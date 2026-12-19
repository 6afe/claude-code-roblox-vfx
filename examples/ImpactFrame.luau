--!strict
--[[
	ImpactFrame — hit-stop + impact frame + FOV punch, with anti-strobe
	gating. Freezes the COMBATANTS (animation speed), never the world:
	no workspace.Gravity / physics hacks. See anime-ultimate-systems.

	Usage (client):
		ImpactFrame.configure({ reduceFlash = false, playerGui = player.PlayerGui })
		ImpactFrame.hitStop({ character, enemy }, 0.06)
		ImpactFrame.impact(enemy, "heavy") -- light|heavy|finisher|ultimate
		ImpactFrame.fovPunch(6)
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

-- READABILITY / SAFETY BUDGETS (v1.5.0)
local READABILITY = {
	HITSTOP = { light = 0.04, heavy = 0.06, finisher = 0.09, ultimate = 0.12 },
	FLASH_FRAMES_ALPHA = 0.55, -- fullscreen black frame, 1-2 frames max
	COOLDOWN = 0.09, -- anti-strobe gate between impact frames
	PRIORITY = { light = 1, heavy = 2, finisher = 3, ultimate = 4 },
	FOV_PUNCH_MAX = 8,
}

export type Tier = "light" | "heavy" | "finisher" | "ultimate"
export type Config = {
	reduceFlash: boolean?,
	playerGui: PlayerGui?,
}

local ImpactFrame = {}
local config: Config = {}
local lastImpactAt = 0
local lastPriority = 0
local flashFrame: Frame? = nil
local baseFov: number? = nil

function ImpactFrame.configure(cfg: Config)
	config = cfg
end

local function getFlashFrame(): Frame?
	if flashFrame and flashFrame.Parent then
		return flashFrame
	end
	local gui = config.playerGui
	if not gui then
		local player = Players.LocalPlayer
		if not player then
			return nil
		end
		gui = player:WaitForChild("PlayerGui") :: PlayerGui
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "ImpactFrameGui"
	screen.IgnoreGuiInset = true
	screen.DisplayOrder = 40
	screen.ResetOnSpawn = false
	screen.Parent = gui
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new(0, 0, 0)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.Parent = screen
	flashFrame = frame
	return frame
end

-- Freeze combatant animations briefly. Tracks restore exactly.
function ImpactFrame.hitStop(characters: { Model }, duration: number)
	local clamped = math.clamp(duration, 0.02, 0.12)
	local frozen: { { track: AnimationTrack, speed: number } } = {}
	for _, character in characters do
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
		if animator then
			for _, track in animator:GetPlayingAnimationTracks() do
				table.insert(frozen, { track = track, speed = track.Speed })
				track:AdjustSpeed(0.05)
			end
		end
	end
	task.delay(clamped, function()
		for _, entry in frozen do
			if entry.track.IsPlaying then
				entry.track:AdjustSpeed(entry.speed)
			end
		end
	end)
end

-- Inverted-silhouette impact frame on target + brief fullscreen frame.
-- Returns false when gated by cooldown/priority or reduceFlash swaps it.
function ImpactFrame.impact(target: Model, tier: Tier): boolean
	local now = os.clock()
	local priority = READABILITY.PRIORITY[tier]
	if now - lastImpactAt < READABILITY.COOLDOWN and priority <= lastPriority then
		return false -- anti-strobe: higher priority may preempt
	end
	lastImpactAt = now
	lastPriority = priority

	-- White silhouette on the target (reads even in daylight).
	local highlight = Instance.new("Highlight")
	highlight.FillColor = Color3.new(1, 1, 1)
	highlight.OutlineColor = Color3.new(0, 0, 0)
	highlight.FillTransparency = 0
	highlight.OutlineTransparency = 0
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = target
	task.delay(0.05, function() -- ~3 frames at 60fps, then gone
		highlight:Destroy()
	end)

	if config.reduceFlash then
		return true -- silhouette only, no fullscreen flash
	end
	local frame = getFlashFrame()
	if frame then
		frame.BackgroundTransparency = 1 - READABILITY.FLASH_FRAMES_ALPHA
		task.delay(0.033, function() -- 2 frames max
			if frame.Parent then
				frame.BackgroundTransparency = 1
			end
		end)
	end
	return true
end

-- Convenience: hit-stop + impact frame + FOV punch from one code path,
-- so flash/shake/light/sound scheduled by the caller stay in sync.
function ImpactFrame.strike(attacker: Model, target: Model, tier: Tier)
	ImpactFrame.hitStop({ attacker, target }, READABILITY.HITSTOP[tier])
	ImpactFrame.impact(target, tier)
	if tier == "finisher" or tier == "ultimate" then
		ImpactFrame.fovPunch(if tier == "ultimate" then 8 else 5)
	end
end

function ImpactFrame.fovPunch(amount: number)
	local camera = workspace.CurrentCamera
	if not camera then
		return
	end
	if not baseFov then
		baseFov = camera.FieldOfView
	end
	local target = (baseFov :: number) + math.clamp(amount, 0, READABILITY.FOV_PUNCH_MAX)
	TweenService:Create(camera, TweenInfo.new(0.07, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
		{ FieldOfView = target }):Play()
	task.delay(0.09, function()
		TweenService:Create(camera, TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ FieldOfView = baseFov }):Play()
	end)
end

return ImpactFrame
