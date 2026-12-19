--!strict
--[[
	UiAdjacentVFX — letterbox, ultimate cut-in banner, charge bar glow,
	damage vignette, speed-line overlay, cooldown-ready flash, hit marker.
	ParticleEmitters do NOT render in GUIs: UI particles are pooled
	ImageLabels. See skills/environmental-and-ui-vfx.

	Usage (client):
		local ui = UiAdjacentVFX.new(player.PlayerGui, { reduceFlash = false })
		ui.letterbox(true)
		ui.cutIn("DOMAIN EXPANSION", Color3.fromRGB(160, 80, 255))
		ui.setCharge(0.85)        -- drive from gameplay state only
		ui.damageVignette(0.4)
		ui.speedLines(0.7)
		ui.cooldownReady(iconFrame)
		ui.hitMarker(true)        -- crit
		ui.destroy()
]]

local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

-- READABILITY / SAFETY BUDGETS (v1.5.0)
local READABILITY = {
	LETTERBOX_FRACTION = 0.1, -- of screen height, per bar
	CUTIN_HOLD = 0.7,
	VIGNETTE_MAX_ALPHA = 0.45,
	SPEED_LINE_COUNT = 18, -- pooled labels, fixed cap
	CHARGE_FULL_FLASH = 0.3,
	Z = { vignette = 10, speedLines = 20, letterbox = 30, cutIn = 40, hitMarker = 50 },
}

export type Options = {
	reduceFlash: boolean?,
	reduceMotion: boolean?,
}
export type Ui = {
	letterbox: (boolean) -> (),
	cutIn: (string, Color3) -> (),
	setCharge: (number) -> (),
	damageVignette: (number) -> (),
	speedLines: (number) -> (),
	cooldownReady: (GuiObject) -> (),
	hitMarker: (boolean) -> (),
	destroy: () -> (),
}

local UiAdjacentVFX = {}

local function frame(parent: Instance, color: Color3, transparency: number, z: number): Frame
	local f = Instance.new("Frame")
	f.BackgroundColor3 = color
	f.BackgroundTransparency = transparency
	f.BorderSizePixel = 0
	f.ZIndex = z
	f.Parent = parent
	return f
end

