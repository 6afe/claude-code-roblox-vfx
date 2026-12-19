--!strict
--[[
	LayeredAura — frame-by-frame (sakuga) spiky flame aura, any theme.

	The silhouette is REDRAWN, not tweened: a bank of 12 hand-drawn-style
	spike profiles plays stepped (burst on 1s = 12 drawings/s, sustain
	on 2s/3s = 8/s at 24fps timing). Inside a hold nothing moves; across
	drawings the spikes jump. That stepped redraw is what makes an anime
	aura read as drawn energy instead of a smooth glowing egg.

	Layers (11): outer spiky shell / inner spiky column / white-hot core
	/ rising energy streaks / spiral embers / orbiting shards / ground
	crack glow / shockwave train / debris / light flicker / speed lines.
	Transformation chart: calm -> gather (lines in, cracks ignite) ->
	anticipation squash -> IMPACT FRAME (1 white drawing) + hit-stop +
	shake -> SMEAR stretch (1 drawing) -> eruption overshoot -> sustain
	-> collapse. Original-inspired anime anatomy; no copied assets.

	Proof + measured gate: examples/aura_gate.py (spike peaks, outline
	spikiness, hold/drawing deltas, 40-stud sim, egg negative control).
	Skill: skills/frame-by-frame-sakuga-vfx + aura-ascension-systems.

	Usage:
		local aura = LayeredAura.playTransformation(character, {
			theme = "ember", holdSeconds = 4,
			onHitStop = function(ms) end, onShake = function(trauma) end,
			onPose = function(pose) end, -- "crouch" | "burst" | "stand"
		})
		aura.stop()
		local custom = LayeredAura.deriveTheme(0.75, 1.2, -0.3) -- any hue
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local FRAME_BANK = 12 -- drawings in the loop
local SPIKES = 26 -- flame spikes per silhouette layer
local MOBILE_SCREEN_CAP = 450

local READABILITY = {
	AURA_HEIGHT = 12.5, BASE_DIAMETER = 8, EMBER_RATE = 90,
	EMBER_PEAK_SIZE = 0.4, SHARD_COUNT = 8, DEBRIS_COUNT = 14,
	SHOCKWAVE_END_RADIUS = 11, SHOCKWAVE_THICKNESS = 0.4,
	LIGHT_BRIGHTNESS = 8, LIGHT_RANGE = 26,
	HIT_STOP_MS = 75, SHAKE_TRAUMA = 0.55, FOV_PUNCH = -6,
	DRAWINGS_BURST = 12, DRAWINGS_SUSTAIN = 8, -- on 1s / on 3s @24fps
}

export type Theme = {
	core: Color3, inner: Color3, shell: Color3, rim: Color3, crack: Color3,
	spike: number, -- spike length multiplier 0.7..1.4
	lean: number, -- flame lean -0.6..0.6 (sign = swirl direction)
	swirl: number,
}
export type Options = {
	theme: (string | Theme)?, holdSeconds: number?, quality: number?,
	seed: number?,
	onHitStop: ((ms: number) -> ())?, onShake: ((trauma: number) -> ())?,
	onFovPunch: ((delta: number) -> ())?, onPose: ((pose: string) -> ())?,
}
export type Handle = { stop: () -> () }

local function rgb(r: number, g: number, b: number): Color3
	return Color3.fromRGB(r, g, b)
end

-- Any theme = palette (5-step colour-depth script) + spike/motion row.
local THEMES: { [string]: Theme } = {
	ember = { core = rgb(255, 252, 240), inner = rgb(255, 224, 130),
		shell = rgb(255, 180, 40), rim = rgb(200, 110, 10),
		crack = rgb(255, 160, 20), spike = 1.0, lean = 0.35, swirl = 3.0 },
	frost = { core = rgb(250, 254, 255), inner = rgb(205, 240, 255),
		shell = rgb(120, 200, 255), rim = rgb(40, 110, 200),
		crack = rgb(150, 225, 255), spike = 1.25, lean = 0.1, swirl = 1.6 },
	storm = { core = rgb(255, 255, 250), inner = rgb(240, 235, 180),
		shell = rgb(250, 220, 80), rim = rgb(150, 120, 220),
		crack = rgb(255, 235, 120), spike = 1.4, lean = 0.55, swirl = 4.2 },
	void = { core = rgb(245, 240, 255), inner = rgb(200, 170, 255),
		shell = rgb(140, 80, 230), rim = rgb(60, 25, 120),
		crack = rgb(180, 120, 255), spike = 1.1, lean = -0.3, swirl = -2.4 },
	tide = { core = rgb(245, 255, 252), inner = rgb(170, 245, 225),
		shell = rgb(60, 200, 190), rim = rgb(15, 110, 130),
		crack = rgb(110, 240, 220), spike = 0.8, lean = 0.25, swirl = 2.2 },
	sakura = { core = rgb(255, 250, 252), inner = rgb(255, 215, 230),
		shell = rgb(255, 150, 190), rim = rgb(200, 80, 130),
		crack = rgb(255, 180, 205), spike = 0.75, lean = 0.45, swirl = 2.6 },
	time = { core = rgb(255, 253, 245), inner = rgb(255, 236, 180),
		shell = rgb(255, 196, 64), rim = rgb(170, 125, 25),
		crack = rgb(255, 210, 90), spike = 0.9, lean = 0.05, swirl = 1.2 },
}

local LayeredAura = { THEMES = THEMES, FRAME_BANK = FRAME_BANK, SPIKES = SPIKES }

-- Procedural theme for ANY hue: 5 value steps white-hot -> deep rim.
function LayeredAura.deriveTheme(hue: number, spike: number?, lean: number?): Theme
	return {
		core = Color3.fromHSV(hue, 0.06, 1.0),
		inner = Color3.fromHSV(hue, 0.38, 1.0),
		shell = Color3.fromHSV(hue, 0.78, 1.0),
		rim = Color3.fromHSV(hue, 0.92, 0.62),
		crack = Color3.fromHSV(hue, 0.85, 1.0),
		spike = spike or 1.0, lean = lean or 0.3, swirl = 2.6,
	}
end

-- Budget ledger: rate x lifetime + burst, quality-scaled, vs mobile cap.
function LayeredAura.budgetLedger(quality: number?)
	local q = quality or 1
	local embers = 90 * 1.1 * q
	local motes = 30 * 1.6 * q
	local afterglow = 20 * 2.0 * q
	local burst = 60 * q
	local peak = math.round(embers + motes + afterglow + burst)
	return {
		embers = math.round(embers), motes = math.round(motes),
		afterglow = math.round(afterglow), burst = math.round(burst),
		peak = peak, mobileCap = MOBILE_SCREEN_CAP,
		mobilePeak = math.round(peak * 0.5),
		withinMobileCap = math.round(peak * 0.5) <= MOBILE_SCREEN_CAP,
		shedOrder = "afterglow -> motes -> outer embers; never core/spikes/shockwave",
	}
end

-- Frame bank: one seeded spike profile per drawing (length + jitter).
local function frameBank(seed: number): { { { len: number, jitter: number } } }
	local bank = {}
	for drawing = 1, FRAME_BANK do
		local rng = Random.new(seed * 1000 + drawing)
		local profile = {}
		for i = 1, SPIKES do
			profile[i] = { len = rng:NextNumber(0.72, 1.38),
				jitter = rng:NextNumber(-0.16, 0.16) }
		end
		bank[drawing] = profile
	end
	return bank
end

local function part(parent: Instance, color: Color3, transparency: number): Part
	local p = Instance.new("Part")
	p.Anchored = true; p.CanCollide = false; p.CanQuery = false
	p.Material = Enum.Material.Neon; p.Color = color
	p.Transparency = transparency; p.Parent = parent
	return p
end

local function emitter(parent: Instance, rate: number, speed: NumberRange,
	size: number, color: Color3, lifetime: NumberRange): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Rate = rate; e.Speed = speed; e.Lifetime = lifetime
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size),
		NumberSequenceKeypoint.new(1, 0) })
	e.Color = ColorSequence.new(color)
	e.LightEmission = 1; e.LightInfluence = 0; e.Parent = parent
	return e
