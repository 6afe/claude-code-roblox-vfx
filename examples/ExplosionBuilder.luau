--!strict
--[[
	ExplosionBuilder — config-driven layered explosion (client ModuleScript).

	Usage:
		local ExplosionBuilder = require(ReplicatedStorage.ExplosionBuilder)
		ExplosionBuilder.play(position, {
			color = Color3.fromRGB(255, 140, 40), -- fire; try ice/poison/void
			scale = 1.5,
			quality = 1, -- 0.35 low .. 1 high (particle multiplier)
		})

	Beats: flash -> fire core -> sparks -> smoke -> shockwave ring -> light
	decay -> scorch decal. Counts scale with scale^2 but are capped.
	Replace TEXTURES with your uploaded asset ids (white textures, tinted).
]]

-- READABILITY FLOORS (v1.4.0): flash diameter 14, light Brightness 8 /
-- Range 32 (was 5/26), spark size 1.0 (was 0.7). Ground ring already
-- 26 diameter; decal transparency 0.08 so the ring body reads.
local READABILITY = {
	FLASH_DIAMETER = 14,
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 32,
	SPARK_SIZE = 1.0,
	RING_DIAMETER = 30,
	SCORCH_DIAMETER = 12,
}

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local TEXTURES = {
	Glow = "rbxassetid://0", -- soft circle
	Flame = "rbxassetid://0", -- flame blob
	Spark = "rbxassetid://0", -- thin spark streak
	Smoke = "rbxassetid://0", -- blotchy smoke puff
	Ring = "rbxassetid://0", -- ring gradient
	Scorch = "rbxassetid://0", -- dark blotch (normal blending)
}

export type ExplosionOptions = {
	color: Color3?,
	scale: number?,
	quality: number?,
	light: boolean?,
}

local ExplosionBuilder = {}

local function anchorAt(position: Vector3): Part
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.zero
	anchor.CFrame = CFrame.new(position)
	anchor.Parent = workspace
	return anchor
end

local function burst(
	parent: Instance,
	texture: string,
	color: Color3,
	count: number,
	configure: (ParticleEmitter) -> ()
)
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.Rate = 0
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.3, color),
		ColorSequenceKeypoint.new(1, color),
	})
	configure(e)
	e.Parent = parent
	e:Emit(count)
	return e
end

