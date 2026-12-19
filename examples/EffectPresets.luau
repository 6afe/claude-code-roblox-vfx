--!strict
--[[
	EffectPresets — config-table preset library + builder (client ModuleScript).

	Usage:
		local EffectPresets = require(ReplicatedStorage.EffectPresets)
		EffectPresets.play("HitSpark", position, { color = Color3.fromRGB(120, 200, 255) })
		local fire = EffectPresets.play("Campfire", position) -- continuous
		fire:stop()

	Presets are data (see skills/roblox-vfx-presets).
	v1.4.0 readability floors applied: burst particle peak size >= 0.9,
	flash/glow >= 2.6, impact lights Brightness >= 4 / Range >= 20,
	continuous rates raised so columns read at 30-60 studs. Small
	presets (HitSpark) are hit feedback, not silhouettes — they get
	size/count, not arc scale. See vfx-readability-quality-gate. Options: color tint
	override, scale (counts scale^2, capped), quality 0.35..1.
	Replace TEXTURES with your uploaded ids (white textures, tinted).
	Server validates gameplay and fires parameters; clients call play().
]]

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local TEXTURES: { [string]: string } = {
	soft_circle = "rbxassetid://0",
	glow = "rbxassetid://0",
	spark = "rbxassetid://0",
	smoke = "rbxassetid://0",
	ring = "rbxassetid://0",
	slash = "rbxassetid://0",
	star = "rbxassetid://0",
	plus = "rbxassetid://0",
}

export type Layer = {
	template: string,
	count: number, -- 0 = continuous
	rate: number?,
	delay: number,
	lifetime: NumberRange,
	speed: NumberRange,
	spread: number,
	size: number,
	color: Color3,
	lightEmission: number,
	drag: number?,
	acceleration: Vector3?,
	rotSpeed: NumberRange?,
}

export type Preset = {
	duration: number, -- math.huge = continuous, returns handle
	layers: { Layer },
	light: { color: Color3, brightness: number, range: number, duration: number }?,
	shake: { magnitude: number, duration: number }?,
}

export type PlayOptions = {
	color: Color3?,
	scale: number?,
	quality: number?,
	parent: Instance?, -- attach anchor here (e.g. character part) instead of workspace
}

export type Handle = { stop: (self: Handle) -> () }

