--!strict
--[[
	SakuraFloralKit — ORIGINAL floral/sakura VFX kit, the worked example
	proving the generation pipeline (skills/procedural-vfx-generation):
	identity brief -> theme recipe (ThemeRecipes "sakura" row) ->
	procedurally drawn textures (generate_theme_textures.py: petal, leaf,
	blossom glyph, thorn) -> layered composition -> budget ledger ->
	40-stud gate. Swap options.recipe for another ThemeRecipes row and the
	same topology re-skins to ember/frost/storm/void/tide.

	Five effects: 5-hit combo slash with petal burst, petal shield dome,
	petal tornado, blossom beam, thorn eruption. Every effect is layered
	anticipation -> flash -> arc/shape -> particles -> shockwave -> debris
	-> light -> afterglow, each layer on its own timing (skill tables).

	Client-render only: server validates the hit, fires a RemoteEvent,
	each client plays this locally. Combat owns damage/input buffering;
	this module owns the look and fires onStrike exactly on flash frames.

	Usage:
		local kit = SakuraFloralKit.new(character, {
			quality = 0.85, -- BudgetGovernor quality 0.2..1
			textures = { petal = "rbxassetid://<uploaded petal.png>", ... },
			onStrike = function(effect, index) end,
			onSound = function(cue) end, -- "sakura_swing_1", ...
		})
		kit.playComboHit(1) -- 1..5, 5 = finisher
		local shield = kit.playShield(4) -- seconds; shield.stop()
		local tornado = kit.playTornado(targetPosition, 3)
		kit.playBeam(targetPosition)
		kit.playThorn(targetPosition)
		kit.destroy()

	Inspiration note: a floral VFX pack reel set the effect list and the
	quality bar only. No assets, code, shapes, or parameters are copied;
	everything here is generated from primitives. Built + locally checked,
	NOT Studio-tested: screenshot/FPS gate rows stay UNTESTED until stills.
]]

local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

-- READABILITY floors (vfx-readability-quality-gate): arc Ø9.2+ vs the
-- ~5-stud character, flash Ø6.5+, light 8/26+, burst 40 @1.35 class.
local READABILITY = {
	ARC_RADIUS = 4.6,
	ARC_BODY_THICK = 2.1,
	ARC_CORE_THICK = 0.75,
	FINISHER_ARC_RADIUS = 6.7,
	FLASH_DIAMETER = 6.5,
	SHIELD_DIAMETER = 11,
	TORNADO_HEIGHT = 15,
	TORNADO_RADIUS = 5.5,
	BEAM_LENGTH = 34,
	BEAM_WIDTH = 2.4,
	THORN_HEIGHT = 7.5,
	TELEGRAPH_RADIUS = 7,
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 26,
	BURST_SIZE = 1.35,
	PETAL_SIZE = 0.85,
}

-- Budget ledger (canonical caps: M1 80, skill 120, persistent 70 peak
-- live particles). Sums are the overlapping-peak window, quality = 1:
--   combo hit 1-4 : burst 24 + petals 18 + sparks 10            = 52
--   combo hit 5   : burst 34 + petals 28 + sparks 14            = 76
--   shield (live) : petals 26/s x 1.6s=42 + motes 12/s x 1.2s=14 = 56
--   tornado peak  : spiral 55/s x 1.4s=77 + opening burst 24    = 101
--   beam peak     : stream 45/s x 0.9s=41 + core 40/s x 0.5s=20
--                   + impact burst 30                           = 91
--   thorn peak    : burst 26 + petals 20 + leaves 14 + motes 16 = 76
local BUDGET = {
	COMBO_PEAK = 52,
	FINISHER_PEAK = 76,
	SHIELD_LIVE = 56,
	TORNADO_PEAK = 101,
	BEAM_PEAK = 91,
	THORN_PEAK = 76,
}

local IDENTITY = {
	motif = "notched petal",
	shapeAllowed = { "petal", "ring" },
	bannedShape = "hard shards / straight bolts",
	motionVerb = "drift-and-swirl",
	signatureGlyph = "blossom", -- 5 notched petals, generate_theme_textures.py
	negativeSpace = "dome and tornado stay hollow: silhouette reads through them",
}

