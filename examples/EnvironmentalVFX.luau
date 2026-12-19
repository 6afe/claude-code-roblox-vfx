--!strict
--[[
	EnvironmentalVFX — rain / petals / embers / ash / fireflies with one
	global wind, camera-following anchor, intensity crossfades, and a
	domain override (rain stops, domain embers rise). Client-side.
	See skills/environmental-and-ui-vfx. Zone weather: WeatherSystem.luau.

	Usage:
		EnvironmentalVFX.start({ quality = 0.55 })
		EnvironmentalVFX.setWeather("rain", 0.8)
		EnvironmentalVFX.setWind(Vector3.new(6, 0, 2))
		EnvironmentalVFX.domainOverride(Color3.fromRGB(160, 80, 255)) -- nil clears
		EnvironmentalVFX.stop()
]]

local RunService = game:GetService("RunService")

-- READABILITY FLOORS (v1.5.0) — visible at 40 studs, budgeted at worst camera
local READABILITY = {
	RAIN_STREAK = Vector2.new(0.08, 1.9), -- width, length (studs)
	RAIN_SPEED = 65,
	RAIN_RATE = 380, -- x quality x intensity; mobile ~210
	PETAL_SIZE = 0.6,
	PETAL_RATE = 90,
	EMBER_SIZE = 0.5,
	EMBER_RATE = 110,
	ASH_SIZE = 0.55,
	ASH_RATE = 170,
	FIREFLY_SIZE = 0.45,
	FIREFLY_RATE = 55,
	AREA = 64, -- camera-following box width (studs)
	CROSSFADE = 2.2, -- seconds, never pop weather
}

export type WeatherKind = "rain" | "petals" | "embers" | "ash" | "fireflies" | "none"

local EnvironmentalVFX = {}
local anchor: Part? = nil
local emitters: { [string]: ParticleEmitter } = {}
local connection: RBXScriptConnection? = nil
local wind = Vector3.new(4, 0, 1)
local quality = 0.85
local currentKind: WeatherKind = "none"
local intensity = 0
local targetIntensity = 0
local domainColor: Color3? = nil

local function makeEmitter(name: string, color: Color3, size: NumberSequence): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = name
	e.Texture = "rbxassetid://0" -- replace per kind: streak / petal / soft circle
	e.Color = ColorSequence.new(color)
	e.Size = size
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(0.85, 0.35),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightInfluence = 0
	e.Shape = Enum.ParticleEmitterShape.Box
	e.Rate = 0
	e.Parent = anchor
	emitters[name] = e
	return e
end

local function build()
	anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(READABILITY.AREA, 2, READABILITY.AREA)
	anchor.Parent = workspace

	local rain = makeEmitter("rain", Color3.fromRGB(170, 190, 220),
		NumberSequence.new(READABILITY.RAIN_STREAK.Y))
	rain.Orientation = Enum.ParticleOrientation.VelocityParallel
	rain.LightEmission = 0.35 -- visible against bright sky, not glowing
	rain.Speed = NumberRange.new(READABILITY.RAIN_SPEED * 0.9, READABILITY.RAIN_SPEED * 1.1)
	rain.Lifetime = NumberRange.new(0.55, 0.7)
	rain.SpreadAngle = Vector2.new(2, 2)
	rain.EmissionDirection = Enum.NormalId.Bottom

	local petals = makeEmitter("petals", Color3.fromRGB(255, 205, 225),
		NumberSequence.new(READABILITY.PETAL_SIZE))
	petals.LightEmission = 0.5
	petals.Speed = NumberRange.new(3, 5)
	petals.Lifetime = NumberRange.new(4, 7)
	petals.SpreadAngle = Vector2.new(25, 25)
	petals.EmissionDirection = Enum.NormalId.Bottom
	petals.Rotation = NumberRange.new(0, 360)
	petals.RotSpeed = NumberRange.new(-70, 70) -- tumble flutter

	local embers = makeEmitter("embers", Color3.fromRGB(255, 140, 50),
		NumberSequence.new(READABILITY.EMBER_SIZE, 0.15))
	embers.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 220, 150)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 120, 40)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(90, 25, 10)), -- fade to dark
	})
	embers.LightEmission = 1
	embers.Speed = NumberRange.new(4, 8)
	embers.Lifetime = NumberRange.new(1.8, 3.2)
	embers.SpreadAngle = Vector2.new(18, 18)
	embers.EmissionDirection = Enum.NormalId.Top

	local ash = makeEmitter("ash", Color3.fromRGB(200, 200, 205),
		NumberSequence.new(READABILITY.ASH_SIZE))
	ash.LightEmission = 0.25
	ash.Speed = NumberRange.new(2.5, 4.5)
	ash.Lifetime = NumberRange.new(4, 7)
	ash.SpreadAngle = Vector2.new(20, 20)
	ash.EmissionDirection = Enum.NormalId.Bottom
	ash.Rotation = NumberRange.new(0, 360)
	ash.RotSpeed = NumberRange.new(-30, 30)

	local fireflies = makeEmitter("fireflies", Color3.fromRGB(190, 255, 150),
		NumberSequence.new(READABILITY.FIREFLY_SIZE))
	fireflies.LightEmission = 1
	fireflies.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.25, 0.1),
		NumberSequenceKeypoint.new(0.5, 1), -- blink
		NumberSequenceKeypoint.new(0.75, 0.1),
		NumberSequenceKeypoint.new(1, 1),
	})
	fireflies.Speed = NumberRange.new(1, 2.5)
	fireflies.Lifetime = NumberRange.new(3, 6)
	fireflies.SpreadAngle = Vector2.new(180, 180)