local PRESETS: { [string]: Preset } = {
	HitSpark = {
		duration = 0.35,
		layers = {
			{ template = "spark", count = 16, delay = 0, lifetime = NumberRange.new(0.2, 0.4),
				speed = NumberRange.new(16, 30), spread = 70, size = 0.9,
				color = Color3.fromRGB(255, 220, 150), lightEmission = 1, drag = 6 },
			{ template = "glow", count = 1, delay = 0, lifetime = NumberRange.new(0.12),
				speed = NumberRange.new(0), spread = 0, size = 2.6,
				color = Color3.fromRGB(255, 200, 120), lightEmission = 1 },
		},
	},
	CritBurst = {
		duration = 0.6,
		layers = {
			{ template = "star", count = 22, delay = 0, lifetime = NumberRange.new(0.35, 0.65),
				speed = NumberRange.new(20, 38), spread = 90, size = 1.1,
				color = Color3.fromRGB(255, 190, 40), lightEmission = 1, drag = 5,
				rotSpeed = NumberRange.new(-360, 360) },
			{ template = "ring", count = 1, delay = 0, lifetime = NumberRange.new(0.3),
				speed = NumberRange.new(0), spread = 0, size = 5,
				color = Color3.fromRGB(255, 210, 80), lightEmission = 1 },
			{ template = "glow", count = 1, delay = 0, lifetime = NumberRange.new(0.18),
				speed = NumberRange.new(0), spread = 0, size = 4,
				color = Color3.fromRGB(255, 180, 60), lightEmission = 1 },
		},
		light = { color = Color3.fromRGB(255, 190, 80), brightness = 4, range = 20, duration = 0.25 },
		shake = { magnitude = 0.15, duration = 0.15 },
	},
	HealRing = {
		duration = math.huge,
		layers = {
			{ template = "plus", count = 0, rate = 18, delay = 0, lifetime = NumberRange.new(0.9, 1.4),
				speed = NumberRange.new(4, 6), spread = 12, size = 0.85,
				color = Color3.fromRGB(120, 255, 160), lightEmission = 1 },
			{ template = "ring", count = 0, rate = 2, delay = 0, lifetime = NumberRange.new(0.9),
				speed = NumberRange.new(0), spread = 0, size = 7,
				color = Color3.fromRGB(90, 230, 140), lightEmission = 0.8 },
		},
	},
	LevelUp = {
		duration = 1.2,
		layers = {
			{ template = "star", count = 40, delay = 0.1, lifetime = NumberRange.new(0.7, 1.2),
				speed = NumberRange.new(12, 20), spread = 25, size = 0.95,
				color = Color3.fromRGB(255, 225, 120), lightEmission = 1,
				acceleration = Vector3.new(0, -8, 0), rotSpeed = NumberRange.new(-270, 270) },
			{ template = "ring", count = 1, delay = 0, lifetime = NumberRange.new(0.5),
				speed = NumberRange.new(0), spread = 0, size = 9,
				color = Color3.fromRGB(255, 215, 100), lightEmission = 1 },
			{ template = "glow", count = 1, delay = 0, lifetime = NumberRange.new(0.8),
				speed = NumberRange.new(0), spread = 0, size = 5,
				color = Color3.fromRGB(255, 230, 160), lightEmission = 1 },
		},
		light = { color = Color3.fromRGB(255, 220, 130), brightness = 5, range = 24, duration = 0.8 },
	},
	PoisonCloud = {
		duration = math.huge,
		layers = {
			{ template = "smoke", count = 0, rate = 14, delay = 0, lifetime = NumberRange.new(1.6, 2.4),
				speed = NumberRange.new(1, 2.5), spread = 180, size = 3.5,
				color = Color3.fromRGB(90, 200, 80), lightEmission = 0.15, drag = 1 },
			{ template = "soft_circle", count = 0, rate = 8, delay = 0, lifetime = NumberRange.new(0.6, 1.0),
				speed = NumberRange.new(2, 3.5), spread = 40, size = 0.95,
				color = Color3.fromRGB(150, 255, 130), lightEmission = 0.6 },
		},
	},
	Campfire = {
		duration = math.huge,
		layers = {
			{ template = "glow", count = 0, rate = 34, delay = 0, lifetime = NumberRange.new(0.45, 0.75),
				speed = NumberRange.new(3.5, 5.5), spread = 14, size = 1.6,
				color = Color3.fromRGB(255, 150, 50), lightEmission = 1 },
			{ template = "spark", count = 0, rate = 10, delay = 0, lifetime = NumberRange.new(0.9, 1.8),
				speed = NumberRange.new(4, 7), spread = 30, size = 0.35,
				color = Color3.fromRGB(255, 190, 90), lightEmission = 1,
				acceleration = Vector3.new(0, 2, 0) },
			{ template = "smoke", count = 0, rate = 3, delay = 0, lifetime = NumberRange.new(1.8, 2.6),
				speed = NumberRange.new(2), spread = 10, size = 1.8,
				color = Color3.fromRGB(120, 120, 120), lightEmission = 0 },
		},
		light = { color = Color3.fromRGB(255, 160, 70), brightness = 3, range = 22, duration = math.huge },
	},
	CoinBurst = {
		duration = 0.9,
		layers = {
			{ template = "star", count = 32, delay = 0, lifetime = NumberRange.new(0.6, 1.0),
				speed = NumberRange.new(14, 22), spread = 60, size = 0.8,
				color = Color3.fromRGB(255, 205, 60), lightEmission = 1,
				acceleration = Vector3.new(0, -45, 0), rotSpeed = NumberRange.new(-360, 360) },
			{ template = "soft_circle", count = 16, delay = 0.05, lifetime = NumberRange.new(0.45, 0.8),
				speed = NumberRange.new(12, 18), spread = 70, size = 0.8,
				color = Color3.fromRGB(255, 225, 130), lightEmission = 1,
				acceleration = Vector3.new(0, -45, 0) },
		},
	},
	GroundSlam = {
		duration = 1,
		layers = {
			{ template = "smoke", count = 24, delay = 0, lifetime = NumberRange.new(0.5, 0.9),
				speed = NumberRange.new(10, 16), spread = 8, size = 2.5,
				color = Color3.fromRGB(170, 150, 130), lightEmission = 0, drag = 3 },
			{ template = "soft_circle", count = 24, delay = 0, lifetime = NumberRange.new(0.5, 0.85),
				speed = NumberRange.new(14, 24), spread = 45, size = 0.95,
				color = Color3.fromRGB(140, 120, 100), lightEmission = 0,
				acceleration = Vector3.new(0, -60, 0) },
			{ template = "ring", count = 1, delay = 0, lifetime = NumberRange.new(0.35),
				speed = NumberRange.new(0), spread = 0, size = 12,
				color = Color3.fromRGB(255, 210, 160), lightEmission = 0.7 },
		},
		light = { color = Color3.fromRGB(255, 190, 130), brightness = 6, range = 28, duration = 0.35 },
		shake = { magnitude = 0.5, duration = 0.35 },
	},
	-- Flat telegraph-grade circle. For the anime domain version
	-- (counter-rotating rune rings + pillar) see AnimePresets.domainCircle.
	MagicCircle = {
		duration = math.huge,
		layers = {
			{ template = "ring", count = 0, rate = 2, delay = 0, lifetime = NumberRange.new(1),
				speed = NumberRange.new(0), spread = 0, size = 11,
				color = Color3.fromRGB(150, 120, 255), lightEmission = 1 },
			{ template = "soft_circle", count = 0, rate = 20, delay = 0, lifetime = NumberRange.new(1.1, 1.8),
				speed = NumberRange.new(3, 5), spread = 20, size = 0.7,
				color = Color3.fromRGB(190, 170, 255), lightEmission = 1 },
		},
	},
}