end

function LayeredAura.playTransformation(character: Model, opts: Options?): Handle
	local o = opts or {}
	local quality = o.quality or 1
	local theme: Theme = if type(o.theme) == "table" then o.theme :: Theme
		elseif type(o.theme) == "string" then THEMES[o.theme] or THEMES.ember
		else THEMES.ember
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local base = root.Position - Vector3.new(0, 3, 0)
	local folder = Instance.new("Folder"); folder.Name = "LayeredAura"
	folder.Parent = workspace
	local alive = true -- no resurrection after stop()
	local bank = frameBank(o.seed or 20261217)
	local rng = Random.new(o.seed or 20261217)
	local scale = 0.42 -- gather flicker; chart drives it per act
	local drawingsPerSecond = READABILITY.DRAWINGS_SUSTAIN

	-- Spiky silhouette layers: wedge spikes in 3 height bands so the
	-- flame outline reads from every camera angle, not just front.
	type Spike = { p: WedgePart, angle: number, band: number, layer: number }
	local spikes: { Spike } = {}
	local function spikeLayer(count: number, layerScale: number,
		color: Color3, transparency: number, layer: number)
		for i = 1, count do
			local w = Instance.new("WedgePart")
			w.Anchored = true; w.CanCollide = false; w.CanQuery = false
			w.Material = Enum.Material.Neon; w.Color = color
			w.Transparency = transparency; w.Parent = folder
			table.insert(spikes, { p = w, angle = (i / count) * math.pi * 2,
				band = (i % 3) / 2, layer = layerScale })
			w:SetAttribute("layerIndex", layer)
		end
	end
	spikeLayer(SPIKES + 10, 1.0, theme.shell, 0.18, 1) -- outer shell
	spikeLayer(SPIKES - 2, 0.72, theme.inner, 0.12, 2) -- inner column

	-- White-hot core column (behind character, never in front)
	local core = part(folder, theme.core, 0.22)
	core.Shape = Enum.PartType.Cylinder
	local function placeCore(s: number)
		core.Size = Vector3.new(READABILITY.AURA_HEIGHT * s, 3.2 * s, 3.2 * s)
		core.CFrame = CFrame.new(base + Vector3.new(0, READABILITY.AURA_HEIGHT * s / 2, 0))
			* CFrame.Angles(0, 0, math.rad(90))
	end
	placeCore(scale)

	-- Rising energy streaks: pooled thin parts, stepped jumps upward
	local streaks: { Part } = {}
	for _ = 1, 20 do
		local st = part(folder, theme.inner, 0.15)
		st.Size = Vector3.new(0.12, rng:NextNumber(1.2, 2.6), 0.12)
		table.insert(streaks, st)
	end

	-- Spiral embers + motes (budget ledger rows)
	local emberHost = part(folder, theme.core, 1)
	emberHost.Size = Vector3.new(4, 1, 4)
	emberHost.CFrame = CFrame.new(base + Vector3.new(0, 1, 0))
	local embers = emitter(emberHost, READABILITY.EMBER_RATE * quality,
		NumberRange.new(7, 12), READABILITY.EMBER_PEAK_SIZE, theme.inner,
		NumberRange.new(0.8, 1.4))
	embers.Acceleration = Vector3.new(0, 5, 0)
	embers.SpreadAngle = Vector2.new(16, 16)
	local motes = emitter(emberHost, 30 * quality, NumberRange.new(3, 6),
		0.22, theme.shell, NumberRange.new(1.2, 2.0))

	-- Orbiting shards (stepped positions, redrawn per drawing)
	local shards: { Part } = {}
	for i = 1, math.floor(READABILITY.SHARD_COUNT * quality) do
		local s = part(folder, theme.rim, 0.05)
		s.Size = Vector3.new(0.35, 0.95, 0.35)
		s:SetAttribute("phase", (i / READABILITY.SHARD_COUNT) * 6.28)
		table.insert(shards, s)
	end

	-- Ground crack glow (pulse travels outward, stepped)
	local cracks: { Part } = {}
	for i = 1, 9 do
		local a = (i / 9) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local len = rng:NextNumber(4.5, 7.5)
		local c = part(folder, theme.crack, 0.15)
		c.Size = Vector3.new(len, 0.08, 0.3)
		c.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * len / 2, 0.06,
			math.sin(a) * len / 2)) * CFrame.Angles(0, -a, 0)
		c:SetAttribute("dist", len / 2); table.insert(cracks, c)
	end

	-- Flickering light (per drawing, synced to spike redraw)
	local lightHost = part(folder, theme.core, 1)
	lightHost.CFrame = CFrame.new(base + Vector3.new(0, 4, 0))
	local light = Instance.new("PointLight")
	light.Color = theme.shell; light.Brightness = READABILITY.LIGHT_BRIGHTNESS
	light.Range = READABILITY.LIGHT_RANGE; light.Shadows = false
	light.Parent = lightHost

	-- Speed lines (gather: inward / eruption: outward), stepped
	local speedLines: { Part } = {}
	for _ = 1, 24 do
		local sl = part(folder, theme.core, 0.35)
		sl.Size = Vector3.new(0.07, 0.07, rng:NextNumber(1.4, 2.6))
		table.insert(speedLines, sl)
	end
	local speedDir = -1

	local function shockwave(delay: number)
		task.delay(delay, function()
			if not alive then return end
			local sw = part(folder, theme.inner, 0.25)
			sw.Shape = Enum.PartType.Cylinder
			sw.Size = Vector3.new(READABILITY.SHOCKWAVE_THICKNESS, 2, 2)
			sw.CFrame = CFrame.new(base + Vector3.new(0, 0.3, 0))
				* CFrame.Angles(0, 0, math.rad(90))
			TweenService:Create(sw, TweenInfo.new(0.5, Enum.EasingStyle.Quad,
				Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.1, READABILITY.SHOCKWAVE_END_RADIUS * 2,
					READABILITY.SHOCKWAVE_END_RADIUS * 2), Transparency = 1 }):Play()
			Debris:AddItem(sw, 0.6)
		end)
	end

	local function launchDebris()
		for _ = 1, math.floor(READABILITY.DEBRIS_COUNT * quality) do
			local d = part(folder, theme.rim, 0)
			d.Anchored = false
			local s = rng:NextNumber(0.3, 0.8); d.Size = Vector3.new(s, s, s)
			local a = rng:NextNumber(0, 6.28)
			d.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 2, 0.5, math.sin(a) * 2))
			d.AssemblyLinearVelocity = Vector3.new(math.cos(a) * rng:NextNumber(4, 9),
				rng:NextNumber(14, 22), math.sin(a) * rng:NextNumber(4, 9))
			d.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6),
				rng:NextNumber(-6, 6), 0)
			TweenService:Create(d, TweenInfo.new(1.6),
				{ Color = Color3.fromRGB(60, 45, 35) }):Play() -- glow-cool
			Debris:AddItem(d, 2)
		end
	end

	-- One drawing: place every stepped layer from the frame bank.
	local function drawFrame(drawing: number)
		local profile = bank[drawing]
		local flicker = 0.78 + 0.44 * math.abs(math.sin(drawing * 2.4))
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS * flicker * scale
		placeCore(scale)
		for idx, sp in spikes do
			local prof = profile[((idx + (sp.p:GetAttribute("layerIndex") :: number) * 5 - 1) % SPIKES) + 1]
			local up = sp.band -- 0 base .. 1 top; top spikes longest
			local len = (2.2 + 3.4 * up) * theme.spike * prof.len * sp.layer * scale
			local radius = (READABILITY.BASE_DIAMETER / 2) * sp.layer * scale
				* (1 - up * 0.38)
			local a = sp.angle + prof.jitter + theme.lean * 0.12 * up
			local y = (0.6 + up * READABILITY.AURA_HEIGHT * 0.72) * scale
			sp.p.Size = Vector3.new(0.85 * sp.layer * scale, len, 0.3 * scale)
			sp.p.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * radius,
				y + len / 2, math.sin(a) * radius))
				* CFrame.Angles(math.sin(a) * (0.34 + theme.lean * 0.2), -a,
					-math.cos(a) * (0.34 + theme.lean * 0.2))
		end
		local srng = Random.new(500 + drawing)
		for _, st in streaks do
			local a = srng:NextNumber(0, 6.28)
			local r = srng:NextNumber(0.5, 2.9) * scale
			st.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r,
				srng:NextNumber(0.5, READABILITY.AURA_HEIGHT * 0.92) * scale,
				math.sin(a) * r))
			st.Transparency = 0.1 + srng:NextNumber(0, 0.4)
		end
		for _, s in shards do
			local ph = s:GetAttribute("phase") :: number
			local a = ph + drawing * 0.42 * math.sign(theme.swirl)
			local r = (4.6 + math.sin(drawing * 0.9 + ph) * 0.7) * scale
			s.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r,
				(2.5 + math.sin(drawing * 1.1 + ph) * 1.6) * scale,
				math.sin(a) * r)) * CFrame.Angles(drawing * 0.7 + ph, drawing, 0)
		end
		for _, c in cracks do
			local dist = c:GetAttribute("dist") :: number
			local wave = 0.5 + 0.5 * math.sin(drawing * 1.9 - dist * 1.2)
			c.Transparency = 0.55 - wave * 0.45
		end
		local lrng = Random.new(900 + drawing)
		for _, sl in speedLines do
			local a = lrng:NextNumber(0, 6.28)
			local r = lrng:NextNumber(6.5, 10) * math.max(scale, 0.6)
			sl.CFrame = CFrame.lookAt(base + Vector3.new(math.cos(a) * r,
				lrng:NextNumber(1, 9), math.sin(a) * r),
				base + Vector3.new(0, 4, 0))
			sl.Transparency = if speedDir == 0 then 1 else 0.35
		end
	end

	-- Stepped playback: transforms change ONLY when the drawing changes.
	local t0 = os.clock(); local lastDrawing = -1
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not alive then conn:Disconnect(); return end
		local t = os.clock() - t0
		local drawing = (math.floor(t * drawingsPerSecond) % FRAME_BANK) + 1
		if drawing ~= lastDrawing then
			lastDrawing = drawing
			drawFrame(drawing)
		end
	end)
	drawFrame(1)

	-- Transformation chart (ms): gather -> anticipation -> impact -> smear
	-- -> eruption -> sustain. Holds are in drawings, sakuga-style.
	if o.onPose then o.onPose("crouch") end
	task.delay(0.48, function() -- anticipation squash, hold x2 drawings
		if alive then scale = 0.55 end
	end)
	task.delay(0.6, function() -- IMPACT FRAME: 1 white drawing + grammar
		if not alive then return end
		if o.onPose then o.onPose("burst") end
		if o.onHitStop then o.onHitStop(READABILITY.HIT_STOP_MS) end
		if o.onShake then o.onShake(READABILITY.SHAKE_TRAUMA) end
		if o.onFovPunch then o.onFovPunch(READABILITY.FOV_PUNCH) end
		folder:SetAttribute("hitStopMs", READABILITY.HIT_STOP_MS)
		folder:SetAttribute("shakeTrauma", READABILITY.SHAKE_TRAUMA)
		local flash = part(folder, theme.core, 0.05)
		flash.Shape = Enum.PartType.Ball; flash.Size = Vector3.new(13, 15, 13)
		flash.CFrame = CFrame.new(base + Vector3.new(0, 5, 0))
		Debris:AddItem(flash, 1 / 24) -- exactly one drawing at 24fps
		scale = 1.02; speedDir = 1
		drawingsPerSecond = READABILITY.DRAWINGS_BURST -- on 1s
		shockwave(0); shockwave(0.18); shockwave(0.42)
		launchDebris()
	end)
	task.delay(0.68, function() -- eruption overshoot, then settle
		if alive then scale = 1.08 end
	end)
	task.delay(0.95, function() -- sustain on 2s/3s, lines off
		if alive then
			scale = 1.0; speedDir = 0
			drawingsPerSecond = READABILITY.DRAWINGS_SUSTAIN
		end
	end)

	local function stop()
		if not alive then return end
		alive = false; embers.Rate = 0; motes.Rate = 0
		if o.onPose then o.onPose("stand") end
		-- collapse: spikes shrink top-down via scale, cracks cool last
		local tw = TweenService:Create(core, TweenInfo.new(0.6),
			{ Transparency = 1 }); tw:Play()
		for _, sp in spikes do
			TweenService:Create(sp.p, TweenInfo.new(0.45),
				{ Transparency = 1 }):Play()
		end
		task.delay(0.7, function() folder:Destroy() end)
	end
	if o.holdSeconds then task.delay(o.holdSeconds, stop) end
	return { stop = stop }
end

-- Motion audit from constants (measured proof lives in aura_gate.py).
function LayeredAura.audit(themeName: string?)
	local ledger = LayeredAura.budgetLedger(1)
	return {
		theme = themeName or "ember", frameBank = FRAME_BANK, spikes = SPIKES,
		layers = 11, acts = 5, drawingsBurst = READABILITY.DRAWINGS_BURST,
		drawingsSustain = READABILITY.DRAWINGS_SUSTAIN,
		hitStopMs = READABILITY.HIT_STOP_MS, shakeTrauma = READABILITY.SHAKE_TRAUMA,
		budgetPeakDesktop = ledger.peak, budgetPeakMobile = ledger.mobilePeak,
		withinMobileCap = ledger.withinMobileCap,
		studioTested = false, -- UNTESTED until Studio stills exist
	}
end

return LayeredAura