export type Palette = {
	core: Color3, rim: Color3, deep: Color3, accent: Color3, silhouette: Color3,
}
export type RecipeLike = {
	palette: Palette?,
	textures: { [string]: string }?,
	timingScale: number?,
	gravity: number?,
	soundFamily: string?,
}
export type Options = {
	quality: number?,
	reduceFlash: boolean?,
	recipe: RecipeLike?,
	textures: { [string]: string }?,
	onStrike: ((string, number) -> ())?,
	onSound: ((string) -> ())?,
	onHitStop: ((number) -> ())?, -- seconds; wire to ImpactFrame.hitStop
}
export type Handle = { stop: () -> () }
export type Kit = {
	playComboHit: (number) -> (),
	playShield: (number?) -> Handle,
	playTornado: (Vector3, number?) -> Handle,
	playBeam: (Vector3) -> (),
	playThorn: (Vector3) -> (),
	destroy: () -> (),
}

local DEFAULT_PALETTE: Palette = {
	core = Color3.fromRGB(255, 255, 255),
	rim = Color3.fromRGB(255, 150, 190),
	deep = Color3.fromRGB(122, 36, 74),
	accent = Color3.fromRGB(255, 205, 225),
	silhouette = Color3.fromRGB(14, 8, 14),
}

-- Combo table: each hit is a different row; hit 5 is not "hit 4 louder"
-- (vertical finisher, blossom glyph, ground shockwave, hit-stop).
local COMBO = {
	{ roll = -35, scale = 1.0, burst = 24, petals = 18, sparks = 10, hitStop = 0.04 },
	{ roll = 40, scale = 1.05, burst = 24, petals = 18, sparks = 10, hitStop = 0.04 },
	{ roll = -80, scale = 1.12, burst = 24, petals = 18, sparks = 10, hitStop = 0.05 },
	{ roll = 75, scale = 1.18, burst = 24, petals = 18, sparks = 10, hitStop = 0.05 },
	{ roll = 0, scale = 1.45, burst = 34, petals = 28, sparks = 14, hitStop = 0.09 },
}

local SakuraFloralKit = {}

