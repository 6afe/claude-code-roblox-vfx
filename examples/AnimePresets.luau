--!strict
--[[
	AnimePresets — anime-grade preset effects (client-side ModuleScript).
	v1.4.0 readability pass: v1.3.0 tested in Studio read tiny/dark/
	distant in a wide dark scene. Sizes/brightness now follow the
	READABILITY floors (skills/vfx-readability-quality-gate): domain
	radius 14 with 0.55-wide rings + filled ground disc, aura ~9 studs
	tall with a real light, beam width 2.2 with Brightness-8 impact.
	Built/locally checked only — Studio test judges.

	Each preset is layered per skills/anime-vfx-composition:
	white core + colored edge, staggered timing, something falls,
	something lingers, light/shake on the strike frame.

		local AnimePresets = require(ReplicatedStorage.AnimePresets)

		-- 3-hit slash combo (needs SlashEffect beside this module):
		AnimePresets.slashCombo(character, { slashModule = SlashEffect })

		-- Domain / magic circle: counter-rotating rune rings, rising
		-- particles, optional beam pillar. Returns a stoppable handle.
		local domain = AnimePresets.domainCircle(position, {
			color = Color3.fromRGB(170, 90, 255), radius = 14, pillar = true,
		})
		domain:stop()

		-- Aura (stage 1 or 2) and beam (charge -> core+glow -> impact):
		local aura = AnimePresets.aura(character, { stage = 2 })
		AnimePresets.beam(fromPos, toPos, { charge = 0.35, duration = 0.8 })

	Rings/arcs are Neon segment parts (visible with no uploaded
	textures). Replace TEXTURES with your asset ids (white, tinted).
	All presets accept quality (0.35 low / 0.65 med / 1 high).
]]

-- READABILITY FLOORS (v1.4.0) — character ~5 studs tall; effects must
-- read at 30-60 studs. See skills/vfx-readability-quality-gate.
local READABILITY = {
	DOMAIN_RADIUS = 14, -- diameter 28 = 5.6x character height (was 12)
	RING_WIDTH_OUTER = 0.55, -- was 0.32: thin rings vanish at distance
	RING_WIDTH_MID = 0.4,
	RING_WIDTH_INNER = 0.3,
	DOMAIN_LIGHT_BRIGHTNESS = 5, -- spawn pulse; idles at 2.8 (was 3.2/1.9)
	DOMAIN_LIGHT_IDLE = 2.8,
	RISING_RATE = 48, -- was 34
	RISING_SIZE = 0.85, -- peak particle size (was 0.5)
	AURA_HEIGHT_TARGET = 9, -- studs of visible column, ~1.8x character
	AURA_LIGHT_BRIGHTNESS = { 2.8, 4.2 }, -- stage 1 / stage 2 (was 1.7/2.6)
	AURA_LIGHT_RANGE = 18, -- was 13
	AURA_RING_RADIUS = 3.6, -- was 2.6
	BEAM_WIDTH = 2.2, -- was 1.6
	IMPACT_LIGHT_BRIGHTNESS = 8, -- was 4.5
	IMPACT_LIGHT_RANGE = 30, -- was 20
	BURST_SIZE = 1.3, -- peak spark size (was 0.8)
	GROUND_SHOCKWAVE_WIDTH = 0.5, -- start width (was 0.22)
}

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TEXTURES = {
	Spark = "rbxassetid://0", -- thin spark streak
	Glow = "rbxassetid://0", -- soft radial glow
}

export type Handle = { stop: (self: Handle) -> () }
export type ShakeModule = { add: (amount: number) -> () }

export type ComboOptions = {
	slashModule: { play: (character: Model, options: { [string]: any }) -> () },
	color: Color3?,
	scale: number?,
	quality: number?,
	shake: ShakeModule?,
	onHit: ((index: number) -> ())?,
}

export type DomainOptions = {
	color: Color3?,
	radius: number?,
	quality: number?,
	pillar: boolean?,
	duration: number?, -- auto-stop after this many seconds (nil = manual)
	shake: ShakeModule?,
	onImpact: (() -> ())?,
}

export type AuraOptions = {
	color: Color3?,
	stage: number?, -- 1 or 2 (2 = faster, whiter, stronger)
	quality: number?,
}

