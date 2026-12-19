--!strict
--[[
	UltimateDomain — five-act ultimate/domain cinematic (client-side).
	Acts: silence (inward convergence) -> declaration (ring ignite) ->
	expansion (wall + rune rings + pillar) -> dominion (breathing hold) ->
	collapse (flash, wall shatters outward, afterglow). See
	skills/anime-ultimate-systems + vfx-readability-quality-gate.

	Usage:
		local UltimateDomain = require(path.to.UltimateDomain)
		local handle = UltimateDomain.play(center, {
			color = Color3.fromRGB(140, 60, 255),
			holdTime = 2.5, quality = 0.55, -- mobile tier
			onAct = function(act) end,     -- "silence"|"declare"|"expand"|"dominion"|"collapse"
			onClimax = function() end,     -- fire damage/hit-stop/sound here
		})
		handle.stop() -- plays collapse early; safe to call twice

	Server decides the ultimate happened; each client plays this locally.
	Texture placeholders are rbxassetid://0 — replace with uploaded ids.
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

-- READABILITY FLOORS (v1.5.0) — character ~5 studs; ultimate reads at 60.
local READABILITY = {
	DOMAIN_RADIUS = 14,
	WALL_HEIGHT = 18,
	WALL_TRANSPARENCY = 0.45, -- fighters inside stay readable
	RING_WIDTHS = { 0.55, 0.4, 0.3 },
	GROUND_DISC_DIAMETER = 28,
	FLASH_DIAMETER = 14,
	LIGHT_BRIGHTNESS = 5,
	LIGHT_IDLE = 2.8,
	LIGHT_RANGE = 36,
	RISING_RATE = 48, -- x lifetime ~1.6 s = ~77 live (budgeted, v1.7 used 90)
	RISING_SIZE = 0.85,
	MOTE_COUNT = 36,
	BURST_COUNT = 80,
	SECOND_SHOCKWAVE_RADIUS = 10,
	-- Canonical five-act timing (protocol ms): silence 600, declaration
	-- 500, expansion 600, dominion >= 2000, collapse + afterglow 1500.
	SILENCE_TIME = 0.6,
	DECLARE_TIME = 0.5,
	EXPAND_TIME = 0.6,
	DOMINION_MIN = 2.0,
	AFTERGLOW_TIME = 1.5,
}

-- BUDGET LEDGER (v1.9.0, quality 1, peak live per act — arithmetic in
-- roblox-vfx-performance): silence converge 84 x 0.43 s = ~36;
-- dominion rising 48 x 1.6 s = ~77; collapse burst 80 + motes 36 +
-- rising residual <=34 (emitter disabled at collapse, decays) = ~150
-- peak. Cap for an ultimate is 220; Mobile quality 0.55 -> ~83 peak.
local BUDGET = {
	SILENCE_PEAK = 36,
	DOMINION_PEAK = 77,
	COLLAPSE_PEAK = 150,
	ULTIMATE_CAP = 220,
}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(8, 8, 14)

export type Options = {
	color: Color3?,
	radius: number?,
	holdTime: number?,
	quality: number?, -- 0..1 tier scalar; cuts motes/ticks, never floors
	onAct: ((string) -> ())?,
	onClimax: (() -> ())?, -- collapse frame only; never on interrupt
	onInterrupted: (() -> ())?, -- stop()/death before collapse
	reduceFlash: boolean?,
}
export type Handle = { stop: () -> () }

local UltimateDomain = {}

local function anchor(cframe: CFrame, parent: Instance): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Transparency = 1
	p.Size = Vector3.one
	p.CFrame = cframe
	p.Parent = parent
	return p
end

local function neon(cframe: CFrame, size: Vector3, color: Color3, transparency: number, parent: Instance): Part
	local p = anchor(cframe, parent)
	p.Transparency = transparency
	p.Size = size
	p.Material = Enum.Material.Neon
	p.Color = color
	return p
end

local function tween(inst: Instance, t: number, style: Enum.EasingStyle, props: { [string]: any })
	TweenService:Create(inst, TweenInfo.new(t, style, Enum.EasingDirection.Out), props):Play()
end

local function groundY(center: Vector3): number
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local hit = workspace:Raycast(center + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
	return if hit then hit.Position.Y else center.Y - 3
end

local function emitter(parent: Instance, color: Color3, size: number): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Texture = "rbxassetid://0" -- replace: soft circle / spark
	e.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.35, color),
		ColorSequenceKeypoint.new(1, color),
	})
	e.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, size * 0.4),
		NumberSequenceKeypoint.new(0.4, size),
		NumberSequenceKeypoint.new(1, size * 0.2),
	})
	e.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.15),
		NumberSequenceKeypoint.new(1, 1),
	})
	e.LightEmission = 1
	e.LightInfluence = 0
	e.Parent = parent
	return e
