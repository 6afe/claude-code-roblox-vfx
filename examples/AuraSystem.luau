--!strict
--[[
	AuraSystem — keyed, start/stop character auras (client-side ModuleScript).

	Usage:
		local AuraSystem = require(ReplicatedStorage.AuraSystem)
		AuraSystem.start(character, "SuperSaiyan", {
			color = Color3.fromRGB(255, 210, 60),
			intensity = 1,
		})
		AuraSystem.stop(character, "SuperSaiyan")

	Layers: rising flames (Disc at feet), orbiting sparks, rotating ground
	ring, pulsing Highlight, PointLight.
	v1.4.0 readability: column ~9 studs tall (was ~5), flame rate 60,
	ring diameter 9 at transparency 0.1, Highlight fill 0.65->0.5, and
	a Brightness-3 / Range-18 light (v1.3.0 had none — auras vanished
	in dark scenes). Floors: skills/vfx-readability-quality-gate. Auras are keyed by name per character — starting
	the same aura twice never stacks; death/removal cleans up automatically.
	Replace TEXTURES with your uploaded asset ids (white textures, tinted).
]]

-- READABILITY FLOORS (v1.4.0): aura column ~9 studs (~1.8x character).
local READABILITY = {
	FLAME_RATE = 60, -- was 42
	FLAME_SIZE_PEAK = 2.8, -- was 2.3
	SPARK_RATE = 26, -- was 18
	SPARK_SIZE = 0.8, -- was 0.55
	RING_DIAMETER = 9, -- was 6.4
	LIGHT_BRIGHTNESS = 3,
	LIGHT_RANGE = 18,
}

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TEXTURES = {
	Flame = "rbxassetid://0", -- soft teardrop / flame blob
	Spark = "rbxassetid://0", -- thin spark streak
	Ring = "rbxassetid://0", -- ring gradient
	Glow = "rbxassetid://0", -- soft circle
}

export type AuraOptions = {
	color: Color3?,
	intensity: number?, -- 0.5 subtle .. 2 ultimate
	rateScale: number?, -- lower for other players (performance)
}

type AuraState = {
	instances: { Instance },
	connections: { RBXScriptConnection },
}

local AuraSystem = {}
local active: { [Model]: { [string]: AuraState } } = {}

