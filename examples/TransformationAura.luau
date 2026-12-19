--!strict
--[[
	TransformationAura — escalation ladder where stages change SILHOUETTE,
	not just color: column height, ring diameter, levitating debris,
	orbiting shards, halo, chromatic ghost column. See
	skills/anime-ultimate-systems (ladder table).

	Usage:
		local aura = TransformationAura.start(character, {
			color = Color3.fromRGB(255, 200, 60), quality = 0.55,
			onStageChanged = function(stage) end, -- hair/eyes tint hook
		})
		aura.setStage(3)  -- transition burst included
		aura.stop()       -- collapse downward, debris drops
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

-- READABILITY FLOORS (v1.5.0) — stage 1 column ~9 studs (~1.8x character)
local READABILITY = {
	COLUMN_HEIGHT = { 9, 11, 12.5, 14 },
	RING_DIAMETER = { 9, 12, 13, 15 },
	LIGHT_BRIGHTNESS = { 2.8, 3.4, 4.2, 5 },
	LIGHT_RANGE = { 18, 20, 22, 26 },
	FLAME_RATE = { 60, 75, 90, 105 },
	FLAME_SIZE = 2.4,
	DEBRIS_COUNT = { 0, 5, 8, 10 }, -- levitating; halved on mobile tier
	HALO_DIAMETER = 4.2,
	TRANSITION_FLASH = 8,
}

local WHITE = Color3.new(1, 1, 1)

export type Options = {
	color: Color3?,
	stageColors: { Color3 }?, -- optional per-stage tint (gold -> blue ...)
	quality: number?,
	onStageChanged: ((number) -> ())?,
}
export type Handle = {
	setStage: (number) -> (),
	getStage: () -> number,
	stop: () -> (),
}

local TransformationAura = {}

local function part(parent: Instance, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Transparency = transparency
	p.Parent = parent
	return p
end

function TransformationAura.start(character: Model, options: Options?): Handle
	local opts: Options = options or {}
	local quality = math.clamp(opts.quality or 0.85, 0.2, 1)
	local baseColor = opts.color or Color3.fromRGB(255, 200, 60)
	local function stageColor(stage: number): Color3
		if opts.stageColors and opts.stageColors[stage] then
			return opts.stageColors[stage]
		end
		return baseColor
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	assert(rootPart, "TransformationAura: character has no HumanoidRootPart")

	local root = Instance.new("Folder")
	root.Name = "TransformationAura"
	root.Parent = workspace

	local stage = 1
	local stopped = false
	local t = 0
	local pulseTimer = 0

	-- Flame column: emitter on invisible part following the character.
	local columnAnchor = part(root, WHITE, 1)
	columnAnchor.Size = Vector3.new(3.4, 1, 3.4)
	local flames = Instance.new("ParticleEmitter")
	flames.Texture = "rbxassetid://0" -- replace: soft circle / flame
	flames.LightEmission = 1
	flames.LightInfluence = 0
	flames.Shape = Enum.ParticleEmitterShape.Box
	flames.EmissionDirection = Enum.NormalId.Top
	flames.Speed = NumberRange.new(10, 15)
	flames.SpreadAngle = Vector2.new(7, 7)
	flames.Parent = columnAnchor

	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxassetid://0" -- replace: spark
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.Speed = NumberRange.new(14, 22)
	sparks.Lifetime = NumberRange.new(0.5, 0.9)
	sparks.SpreadAngle = Vector2.new(14, 14)
	sparks.Rate = 26 * quality
	sparks.Parent = columnAnchor

	local ring = part(root, baseColor, 0.3)
	ring.Shape = Enum.PartType.Cylinder
	local halo = part(root, WHITE, 1)
	halo.Shape = Enum.PartType.Cylinder
	local ghost = part(root, Color3.fromRGB(255, 60, 80), 1) -- chromatic ghost column (stage 4)
	ghost.Shape = Enum.PartType.Cylinder

	local lightPart = part(root, WHITE, 1)
	local light = Instance.new("PointLight")
	light.Shadows = false
	light.Parent = lightPart

	local highlight = Instance.new("Highlight")
	highlight.FillTransparency = 0.65
	highlight.OutlineTransparency = 0.25
	highlight.DepthMode = Enum.HighlightDepthMode.Occluded
	highlight.Parent = character

	-- Levitating debris pool (max stage count; shown/hidden per stage).
	local debris: { { part: Part, radius: number, phase: number, speed: number, rise: number } } = {}
	local debrisCap = READABILITY.DEBRIS_COUNT[4]
	if quality < 0.6 then
		debrisCap = math.ceil(debrisCap / 2)
	end
	local rng = Random.new(12345)
	for i = 1, debrisCap do
		local d = part(root, Color3.fromRGB(70, 64, 60), 0)
		d.Material = Enum.Material.Slate
		local s = rng:NextNumber(0.35, 0.8)
		d.Size = Vector3.new(s, s * 0.8, s)
		debris[i] = {
			part = d,
			radius = rng:NextNumber(2.6, 4.6),
			phase = rng:NextNumber(0, math.pi * 2),
			speed = rng:NextNumber(0.5, 1.1) * (if rng:NextNumber() > 0.5 then 1 else -1),
			rise = rng:NextNumber(0, 1),
		}
	end

	local function applyStage(newStage: number, transition: boolean)
		stage = math.clamp(newStage, 1, 4)
		local color = stageColor(stage)
		local height = READABILITY.COLUMN_HEIGHT[stage]
		flames.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, WHITE),
			ColorSequenceKeypoint.new(0.3, color),
			ColorSequenceKeypoint.new(1, color),
		})
		flames.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, READABILITY.FLAME_SIZE * 0.7),
			NumberSequenceKeypoint.new(0.5, READABILITY.FLAME_SIZE),
			NumberSequenceKeypoint.new(1, 0.4),
		})
		flames.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.7, 0.55),
			NumberSequenceKeypoint.new(1, 1),
		})
		-- Lifetime from height/speed so column top matches the ladder.
		flames.Lifetime = NumberRange.new(height / 15, height / 10)
		flames.Rate = READABILITY.FLAME_RATE[stage] * quality
		sparks.Color = ColorSequence.new(WHITE, color)
		sparks.Size = NumberSequence.new(0.65, 0.1)
		sparks.Transparency = NumberSequence.new(0.1, 1)
		ring.Color = color
		halo.Color = WHITE:Lerp(color, 0.3)
		light.Color = color
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS[stage]
		light.Range = READABILITY.LIGHT_RANGE[stage]
		highlight.FillColor = color
		highlight.OutlineColor = WHITE:Lerp(color, 0.4)
		highlight.FillTransparency = 0.65 - stage * 0.04

		if transition and rootPart then
			-- Punctuation beat: flash + expanding ring shockwave.
			local flash = part(root, WHITE, 0.1)
			flash.Shape = Enum.PartType.Ball
			flash.CFrame = CFrame.new(rootPart.Position)
			flash.Size = Vector3.one * 2
			TweenService:Create(flash, TweenInfo.new(0.28, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = Vector3.one * READABILITY.TRANSITION_FLASH, Transparency = 1 }):Play()
			Debris:AddItem(flash, 0.35)
			local wave = part(root, color, 0.25)
			wave.Shape = Enum.PartType.Cylinder
			local gy = rootPart.Position.Y - 2.9
			wave.CFrame = CFrame.new(rootPart.Position.X, gy, rootPart.Position.Z) * CFrame.Angles(0, 0, math.pi / 2)
			wave.Size = Vector3.new(0.35, 4, 4)
			local target = READABILITY.RING_DIAMETER[stage] * 1.8
			TweenService:Create(wave, TweenInfo.new(0.55, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.35, target, target), Transparency = 1 }):Play()
			Debris:AddItem(wave, 0.65)
		end
		if opts.onStageChanged then
			opts.onStageChanged(stage)
		end
	end

	applyStage(1, true)

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		if stopped or not rootPart or not rootPart.Parent then
			return
		end
		t += dt
		local pos = rootPart.Position
		local gy = pos.Y - 2.9
		columnAnchor.CFrame = CFrame.new(pos.X, gy + 0.4, pos.Z)
		local ringD = READABILITY.RING_DIAMETER[stage] * (1 + 0.04 * math.sin(t * 5))
		ring.Size = Vector3.new(0.22, ringD, ringD)
		ring.CFrame = CFrame.new(pos.X, gy + 0.12, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
		lightPart.CFrame = CFrame.new(pos)
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS[stage] + math.sin(t * 6.5) * 0.5

		-- Wind pulse rings from stage 2 up.
		if stage >= 2 then
			pulseTimer += dt
			if pulseTimer >= 0.9 then
				pulseTimer = 0
				local pulse = part(root, stageColor(stage), 0.55)
				pulse.Shape = Enum.PartType.Cylinder
				pulse.CFrame = CFrame.new(pos.X, gy + 0.2, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
				pulse.Size = Vector3.new(0.18, 5, 5)
				TweenService:Create(pulse, TweenInfo.new(0.7, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
					{ Size = Vector3.new(0.18, READABILITY.RING_DIAMETER[stage] * 1.6, READABILITY.RING_DIAMETER[stage] * 1.6), Transparency = 1 }):Play()
				Debris:AddItem(pulse, 0.8)
			end
		end

		-- Halo + chromatic ghost at apex.
		if stage >= 4 then
			halo.Transparency = 0.25
			halo.Size = Vector3.new(0.16, READABILITY.HALO_DIAMETER, READABILITY.HALO_DIAMETER)
			halo.CFrame = CFrame.new(pos.X, pos.Y + 3.4 + math.sin(t * 2) * 0.15, pos.Z) * CFrame.Angles(0, 0, math.pi / 2)
			ghost.Transparency = 0.78
			ghost.Size = Vector3.new(READABILITY.COLUMN_HEIGHT[4], 3.8, 3.8)
			ghost.CFrame = CFrame.new(pos.X + 0.35, gy + READABILITY.COLUMN_HEIGHT[4] / 2, pos.Z)
				* CFrame.Angles(0, 0, math.pi / 2)
		else
			halo.Transparency = 1
			ghost.Transparency = 1
		end

		-- Levitating debris: orbit + rise loop, reset at ground.
		local visible = math.min(debrisCap, READABILITY.DEBRIS_COUNT[stage])
		for i, d in debris do
			if i <= visible then
				d.rise = (d.rise + dt * 0.16) % 1
				local a = d.phase + t * d.speed
				local y = gy + 0.4 + d.rise * (READABILITY.COLUMN_HEIGHT[stage] * 0.55)
				d.part.Transparency = 0
				d.part.CFrame = CFrame.new(pos.X + math.cos(a) * d.radius, y, pos.Z + math.sin(a) * d.radius)
					* CFrame.Angles(t * d.speed, a, 0)
			else
				d.part.Transparency = 1
			end
		end
	end)

	-- Auto-cleanup on death.
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local deathConn: RBXScriptConnection? = nil
	local handle: Handle
	handle = {
		setStage = function(newStage: number)
			if not stopped then
				applyStage(newStage, true)
			end
		end,
		getStage = function()
			return stage
		end,
		stop = function()
			if stopped then
				return
			end
			stopped = true
			connection:Disconnect()
			if deathConn then
				deathConn:Disconnect()
			end
			flames.Enabled = false
			sparks.Enabled = false
			-- Debris drops, column collapses: powering down is a beat.
			for _, d in debris do
				local p = d.part
				if p.Transparency < 1 then
					TweenService:Create(p, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
						{ CFrame = p.CFrame - Vector3.new(0, 2.5, 0), Transparency = 1 }):Play()
				end
			end
			for _, child in root:GetDescendants() do
				if child:IsA("BasePart") and child.Transparency < 1 then
					TweenService:Create(child, TweenInfo.new(0.5), { Transparency = 1 }):Play()
				end
			end
			highlight:Destroy()
			Debris:AddItem(root, 1.2)
		end,
	}
	if humanoid then
		deathConn = humanoid.Died:Connect(function()
			handle.stop()
		end)
	end
	return handle
end

return TransformationAura
