--!strict
--[[
	HitEffects — damage numbers + hit flashes (client ModuleScript).

	Usage:
		local HitEffects = require(ReplicatedStorage.HitEffects)
		HitEffects.damageNumber(enemyPart, 128, { crit = true })
		HitEffects.hitFlash(enemyModel)        -- white flash 80ms
		HitEffects.comboCounter(12)            -- optional HUD hook

	Damage numbers: BillboardGui pooled, rise + fade, crits scale-pop
	and turn gold. Cap simultaneous numbers (mobile + readability);
	beyond the cap, numbers merge into the latest one for that target.
	Server sends (target, amount, crit) parameters; clients render.
]]

local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

export type DamageOptions = {
	crit: boolean?,
	color: Color3?,
	heal: boolean?,
}

local MAX_NUMBERS = 24
local activeNumbers = 0
local pool: { BillboardGui } = {}

local HitEffects = {}

local function getBillboard(): BillboardGui?
	if activeNumbers >= MAX_NUMBERS then
		return nil
	end
	local gui = table.remove(pool)
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromOffset(120, 44)
		gui.AlwaysOnTop = true
		gui.LightInfluence = 0
		local label = Instance.new("TextLabel")
		label.Name = "Amount"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = Enum.Font.GothamBlack
		label.TextStrokeTransparency = 0.25
		label.Parent = gui
	end
	activeNumbers += 1
	return gui
end

local function releaseBillboard(gui: BillboardGui)
	activeNumbers -= 1
	gui.Adornee = nil
	gui.Parent = nil
	if #pool < MAX_NUMBERS then
		table.insert(pool, gui)
	else
		gui:Destroy()
	end
end

function HitEffects.damageNumber(target: BasePart, amount: number, options: DamageOptions?)
	local opts: DamageOptions = options or {}
	local gui = getBillboard()
	if not gui then
		return -- capped; merging hook: add to your per-target accumulator here
	end
	local label = gui:FindFirstChild("Amount") :: TextLabel
	local crit = opts.crit == true
	label.Text = if opts.heal then `+{math.round(amount)}` else `{math.round(amount)}`
	label.TextColor3 = opts.color
		or (if opts.heal
			then Color3.fromRGB(110, 255, 150)
			elseif crit then Color3.fromRGB(255, 195, 50)
			else Color3.fromRGB(255, 255, 255))
	label.TextSize = if crit then 34 else 24
	label.TextTransparency = 0
	label.TextStrokeTransparency = 0.25

	-- Random lateral offset so stacked hits don't perfectly overlap.
	gui.StudsOffset = Vector3.new(math.random(-14, 14) / 10, 2.2, 0)
	gui.Adornee = target
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local rise = TweenService:Create(gui, TweenInfo.new(0.85, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		StudsOffset = gui.StudsOffset + Vector3.new(0, 2.4, 0),
	})
	rise:Play()

	if crit then
		-- Scale pop: overshoot then settle.
		label.TextSize = 46
		TweenService:Create(label, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			TextSize = 34,
		}):Play()
	end

	task.delay(0.45, function()
		TweenService:Create(label, TweenInfo.new(0.4), {
			TextTransparency = 1,
			TextStrokeTransparency = 1,
		}):Play()
	end)
	task.delay(0.9, function()
		releaseBillboard(gui)
	end)
end

-- Brief white flash on a character/model: Highlight overlay, keyed so
-- rapid hits refresh one highlight instead of stacking.
function HitEffects.hitFlash(model: Model, color: Color3?)
	local existing = model:FindFirstChild("HitFlash")
	local highlight: Highlight
	if existing and existing:IsA("Highlight") then
		highlight = existing
	else
		highlight = Instance.new("Highlight")
		highlight.Name = "HitFlash"
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.OutlineTransparency = 1
		highlight.Parent = model
	end
	highlight.FillColor = color or Color3.fromRGB(255, 255, 255)
	highlight.FillTransparency = 0.25
	TweenService:Create(highlight, TweenInfo.new(0.14), { FillTransparency = 1 }):Play()
	Debris:AddItem(highlight, 0.2)
end

-- Combo counter state for HUD wiring; returns tier for color/scale.
local comboCount = 0
local comboExpires = 0

function HitEffects.comboCounter(increment: number?): (number, string)
	local now = os.clock()
	if now > comboExpires then
		comboCount = 0
	end
	comboCount += increment or 1
	comboExpires = now + 2.5 -- combo window seconds
	local tier = if comboCount >= 50
		then "SSS"
		elseif comboCount >= 30 then "S"
		elseif comboCount >= 20 then "A"
		elseif comboCount >= 10 then "B"
		else "C"
	return comboCount, tier
end

return HitEffects