local EffectPresets = {}
EffectPresets.PRESETS = PRESETS

local function makeAnchor(position: Vector3, parent: Instance?): Part
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.zero
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = parent or workspace
	return anchor
end

local function buildLayer(anchor: Part, layer: Layer, scale: number, quality: number, tint: Color3?)
	local e = Instance.new("ParticleEmitter")
	e.Texture = TEXTURES[layer.template] or TEXTURES.soft_circle
	e.Color = ColorSequence.new(tint or layer.color)
	e.LightEmission = layer.lightEmission
	e.Lifetime = layer.lifetime
	e.Speed = NumberRange.new(layer.speed.Min * scale, layer.speed.Max * scale)
	e.SpreadAngle = Vector2.new(layer.spread, layer.spread)
	e.Drag = layer.drag or 0
	e.Acceleration = layer.acceleration or Vector3.zero
	if layer.rotSpeed then
		e.RotSpeed = layer.rotSpeed
	end
	local s = layer.size * scale
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, s * 0.4),
		NumberSequenceKeypoint.new(0.25, s),
		NumberSequenceKeypoint.new(1, s * 0.15),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = anchor
	return e
end

function EffectPresets.play(name: string, position: Vector3, options: PlayOptions?): Handle?
	local preset = PRESETS[name]
	if not preset then
		warn(`EffectPresets: unknown preset "{name}"`)
		return nil
	end
	local opts: PlayOptions = options or {}
	local scale = opts.scale or 1
	local quality = math.clamp(opts.quality or 1, 0.1, 1)
	local countScale = math.min(scale * scale, 2.5) * quality

	local anchor = makeAnchor(position, opts.parent)
	local emitters: { ParticleEmitter } = {}

	for _, layer in preset.layers do
		local emitter = buildLayer(anchor, layer, scale, quality, opts.color)
		table.insert(emitters, emitter)
		if layer.count > 0 then
			emitter.Rate = 0
			local count = math.max(1, math.round(layer.count * countScale))
			if layer.delay > 0 then
				task.delay(layer.delay, function()
					if emitter.Parent then
						emitter:Emit(count)
					end
				end)
			else
				emitter:Emit(count)
			end
		else
			emitter.Rate = (layer.rate or 10) * quality
			emitter.Enabled = true
		end
	end

	if preset.light then
		local light = Instance.new("PointLight")
		light.Color = opts.color or preset.light.color
		light.Brightness = preset.light.brightness
		light.Range = preset.light.range * scale
		light.Shadows = false
		light.Parent = anchor
		if preset.light.duration ~= math.huge then
			TweenService:Create(light, TweenInfo.new(preset.light.duration), { Brightness = 0 }):Play()
		end
	end

	-- Shake is intentionally left to your CameraShake module: read
	-- preset.shake and call CameraShake.add(magnitude * distanceFalloff).

	local stopped = false
	local handle: Handle = {
		stop = function(_self: Handle)
			if stopped then
				return
			end
			stopped = true
			for _, emitter in emitters do
				emitter.Enabled = false
			end
			Debris:AddItem(anchor, 2.5) -- let live particles finish
		end,
	}

	if preset.duration ~= math.huge then
		Debris:AddItem(anchor, preset.duration + 1)
	end
	return handle
end

return EffectPresets