function ExplosionBuilder.play(position: Vector3, options: ExplosionOptions?)
	local opts: ExplosionOptions = options or {}
	local color = opts.color or Color3.fromRGB(255, 140, 40)
	local scale = opts.scale or 1
	local quality = math.clamp(opts.quality or 1, 0.2, 1)
	local countScale = math.min(scale * scale, 4) * quality

	local anchor = anchorAt(position)
	local maxLife = 0

	-- Flash: one huge short-lived glow.
	burst(anchor, TEXTURES.Glow, color, 1, function(e)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Lifetime = NumberRange.new(0.16, 0.16)
		e.Speed = NumberRange.new(0, 0)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 5 * scale),
			NumberSequenceKeypoint.new(1, READABILITY.FLASH_DIAMETER * scale),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 1),
		})
	end)

	-- Fire core.
	burst(anchor, TEXTURES.Flame, color, math.floor(38 * countScale), function(e)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Lifetime = NumberRange.new(0.35, 0.7)
		e.Speed = NumberRange.new(10, 22)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Drag = 3
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-120, 120)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.6 * scale, 0.5),
			NumberSequenceKeypoint.new(0.4, 3.2 * scale, 0.8),
			NumberSequenceKeypoint.new(1, 1.2 * scale, 0.4),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.7, 0.45),
			NumberSequenceKeypoint.new(1, 1),
		})
	end)
	maxLife = math.max(maxLife, 0.7)

	-- Sparks with gravity.
	burst(anchor, TEXTURES.Spark, color, math.floor(52 * countScale), function(e)
		e.LightEmission = 1
		e.LightInfluence = 0
		e.Lifetime = NumberRange.new(0.4, 1.1)
		e.Speed = NumberRange.new(24, 48)
		e.SpreadAngle = Vector2.new(180, 180)
		e.Acceleration = Vector3.new(0, -42, 0)
		e.Drag = 1.2
		e.Rotation = NumberRange.new(0, 360)
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, READABILITY.SPARK_SIZE),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end)
	maxLife = math.max(maxLife, 1.1)

	-- Smoke aftermath (normal blending, lit by scene).
	task.delay(0.07, function()
		if not anchor.Parent then
			return
		end
		burst(anchor, TEXTURES.Smoke, Color3.fromRGB(70, 66, 62), math.floor(16 * countScale), function(e)
			e.LightEmission = 0
			e.LightInfluence = 0.7
			e.Lifetime = NumberRange.new(1.2, 2.2)
			e.Speed = NumberRange.new(4, 10)
			e.SpreadAngle = Vector2.new(180, 180)
			e.Acceleration = Vector3.new(0, 5, 0)
			e.Drag = 2
			e.Rotation = NumberRange.new(0, 360)
			e.RotSpeed = NumberRange.new(-45, 45)
			e.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.4 * scale, 0.7),
				NumberSequenceKeypoint.new(1, 6.5 * scale, 1.4),
			})
			e.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.45),
				NumberSequenceKeypoint.new(1, 1),
			})
		end)
	end)
	maxLife = math.max(maxLife, 2.3)

	-- Shockwave ring on the ground.
	local ring = Instance.new("Part")
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CastShadow = false
	ring.Transparency = 1
	ring.Size = Vector3.new(2, 0.05, 2)
	ring.CFrame = CFrame.new(position + Vector3.new(0, -1.4, 0))
	ring.Parent = workspace

	local ringDecal = Instance.new("Decal")
	ringDecal.Texture = TEXTURES.Ring
	ringDecal.Face = Enum.NormalId.Top
	ringDecal.Color3 = color
	ringDecal.Transparency = 0.08
	ringDecal.Parent = ring

	TweenService:Create(
		ring,
		TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ Size = Vector3.new(READABILITY.RING_DIAMETER * scale, 0.05, READABILITY.RING_DIAMETER * scale) }
	):Play()
	TweenService:Create(
		ringDecal,
		TweenInfo.new(0.55, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ Transparency = 1 }
	):Play()
	Debris:AddItem(ring, 0.7)

	-- Light flash with decay (skip on low quality).
	if opts.light ~= false and quality > 0.4 then
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS
		light.Range = READABILITY.LIGHT_RANGE * scale
		light.Shadows = false
		light.Parent = anchor
		TweenService:Create(
			light,
			TweenInfo.new(0.4, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Brightness = 0, Range = 8 * scale }
		):Play()
	end

	-- Scorch decal that lingers, then fades.
	local scorch = Instance.new("Part")
	scorch.Anchored = true
	scorch.CanCollide = false
	scorch.CanQuery = false
	scorch.CastShadow = false
	scorch.Transparency = 1
	scorch.Size = Vector3.new(READABILITY.SCORCH_DIAMETER * scale, 0.05, READABILITY.SCORCH_DIAMETER * scale)
	scorch.CFrame = CFrame.new(position + Vector3.new(0, -1.45, 0))
	scorch.Parent = workspace

	local scorchDecal = Instance.new("Decal")
	scorchDecal.Texture = TEXTURES.Scorch
	scorchDecal.Face = Enum.NormalId.Top
	scorchDecal.Transparency = 0.25
	scorchDecal.Parent = scorch

	task.delay(4, function()
		if scorchDecal.Parent then
			TweenService:Create(
				scorchDecal,
				TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
				{ Transparency = 1 }
			):Play()
		end
	end)
	Debris:AddItem(scorch, 6.2)

	Debris:AddItem(anchor, maxLife + 0.2)
end

return ExplosionBuilder
