--!strict
--[[
	CameraShake — trauma-based Perlin camera shake + FOV kick (client module).

	Usage (once, in a LocalScript):
		local CameraShake = require(ReplicatedStorage.CameraShake)
		CameraShake.start()

	Then anywhere on the client:
		CameraShake.add(0.35)                 -- medium hit
		CameraShake.addAt(position, 0.8, 60)  -- explosion, distance-scaled
		CameraShake.fovKick(8, 0.18)          -- dash punch
		CameraShake.setIntensity(0.5)         -- accessibility setting 0..1
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local CameraShake = {}

local trauma = 0
local intensitySetting = 1
local seed = math.random() * 100
local started = false
local baseFov: number? = nil

function CameraShake.setIntensity(value: number)
	intensitySetting = math.clamp(value, 0, 1)
end

function CameraShake.add(amount: number)
	trauma = math.clamp(trauma + amount * intensitySetting, 0, 1)
end

-- Add shake scaled by distance from an event position.
function CameraShake.addAt(position: Vector3, amount: number, radius: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	local distance = (camera.CFrame.Position - position).Magnitude
	if distance >= radius then
		return
	end
	local falloff = 1 - (distance / radius)
	CameraShake.add(amount * falloff * falloff)
end

function CameraShake.fovKick(amount: number, duration: number?)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if not baseFov then
		baseFov = camera.FieldOfView
	end
	local target = (baseFov :: number) + amount * intensitySetting
	TweenService:Create(
		camera,
		TweenInfo.new(0.08, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ FieldOfView = target }
	):Play()
	task.delay(duration or 0.16, function()
		if workspace.CurrentCamera then
			TweenService:Create(
				workspace.CurrentCamera,
				TweenInfo.new(0.28, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ FieldOfView = baseFov }
			):Play()
		end
	end)
end

-- Call when the player's base FOV setting changes / on respawn.
function CameraShake.resetFov()
	baseFov = nil
	local camera = workspace.CurrentCamera
	if camera then
		baseFov = camera.FieldOfView
	end
end

function CameraShake.start()
	if started then
		return
	end
	started = true

	RunService:BindToRenderStep(
		"CameraShake",
		Enum.RenderPriority.Camera.Value + 1,
		function(dt: number)
			if trauma <= 0 then
				return
			end
			trauma = math.max(0, trauma - dt * 1.6)
			local amplitude = trauma * trauma
			local t = os.clock() * 28
			local camera = workspace.CurrentCamera
			if not camera then
				return
			end
			local offset = CFrame.Angles(
				math.noise(seed, t) * 0.055 * amplitude,
				math.noise(seed + 10, t) * 0.055 * amplitude,
				math.noise(seed + 20, t) * 0.04 * amplitude
			)
			camera.CFrame = camera.CFrame * offset
		end
	)
end

function CameraShake.stop()
	if not started then
		return
	end
	started = false
	trauma = 0
	RunService:UnbindFromRenderStep("CameraShake")
end

return CameraShake