function SakuraFloralKit.new(character: Model, options: Options?): Kit
	local opts: Options = options or {}
	local recipe: RecipeLike = opts.recipe or {}
	local palette: Palette = recipe.palette or DEFAULT_PALETTE
	local quality = math.clamp(opts.quality or 0.85, 0.2, 1)
	local timing = recipe.timingScale or 1
	local gravityY = recipe.gravity or -2.5 -- petals settle, never plummet
	local soundFamily = recipe.soundFamily or "sakura"
	local textures: { [string]: string } = {}
	for k, v in (recipe.textures or {}) do textures[k] = v end
	for k, v in (opts.textures or {}) do textures[k] = v end
	local function tex(name: string): string
		return textures[name] or "rbxassetid://0" -- upload generated PNG, paste id
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	assert(rootPart, "SakuraFloralKit: no HumanoidRootPart")
	local root: BasePart = rootPart

	local folder = Instance.new("Folder")
	folder.Name = "SakuraFloralVFX_client"
	folder.Parent = workspace

	local generation = 0 -- bumped on destroy; delayed layers check it
	local connections: { RBXScriptConnection } = {}

	local function scaled(n: number): number
		return math.max(1, math.floor(n * quality + 0.5))
	end
	local function alive(gen: number): boolean
		return gen == generation and folder.Parent ~= nil
	end
	local function sound(cue: string)
		if opts.onSound then opts.onSound(`{soundFamily}_{cue}`) end
	end
	local function strike(effect: string, index: number)
		if opts.onStrike then opts.onStrike(effect, index) end
	end

	-- Layer primitives -----------------------------------------------------
	local function part(color: Color3, transparency: number): Part
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.Material = Enum.Material.Neon
		p.Color = color
		p.Transparency = transparency
		p.Parent = folder
		return p
	end

	local function anchorAt(pos: Vector3): Part
		local p = part(palette.rim, 1)
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Position = pos
		return p
	end

	local function tween(obj: Instance, time: number, props: { [string]: any })
		TweenService:Create(obj, TweenInfo.new(time, Enum.EasingStyle.Quad,
			Enum.EasingDirection.Out), props):Play()
	end

	-- Flash: white-hot core sphere, 90 ms, the strike frame itself.
	local function flash(pos: Vector3, diameter: number)
		local d = if opts.reduceFlash then diameter * 0.55 else diameter
		local p = part(palette.core, 0.05)
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(d, d, d) * 0.55
		p.Position = pos
		tween(p, 0.09 * timing, { Size = Vector3.new(d, d, d), Transparency = 1 })
		Debris:AddItem(p, 0.14 * timing)
	end

	-- Light: one per effect peak, Shadows off, decays with the flash.
	local function lightFlash(pos: Vector3, brightness: number, range: number, life: number)
		local host = anchorAt(pos)
		local light = Instance.new("PointLight")
		light.Color = palette.rim
		light.Brightness = brightness
		light.Range = range
		light.Shadows = false
		light.Parent = host
		tween(light, life, { Brightness = 0 })
		Debris:AddItem(host, life + 0.05)
	end

	-- Shockwave: flat ring disc expanding on the ground plane.
	local function shockwave(pos: Vector3, radius: number, color: Color3, life: number)
		local p = part(color, 0.25)
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.22, radius * 0.5, radius * 0.5)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		tween(p, life, {
			Size = Vector3.new(0.1, radius * 2, radius * 2), Transparency = 1,
		})
		Debris:AddItem(p, life + 0.05)
	end

	-- Emitter factory: colour script core->rim->accent->deep over life,
	-- size/transparency shaped (never constant sequences), LightInfluence 0
	-- so petals read at night and in daylight alike.
	local function emitter(host: BasePart, texture: string, size: number,
		lifetime: NumberRange, speed: NumberRange, spread: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.LightInfluence = 0
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, palette.core),
			ColorSequenceKeypoint.new(0.18, palette.rim),
			ColorSequenceKeypoint.new(0.65, palette.accent),
			ColorSequenceKeypoint.new(1, palette.deep),
		})
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.55),
			NumberSequenceKeypoint.new(0.25, size),
			NumberSequenceKeypoint.new(1, size * 0.7),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.08),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = lifetime
		e.Speed = speed
		e.SpreadAngle = Vector2.new(spread, spread)
		e.Acceleration = Vector3.new(0, gravityY, 0)
		e.Drag = 1.6 -- petal flutter: fast launch, gentle settle
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-160, 160)
		e.Rate = 0
		e.Parent = host
		return e
	end

	local function burst(pos: Vector3, texture: string, count: number, size: number,
		lifetime: NumberRange, speed: NumberRange, spread: number)
		local host = anchorAt(pos)
		local e = emitter(host, texture, size, lifetime, speed, spread)
		e:Emit(scaled(count))
		Debris:AddItem(host, lifetime.Max + 0.1)
	end

	-- Debris: physical petal cards that tumble and settle (not particles,
	-- so they sit outside the particle ledger; capped by quality).
	local function debrisPetals(pos: Vector3, count: number)
		local n = if quality < 0.4 then 0 else scaled(count) -- Low tier cut
		for _ = 1, n do
			local p = part(palette.accent, 0.15)
			p.Size = Vector3.new(0.7, 0.06, 0.95)
			local dir = Vector3.new(math.random(-100, 100) / 100,
				math.random(35, 90) / 100, math.random(-100, 100) / 100).Unit
			p.CFrame = CFrame.new(pos + dir * 1.5)
				* CFrame.Angles(math.random() * 3, math.random() * 3, 0)
			local land = pos + dir * math.random(4, 8) - Vector3.new(0, pos.Y - 0.4, 0)
			tween(p, 0.85 * timing, {
				CFrame = CFrame.new(land) * CFrame.Angles(0, math.random() * 3, 0),
				Transparency = 0.85,
			})
			Debris:AddItem(p, 1.1 * timing)
		end
	end

	-- Arc: tapered segment crescent + thinner white core + silhouette
	-- shell behind (daylight readability), swept in the rolled plane.
	local function arc(rollDeg: number, scale: number)
		local gen = generation
		local origin = root.Position + Vector3.new(0, 0.4, 0)
		local forward = root.CFrame.LookVector
		local rolled = CFrame.lookAt(origin, origin + forward)
			* CFrame.Angles(0, 0, math.rad(rollDeg))
		local radius = READABILITY.ARC_RADIUS * scale
		local segments = 11
		local layers = {
			{ thick = READABILITY.ARC_BODY_THICK * scale, color = palette.silhouette,
				transparency = 0.45, back = -0.35, widen = 1.35 },
			{ thick = READABILITY.ARC_BODY_THICK * scale, color = palette.rim,
				transparency = 0.12, back = 0, widen = 1 },
			{ thick = READABILITY.ARC_CORE_THICK * scale, color = palette.core,
				transparency = 0.02, back = 0.3, widen = 1 },
		}
		for _, layer in layers do
			for i = 0, segments - 1 do
				local a = math.rad(-78 + (156 * i) / (segments - 1))
				local taper = math.sin((i + 0.5) / segments * math.pi) ^ 0.7
				local localPos = Vector3.new(math.cos(a) * radius,
					math.sin(a) * radius, layer.back)
				local p = part(layer.color, layer.transparency)
				local segLen = (2 * math.pi * radius * (156 / 360)) / segments * 1.25
				p.Size = Vector3.new(segLen, layer.thick * taper * layer.widen, 0.16)
				p.CFrame = rolled * CFrame.new(localPos) * CFrame.Angles(0, 0, a + math.pi / 2)
				task.delay(0.03 * timing * (i / segments), function()
					if alive(gen) then
						tween(p, 0.3 * timing, { Transparency = 1 })
					end
				end)
				Debris:AddItem(p, 0.45 * timing)
			end
		end
	end

	-- Signature glyph: blossom billboard that blooms on finisher/beam.
	local function glyph(pos: Vector3, diameter: number, life: number)
		local host = anchorAt(pos)
		local bb = Instance.new("BillboardGui")
		bb.Size = UDim2.fromScale(diameter, diameter)
		bb.AlwaysOnTop = false
		bb.Parent = host
		local img = Instance.new("ImageLabel")
		img.BackgroundTransparency = 1
		img.Size = UDim2.fromScale(1, 1)
		img.Image = tex("blossom")
		img.ImageColor3 = palette.accent
		img.ImageTransparency = 0.1
		img.Parent = bb
		tween(img, life, { ImageTransparency = 1, Rotation = 40 })
		Debris:AddItem(host, life + 0.05)
	end

	-- 1) 5-hit combo --------------------------------------------------------
	local function playComboHit(index: number)
		local row = COMBO[math.clamp(index, 1, 5)]
		local gen = generation
		local finisher = index >= 5
		-- Anticipation (90/160 ms): petals converge, faint rim glow.
		sound(`swing_{index}`)
		burst(root.Position + Vector3.new(0, 1, 0), tex("petal"), 6,
			READABILITY.PETAL_SIZE, NumberRange.new(0.3, 0.45),
			NumberRange.new(2, 4), 180)
		task.delay((if finisher then 0.16 else 0.09) * timing, function()
			if not alive(gen) then return end
			local hitPos = root.Position + root.CFrame.LookVector * 3.4
				+ Vector3.new(0, 0.4, 0)
			-- Strike frame: flash + arc + burst + light land together.
			flash(hitPos, READABILITY.FLASH_DIAMETER * row.scale)
			arc(row.roll, row.scale)
			burst(hitPos, tex("glow"), row.burst, READABILITY.BURST_SIZE,
				NumberRange.new(0.35, 0.55), NumberRange.new(9, 15), 180)
			burst(hitPos, tex("petal"), row.petals, READABILITY.PETAL_SIZE,
				NumberRange.new(0.9, 1.5), NumberRange.new(6, 11), 150)
			burst(hitPos, tex("spark"), row.sparks, 0.9,
				NumberRange.new(0.25, 0.4), NumberRange.new(14, 22), 120)
			lightFlash(hitPos, READABILITY.LIGHT_BRIGHTNESS * row.scale,
				READABILITY.LIGHT_RANGE, 0.35 * timing)
			debrisPetals(hitPos, if finisher then 14 else 8)
			strike("combo", index)
			if opts.onHitStop then opts.onHitStop(row.hitStop) end
			if finisher then
				sound("finisher")
				glyph(hitPos + Vector3.new(0, 2.2, 0), 7.5, 0.7 * timing)
				shockwave(Vector3.new(root.Position.X, root.Position.Y - 2.6,
					root.Position.Z), 9, palette.rim, 0.55 * timing)
			end
			-- Afterglow: slow petal rain outlives every other layer.
			task.delay(0.22 * timing, function()
				if alive(gen) then
					burst(hitPos + Vector3.new(0, 2.5, 0), tex("petal"), 10,
						READABILITY.PETAL_SIZE, NumberRange.new(1.4, 2.1),
						NumberRange.new(1, 3), 180)
				end
			end)
		end)
	end

	-- 2) Shield dome --------------------------------------------------------
	local function playShield(duration: number?): Handle
		local gen = generation
		local life = duration or 4
		sound("shield_open")
		local dome = part(palette.rim, 0.78)
		dome.Shape = Enum.PartType.Ball
		local d = READABILITY.SHIELD_DIAMETER
		dome.Size = Vector3.new(d, d, d) * 0.4
		dome.Position = root.Position
		tween(dome, 0.28 * timing, { Size = Vector3.new(d, d, d) })
		local shell = part(palette.silhouette, 0.88) -- daylight edge
		shell.Shape = Enum.PartType.Ball
		shell.Size = Vector3.new(d, d, d) * 1.02
		shell.Position = root.Position
		shockwave(Vector3.new(root.Position.X, root.Position.Y - 2.6, root.Position.Z),
			d * 0.62, palette.accent, 0.5 * timing)
		flash(root.Position, READABILITY.FLASH_DIAMETER)
		lightFlash(root.Position, READABILITY.LIGHT_BRIGHTNESS,
			READABILITY.LIGHT_RANGE, 0.4 * timing)
		strike("shield", 0)

		local host = anchorAt(root.Position)
		local petals = emitter(host, tex("petal"), READABILITY.PETAL_SIZE,
			NumberRange.new(1.3, 1.9), NumberRange.new(3, 5), 180)
		petals.Shape = Enum.ParticleEmitterShape.Sphere
		petals.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
		petals.Rate = 26 * quality
		petals.Enabled = true
		local motes = emitter(host, tex("glow"), 0.55,
			NumberRange.new(1.0, 1.4), NumberRange.new(1.5, 3), 180)
		motes.Rate = 12 * quality
		motes.Enabled = true

		-- Orbiting petal cards on the dome surface (shape layer).
		local orbiters: { Part } = {}
		for _ = 1, 10 do
			local p = part(palette.accent, 0.2)
			p.Size = Vector3.new(0.85, 0.06, 1.1)
			table.insert(orbiters, p)
		end
		local started = os.clock()
		local stopped = false
		local conn: RBXScriptConnection
		conn = RunService.RenderStepped:Connect(function()
			if stopped or not alive(gen) then
				conn:Disconnect()
				return
			end
			local t = os.clock() - started
			dome.Position = root.Position
			shell.Position = root.Position
			host.Position = root.Position
			dome.Transparency = 0.78 + math.sin(t * 3.2) * 0.05 -- breathing
			for i, p in orbiters do
				local a = t * 1.5 + (i / #orbiters) * math.pi * 2
				local y = math.sin(t * 0.9 + i * 1.7) * d * 0.32
				p.CFrame = CFrame.new(root.Position
					+ Vector3.new(math.cos(a) * d * 0.52, y, math.sin(a) * d * 0.52))
					* CFrame.Angles(0, -a, 0.5)
			end
		end)
		table.insert(connections, conn)

		local function stop()
			if stopped then return end
			stopped = true
			sound("shield_close")
			petals.Enabled = false -- no resurrection: rates die before bursts
			motes.Enabled = false
			burst(root.Position, tex("petal"), 22, READABILITY.PETAL_SIZE,
				NumberRange.new(0.8, 1.3), NumberRange.new(7, 12), 180)
			tween(dome, 0.3 * timing, { Transparency = 1 })
			tween(shell, 0.3 * timing, { Transparency = 1 })
			for _, p in orbiters do Debris:AddItem(p, 0.05) end
			Debris:AddItem(dome, 0.35)
			Debris:AddItem(shell, 0.35)
			Debris:AddItem(host, 2.0)
		end
		task.delay(life, function()
			if alive(gen) then stop() end
		end)
		return { stop = stop }
	end

	-- 3) Petal tornado ------------------------------------------------------
	local function playTornado(target: Vector3, duration: number?): Handle
		local gen = generation
		local life = duration or 3
		sound("tornado")
		local ground = Vector3.new(target.X, target.Y, target.Z)
		-- Anticipation: telegraph ring + inward petal pull (450 ms).
		shockwave(ground + Vector3.new(0, 0.2, 0), READABILITY.TELEGRAPH_RADIUS,
			palette.deep, 0.45 * timing)
		burst(ground + Vector3.new(0, 1, 0), tex("petal"), 16,
			READABILITY.PETAL_SIZE, NumberRange.new(0.4, 0.6),
			NumberRange.new(5, 8), 180)
		local stopped = false
		local rings: { Part } = {}
		local host: Part? = nil
		task.delay(0.45 * timing, function()
			if stopped or not alive(gen) then return end
			local centre = ground + Vector3.new(0, READABILITY.TORNADO_HEIGHT / 2, 0)
			flash(ground + Vector3.new(0, 2, 0), READABILITY.FLASH_DIAMETER * 1.2)
			lightFlash(centre, READABILITY.LIGHT_BRIGHTNESS + 2,
				READABILITY.LIGHT_RANGE + 6, 0.5 * timing)
			strike("tornado", 0)
			-- Shape: stacked hollow rings, wider at top (negative space).
			for i = 1, 6 do
				local f = i / 6
				local r = READABILITY.TORNADO_RADIUS * (0.45 + 0.75 * f)
				local ring = part(if i % 2 == 0 then palette.rim else palette.accent,
					0.55)
				ring.Shape = Enum.PartType.Cylinder
				ring.Size = Vector3.new(0.35, r * 2, r * 2)
				ring.CFrame = CFrame.new(ground
					+ Vector3.new(0, READABILITY.TORNADO_HEIGHT * f, 0))
					* CFrame.Angles(0, 0, math.rad(90))
				table.insert(rings, ring)
			end
			host = anchorAt(ground + Vector3.new(0, 1, 0))
			local spiral = emitter(host, tex("petal"), READABILITY.PETAL_SIZE * 1.15,
				NumberRange.new(1.2, 1.6), NumberRange.new(13, 18), 26)
			spiral.Shape = Enum.ParticleEmitterShape.Cylinder
			spiral.EmissionDirection = Enum.NormalId.Top
			spiral.Acceleration = Vector3.new(0, 4, 0) -- column lift
			spiral.Rate = 55 * quality
			spiral.Enabled = true
			spiral:Emit(scaled(24)) -- opening burst overlaps rate ramp = peak
			debrisPetals(ground + Vector3.new(0, 3, 0), 12)
			local started = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if stopped or not alive(gen) then
					conn:Disconnect()
					return
				end
				local t = os.clock() - started
				for i, ring in rings do
					local f = i / #rings
					local wobble = math.sin(t * 2.4 + f * 5) * 0.7 * f
					ring.CFrame = CFrame.new(ground + Vector3.new(wobble,
						READABILITY.TORNADO_HEIGHT * f, math.cos(t * 2 + f * 4) * 0.5 * f))
						* CFrame.Angles(0, t * (2.6 - f), math.rad(90))
				end
			end)
			table.insert(connections, conn)
		end)
		local function stop()
			if stopped then return end
			stopped = true
			if host then
				for _, e in host:GetChildren() do
					if e:IsA("ParticleEmitter") then e.Enabled = false end
				end
				Debris:AddItem(host, 1.8)
			end
			for _, ring in rings do
				tween(ring, 0.4 * timing, { Transparency = 1 })
				Debris:AddItem(ring, 0.45)
			end
			-- Afterglow rain where the column stood.
			burst(ground + Vector3.new(0, 9, 0), tex("petal"), 20,
				READABILITY.PETAL_SIZE, NumberRange.new(1.6, 2.4),
				NumberRange.new(1, 3), 180)
		end
		task.delay(life + 0.45, function()
			if alive(gen) then stop() end
		end)
		return { stop = stop }
	end

	-- 4) Blossom beam -------------------------------------------------------
	local function playBeam(target: Vector3)
		local gen = generation
		local origin = root.Position + Vector3.new(0, 0.6, 0)
			+ root.CFrame.LookVector * 2
		local dir = (target - origin)
		local length = math.min(dir.Magnitude, READABILITY.BEAM_LENGTH)
		dir = dir.Unit
		local endPos = origin + dir * length
		sound("beam_charge")
		-- Anticipation: converging petals + growing glyph (280 ms).
		glyph(origin, 3.2, 0.3 * timing)
		burst(origin, tex("petal"), 14, READABILITY.PETAL_SIZE,
			NumberRange.new(0.25, 0.4), NumberRange.new(3, 5), 180)
		lightFlash(origin, 6, 20, 0.28 * timing)
		task.delay(0.28 * timing, function()
			if not alive(gen) then return end
			sound("beam_fire")
			flash(origin, READABILITY.FLASH_DIAMETER)
			flash(endPos, READABILITY.FLASH_DIAMETER * 1.25)
			strike("beam", 0)
			-- Shape: outer rim cylinder + white core, 650 ms sustain.
			local mid = origin + dir * (length / 2)
			local function beamPart(width: number, color: Color3, transp: number): Part
				local p = part(color, transp)
				p.Shape = Enum.PartType.Cylinder
				p.Size = Vector3.new(length, width, width)
				p.CFrame = CFrame.lookAt(mid, endPos) * CFrame.Angles(0, math.rad(90), 0)
				return p
			end
			local outer = beamPart(READABILITY.BEAM_WIDTH, palette.rim, 0.3)
			local core = beamPart(READABILITY.BEAM_WIDTH * 0.42, palette.core, 0.05)
			-- Petal stream along the beam + muzzle core sparks.
			local muzzle = anchorAt(origin)
			local stream = emitter(muzzle, tex("petal"), READABILITY.PETAL_SIZE,
				NumberRange.new(0.7, 1.1), NumberRange.new(26, 34), 9)
			stream.Acceleration = Vector3.zero
			stream.Drag = 0.4
			muzzle.CFrame = CFrame.lookAt(origin, endPos)
			stream.EmissionDirection = Enum.NormalId.Front
			stream.Rate = 45 * quality
			stream.Enabled = true
			local sparks = emitter(muzzle, tex("spark"), 0.9,
				NumberRange.new(0.35, 0.65), NumberRange.new(18, 26), 14)
			sparks.EmissionDirection = Enum.NormalId.Front
			sparks.Rate = 40 * quality
			sparks.Enabled = true
			-- Impact: burst + shockwave + glyph + debris + light.
			burst(endPos, tex("petal"), 30, READABILITY.PETAL_SIZE * 1.1,
				NumberRange.new(0.8, 1.3), NumberRange.new(8, 14), 180)
			shockwave(endPos, 8, palette.rim, 0.5 * timing)
			glyph(endPos + Vector3.new(0, 1.5, 0), 6.5, 0.6 * timing)
			debrisPetals(endPos, 10)
			lightFlash(endPos, READABILITY.LIGHT_BRIGHTNESS + 2,
				READABILITY.LIGHT_RANGE + 6, 0.45 * timing)
			task.delay(0.65 * timing, function()
				stream.Enabled = false -- rates die before afterglow
				sparks.Enabled = false
				tween(outer, 0.3 * timing, { Transparency = 1 })
				tween(core, 0.22 * timing, { Transparency = 1 })
				Debris:AddItem(outer, 0.35)
				Debris:AddItem(core, 0.3)
				Debris:AddItem(muzzle, 1.3)
				if alive(gen) then
					burst(endPos + Vector3.new(0, 2, 0), tex("petal"), 12,
						READABILITY.PETAL_SIZE, NumberRange.new(1.5, 2.2),
						NumberRange.new(1, 3), 180)
				end
			end)
		end)
	end

	-- 5) Thorn eruption -----------------------------------------------------
	local function playThorn(target: Vector3)
		local gen = generation
		sound("thorn_telegraph")
		-- Anticipation: ground telegraph ring R7 for 450 ms (fair warning),
		-- leaves stir at the rim. Damage timing must match the eruption.
		shockwave(target + Vector3.new(0, 0.25, 0), READABILITY.TELEGRAPH_RADIUS,
			palette.deep, 0.45 * timing)
		burst(target + Vector3.new(0, 0.6, 0), tex("leaf"), 14, 0.8,
			NumberRange.new(0.4, 0.6), NumberRange.new(3, 6), 180)
		task.delay(0.45 * timing, function()
			if not alive(gen) then return end
			sound("thorn_erupt")
			flash(target + Vector3.new(0, 1.6, 0), READABILITY.FLASH_DIAMETER * 1.15)
			strike("thorn", 0)
			-- Shape: 7 curved thorn wedges, centre tallest, staggered 45 ms.
			local spikes = 7
			for i = 1, spikes do
				local centreSpike = i == 1
				local a = (i / spikes) * math.pi * 2
				local offset = if centreSpike then Vector3.zero
					else Vector3.new(math.cos(a) * 3.4, 0, math.sin(a) * 3.4)
				local height = READABILITY.THORN_HEIGHT
					* (if centreSpike then 1 else 0.62 + (i % 3) * 0.1)
				task.delay((i - 1) * 0.045 * timing, function()
					if not alive(gen) then return end
					local p = part(if centreSpike then palette.rim else palette.deep, 0.08)
					p.Size = Vector3.new(1.15, 0.4, 1.15)
					local base = target + offset
					p.CFrame = CFrame.new(base + Vector3.new(0, 0.2, 0))
						* CFrame.Angles(math.rad(14) * math.cos(a), a,
							math.rad(14) * math.sin(a))
					tween(p, 0.16 * timing, {
						Size = Vector3.new(1.15, height, 1.15),
						CFrame = CFrame.new(base + Vector3.new(0, height / 2, 0))
							* CFrame.Angles(math.rad(14) * math.cos(a), a,
								math.rad(14) * math.sin(a)),
					})
					task.delay(0.85 * timing, function()
						tween(p, 0.4 * timing, { Transparency = 1 })
					end)
					Debris:AddItem(p, 1.4 * timing)
				end)
			end
			-- Particles + shockwave + debris + light + afterglow.
			burst(target + Vector3.new(0, 1.5, 0), tex("glow"), 26,
				READABILITY.BURST_SIZE, NumberRange.new(0.4, 0.6),
				NumberRange.new(10, 16), 160)
			burst(target + Vector3.new(0, 2.5, 0), tex("petal"), 20,
				READABILITY.PETAL_SIZE, NumberRange.new(1.0, 1.6),
				NumberRange.new(7, 12), 170)
			burst(target + Vector3.new(0, 1, 0), tex("leaf"), 14, 0.8,
				NumberRange.new(0.9, 1.4), NumberRange.new(6, 10), 170)
			shockwave(target + Vector3.new(0, 0.3, 0), 9.5, palette.rim, 0.55 * timing)
			debrisPetals(target + Vector3.new(0, 2, 0), 12)
			lightFlash(target + Vector3.new(0, 2, 0), READABILITY.LIGHT_BRIGHTNESS,
				READABILITY.LIGHT_RANGE, 0.4 * timing)
			task.delay(0.5 * timing, function()
				if alive(gen) then
					burst(target + Vector3.new(0, 4, 0), tex("petal"), 16,
						READABILITY.PETAL_SIZE, NumberRange.new(1.6, 2.4),
						NumberRange.new(1, 3), 180)
				end
			end)
		end)
	end

	local function destroy()
		generation += 1 -- delayed layers see a stale generation and die
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		folder:Destroy()
	end

	-- Referenced so the identity/budget tables stay auditable in code.
	local _audit = { IDENTITY = IDENTITY, BUDGET = BUDGET }
	local _ = _audit

	return {
		playComboHit = playComboHit,
		playShield = playShield,
		playTornado = playTornado,
		playBeam = playBeam,
		playThorn = playThorn,
		destroy = destroy,
	}
end

return SakuraFloralKit