export type BeamOptions = {
	color: Color3?,
	width: number?,
	charge: number?, -- anticipation seconds, default 0.3
	duration: number?, -- beam alive seconds, default 0.7
	quality: number?,
	shake: ShakeModule?,
	onImpact: (() -> ())?,
}

type RingState = { model: Model, speed: number, delay: number, angle: number }

local AnimePresets = {}
local WHITE = Color3.new(1, 1, 1)

local function makeAnchor(cframe: CFrame, parent: Instance): Part
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.zero
	anchor.CFrame = cframe
	anchor.Parent = parent
	return anchor
end

local function makeNeonPart(cframe: CFrame, size: Vector3, color: Color3, transparency: number, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function tween(instance: Instance, duration: number, style: Enum.EasingStyle, props: { [string]: any })
	TweenService:Create(instance, TweenInfo.new(duration, style, Enum.EasingDirection.Out), props):Play()
end

local function backOut(t: number): number
	local c = 1.70158
	local u = t - 1
	return 1 + (c + 1) * u * u * u + c * u * u
end

-- Flat segment ring in the XZ plane, parented to a Model whose pivot is
-- the ring center, so callers rotate/scale the whole ring with
-- PivotTo/ScaleTo. radialTicks adds rune boxes pointing outward.
local function buildGroundRing(
	center: Vector3,
	radius: number,
	width: number,
	segments: number,
	color: Color3,
	transparency: number,
	radialTicks: number,
	parent: Instance
): Model
	local model = Instance.new("Model")
	model.Parent = parent
	local pivot = makeAnchor(CFrame.new(center), model)
	model.PrimaryPart = pivot
	for i = 0, segments - 1 do
		local angle = (i / segments) * math.pi * 2
		local pos = center + Vector3.new(math.cos(angle) * radius, 0, math.sin(angle) * radius)
		local segLength = (math.pi * 2 * radius / segments) * 1.12
		makeNeonPart(
			CFrame.new(pos) * CFrame.Angles(0, -(angle + math.pi / 2), 0),
			Vector3.new(segLength, 0.07, width),
			color,
			transparency,
			model
		)
	end
	for i = 0, radialTicks - 1 do
		local angle = (i / radialTicks) * math.pi * 2
		local pos = center + Vector3.new(math.cos(angle) * radius, 0.02, math.sin(angle) * radius)
		makeNeonPart(
			CFrame.new(pos) * CFrame.Angles(0, -angle, 0),
			Vector3.new(width * 2.4, 0.09, width * 0.45),
			WHITE:Lerp(color, 0.35),
			math.max(0, transparency - 0.15),
			model
		)
	end
	return model
end

-- One-shot expanding ground shockwave (segment ring tweened outward).
local function groundShockwave(center: Vector3, startRadius: number, endRadius: number, color: Color3, parent: Instance)
	local segments = 28
	for i = 0, segments - 1 do
		local angle = (i / segments) * math.pi * 2
		local dir = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local segLength = (math.pi * 2 * endRadius / segments) * 1.05
		local segment = makeNeonPart(
			CFrame.new(center + dir * startRadius) * CFrame.Angles(0, -(angle + math.pi / 2), 0),
			Vector3.new(segLength * 0.4, 0.09, READABILITY.GROUND_SHOCKWAVE_WIDTH),
			WHITE:Lerp(color, 0.4),
			0.12,
			parent
		)
		tween(segment, 0.5, Enum.EasingStyle.Quint, {
			CFrame = CFrame.new(center + dir * endRadius) * CFrame.Angles(0, -(angle + math.pi / 2), 0),
			Size = Vector3.new(segLength, 0.09, 0.22),
			Transparency = 1,
		})
	end
end

local function burstEmitter(parent: Instance, color: Color3, count: number, quality: number)
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = TEXTURES.Spark
	emitter.Rate = 0
	emitter.Lifetime = NumberRange.new(0.3, 0.65)
	emitter.Speed = NumberRange.new(18, 38)
	emitter.SpreadAngle = Vector2.new(70, 70)
	emitter.Drag = 4.5
	emitter.Acceleration = Vector3.new(0, -22, 0)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Color = ColorSequence.new(WHITE, color)
	emitter.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, READABILITY.BURST_SIZE),
		NumberSequenceKeypoint.new(1, 0.12),
	})
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = parent
	emitter:Emit(math.max(8, math.round(count * quality)))