local function emitter(parent: Instance, texture: string, color: Color3): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = texture
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
		ColorSequenceKeypoint.new(0.35, color),
		ColorSequenceKeypoint.new(1, color),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(0.7, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.Parent = parent
	return e
end

function AuraSystem.start(character: Model, name: string, options: AuraOptions?)
	local opts: AuraOptions = options or {}
	local color = opts.color or Color3.fromRGB(255, 210, 60)
	local intensity = opts.intensity or 1
	local rateScale = opts.rateScale or 1

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not root or not humanoid then
		return
	end

	-- Never stack the same aura.
	AuraSystem.stop(character, name)

	local instances: { Instance } = {}
	local connections: { RBXScriptConnection } = {}

	-- Rising flames from a disc at the feet.
	local flameAnchor = Instance.new("Attachment")
	flameAnchor.Position = Vector3.new(0, -2.6, 0)
	flameAnchor.Parent = root
	table.insert(instances, flameAnchor)

	local flames = emitter(flameAnchor, TEXTURES.Flame, color)
	flames.Shape = Enum.ParticleEmitterShape.Disc
	flames.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	flames.ShapePartial = 1
	flames.Rate = READABILITY.FLAME_RATE * intensity * rateScale
	flames.Lifetime = NumberRange.new(0.6, 1.0)
	flames.Speed = NumberRange.new(6, 10)
	flames.SpreadAngle = Vector2.new(14, 14)
	flames.Acceleration = Vector3.new(0, 12, 0)
	flames.Drag = 1.5
	flames.Rotation = NumberRange.new(0, 360)
	flames.RotSpeed = NumberRange.new(-90, 90)
	flames.LockedToPart = true
	flames.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1.9 * intensity, 0.4),
		NumberSequenceKeypoint.new(0.6, READABILITY.FLAME_SIZE_PEAK * intensity, 0.5),
		NumberSequenceKeypoint.new(1, 0.6, 0.2),
	})

	-- Orbiting sparks around the body.
	local sparkAnchor = Instance.new("Attachment")
	sparkAnchor.Parent = root
	table.insert(instances, sparkAnchor)

	local sparks = emitter(sparkAnchor, TEXTURES.Spark, color)
	sparks.Shape = Enum.ParticleEmitterShape.Sphere
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	sparks.Rate = READABILITY.SPARK_RATE * intensity * rateScale
	sparks.Lifetime = NumberRange.new(0.6, 1.3)
	sparks.Speed = NumberRange.new(1.5, 3.5)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Acceleration = Vector3.new(0, 7, 0)
	sparks.Rotation = NumberRange.new(0, 360)
	sparks.RotSpeed = NumberRange.new(-240, 240)
	sparks.LockedToPart = false -- sparks trail behind when dashing: energy feel
	sparks.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, READABILITY.SPARK_SIZE),
		NumberSequenceKeypoint.new(1, 0.05),
	})

	-- Rotating ground ring.
	local ring = Instance.new("Part")
	ring.Anchored = false
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.CastShadow = false
	ring.Massless = true
	ring.Transparency = 1
	ring.Size = Vector3.new(READABILITY.RING_DIAMETER * intensity, 0.05, READABILITY.RING_DIAMETER * intensity)
	ring.CFrame = root.CFrame * CFrame.new(0, -2.85, 0)
	ring.Parent = character
	table.insert(instances, ring)

	local weld = Instance.new("WeldConstraint")
	weld.Part0 = root
	weld.Part1 = ring
	weld.Parent = ring

	local ringDecal = Instance.new("Decal")
	ringDecal.Texture = TEXTURES.Ring
	ringDecal.Face = Enum.NormalId.Top
	ringDecal.Color3 = color
	ringDecal.Transparency = 0.1
	ringDecal.Parent = ring

	local angle = 0
	local spinConnection = RunService.Heartbeat:Connect(function(dt)
		angle += dt * 1.4
		-- Rotate the decal's part around Y relative to the character.
		ring.CFrame = (root.CFrame * CFrame.new(0, -2.85, 0)) * CFrame.Angles(0, angle, 0)
	end)
	table.insert(connections, spinConnection)

	-- Pulsing highlight.
	local highlight = Instance.new("Highlight")
	highlight.FillColor = color
	highlight.OutlineColor = color
	highlight.FillTransparency = 0.65
	highlight.OutlineTransparency = 0.15
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character
	table.insert(instances, highlight)

	-- PointLight: the layer v1.3.0 lacked. Without it the aura emits
	-- particles but the world never reacts, and in a dark scene the
	-- character stays a silhouette inside his own effect.
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = READABILITY.LIGHT_BRIGHTNESS * intensity
	light.Range = READABILITY.LIGHT_RANGE
	light.Shadows = false
	light.Parent = root
	table.insert(instances, light)
	local lightPulse = TweenService:Create(
		light,
		TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ Brightness = READABILITY.LIGHT_BRIGHTNESS * intensity * 1.35 }
	)
	lightPulse:Play()

	local pulse = TweenService:Create(
		highlight,
		TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
		{ FillTransparency = 0.5, OutlineTransparency = 0 }
	)
	pulse:Play()

	-- Cleanup on death / removal.
	local function cleanup()
		AuraSystem.stop(character, name)
	end
	table.insert(connections, humanoid.Died:Connect(cleanup))
	table.insert(connections, character.AncestryChanged:Connect(function(_, parent)
		if not parent then
			cleanup()
		end
	end))

	active[character] = active[character] or {}
	active[character][name] = { instances = instances, connections = connections }
end

function AuraSystem.stop(character: Model, name: string)
	local byName = active[character]
	if not byName or not byName[name] then
		return
	end
	local state = byName[name]
	byName[name] = nil
	for _, connection in state.connections do
		connection:Disconnect()
	end
	for _, instance in state.instances do
		instance:Destroy()
	end
	if next(byName) == nil then
		active[character] = nil
	end
end

function AuraSystem.isActive(character: Model, name: string): boolean
	return active[character] ~= nil and active[character][name] ~= nil
end

return AuraSystem