end

-- Segmented ground ring with rune ticks; returns model pivoted at center.
local function buildRing(center: Vector3, radius: number, width: number, ticks: number, color: Color3, parent: Instance): Model
	local model = Instance.new("Model")
	model.Parent = parent
	local segments = 40
	for i = 1, segments do
		local a = (i / segments) * math.pi * 2
		local pos = center + Vector3.new(math.cos(a) * radius, 0.12, math.sin(a) * radius)
		local segLen = (2 * math.pi * radius / segments) * 1.05
		neon(CFrame.lookAt(pos, center) * CFrame.Angles(0, math.pi / 2, 0),
			Vector3.new(segLen, 0.18, width), color, 0.08, model)
	end
	for i = 1, ticks do
		local a = (i / ticks) * math.pi * 2
		local pos = center + Vector3.new(math.cos(a) * radius, 0.3, math.sin(a) * radius)
		neon(CFrame.lookAt(pos, center), Vector3.new(0.22, 0.65, width * 0.8), WHITE:Lerp(color, 0.4), 0.1, model)
	end
	model.PrimaryPart = anchor(CFrame.new(center), model)
	return model
end

-- ACT 4: collapse — climax flash, outward debris, afterglow motes.
local function collapse(root: Folder, center: Vector3, ground: Vector3, color: Color3,
	quality: number, connection: RBXScriptConnection?, opts: Options)
	if opts.onAct then
		opts.onAct("collapse")
	end
	if opts.onClimax then
		opts.onClimax() -- damage / hit-stop / sound fire on this frame
	end
	if connection then
		connection:Disconnect()
	end
	-- Stop every continuous emitter NOW: rising particles already alive
	-- decay as the afterglow, but the emitter must not keep spawning
	-- through collapse (v1.8 left Rate running until root cleanup,
	-- silently busting the collapse budget for ~3.7 s).
	for _, desc in root:GetDescendants() do
		if desc:IsA("ParticleEmitter") then
			desc.Enabled = false
		end
	end
	for _, child in root:GetChildren() do
		if child:IsA("BasePart") and child.Transparency < 1 then
			tween(child, 0.45, Enum.EasingStyle.Quad, { Transparency = 1 })
		elseif child:IsA("Model") then
			for _, part in child:GetDescendants() do
				if part:IsA("BasePart") then
					tween(part, 0.45, Enum.EasingStyle.Quad, { Transparency = 1 })
				end
			end
		end
	end
	-- Climax flash Ø14 (reduceFlash shrinks to a ring-pulse read) +
	-- second shockwave disc + ground-crack residue. v1.7 collapse had
	-- no flash at all: the biggest beat was the quietest layer.
	local flashPart = neon(CFrame.new(center), Vector3.one * 2, WHITE, 0.05, root)
	flashPart.Shape = Enum.PartType.Ball
	local flashDiameter = if opts.reduceFlash then 8 else READABILITY.FLASH_DIAMETER
	tween(flashPart, 0.22, Enum.EasingStyle.Quint,
		{ Size = Vector3.one * flashDiameter, Transparency = 1 })
	Debris:AddItem(flashPart, 0.3)
	local shock = neon(CFrame.new(ground + Vector3.new(0, 0.14, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(0.16, 4, 4), color, 0.3, root)
	shock.Shape = Enum.PartType.Cylinder
	tween(shock, 0.6, Enum.EasingStyle.Quint, {
		Size = Vector3.new(0.16, READABILITY.SECOND_SHOCKWAVE_RADIUS * 2, READABILITY.SECOND_SHOCKWAVE_RADIUS * 2),
		Transparency = 1,
	})
	local crack = neon(CFrame.new(ground + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.pi / 2),
		Vector3.new(0.08, READABILITY.GROUND_DISC_DIAMETER * 0.8, READABILITY.GROUND_DISC_DIAMETER * 0.8),
		BLACK, 0.35, root)
	crack.Shape = Enum.PartType.Cylinder -- ground_crack.png decal in production
	tween(crack, 3.5, Enum.EasingStyle.Quad, { Transparency = 1 })
	Debris:AddItem(crack, 3.6)
	local burstAnchor = anchor(CFrame.new(center), root)
	local burst = emitter(burstAnchor, color, 1.35)
	burst.Speed = NumberRange.new(24, 40)
	burst.Lifetime = NumberRange.new(0.5, 0.9)
	burst.SpreadAngle = Vector2.new(180, 180)
	burst.Rate = 0
	burst:Emit(math.max(28, math.floor(READABILITY.BURST_COUNT * quality)))
	local motes = emitter(burstAnchor, color, 0.65)
	motes.Speed = NumberRange.new(2, 5)
	motes.Lifetime = NumberRange.new(1.5, 2.5)
	motes.SpreadAngle = Vector2.new(180, 180)
	motes.Rate = 0
	motes:Emit(math.max(12, math.floor(READABILITY.MOTE_COUNT * quality)))
	Debris:AddItem(root, READABILITY.AFTERGLOW_TIME + 2.2) -- crack residue outlives motes
end

function UltimateDomain.play(center: Vector3, options: Options?): Handle
	local opts: Options = options or {}
	local color = opts.color or Color3.fromRGB(140, 60, 255)
	local radius = opts.radius or READABILITY.DOMAIN_RADIUS
	local quality = math.clamp(opts.quality or 0.85, 0.2, 1)
	local holdTime = math.max(READABILITY.DOMINION_MIN, opts.holdTime or 2.5) -- dominion duration
	local gy = groundY(center)
	local ground = Vector3.new(center.X, gy, center.Z)

	local root = Instance.new("Folder")
	root.Name = "UltimateDomain"
	root.Parent = workspace

	local stopped = false
	local climaxed = false
	local connection: RBXScriptConnection? = nil
	local function act(name: string)
		if opts.onAct then
			opts.onAct(name)
		end
	end

	-- ACT 0: silence — particles converge inward, rim light breathes in.
	act("silence")
	local core = anchor(CFrame.new(center), root)
	local converge = emitter(core, color, READABILITY.RISING_SIZE)
	converge.Shape = Enum.ParticleEmitterShape.Sphere
	converge.Speed = NumberRange.new(-26, -18) -- inward
	converge.Lifetime = NumberRange.new(0.35, 0.5)
	converge.Rate = 84 * quality -- live ~36 at lifetime 0.43 s
	converge.SpreadAngle = Vector2.new(180, 180)
	-- Sphere shape under a Part (not Attachment) renders correctly.
	core.Size = Vector3.new(radius * 1.4, 6, radius * 1.4)

	local lightPart = anchor(CFrame.new(center + Vector3.new(0, 4, 0)), root)
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = 1.2
	light.Range = READABILITY.LIGHT_RANGE
	light.Shadows = false
	light.Parent = lightPart
	tween(light, READABILITY.SILENCE_TIME, Enum.EasingStyle.Quad, { Brightness = READABILITY.LIGHT_BRIGHTNESS })

	task.delay(READABILITY.SILENCE_TIME, function()
		if stopped then
			return
		end
		converge.Enabled = false
		Debris:AddItem(core, 0.6)

		-- ACT 1: declaration — ground disc + ring ignite, flash core.
		act("declare")
		local disc = neon(CFrame.new(ground + Vector3.new(0, 0.06, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(0.1, READABILITY.GROUND_DISC_DIAMETER, READABILITY.GROUND_DISC_DIAMETER), color, 0.68, root)
		disc.Shape = Enum.PartType.Cylinder
		local flash = neon(CFrame.new(center), Vector3.one * 2, WHITE, 0.05, root)
		flash.Shape = Enum.PartType.Ball
		tween(flash, 0.22, Enum.EasingStyle.Quint,
			{ Size = Vector3.one * 8, Transparency = 1 }) -- declaration flash < collapse Ø14
		Debris:AddItem(flash, 0.3)

		-- Declaration holds 500 ms: ring ignited, cut-in reads, opponent
		-- gets the telegraph. Expansion is a separate act, not same frame.
		task.delay(READABILITY.DECLARE_TIME, function()
			if stopped then
				return -- interrupted during declaration: no resurrection
			end
			-- ACT 2: expansion — wall grows, rings counter-rotate, pillar.
		act("expand")
		local wall = neon(CFrame.new(ground + Vector3.new(0, READABILITY.WALL_HEIGHT / 2, 0))
			* CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(READABILITY.WALL_HEIGHT, 1, 1), color, READABILITY.WALL_TRANSPARENCY, root)
		wall.Shape = Enum.PartType.Cylinder -- domain_wall.png Texture wrap in production
		-- Black silhouette shell just outside: daylight readability.
		local shell = neon(wall.CFrame, wall.Size, BLACK, 0.82, root)
		shell.Shape = Enum.PartType.Cylinder
		tween(wall, READABILITY.EXPAND_TIME, Enum.EasingStyle.Quint,
			{ Size = Vector3.new(READABILITY.WALL_HEIGHT, radius * 2, radius * 2) })
		tween(shell, READABILITY.EXPAND_TIME, Enum.EasingStyle.Quint,
			{ Size = Vector3.new(READABILITY.WALL_HEIGHT, radius * 2 + 0.6, radius * 2 + 0.6) })

		local tickScale = if quality < 0.5 then 0.5 else 1
		local rings = {
			{ model = buildRing(ground, radius, READABILITY.RING_WIDTHS[1], math.floor(24 * tickScale), color, root), speed = 0.4, angle = 0 },
			{ model = buildRing(ground, radius * 0.78, READABILITY.RING_WIDTHS[2], math.floor(18 * tickScale), WHITE:Lerp(color, 0.55), root), speed = -0.65, angle = 0 },
			{ model = buildRing(ground, radius * 0.55, READABILITY.RING_WIDTHS[3], math.floor(12 * tickScale), color, root), speed = 1.0, angle = 0 },
		}

		local pillar = neon(CFrame.new(ground + Vector3.new(0, 9, 0)) * CFrame.Angles(0, 0, math.pi / 2),
			Vector3.new(18, 0.5, 0.5), WHITE:Lerp(color, 0.35), 0.25, root)
		pillar.Shape = Enum.PartType.Cylinder
		tween(pillar, 0.5, Enum.EasingStyle.Quint, { Size = Vector3.new(18, 3.2, 3.2), Transparency = 0.55 })

		local risingAnchor = anchor(CFrame.new(ground + Vector3.new(0, 0.5, 0)), root)
		risingAnchor.Size = Vector3.new(radius * 1.7, 1, radius * 1.7)
		local rising = emitter(risingAnchor, color, READABILITY.RISING_SIZE)
		rising.Shape = Enum.ParticleEmitterShape.Box
		rising.EmissionDirection = Enum.NormalId.Top
		rising.Speed = NumberRange.new(4, 8)
		rising.Lifetime = NumberRange.new(1.2, 2)
		rising.Rate = READABILITY.RISING_RATE * quality
		rising.SpreadAngle = Vector2.new(6, 6)

		tween(light, 0.8, Enum.EasingStyle.Quad, { Brightness = READABILITY.LIGHT_IDLE })

		local elapsed = 0
		local nextPulse = 0.9 -- dominion breathing: ring pulse every 900 ms
		connection = RunService.Heartbeat:Connect(function(dt)
			elapsed += dt
			if elapsed >= nextPulse and not stopped then
				nextPulse += 0.9
				local pulse = neon(CFrame.new(ground + Vector3.new(0, 0.12, 0)) * CFrame.Angles(0, 0, math.pi / 2),
					Vector3.new(0.14, radius * 0.8, radius * 0.8), color, 0.45, root)
				pulse.Shape = Enum.PartType.Cylinder
				tween(pulse, 0.7, Enum.EasingStyle.Quint, {
					Size = Vector3.new(0.14, radius * 2, radius * 2),
					Transparency = 1,
				})
				Debris:AddItem(pulse, 0.8)
			end
			for _, ring in rings do
				ring.angle += ring.speed * dt
				ring.model:PivotTo(CFrame.new(ground) * CFrame.Angles(0, ring.angle, 0))
			end
			light.Brightness = READABILITY.LIGHT_IDLE + math.sin(elapsed * 2.2) * 0.5
		end)

		-- Dominion starts after expansion completes, not during it.
		task.delay(READABILITY.EXPAND_TIME, function()
			if not stopped then
				act("dominion")
			end
		end)
		task.delay(READABILITY.EXPAND_TIME + holdTime, function()
			if stopped then
				return -- already collapsed via stop(); do not re-collapse
			end
			if not stopped then
				climaxed = true
				collapse(root, center, ground, color, quality, connection, opts)
				stopped = true
			end
		end)
		end) -- declaration delay
	end)

	local handle: Handle
	handle = {
		stop = function()
			if stopped then
				return
			end
			stopped = true
			if climaxed then
				return
			end
			-- Interrupted before collapse: no climax hook, no flash.
			-- Designed early collapse still plays so nothing pops out.
			if opts.onInterrupted then
				opts.onInterrupted()
			end
			local interruptOpts: Options = {
				color = opts.color,
				quality = opts.quality,
				reduceFlash = true,
			}
			collapse(root, center, ground, color, quality, connection, interruptOpts)
		end,
	}
	return handle
end

return UltimateDomain