end

-- 3-hit slash combo: alternating roll, finisher bigger + longer hit-stop.
function AnimePresets.slashCombo(character: Model, options: ComboOptions)
	local color = options.color or Color3.fromRGB(160, 220, 255)
	local scale = options.scale or 1
	local quality = options.quality or 1
	local hits = {
		{ roll = -40, scale = scale, hitStop = 0.04, anticipation = 0.06, shakeAmount = 0.28 },
		{ roll = 38, scale = scale * 1.1, hitStop = 0.05, anticipation = 0.03, shakeAmount = 0.32 },
		{ roll = -8, scale = scale * 1.5, hitStop = 0.09, anticipation = 0.12, shakeAmount = 0.55 },
	}
	for index, hit in hits do
		task.delay((index - 1) * 0.34, function()
			if not character.Parent then
				return
			end
			options.slashModule.play(character, {
				color = color,
				scale = hit.scale,
				roll = hit.roll,
				quality = quality,
				anticipation = hit.anticipation,
				hitStop = hit.hitStop,
				shake = options.shake,
				shakeAmount = hit.shakeAmount,
				onImpact = function()
					local onHit = options.onHit
					if onHit then
						onHit(index)
					end
				end,
			})
		end)
	end
end

-- Domain / magic circle: 3 counter-rotating rune rings + rising
-- particles + light + optional beam pillar. Stoppable handle.
function AnimePresets.domainCircle(position: Vector3, options: DomainOptions?): Handle
	local opts: DomainOptions = options or {}
	local color = opts.color or Color3.fromRGB(170, 90, 255)
	local radius = opts.radius or READABILITY.DOMAIN_RADIUS
	local quality = math.clamp(opts.quality or 1, 0.1, 1)
	local ground = position + Vector3.new(0, 0.12, 0)

	local root = makeAnchor(CFrame.new(position), workspace)
	local shake = opts.shake
	if shake then
		shake.add(0.45)
	end
	local onImpact = opts.onImpact
	if onImpact then
		onImpact()
	end

	-- Spawn impact: flash + shockwave + light pulse.
	local flash = makeNeonPart(CFrame.new(position + Vector3.new(0, 1, 0)), Vector3.one * 2, WHITE, 0, root)
	flash.Shape = Enum.PartType.Ball
	tween(flash, 0.2, Enum.EasingStyle.Quint, { Size = Vector3.one * radius * 1.1, Transparency = 1 })
	groundShockwave(ground, radius * 0.25, radius * 1.25, color, root)
	burstEmitter(root, color, 44, quality)

	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = READABILITY.DOMAIN_LIGHT_BRIGHTNESS
	light.Range = radius * 2.6
	light.Shadows = false
	light.Parent = root
	tween(light, 0.5, Enum.EasingStyle.Quint, { Brightness = READABILITY.DOMAIN_LIGHT_IDLE })

	-- Counter-rotating rings; inner rings faster (parallax = depth).
	local rings: { RingState } = {
		{ model = buildGroundRing(ground, radius, READABILITY.RING_WIDTH_OUTER, 36, color, 0.05, 20, root), speed = 0.44, delay = 0, angle = 0 },
		{ model = buildGroundRing(ground, radius * 0.78, READABILITY.RING_WIDTH_MID, 30, WHITE:Lerp(color, 0.55), 0.1, 16, root), speed = -0.7, delay = 0.08, angle = 0 },
		{ model = buildGroundRing(ground, radius * 0.55, READABILITY.RING_WIDTH_INNER, 24, color, 0.16, 0, root), speed = 1.05, delay = 0.16, angle = 0 },
	}

	-- Filled ground disc: a ring alone reads as an outline at distance;
	-- the disc gives the domain a body the eye can lock onto.
	local disc = makeNeonPart(
		CFrame.new(ground.X, ground.Y - 0.04, ground.Z) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(0.06, radius * 2, radius * 2), color, 0.78, root
	)
	disc.Shape = Enum.PartType.Cylinder
	tween(disc, 0.4, Enum.EasingStyle.Quad, { Transparency = 0.68 })

	-- Rising particles inside the circle.
	local rising = Instance.new("ParticleEmitter")
	rising.Texture = TEXTURES.Glow
	rising.Rate = READABILITY.RISING_RATE * quality
	rising.EmissionDirection = Enum.NormalId.Top
	rising.Lifetime = NumberRange.new(1.2, 2.0)
	rising.Speed = NumberRange.new(4, 8)
	rising.SpreadAngle = Vector2.new(12, 12)
	rising.Acceleration = Vector3.new(0, 1.8, 0)
	rising.LightEmission = 1
	rising.LightInfluence = 0
	rising.Color = ColorSequence.new(WHITE, color)
	rising.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.35, READABILITY.RISING_SIZE),
		NumberSequenceKeypoint.new(1, 0.08),
	})
	rising.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(0.3, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	-- Emitter shape: disc matching the domain (Shape = Disc, radius via
	-- ShapeStyle/ShapeInOut only scale the disc; approximate with a flat
	-- box part the size of the circle).
	rising.Shape = Enum.ParticleEmitterShape.Disc
	rising.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rising.Parent = root
	-- Note: disc radius follows the parent part size; root is zero-size,
	-- so widen it (invisible) to spread emission across the circle.
	root.Size = Vector3.new(radius * 1.5, 0.1, radius * 1.5)

	-- Optional beam pillar (ultimates / summoning).
	local pillarCore: Part? = nil
	local pillarGlow: Part? = nil
	if opts.pillar then
		local height = radius * 2.6
		local pillarCF = CFrame.new(position + Vector3.new(0, height / 2, 0)) * CFrame.Angles(0, 0, math.pi / 2)
		pillarGlow = makeNeonPart(pillarCF, Vector3.new(height, radius * 0.85, radius * 0.85), color, 0.65, root)
		pillarGlow.Shape = Enum.PartType.Cylinder
		pillarCore = makeNeonPart(pillarCF, Vector3.new(height, radius * 0.42, radius * 0.42), WHITE:Lerp(color, 0.3), 0.35, root)
		pillarCore.Shape = Enum.PartType.Cylinder
	end

	local startTime = os.clock()
	local stopped = false
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function(dt: number)
		if stopped or not root.Parent then
			return
		end
		local elapsed = os.clock() - startTime
		for _, ring in rings do
			ring.angle += ring.speed * dt
			ring.model:PivotTo(CFrame.new(ground) * CFrame.Angles(0, ring.angle, 0))
			local t = math.clamp((elapsed - ring.delay) / 0.38, 0, 1)
			if elapsed - ring.delay < 0.5 then
				ring.model:ScaleTo(math.max(0.02, backOut(t)))
			end
		end
		-- Light breathing (Sine is for idle motion).
		light.Brightness = READABILITY.DOMAIN_LIGHT_IDLE + math.sin(elapsed * 2.2) * 0.5
		local core, glow = pillarCore, pillarGlow
		if core and glow then
			local flicker = 1 + math.sin(elapsed * 23) * 0.05 + math.sin(elapsed * 41) * 0.03
			local height = radius * 2.6
			core.Size = Vector3.new(height, radius * 0.42 * flicker, radius * 0.42 * flicker)
			glow.Size = Vector3.new(height, radius * 0.85 * flicker, radius * 0.85 * flicker)
		end
	end)

	local handle: Handle
	handle = {
		stop = function(_self: Handle)
			if stopped then
				return
			end
			stopped = true
			if connection then
				connection:Disconnect()
			end
			rising.Enabled = false
			groundShockwave(ground, radius * 0.8, radius * 1.5, color, root)
			tween(light, 0.4, Enum.EasingStyle.Quad, { Brightness = 0 })
			for _, descendant in root:GetDescendants() do
				if descendant:IsA("BasePart") and descendant ~= root then
					tween(descendant, 0.35, Enum.EasingStyle.Quad, { Transparency = 1 })
				end
			end
			Debris:AddItem(root, 1.6)
		end,
	}
	local autoStop = opts.duration
	if autoStop then
		task.delay(autoStop, function()
			handle:stop()
		end)
	end
	return handle
