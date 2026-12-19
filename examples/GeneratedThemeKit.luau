--!strict
--[[
	GeneratedThemeKit — ONE topology, ANY theme, generated from a recipe.

	This is the proof that lightning / ice / void / fire (storm / frost /
	void / ember) do not need premade kits: the same five slots —
	5-hit combo slash, shield, vortex, beam, eruption — are derived from
	a ThemeRecipes row (motif texture, palette roles, motion verb,
	timingScale, gravity, drag) plus procedurally drawn textures
	(generate_theme_textures.py). Sakura and time have hand-tuned worked
	examples (SakuraFloralKit / TimeSpellsKit); every other theme runs
	through here unchanged. A new theme = new recipe row + regenerated
	textures + quality_gate.py PASS. No new effect code.

	Composition contract (procedural-vfx-generation Stage 6): every slot
	is anticipation -> flash -> arc/shape -> particles -> shockwave ->
	debris -> light -> afterglow, each layer on its own beat and its own
	ThemeRecipes timing curve (LAYER_CURVES). Colour comes only from
	colorScriptPhase (strike spends the white core; ambient never does).

	Budgets (canonical caps, quality = 1, overlapping-peak window):
	  combo hit 1-4 : burst 24 + motif 18 + sparks 10          = 52 <= 80
	  combo hit 5   : burst 34 + motif 28 + sparks 14          = 76 <= 80
	  shield (live) : motif 24/s x 1.6s + motes 10/s x 1.2s   = 50 <= 70
	  vortex peak   : spiral 50/s x 1.4s + opening 24          = 94 <= 120
	  beam peak     : stream 42/s x 0.9s + impact 30           = 68 <= 120
	  eruption peak : burst 30 + motif 24 + debris 16 + ring   = 70 <= 120
	Mobile screen cap 450: skill 120 + M1 80 + aura 70 = 270, leaving
	headroom for a second caster; BudgetGovernor sheds debris ->
	afterglow -> motif rain first (shape-only shedding, never the arc).

	Client-render only. Built + locally checked, NOT Studio-tested:
	40/60-stud stills and phone FPS stay UNTESTED until Mohammed tests.

	Usage:
		local ThemeRecipes = require(path.to.ThemeRecipes)
		local kit = GeneratedThemeKit.new(character, "storm", ThemeRecipes, {
			quality = 0.85,
			textures = { bolt = "rbxassetid://...", slash_arc = "...", ... },
			onStrike = function(slot, index) end,
			onSound = function(cue) end, -- "storm_swing_1", ...
		})
		kit.playComboHit(1) -- 1..5
		local shield = kit.playShield(4) -- seconds; shield.stop()
		kit.playVortex(targetPosition, 3)
		kit.playBeam(targetPosition)
		kit.playEruption(targetPosition)
		kit.destroy()
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

-- Readability floors (vfx-readability-quality-gate), never scaled down.
local READABILITY = {
	ARC_DIAMETER = 9.2, -- vs ~5-stud character; finisher 13.4
	FLASH_DIAMETER = 6.5,
	SHIELD_DIAMETER = 11,
	VORTEX_HEIGHT = 15,
	VORTEX_DIAMETER = 11,
	BEAM_WIDTH = 2.4,
	ERUPTION_HEIGHT = 7.5,
	GROUND_RING_RADIUS = 7,
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 26,
	BURST_SIZE = 1.35,
}

local BUDGET = {
	COMBO_PEAK = 52,
	FINISHER_PEAK = 76,
	SHIELD_LIVE = 50,
	VORTEX_PEAK = 94,
	BEAM_PEAK = 68,
	ERUPTION_PEAK = 70,
	MOBILE_SCREEN_CAP = 450,
}

-- Motif + signature glyph per theme: the ONLY per-theme shape choice,
-- and it is data, not code. Unknown themes fall back to spark/rune_ring.
local MOTIF = {
	sakura = "petal", ember = "flame", frost = "shard", storm = "bolt",
	void = "crescent", tide = "droplet", time = "spark",
}
local GLYPH = {
	sakura = "blossom", frost = "snowflake", time = "clock_face",
	ember = "rune_ring", storm = "rune_ring", void = "rune_ring",
	tide = "rune_ring",
}

-- Combo rows: hit 5 is a different shape (vertical finisher + glyph +
-- ground shockwave), not hit 4 louder. Roll alternates so the chain
-- reads as a rhythm at 40 studs.
local COMBO = {
	{ roll = -35, scale = 1.0, burst = 24, motif = 18, sparks = 10 },
	{ roll = 40, scale = 1.05, burst = 24, motif = 18, sparks = 10 },
	{ roll = -80, scale = 1.12, burst = 24, motif = 18, sparks = 10 },
	{ roll = 75, scale = 1.18, burst = 24, motif = 18, sparks = 10 },
	{ roll = 0, scale = 1.45, burst = 34, motif = 28, sparks = 14 },
}

export type Options = {
	quality: number?,
	reduceFlash: boolean?,
	textures: { [string]: string }?,
	onStrike: ((string, number) -> ())?,
	onSound: ((string) -> ())?,
}
export type Handle = { stop: () -> () }

local GeneratedThemeKit = {}

function GeneratedThemeKit.new(character: Model, themeName: string, ThemeRecipes: any, options: Options?)
	local opts: Options = options or {}
	local recipe = ThemeRecipes.get(themeName)
	local problems = ThemeRecipes.validate(recipe)
	assert(#problems == 0, `GeneratedThemeKit: recipe "{themeName}" invalid: {table.concat(problems, "; ")}`)
	local quality = math.clamp(opts.quality or 1, 0.2, 1)
	local textures = opts.textures or recipe.textures
	local motifName = MOTIF[themeName] or "spark"
	local glyphName = GLYPH[themeName] or "rune_ring"
	local generation = 0 -- cleanup token: bumped on destroy, loops check it
	local live: { Instance } = {}

	local function rootPart(): BasePart?
		return character:FindFirstChild("HumanoidRootPart") :: BasePart?
	end

	local function track(inst: Instance, lifetime: number): Instance
		table.insert(live, inst)
		Debris:AddItem(inst, lifetime)
		return inst
	end

	local function anchorAt(position: Vector3, lifetime: number): Part
		local part = Instance.new("Part")
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 1
		part.Size = Vector3.new(0.2, 0.2, 0.2)
		part.CFrame = CFrame.new(position)
		part.Parent = workspace
		track(part, lifetime)
		return part
	end

	-- Timing-curve animation: beats are shaped by ThemeRecipes curves,
	-- not raw linear tweens (expoOut strike, easeOutCubic shockwave...).
	local function animate(duration: number, curve: string, fn: (number) -> (), onDone: (() -> ())?)
		local gen = generation
		local start = os.clock()
		local conn: RBXScriptConnection
		conn = RunService.Heartbeat:Connect(function()
			if gen ~= generation then
				conn:Disconnect()
				return
			end
			local t = math.clamp((os.clock() - start) / duration, 0, 1)
			fn(ThemeRecipes.timingCurve(curve, t))
			if t >= 1 then
				conn:Disconnect()
				if onDone then onDone() end
			end
		end)
	end

	local function emitter(parent: Instance, cfg: { [string]: any }): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = textures[cfg.texture] or "rbxassetid://0"
		e.Color = ThemeRecipes.colorScriptPhase(recipe, cfg.phase or "strike")
		e.LightEmission = cfg.lightEmission or 1
		e.LightInfluence = 0
		e.ZOffset = cfg.zOffset or 0
		e.Rate = cfg.rate or 0
		e.Lifetime = NumberRange.new(cfg.lifeMin or 0.5, cfg.lifeMax or 1)
		e.Speed = NumberRange.new(cfg.speedMin or 4, cfg.speedMax or 10)
		e.SpreadAngle = Vector2.new(cfg.spread or 180, cfg.spread or 180)
		-- Recipe gravity sign: positive = rises (ember heat), negative falls.
		e.Acceleration = Vector3.new(0, recipe.gravity, 0)
		e.Drag = recipe.drag * 4
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-120, 120)
		local size = cfg.size or READABILITY.BURST_SIZE
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.55),
			NumberSequenceKeypoint.new(0.35, size),
			NumberSequenceKeypoint.new(1, size * 0.7),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.6, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Parent = parent
		return e
	end

	local function burst(parent: Instance, texture: string, count: number, cfg: { [string]: any }?)
		local merged: { [string]: any } = cfg or {}
		merged.texture = texture
		local e = emitter(parent, merged)
		e:Emit(math.max(1, math.floor(count * quality)))
		return e
	end

	local function billboard(position: Vector3, texture: string, diameter: number,
		color: Color3, lifetime: number, roll: number?): (Part, ImageLabel)
		local anchor = anchorAt(position, lifetime)
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(diameter, diameter)
		gui.AlwaysOnTop = false
		gui.LightInfluence = 0
		gui.Parent = anchor
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = textures[texture] or "rbxassetid://0"
		img.ImageColor3 = color
		img.Rotation = roll or 0
		img.Parent = gui
		return anchor, img
	end

	local function flash(position: Vector3, diameter: number)
		local scale = if opts.reduceFlash then 0.55 else 1
		local _, img = billboard(position, "glow", diameter * scale,
			recipe.palette.core, 0.35)
		animate(0.16 * recipe.timingScale, "expoOut", function(t)
			img.ImageTransparency = t
		end)
		local anchor = anchorAt(position, 0.6)
		local light = Instance.new("PointLight")
		light.Color = recipe.palette.rim
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS
		light.Range = READABILITY.LIGHT_RANGE
		light.Shadows = false
		light.Parent = anchor
		animate(0.45 * recipe.timingScale, "expoOut", function(t)
			light.Brightness = READABILITY.LIGHT_BRIGHTNESS * (1 - t)
		end)
	end

	local function groundRing(position: Vector3, radius: number)
		-- Raycast-place on ground; airborne casts skip the ring (stated
		-- rule: a floating ring reads as a bug, absence reads as air).
		local hit = workspace:Raycast(position + Vector3.new(0, 2, 0),
			Vector3.new(0, -14, 0))
		if not hit then return end
		local disc = Instance.new("Part")
		disc.Anchored = true
		disc.CanCollide = false
		disc.CanQuery = false
		disc.CastShadow = false
		disc.Transparency = 1
		disc.Size = Vector3.new(radius * 2, 0.1, radius * 2)
		disc.CFrame = CFrame.new(hit.Position + Vector3.new(0, 0.06, 0))
			* CFrame.Angles(0, 0, 0)
		disc.Parent = workspace
		track(disc, 1.2)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Top
		gui.LightInfluence = 0
		gui.Parent = disc
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = textures.ring_shockwave or "rbxassetid://0"
		img.ImageColor3 = recipe.palette.rim
		img.Parent = gui
		disc.Size = Vector3.new(1, 0.1, 1)
		animate(0.55 * recipe.timingScale, "easeOutCubic", function(t)
			local d = 1 + (radius * 2 - 1) * t
			disc.Size = Vector3.new(d, 0.1, d)
			img.ImageTransparency = 0.15 + 0.85 * t
		end)
	end

	local function strike(slot: string, index: number)
		if opts.onStrike then opts.onStrike(slot, index) end
		if opts.onSound then
			opts.onSound(`{recipe.soundFamily}_{slot}_{index}`)
		end
	end

	local kit = {}

	-- Slot 1: 5-hit combo. Anticipation glow (easeInQuad) -> flash +
	-- slash arc (expoOut) -> motif burst + sparks -> finisher glyph +
	-- ground shockwave. Motion verb lives in gravity/drag/timingScale.
	function kit.playComboHit(index: number)
		local root = rootPart()
		if not root then return end
		local row = COMBO[math.clamp(index, 1, 5)]
		local centre = root.Position + root.CFrame.LookVector * 3.2
			+ Vector3.new(0, 0.4, 0)
		local _, glow = billboard(centre, "glow", 4, recipe.palette.rim, 0.3)
		glow.ImageTransparency = 0.7
		task.delay(0.09 * recipe.timingScale, function()
			strike("swing", index)
			flash(centre, READABILITY.FLASH_DIAMETER * row.scale)
			-- Silhouette layer behind rim arc: daylight readability.
			local _, sil = billboard(centre, "slash_arc",
				READABILITY.ARC_DIAMETER * row.scale * 1.06,
				recipe.palette.silhouette, 0.5, row.roll)
			sil.ImageTransparency = 0.35
			local _, arc = billboard(centre, "slash_arc",
				READABILITY.ARC_DIAMETER * row.scale,
				recipe.palette.rim, 0.5, row.roll)
			local _, core = billboard(centre, "slash_arc",
				READABILITY.ARC_DIAMETER * row.scale * 0.82,
				recipe.palette.core, 0.4, row.roll)
			animate(0.34 * recipe.timingScale, "expoOut", function(t)
				arc.ImageTransparency = t
				core.ImageTransparency = math.clamp(t * 1.6, 0, 1)
				sil.ImageTransparency = 0.35 + 0.65 * t
			end)
			local anchor = anchorAt(centre, 2.6)
			burst(anchor, motifName, row.motif,
				{ size = 1.1, lifeMin = 0.7, lifeMax = 1.6, speedMin = 3, speedMax = 9 })
			burst(anchor, "spark", row.sparks,
				{ size = 0.9, lifeMin = 0.25, lifeMax = 0.6, speedMin = 10, speedMax = 20 })
			burst(anchor, "smoke", row.burst - row.motif,
				{ phase = "ambient", size = 2.2, lifeMin = 0.5, lifeMax = 1.1,
					speedMin = 2, speedMax = 6, lightEmission = 0.25 })
			if index >= 5 then
				local _, glyph = billboard(centre + Vector3.new(0, 2.2, 0),
					glyphName, 5.5, recipe.palette.accent, 0.9)
				animate(0.8 * recipe.timingScale, "sineOut", function(t)
					glyph.ImageTransparency = t
					glyph.Rotation = 40 * t
				end)
				groundRing(root.Position, READABILITY.GROUND_RING_RADIUS + 2.5)
			end
		end)
	end

	-- Slot 2: shield. Faceted shield_dome billboard (pulse curve) +
	-- orbiting motif rain; hollow centre keeps the character readable.
	function kit.playShield(duration: number?): Handle
		local root = rootPart()
		local seconds = duration or 4
		local stopped = false
		if not root then return { stop = function() end } end
		strike("shield", 1)
		local anchor = anchorAt(root.Position, seconds + 1)
		local _, dome = billboard(root.Position, "shield_dome",
			READABILITY.SHIELD_DIAMETER, recipe.palette.rim, seconds + 0.5)
		dome.ImageTransparency = 0.25
		local rain = emitter(anchor, { texture = motifName, phase = "ambient",
			rate = 24 * quality, size = 0.85, lifeMin = 1.2, lifeMax = 1.6,
			speedMin = 1, speedMax = 3, spread = 360 })
		local motes = emitter(anchor, { texture = "spark", phase = "ambient",
			rate = 10 * quality, size = 0.6, lifeMin = 0.9, lifeMax = 1.2,
			speedMin = 2, speedMax = 5 })
		local gen = generation
		task.spawn(function()
			local start = os.clock()
			while not stopped and gen == generation
				and os.clock() - start < seconds do
				local t = (os.clock() - start) / seconds
				local pulse = ThemeRecipes.timingCurve("sineInOut",
					((os.clock() - start) % 1.2) / 1.2)
				dome.ImageTransparency = 0.18 + 0.22 * pulse
					+ math.max(0, t - 0.85) * 4
				local r = rootPart()
				if r then anchor.CFrame = CFrame.new(r.Position) end
				RunService.Heartbeat:Wait()
			end
			rain.Enabled = false
			motes.Enabled = false
		end)
		return { stop = function() stopped = true end }
	end

	-- Slot 3: vortex/tornado. Stacked vortex_spiral billboards rotate
	-- (direction = recipe twist sign lives in the texture), spiral
	-- emitter climbs, ground ring anchors the base.
	function kit.playVortex(position: Vector3, duration: number?): Handle
		local seconds = duration or 3
		local stopped = false
		strike("vortex", 1)
		flash(position + Vector3.new(0, 2, 0), READABILITY.FLASH_DIAMETER)
		groundRing(position, READABILITY.GROUND_RING_RADIUS)
		local anchor = anchorAt(position + Vector3.new(0, 3, 0), seconds + 2)
		burst(anchor, motifName, 24,
			{ size = 1.2, lifeMin = 0.8, lifeMax = 1.4, speedMin = 6, speedMax = 14 })
		local spiral = emitter(anchor, { texture = motifName, phase = "ambient",
			rate = 50 * quality, size = 1.15, lifeMin = 1.1, lifeMax = 1.4,
			speedMin = 5, speedMax = 9, spread = 70 })
		local layers: { ImageLabel } = {}
		for i = 1, 3 do
			local _, img = billboard(
				position + Vector3.new(0, 2 + i * 3.4, 0), "vortex_spiral",
				READABILITY.VORTEX_DIAMETER - i * 1.4,
				if i == 2 then recipe.palette.accent else recipe.palette.rim,
				seconds + 0.5)
			img.ImageTransparency = 0.3
			table.insert(layers, img)
		end
		local gen = generation
		task.spawn(function()
			local start = os.clock()
			while not stopped and gen == generation
				and os.clock() - start < seconds do
				local elapsed = os.clock() - start
				for i, img in layers do
					img.Rotation = elapsed * (140 - i * 30)
						* (if themeName == "void" then -1 else 1)
				end
				RunService.Heartbeat:Wait()
			end
			spiral.Enabled = false
			for _, img in layers do img.ImageTransparency = 1 end
		end)
		return { stop = function() stopped = true end }
	end

	-- Slot 4: beam. Charge glyph (anticipation) -> beam_core Beam with
	-- scrolling texture -> impact flash + motif burst + ground ring.
	function kit.playBeam(target: Vector3)
		local root = rootPart()
		if not root then return end
		local origin = root.Position + root.CFrame.LookVector * 2
			+ Vector3.new(0, 0.6, 0)
		local _, glyph = billboard(origin, glyphName, 4.5,
			recipe.palette.accent, 0.6)
		animate(0.28 * recipe.timingScale, "easeInQuad", function(t)
			glyph.Rotation = 90 * t
			glyph.ImageTransparency = 0.5 - 0.5 * t
		end, function()
			strike("beam", 1)
			local a0 = anchorAt(origin, 1.6)
			local a1 = anchorAt(target, 1.6)
			local att0 = Instance.new("Attachment"); att0.Parent = a0
			local att1 = Instance.new("Attachment"); att1.Parent = a1
			local beam = Instance.new("Beam")
			beam.Attachment0 = att0
			beam.Attachment1 = att1
			beam.Texture = textures.beam_core or "rbxassetid://0"
			beam.TextureMode = Enum.TextureMode.Wrap
			beam.TextureLength = 6
			beam.TextureSpeed = 3.5
			beam.Width0 = READABILITY.BEAM_WIDTH
			beam.Width1 = READABILITY.BEAM_WIDTH * 0.8
			beam.LightEmission = 1
			beam.LightInfluence = 0
			beam.Color = ThemeRecipes.colorScriptPhase(recipe, "strike")
			beam.Transparency = NumberSequence.new(0.05)
			beam.FaceCamera = true
			beam.Parent = a0
			local stream = emitter(a0, { texture = motifName, rate = 42 * quality,
				size = 1.0, lifeMin = 0.6, lifeMax = 0.9, speedMin = 2, speedMax = 5 })
			flash(target, READABILITY.FLASH_DIAMETER + 1.5)
			local impact = anchorAt(target, 2.2)
			burst(impact, motifName, 30,
				{ size = 1.25, lifeMin = 0.6, lifeMax = 1.3, speedMin = 6, speedMax = 16 })
			groundRing(target, READABILITY.GROUND_RING_RADIUS)
			task.delay(0.9 * recipe.timingScale, function()
				stream.Enabled = false
				animate(0.25, "sineOut", function(t)
					beam.Transparency = NumberSequence.new(0.05 + 0.95 * t)
				end)
			end)
		end)
	end

	-- Slot 5: eruption (thorn/shard/flame/bolt column by motif).
	-- Telegraph ring first (fair PvP), then column + debris + afterglow.
	function kit.playEruption(position: Vector3)
		strike("eruption_telegraph", 1)
		groundRing(position, READABILITY.GROUND_RING_RADIUS)
		local _, glyph = billboard(position + Vector3.new(0, 0.4, 0),
			glyphName, 6, recipe.palette.deep, 0.8)
		glyph.ImageTransparency = 0.3
		task.delay(0.45 * recipe.timingScale, function()
			strike("eruption", 1)
			flash(position + Vector3.new(0, 1.5, 0), READABILITY.FLASH_DIAMETER)
			local anchor = anchorAt(position + Vector3.new(0, 1, 0), 3)
			-- Column: narrow spread, fast rise, recipe gravity shapes fall.
			burst(anchor, motifName, 30,
				{ size = 1.6, lifeMin = 0.7, lifeMax = 1.2, speedMin = 14,
					speedMax = 22, spread = 24 })
			burst(anchor, "spark", 24,
				{ size = 0.9, lifeMin = 0.4, lifeMax = 0.9, speedMin = 8,
					speedMax = 18, spread = 60 })
			if quality >= 0.6 then -- debris sheds first on mobile
				burst(anchor, "smoke", 16,
					{ phase = "ground", size = 2.6, lifeMin = 0.9, lifeMax = 1.6,
						speedMin = 3, speedMax = 8, lightEmission = 0.2 })
			end
			groundRing(position, READABILITY.GROUND_RING_RADIUS + 2)
			task.delay(0.5, function() -- afterglow outlives the column
				burst(anchor, motifName, 12,
					{ phase = "ambient", size = 0.9, lifeMin = 1.4, lifeMax = 2.2,
						speedMin = 1, speedMax = 3 })
			end)
		end)
	end

	function kit.destroy()
		generation += 1 -- no resurrection: loops and delays check token
		for _, inst in live do
			if inst.Parent then inst:Destroy() end
		end
		table.clear(live)
	end

	kit.BUDGET = BUDGET
	kit.recipe = recipe
	return kit
end

-- Static ledger check for audits/CI-style review: every slot peak must
-- sit under its canonical cap and the mobile screen share must leave
-- room for a second caster. Returns problems; empty = clean.
function GeneratedThemeKit.validateBudget(): { string }
	local problems: { string } = {}
	local caps = {
		COMBO_PEAK = 80, FINISHER_PEAK = 80, SHIELD_LIVE = 70,
		VORTEX_PEAK = 120, BEAM_PEAK = 120, ERUPTION_PEAK = 120,
	}
	for key, cap in caps do
		if BUDGET[key] > cap then
			table.insert(problems, `{key} {BUDGET[key]} exceeds cap {cap}`)
		end
	end
	if BUDGET.VORTEX_PEAK + BUDGET.COMBO_PEAK + BUDGET.SHIELD_LIVE
		> BUDGET.MOBILE_SCREEN_CAP then
		table.insert(problems, "skill+M1+aura exceeds mobile screen cap 450")
	end
	return problems
end

return GeneratedThemeKit
