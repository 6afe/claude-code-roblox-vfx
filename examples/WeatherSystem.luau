--!strict
--[[
	WeatherSystem — rain/snow/fog zones (client ModuleScript).

	Usage:
		local Weather = require(ReplicatedStorage.WeatherSystem)
		Weather.setGlobal("Rain", 0.7)        -- kind, intensity 0..1
		Weather.addZone(zonePart, "Snow", 1)  -- inside part = snow
		Weather.setQuality(0.5)               -- mobile scaling

	Emitters follow the camera in a box overhead, so weather costs the
	same anywhere on the map. Zones override global weather with
	hysteresis (enter/exit margins) so borders don't flicker. Fog tweens
	Lighting Atmosphere. Replace TEXTURES with uploaded ids.
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local TEXTURES = {
	rain = "rbxassetid://0", -- thin vertical streak (spark rotated)
	snow = "rbxassetid://0", -- soft circle
}

export type WeatherKind = "None" | "Rain" | "Snow" | "Fog"

type Zone = { part: BasePart, kind: WeatherKind, intensity: number }

local WeatherSystem = {}

local quality = 1
local globalKind: WeatherKind = "None"
local globalIntensity = 0
local zones: { Zone } = {}
local currentKind: WeatherKind = "None"
local currentIntensity = 0

local anchor: Part? = nil
local rainEmitter: ParticleEmitter? = nil
local snowEmitter: ParticleEmitter? = nil
local atmosphere: Atmosphere? = nil
local baseDensity = 0.3

local function ensureAnchor(): Part
	if anchor then
		return anchor
	end
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.new(70, 1, 70) -- emitter box footprint
	part.Parent = workspace
	anchor = part

	local rain = Instance.new("ParticleEmitter")
	rain.Texture = TEXTURES.rain
	rain.Color = ColorSequence.new(Color3.fromRGB(170, 200, 255))
	rain.LightEmission = 0.4
	rain.Lifetime = NumberRange.new(0.55, 0.75)
	rain.Speed = NumberRange.new(55, 70)
	rain.SpreadAngle = Vector2.new(2, 2)
	rain.Rotation = NumberRange.new(8) -- wind slant; match Acceleration x
	rain.Acceleration = Vector3.new(-6, 0, 0)
	rain.Size = NumberSequence.new(0.55)
	rain.Transparency = NumberSequence.new(0.45)
	rain.Shape = Enum.ParticleEmitterShape.Box
	rain.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	rain.EmissionDirection = Enum.NormalId.Bottom
	rain.Rate = 0
	rain.Parent = part
	rainEmitter = rain

	local snow = Instance.new("ParticleEmitter")
	snow.Texture = TEXTURES.snow
	snow.Color = ColorSequence.new(Color3.fromRGB(245, 250, 255))
	snow.LightEmission = 0.25
	snow.Lifetime = NumberRange.new(4, 6)
	snow.Speed = NumberRange.new(3, 6)
	snow.SpreadAngle = Vector2.new(25, 25)
	snow.Drag = 1.5
	snow.RotSpeed = NumberRange.new(-60, 60)
	snow.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.22),
		NumberSequenceKeypoint.new(1, 0.3),
	})
	snow.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.25),
		NumberSequenceKeypoint.new(1, 0.9),
	})
	snow.Shape = Enum.ParticleEmitterShape.Box
	snow.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	snow.EmissionDirection = Enum.NormalId.Bottom
	snow.Rate = 0
	snow.Parent = part
	snowEmitter = snow

	return part
end

local function applyWeather(kind: WeatherKind, intensity: number)
	ensureAnchor()
	local rain = rainEmitter :: ParticleEmitter
	local snow = snowEmitter :: ParticleEmitter
	-- Rates are the high-quality budget; quality scales them down.
	rain.Rate = if kind == "Rain" then 550 * intensity * quality else 0
	snow.Rate = if kind == "Snow" then 180 * intensity * quality else 0

	if not atmosphere then
		atmosphere = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmosphere then
			baseDensity = atmosphere.Density
		end
	end
	if atmosphere then
		local target = if kind == "Fog"
			then baseDensity + 0.45 * intensity
			else baseDensity
		TweenService:Create(atmosphere, TweenInfo.new(2.5), { Density = target }):Play()
	end
end

local function insideZone(part: BasePart, position: Vector3, margin: number): boolean
	local localPos = part.CFrame:PointToObjectSpace(position)
	local half = part.Size / 2 + Vector3.new(margin, margin, margin)
	return math.abs(localPos.X) <= half.X
		and math.abs(localPos.Y) <= half.Y
		and math.abs(localPos.Z) <= half.Z
end

local activeZone: Zone? = nil

local function step()
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local camPos = camera.CFrame.Position
	local part = ensureAnchor()
	part.CFrame = CFrame.new(camPos + Vector3.new(0, 32, 0))

	-- Zone resolution with hysteresis: stay in current zone until the
	-- camera leaves it by 4 studs; enter a new zone only fully inside.
	if activeZone and not insideZone(activeZone.part, camPos, 4) then
		activeZone = nil
	end
	if not activeZone then
		for _, zone in zones do
			if insideZone(zone.part, camPos, 0) then
				activeZone = zone
				break
			end
		end
	end

	local kind = if activeZone then activeZone.kind else globalKind
	local intensity = if activeZone then activeZone.intensity else globalIntensity
	if kind ~= currentKind or math.abs(intensity - currentIntensity) > 0.05 then
		currentKind = kind
		currentIntensity = intensity
		applyWeather(kind, intensity)
	end
end

function WeatherSystem.setGlobal(kind: WeatherKind, intensity: number)
	globalKind = kind
	globalIntensity = math.clamp(intensity, 0, 1)
end

function WeatherSystem.addZone(part: BasePart, kind: WeatherKind, intensity: number)
	table.insert(zones, { part = part, kind = kind, intensity = math.clamp(intensity, 0, 1) })
end

function WeatherSystem.setQuality(q: number)
	quality = math.clamp(q, 0.15, 1)
	applyWeather(currentKind, currentIntensity)
end

RunService.RenderStepped:Connect(step)

return WeatherSystem