end

-- Aura: rising particles + pulsing ground ring + Highlight + light.
-- Stage 2 = faster/whiter/stronger. Stoppable handle; auto-stops if
-- the character is removed.
function AnimePresets.aura(character: Model, options: AuraOptions?): Handle
	local opts: AuraOptions = options or {}
	local color = opts.color or Color3.fromRGB(255, 190, 60)
	local stage = math.clamp(opts.stage or 1, 1, 2)
	local quality = math.clamp(opts.quality or 1, 0.1, 1)
	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?

	local handle: Handle
	if not root then
		handle = { stop = function(_self: Handle) end }
		return handle
	end

	local attachment = Instance.new("Attachment")
	attachment.Position = Vector3.new(0, -2.4, 0)
	attachment.Parent = root

	local function risingEmitter(rate: number, size: number, speedMin: number, speedMax: number, tint: Color3)
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = TEXTURES.Glow
		emitter.Rate = rate * quality
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.Lifetime = NumberRange.new(0.7, 1.15)
		emitter.Speed = NumberRange.new(speedMin, speedMax)
		emitter.SpreadAngle = Vector2.new(16, 16)
		emitter.Acceleration = Vector3.new(0, 7, 0)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Color = ColorSequence.new(WHITE:Lerp(tint, 0.4), tint)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size),
			NumberSequenceKeypoint.new(1, size * 0.15),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Shape = Enum.ParticleEmitterShape.Disc
		emitter.Parent = attachment
		return emitter
	end
	-- Fat soft core + thin fast streaks (thickness contrast).
	-- Column math: avg speed ~7 * lifetime ~0.9 + buoyancy ~= 9 studs
	-- of visible aura above the feet (AURA_HEIGHT_TARGET).
	local coreEmitter = risingEmitter(if stage == 2 then 64 else 44, 2.0, 5, 9, color)
	local streakEmitter = risingEmitter(if stage == 2 then 44 else 28, 0.6, 11, 18, WHITE:Lerp(color, 0.5))

	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.FillTransparency = 0.6
	highlight.OutlineColor = WHITE:Lerp(color, 0.4)
	highlight.OutlineTransparency = 0.1
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character

	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = READABILITY.AURA_LIGHT_BRIGHTNESS[stage]
	light.Range = READABILITY.AURA_LIGHT_RANGE
	light.Shadows = false
	light.Parent = attachment

	local ringRoot = makeAnchor(CFrame.new(root.Position), workspace)
	local ring = buildGroundRing(root.Position - Vector3.new(0, 2.85, 0), READABILITY.AURA_RING_RADIUS, 0.32, 26, color, 0.12, 12, ringRoot)

	local startTime = os.clock()
	local stopped = false
	local connection: RBXScriptConnection? = nil
	connection = RunService.RenderStepped:Connect(function(_dt: number)
		if stopped then
			return
		end
		if not root.Parent then
			handle:stop()
			return
		end
		local elapsed = os.clock() - startTime
		local feet = root.Position - Vector3.new(0, 2.85, 0)
		local pulse = 1 + math.sin(elapsed * (if stage == 2 then 5.2 else 3.4)) * 0.14
		ring:PivotTo(CFrame.new(feet) * CFrame.Angles(0, elapsed * 0.9, 0))
		ring:ScaleTo(pulse)
		highlight.FillTransparency = 0.6 + math.sin(elapsed * 4) * 0.08
		light.Brightness = READABILITY.AURA_LIGHT_BRIGHTNESS[stage] + math.sin(elapsed * 6.5) * 0.6
	end)

	handle = {
		stop = function(_self: Handle)
			if stopped then
				return
			end
			stopped = true
			if connection then
				connection:Disconnect()
			end
			coreEmitter.Enabled = false
			streakEmitter.Enabled = false
			tween(light, 0.3, Enum.EasingStyle.Quad, { Brightness = 0 })
			tween(highlight, 0.3, Enum.EasingStyle.Quad, { FillTransparency = 1, OutlineTransparency = 1 })
			Debris:AddItem(attachment, 1.1)
			Debris:AddItem(highlight, 0.35)
			Debris:AddItem(ringRoot, 0.1)
		end,
	}
	return handle