end

local RATES: { [string]: number } = {
	rain = READABILITY.RAIN_RATE,
	petals = READABILITY.PETAL_RATE,
	embers = READABILITY.EMBER_RATE,
	ash = READABILITY.ASH_RATE,
	fireflies = READABILITY.FIREFLY_RATE,
}

local function applyRates()
	for kind, emitter in emitters do
		local active = (domainColor ~= nil and kind == "embers")
			or (domainColor == nil and kind == currentKind)
		emitter.Rate = if active then RATES[kind] * quality * intensity else 0
		-- Single global wind drives every kind (domain: radial calm).
		emitter.Acceleration = if domainColor then Vector3.new(0, 2, 0) else wind
	end
	local dc = domainColor
	if dc and emitters.embers then
		emitters.embers.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.new(1, 1, 1)),
			ColorSequenceKeypoint.new(0.4, dc),
			ColorSequenceKeypoint.new(1, dc),
		})
	end
end

function EnvironmentalVFX.start(options: { quality: number? }?)
	if anchor then
		return
	end
	quality = math.clamp((options and options.quality) or 0.85, 0.2, 1)
	build()
	connection = RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if camera and anchor then
			-- Snap (never tween) above/ahead of camera; rain slant stays true.
			local pos = camera.CFrame.Position + camera.CFrame.LookVector * 14 + Vector3.new(0, 16, 0)
			anchor.CFrame = CFrame.new(pos)
		end
		-- Intensity crossfade toward target.
		local step = dt / READABILITY.CROSSFADE
		if intensity < targetIntensity then
			intensity = math.min(targetIntensity, intensity + step)
		elseif intensity > targetIntensity then
			intensity = math.max(targetIntensity, intensity - step)
		end
		applyRates()
	end)
end

function EnvironmentalVFX.setWeather(kind: WeatherKind, newIntensity: number)
	currentKind = kind
	targetIntensity = if kind == "none" then 0 else math.clamp(newIntensity, 0, 1)
end

function EnvironmentalVFX.setWind(vector: Vector3)
	wind = vector
end

-- Inside an ultimate domain the air itself changes. Pass nil to restore.
function EnvironmentalVFX.domainOverride(color: Color3?)
	domainColor = color
	if color then
		targetIntensity = math.max(targetIntensity, 0.9)
	end
	applyRates()
end

function EnvironmentalVFX.setQuality(q: number)
	quality = math.clamp(q, 0.2, 1)
end

function EnvironmentalVFX.stop()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	if anchor then
		anchor:Destroy()
		anchor = nil
	end
	emitters = {}
	currentKind = "none"
	intensity, targetIntensity = 0, 0
	domainColor = nil
end

return EnvironmentalVFX