function UiAdjacentVFX.new(playerGui: PlayerGui, options: Options?): Ui
	local opts: Options = options or {}
	local gui = Instance.new("ScreenGui")
	gui.Name = "UiAdjacentVFX"
	gui.IgnoreGuiInset = true
	gui.ResetOnSpawn = false -- handles clean up explicitly; no stranded bars
	gui.Parent = playerGui

	-- Damage vignette: 4 edge gradients faked with translucent bars + UI gradient.
	local vignette = frame(gui, Color3.fromRGB(200, 20, 30), 1, READABILITY.Z.vignette)
	vignette.Size = UDim2.fromScale(1, 1)
	local gradient = Instance.new("UIGradient")
	gradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(0.5, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	gradient.Rotation = 90
	gradient.Parent = vignette

	-- Speed lines: pooled labels radiating from screen edges.
	local speedFolder = Instance.new("Folder")
	speedFolder.Parent = gui
	local speedLabels: { Frame } = {}
	local rng = Random.new(777)
	for i = 1, READABILITY.SPEED_LINE_COUNT do
		local line = frame(speedFolder, Color3.new(1, 1, 1), 1, READABILITY.Z.speedLines)
		local angle = (i / READABILITY.SPEED_LINE_COUNT) * math.pi * 2
		line.AnchorPoint = Vector2.new(0.5, 0.5)
		line.Position = UDim2.fromScale(0.5 + math.cos(angle) * 0.46, 0.5 + math.sin(angle) * 0.46)
		line.Size = UDim2.fromScale(0.16 + rng:NextNumber() * 0.1, 0.004)
		line.Rotation = math.deg(angle)
		speedLabels[i] = line
	end

	-- Letterbox bars.
	local barTop = frame(gui, Color3.new(0, 0, 0), 0, READABILITY.Z.letterbox)
	barTop.Size = UDim2.fromScale(1, 0)
	local barBottom = frame(gui, Color3.new(0, 0, 0), 0, READABILITY.Z.letterbox)
	barBottom.AnchorPoint = Vector2.new(0, 1)
	barBottom.Position = UDim2.fromScale(0, 1)
	barBottom.Size = UDim2.fromScale(1, 0)

	-- Cut-in banner (queued, one at a time).
	local banner = frame(gui, Color3.fromRGB(12, 12, 20), 0.12, READABILITY.Z.cutIn)
	banner.AnchorPoint = Vector2.new(0.5, 0.5)
	banner.Position = UDim2.fromScale(1.6, 0.32) -- offscreen right
	banner.Size = UDim2.fromScale(0.72, 0.13)
	banner.Rotation = -4
	local stripe = frame(banner, Color3.new(1, 1, 1), 0, READABILITY.Z.cutIn + 1)
	stripe.Size = UDim2.fromScale(1, 0.09)
	stripe.Position = UDim2.fromScale(0, 0.86)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Size = UDim2.fromScale(0.94, 0.8)
	label.Position = UDim2.fromScale(0.03, 0.05)
	label.Font = Enum.Font.GothamBlack
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextScaled = true
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.ZIndex = READABILITY.Z.cutIn + 1
	label.Parent = banner
	local cutInBusy = false
	local cutInQueue: { { text: string, color: Color3 } } = {}

	-- Charge bar (bottom center): fill + accelerating glow pulse.
	local chargeBack = frame(gui, Color3.fromRGB(20, 20, 28), 0.25, READABILITY.Z.letterbox)
	chargeBack.AnchorPoint = Vector2.new(0.5, 1)
	chargeBack.Position = UDim2.fromScale(0.5, 0.94)
	chargeBack.Size = UDim2.fromScale(0.34, 0.022)
	local chargeFill = frame(chargeBack, Color3.fromRGB(255, 200, 60), 0, READABILITY.Z.letterbox + 1)
	chargeFill.Size = UDim2.fromScale(0, 1)
	local chargeValue = 0
	local wasFull = false

	-- Hit marker: 4 ticks around center, pooled single instance.
	local marker = frame(gui, Color3.new(1, 1, 1), 1, READABILITY.Z.hitMarker)
	marker.AnchorPoint = Vector2.new(0.5, 0.5)
	marker.Position = UDim2.fromScale(0.5, 0.5)
	marker.Size = UDim2.fromOffset(6, 6)
	marker.Rotation = 45

	local pulseConnection = RunService.Heartbeat:Connect(function()
		-- Glow pulse rate grows with charge^2; full = steady bright.
		local speed = 2 + chargeValue * chargeValue * 10
		local glow = 0.15 + 0.2 * (0.5 + 0.5 * math.sin(os.clock() * speed))
		chargeFill.BackgroundTransparency = if chargeValue >= 1 then 0 else glow
	end)

	local function playCutIn(text: string, color: Color3)
		cutInBusy = true
		label.Text = text
		stripe.BackgroundColor3 = color
		local slideTime = if opts.reduceMotion then 0 else 0.18
		TweenService:Create(banner, TweenInfo.new(slideTime, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Position = UDim2.fromScale(0.5, 0.32) }):Play()
		task.delay(slideTime + READABILITY.CUTIN_HOLD, function()
			TweenService:Create(banner, TweenInfo.new(if opts.reduceMotion then 0 else 0.25,
				Enum.EasingStyle.Quint, Enum.EasingDirection.In),
				{ Position = UDim2.fromScale(-0.6, 0.32) }):Play()
			task.delay(0.3, function()
				banner.Position = UDim2.fromScale(1.6, 0.32)
				cutInBusy = false
				local nextItem = table.remove(cutInQueue, 1)
				if nextItem then
					playCutIn(nextItem.text, nextItem.color)
				end
			end)
		end)
	end

	return {
		letterbox = function(on: boolean)
			local target = if on then READABILITY.LETTERBOX_FRACTION else 0
			local t = if opts.reduceMotion then 0 else 0.25
			TweenService:Create(barTop, TweenInfo.new(t, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = UDim2.fromScale(1, target) }):Play()
			TweenService:Create(barBottom, TweenInfo.new(t, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = UDim2.fromScale(1, target) }):Play()
		end,
		cutIn = function(text: string, color: Color3)
			if cutInBusy then
				table.insert(cutInQueue, { text = text, color = color })
			else
				playCutIn(text, color)
			end
		end,
		setCharge = function(value: number)
			chargeValue = math.clamp(value, 0, 1)
			chargeFill.Size = UDim2.fromScale(chargeValue, 1)
			if chargeValue >= 1 and not wasFull and not opts.reduceFlash then
				wasFull = true
				local flash = frame(chargeBack, Color3.new(1, 1, 1), 0.1, READABILITY.Z.cutIn)
				flash.Size = UDim2.fromScale(1, 1)
				TweenService:Create(flash, TweenInfo.new(READABILITY.CHARGE_FULL_FLASH),
					{ BackgroundTransparency = 1 }):Play()
				task.delay(READABILITY.CHARGE_FULL_FLASH + 0.05, function()
					flash:Destroy()
				end)
			elseif chargeValue < 1 then
				wasFull = false
			end
		end,
		damageVignette = function(amount: number)
			local cap = if opts.reduceFlash then 0.2 else READABILITY.VIGNETTE_MAX_ALPHA
			vignette.BackgroundTransparency = 1 - math.min(cap, math.clamp(amount, 0, 1) * cap)
			TweenService:Create(vignette, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ BackgroundTransparency = 1 }):Play()
		end,
		speedLines = function(intensity: number)
			local alpha = if opts.reduceMotion then 0 else math.clamp(intensity, 0, 1) * 0.55
			for _, line in speedLabels do
				line.BackgroundTransparency = 1 - alpha
			end
		end,
		cooldownReady = function(icon: GuiObject)
			local original = icon.Size
			local pop = UDim2.new(original.X.Scale * 1.25, original.X.Offset,
				original.Y.Scale * 1.25, original.Y.Offset)
			TweenService:Create(icon, TweenInfo.new(0.1, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
				{ Size = pop }):Play()
			task.delay(0.12, function()
				TweenService:Create(icon, TweenInfo.new(0.18), { Size = original }):Play()
			end)
		end,
		hitMarker = function(crit: boolean)
			marker.BackgroundColor3 = if crit then Color3.fromRGB(255, 200, 60) else Color3.new(1, 1, 1)
			marker.Size = UDim2.fromOffset(if crit then 11 else 7, if crit then 11 else 7)
			marker.BackgroundTransparency = 0
			TweenService:Create(marker, TweenInfo.new(0.22), { BackgroundTransparency = 1 }):Play()
		end,
		destroy = function()
			pulseConnection:Disconnect()
			gui:Destroy()
		end,
	}
end

return UiAdjacentVFX