end

-- Beam: charge orb -> white core + colored glow cylinders -> impact
-- burst (flash/sparks/shockwave/light) -> cutoff flash. Stoppable.
function AnimePresets.beam(fromPos: Vector3, toPos: Vector3, options: BeamOptions?): Handle
	local opts: BeamOptions = options or {}
	local color = opts.color or Color3.fromRGB(120, 200, 255)
	local width = opts.width or READABILITY.BEAM_WIDTH
	local charge = opts.charge or 0.3
	local duration = opts.duration or 0.7
	local quality = math.clamp(opts.quality or 1, 0.1, 1)

	local root = makeAnchor(CFrame.new(fromPos), workspace)
	local stopped = false

	-- Anticipation: gathering orb at the muzzle.
	local orb = makeNeonPart(CFrame.new(fromPos), Vector3.one * 0.6, color, 0.25, root)
	orb.Shape = Enum.PartType.Ball
	tween(orb, math.max(0.05, charge), Enum.EasingStyle.Quad, {
		Size = Vector3.one * width * 2.2,
		Transparency = 0.02,
	})
	local chargeLight = Instance.new("PointLight")
	chargeLight.Color = color
	chargeLight.Brightness = 2
	chargeLight.Range = 18
	chargeLight.Shadows = false
	chargeLight.Parent = root
	tween(chargeLight, math.max(0.05, charge), Enum.EasingStyle.Quad, { Brightness = 6 })

	local handle: Handle
	handle = {
		stop = function(_self: Handle)
			if stopped then
				return
			end
			stopped = true
			for _, descendant in root:GetDescendants() do
				if descendant:IsA("BasePart") and descendant ~= root then
					tween(descendant, 0.18, Enum.EasingStyle.Quad, { Transparency = 1 })
				elseif descendant:IsA("PointLight") then
					tween(descendant, 0.18, Enum.EasingStyle.Quad, { Brightness = 0 })
				end
			end
			Debris:AddItem(root, 1.2)
		end,
	}

	task.delay(charge, function()
		if stopped or not root.Parent then
			return
		end
		local shake = opts.shake
		if shake then
			shake.add(0.5)
		end
		local onImpact = opts.onImpact
		if onImpact then
			onImpact()
		end
		tween(orb, 0.12, Enum.EasingStyle.Quint, { Size = Vector3.one * width * 2.6, Transparency = 1 })

		local mid = (fromPos + toPos) / 2
		local length = (toPos - fromPos).Magnitude
		-- Cylinder height runs along X; rotate so X aims at the target.
		local beamCF = CFrame.lookAt(mid, toPos) * CFrame.Angles(0, math.pi / 2, 0)
		local glow = makeNeonPart(beamCF, Vector3.new(length, width * 2.2, width * 2.2), color, 0.45, root)
		glow.Shape = Enum.PartType.Cylinder
		local core = makeNeonPart(beamCF, Vector3.new(length, width, width), WHITE, 0.05, root)
		core.Shape = Enum.PartType.Cylinder

		-- Impact burst where the beam lands: this is where damage reads.
		local impact = makeAnchor(CFrame.new(toPos), root)
		local flash = makeNeonPart(CFrame.new(toPos), Vector3.one * width * 1.4, WHITE, 0, root)
		flash.Shape = Enum.PartType.Ball
		tween(flash, 0.22, Enum.EasingStyle.Quint, { Size = Vector3.one * width * 5.5, Transparency = 1 })
		burstEmitter(impact, color, 48, quality)
		groundShockwave(toPos + Vector3.new(0, 0.1, 0), width * 0.8, width * 6, color, root)
		local impactLight = Instance.new("PointLight")
		impactLight.Color = color
		impactLight.Brightness = READABILITY.IMPACT_LIGHT_BRIGHTNESS
		impactLight.Range = READABILITY.IMPACT_LIGHT_RANGE
		impactLight.Shadows = false
		impactLight.Parent = impact
		tween(impactLight, duration, Enum.EasingStyle.Quad, { Brightness = 2 })

		-- Width flicker while alive.
		task.spawn(function()
			local rng = Random.new()
			while not stopped and core.Parent do
				local f = rng:NextNumber(0.88, 1.14)
				core.Size = Vector3.new(length, width * f, width * f)
				glow.Size = Vector3.new(length, width * 2.2 * f, width * 2.2 * f)
				task.wait(0.045)
			end
		end)

		task.delay(duration, function()
			if not stopped then
				handle:stop()
			end
		end)
	end)

	return handle
end

return AnimePresets
