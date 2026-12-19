--!strict
--[[
	TimeSpellsKit — ORIGINAL time-spells VFX kit, second worked example of
	the generation pipeline (skills/procedural-vfx-generation), proving it
	generalises from organic (sakura) to geometric themes. Inspiration was
	a realistic time-spells pack reel (effect list + quality bar only); no
	assets, code, shapes, or parameters are copied. The clock face is
	drawn by math (rings + 60/12 ticks + Roman numerals from stroke
	segments) in generate_theme_textures.py --theme time.

	Effects: pulsing clock summon with spinning hands, golden-spark
	shockwave pulse, time-warp rift, rewind ghost trail, slow-mo field.
	Layered anticipation -> flash -> shape -> sparks -> shockwave ->
	debris -> light -> afterglow on a tick-grid timing system (beats land
	on 125 ms multiples: time reads as mechanism, not weather).

	Client-render only. This module owns the look and the hooks:
	onTimeScale(scale) — game applies local slow-mo (animation speed,
	movement, camera) and restores on scale = 1; onRewindTo(cframe) —
	game lerps/teleports the character; server validates everything.

	Usage:
		local kit = TimeSpellsKit.new(character, {
			quality = 0.85,
			textures = { clock_face = "rbxassetid://<uploaded>", ... },
			onTimeScale = function(scale) end,
			onRewindTo = function(cf) end,
			onSound = function(cue) end, -- "time_tick", "time_warp", ...
		})
		local clock = kit.playClockSummon(4) -- seconds; clock.stop()
		kit.playPulse()                      -- golden shockwave + tick
		kit.playWarp(targetPosition)
		kit.playRewind()                     -- uses recorded snapshots
		kit.playSlowMo(2.5, 0.35)            -- seconds, scale
		kit.destroy()                        -- also stops snapshot recorder

	Built + locally checked, NOT Studio-tested: screenshot/FPS gate rows
	stay UNTESTED until stills. Snapshot recorder runs from new() so
	rewind always has history; call destroy() on character removal.
]]

local Debris = game:GetService("Debris")
local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local READABILITY = {
	CLOCK_DIAMETER = 9.5, -- vs ~5-stud character: glyph reads at 40 studs
	FLASH_DIAMETER = 6.5,
	SHOCKWAVE_RADIUS = 10,
	WARP_DIAMETER = 8,
	SLOWMO_RING_RADIUS = 8,
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 26,
	SPARK_SIZE = 0.95,
	TICK_MS = 125, -- every beat is a multiple of one tick
}

-- Budget ledger (caps: skill 120, persistent 70 peak live particles):
--   clock summon live : sparks 24/s x 1.1s=26 + motes 16/s x 1.4s=22
--                       + tick burst overlap 10               = 58
--   pulse peak        : sparks 36 + ring motes 18 + debris sparks 10 = 64
--   warp peak         : spiral 40/s x 0.9s=36 + burst 32 + motes 20 = 88
--   rewind peak       : ghost sparks 30 + arrival burst 24    = 54
--   slow-mo live      : drifting sparks 18/s x 1.6s=29 + ring motes 12 = 41
local BUDGET = {
	CLOCK_LIVE = 58,
	PULSE_PEAK = 64,
	WARP_PEAK = 88,
	REWIND_PEAK = 54,
	SLOWMO_LIVE = 41,
}

local IDENTITY = {
	motif = "roman clock face",
	shapeAllowed = { "clock ring", "straight hand" },
	bannedShape = "organic petals / soft smoke hero",
	motionVerb = "tick-pulse-and-rewind",
	signatureGlyph = "clock_face", -- stroke-drawn numerals, generator script
	negativeSpace = "dial centre stays empty; hands + hub carry the read",
}

export type Palette = {
	core: Color3, rim: Color3, deep: Color3, accent: Color3, silhouette: Color3,
}
export type Options = {
	quality: number?,
	reduceFlash: boolean?,
	textures: { [string]: string }?,
	onStrike: ((string) -> ())?,
	onSound: ((string) -> ())?,
	onTimeScale: ((number) -> ())?,
	onRewindTo: ((CFrame) -> ())?,
}
export type Handle = { stop: () -> () }
export type Kit = {
	playClockSummon: (number?) -> Handle,
	playPulse: () -> (),
	playWarp: (Vector3) -> (),
	playRewind: () -> (),
	playSlowMo: (number?, number?) -> Handle,
	destroy: () -> (),
}

local PALETTE: Palette = {
	core = Color3.fromRGB(255, 250, 230),
	rim = Color3.fromRGB(255, 196, 64),
	deep = Color3.fromRGB(92, 58, 8),
	accent = Color3.fromRGB(255, 226, 150),
	silhouette = Color3.fromRGB(16, 12, 6),
}

local TimeSpellsKit = {}

function TimeSpellsKit.new(character: Model, options: Options?): Kit
	local opts: Options = options or {}
	local quality = math.clamp(opts.quality or 0.85, 0.2, 1)
	local textures: { [string]: string } = opts.textures or {}
	local function tex(name: string): string
		return textures[name] or "rbxassetid://0"
	end

	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	assert(rootPart, "TimeSpellsKit: no HumanoidRootPart")
	local root: BasePart = rootPart

	local folder = Instance.new("Folder")
	folder.Name = "TimeSpellsVFX_client"
	folder.Parent = workspace

	local generation = 0
	local connections: { RBXScriptConnection } = {}

	-- Rewind history: snapshot every 100 ms, keep 3 s (30 frames).
	local snapshots: { CFrame } = {}
	local snapAccum = 0
	local recorder = RunService.Heartbeat:Connect(function(dt: number)
		snapAccum += dt
		if snapAccum >= 0.1 then
			snapAccum = 0
			table.insert(snapshots, root.CFrame)
			if #snapshots > 30 then
				table.remove(snapshots, 1)
			end
		end
	end)
	table.insert(connections, recorder)

	local function scaled(n: number): number
		return math.max(1, math.floor(n * quality + 0.5))
	end
	local function alive(gen: number): boolean
		return gen == generation and folder.Parent ~= nil
	end
	local function sound(cue: string)
		if opts.onSound then opts.onSound(`time_{cue}`) end
	end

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
		local p = part(PALETTE.rim, 1)
		p.Size = Vector3.new(0.2, 0.2, 0.2)
		p.Position = pos
		return p
	end
	local function tween(obj: Instance, time: number, props: { [string]: any },
		style: Enum.EasingStyle?)
		TweenService:Create(obj, TweenInfo.new(time,
			style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), props):Play()
	end
	local function flash(pos: Vector3, diameter: number)
		local d = if opts.reduceFlash then diameter * 0.55 else diameter
		local p = part(PALETTE.core, 0.05)
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.new(d, d, d) * 0.55
		p.Position = pos
		tween(p, 0.09, { Size = Vector3.new(d, d, d), Transparency = 1 })
		Debris:AddItem(p, 0.14)
	end
	local function lightFlash(pos: Vector3, brightness: number, range: number, life: number)
		local host = anchorAt(pos)
		local light = Instance.new("PointLight")
		light.Color = PALETTE.rim
		light.Brightness = brightness
		light.Range = range
		light.Shadows = false
		light.Parent = host
		tween(light, life, { Brightness = 0 })
		Debris:AddItem(host, life + 0.05)
	end
	local function shockwave(pos: Vector3, radius: number, color: Color3, life: number)
		local p = part(color, 0.22)
		p.Shape = Enum.PartType.Cylinder
		p.Size = Vector3.new(0.22, radius * 0.5, radius * 0.5)
		p.CFrame = CFrame.new(pos) * CFrame.Angles(0, 0, math.rad(90))
		tween(p, life, { Size = Vector3.new(0.1, radius * 2, radius * 2),
			Transparency = 1 })
		Debris:AddItem(p, life + 0.05)
	end
	-- Golden sparks: colour script core->gold->accent->deep, gravity like
	-- metal filings, low drag so ticks feel mechanical.
	local function emitter(host: BasePart, texture: string, size: number,
		lifetime: NumberRange, speed: NumberRange, spread: number): ParticleEmitter
		local e = Instance.new("ParticleEmitter")
		e.Texture = texture
		e.LightInfluence = 0
		e.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, PALETTE.core),
			ColorSequenceKeypoint.new(0.18, PALETTE.rim),
			ColorSequenceKeypoint.new(0.65, PALETTE.accent),
			ColorSequenceKeypoint.new(1, PALETTE.deep),
		})
		e.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, size * 0.55),
			NumberSequenceKeypoint.new(0.25, size),
			NumberSequenceKeypoint.new(1, size * 0.6),
		})
		e.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.05),
			NumberSequenceKeypoint.new(0.7, 0.3),
			NumberSequenceKeypoint.new(1, 1),
		})
		e.Lifetime = lifetime
		e.Speed = speed
		e.SpreadAngle = Vector2.new(spread, spread)
		e.Acceleration = Vector3.new(0, -6, 0)
		e.Drag = 0.7
		e.Rotation = NumberRange.new(0, 360)
		e.RotSpeed = NumberRange.new(-90, 90)
		e.Rate = 0
		e.Parent = host
		return e
	end
	local function burst(pos: Vector3, texture: string, count: number, size: number,
		lifetime: NumberRange, speed: NumberRange, spread: number)
		local host = anchorAt(pos)
		emitter(host, texture, size, lifetime, speed, spread):Emit(scaled(count))
		Debris:AddItem(host, lifetime.Max + 0.1)
	end
	-- Debris: gear-tooth cards that clatter outward and settle.
	local function debrisCards(pos: Vector3, count: number)
		local n = if quality < 0.4 then 0 else scaled(count)
		for _ = 1, n do
			local p = part(PALETTE.accent, 0.15)
			p.Size = Vector3.new(0.55, 0.08, 0.8)
			local dir = Vector3.new(math.random(-100, 100) / 100,
				math.random(40, 95) / 100, math.random(-100, 100) / 100).Unit
			p.CFrame = CFrame.new(pos + dir * 1.4)
				* CFrame.Angles(math.random() * 3, math.random() * 3, 0)
			local land = pos + dir * math.random(4, 8) - Vector3.new(0, pos.Y - 0.4, 0)
			tween(p, 0.7, { CFrame = CFrame.new(land)
				* CFrame.Angles(0, math.random() * 3, 0), Transparency = 0.85 })
			Debris:AddItem(p, 0.95)
		end
	end

	-- Clock face on a SurfaceGui: dial image + two hand images rotating
	-- around the exact centre (generator guarantees the pivot). Hands are
	-- children so pulse scaling moves the whole mechanism together.
	local function makeClock(diameter: number): (Part, ImageLabel, ImageLabel, ImageLabel)
		local disc = part(PALETTE.silhouette, 0.92) -- daylight edge layer
		disc.Size = Vector3.new(diameter, diameter, 0.18)
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Front
		gui.LightInfluence = 0
		gui.Parent = disc
		local function layer(image: string, color: Color3, scale: number): ImageLabel
			local img = Instance.new("ImageLabel")
			img.BackgroundTransparency = 1
			img.AnchorPoint = Vector2.new(0.5, 0.5)
			img.Position = UDim2.fromScale(0.5, 0.5)
			img.Size = UDim2.fromScale(scale, scale)
			img.Image = image
			img.ImageColor3 = color
			img.Parent = gui
			return img
		end
		local face = layer(tex("clock_face"), PALETTE.rim, 1)
		local hourHand = layer(tex("clock_hand"), PALETTE.accent, 0.62)
		local minuteHand = layer(tex("clock_hand"), PALETTE.core, 0.88)
		return disc, face, hourHand, minuteHand
	end

	-- 1) Pulsing clock summon with spinning hands ---------------------------
	local function playClockSummon(duration: number?): Handle
		local gen = generation
		local life = duration or 4
		sound("summon")
		local centre = root.Position + Vector3.new(0, 3.4, 0)
			- root.CFrame.LookVector * 1.2
		-- Anticipation: sparks converge on the tick grid (250 ms).
		burst(centre, tex("spark"), 16, READABILITY.SPARK_SIZE,
			NumberRange.new(0.22, 0.35), NumberRange.new(4, 7), 180)
		local stopped = false
		local disc: Part? = nil
		local host: Part? = nil
		task.delay(0.25, function()
			if stopped or not alive(gen) then return end
			flash(centre, READABILITY.FLASH_DIAMETER)
			lightFlash(centre, READABILITY.LIGHT_BRIGHTNESS,
				READABILITY.LIGHT_RANGE, 0.45)
			shockwave(Vector3.new(root.Position.X, root.Position.Y - 2.6,
				root.Position.Z), 8.5, PALETTE.rim, 0.5)
			if opts.onStrike then opts.onStrike("clock") end
			local d, face, hourHand, minuteHand = makeClock(READABILITY.CLOCK_DIAMETER)
			disc = d
			d.CFrame = CFrame.lookAt(centre, centre + root.CFrame.LookVector)
			d.Size = Vector3.new(0.1, 0.1, 0.18)
			-- Pulse: scale beats on ticks (1.0 -> 1.07 -> 1.0 every 500 ms).
			tween(d, 0.25, { Size = Vector3.new(READABILITY.CLOCK_DIAMETER,
				READABILITY.CLOCK_DIAMETER, 0.18) }, Enum.EasingStyle.Back)
			host = anchorAt(centre)
			local sparks = emitter(host, tex("spark"), READABILITY.SPARK_SIZE,
				NumberRange.new(0.9, 1.3), NumberRange.new(5, 9), 180)
			sparks.Shape = Enum.ParticleEmitterShape.Sphere
			sparks.Rate = 24 * quality
			sparks.Enabled = true
			local motes = emitter(host, tex("glow"), 0.55,
				NumberRange.new(1.2, 1.6), NumberRange.new(1.5, 3), 180)
			motes.Rate = 16 * quality
			motes.Enabled = true
			local started = os.clock()
			local lastTick = -1
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				if stopped or not alive(gen) then
					conn:Disconnect()
					return
				end
				local t = os.clock() - started
				-- Hands: minute spins fast with tick easing (steps of 6
				-- degrees snapped by a quantised angle), hour counter-rotates
				-- slowly. Rewind direction = counter-clockwise.
				local minuteAngle = -math.floor(t * 8) * 6 - (t * 8 % 1) ^ 3 * 6
				minuteHand.Rotation = minuteAngle
				hourHand.Rotation = t * 14
				face.Rotation = math.sin(t * 1.57) * 2.5 -- dial breathing sway
				local pulse = 1 + math.max(0, math.sin(t * math.pi * 2)) ^ 6 * 0.07
				local s = READABILITY.CLOCK_DIAMETER * pulse
				d.Size = Vector3.new(s, s, 0.18)
				d.CFrame = CFrame.lookAt(
					root.Position + Vector3.new(0, 3.4, 0) - root.CFrame.LookVector * 1.2,
					root.Position + Vector3.new(0, 3.4, 0) + root.CFrame.LookVector * 10)
				host.Position = d.Position
				local tick = math.floor(t / 0.5)
				if tick ~= lastTick then
					lastTick = tick
					sound("tick")
					sparks:Emit(scaled(5)) -- tick burst, inside live ledger
				end
			end)
			table.insert(connections, conn)
		end)
		local function stop()
			if stopped then return end
			stopped = true
			sound("dismiss")
			if host then
				for _, e in host:GetChildren() do
					if e:IsA("ParticleEmitter") then e.Enabled = false end
				end
				Debris:AddItem(host, 1.7)
			end
			if disc then
				-- Hands spin out counter-clockwise as the dial collapses.
				tween(disc, 0.375, { Size = Vector3.new(0.1, 0.1, 0.18),
					Transparency = 1 }, Enum.EasingStyle.Back)
				Debris:AddItem(disc, 0.45)
			end
			burst(root.Position + Vector3.new(0, 3.4, 0), tex("spark"), 24,
				READABILITY.SPARK_SIZE, NumberRange.new(0.7, 1.1),
				NumberRange.new(8, 13), 180)
		end
		task.delay(life + 0.25, function()
			if alive(gen) then stop() end
		end)
		return { stop = stop }
	end

	-- 2) Golden-spark shockwave pulse ---------------------------------------
	local function playPulse()
		local gen = generation
		sound("pulse_charge")
		local ground = Vector3.new(root.Position.X, root.Position.Y - 2.6,
			root.Position.Z)
		burst(root.Position + Vector3.new(0, 1, 0), tex("spark"), 12,
			READABILITY.SPARK_SIZE, NumberRange.new(0.2, 0.3),
			NumberRange.new(3, 5), 180) -- anticipation converge, 250 ms
		task.delay(0.25, function()
			if not alive(gen) then return end
			sound("pulse")
			flash(root.Position + Vector3.new(0, 1, 0), READABILITY.FLASH_DIAMETER)
			shockwave(ground, READABILITY.SHOCKWAVE_RADIUS, PALETTE.rim, 0.5)
			shockwave(ground + Vector3.new(0, 0.35, 0),
				READABILITY.SHOCKWAVE_RADIUS * 0.72, PALETTE.accent, 0.625)
			burst(root.Position + Vector3.new(0, 1, 0), tex("spark"), 36,
				READABILITY.SPARK_SIZE * 1.15, NumberRange.new(0.6, 1.0),
				NumberRange.new(13, 20), 170)
			burst(ground + Vector3.new(0, 0.5, 0), tex("glow"), 18, 0.8,
				NumberRange.new(0.8, 1.2), NumberRange.new(9, 14), 180)
			debrisCards(root.Position + Vector3.new(0, 1, 0), 10)
			lightFlash(root.Position + Vector3.new(0, 1, 0),
				READABILITY.LIGHT_BRIGHTNESS + 2, READABILITY.LIGHT_RANGE + 6, 0.45)
			if opts.onStrike then opts.onStrike("pulse") end
			task.delay(0.375, function() -- afterglow tick ring
				if alive(gen) then
					shockwave(ground, READABILITY.SHOCKWAVE_RADIUS * 1.25,
						PALETTE.deep, 0.75)
				end
			end)
		end)
	end

	-- 3) Time-warp rift ------------------------------------------------------
	local function playWarp(target: Vector3)
		local gen = generation
		sound("warp_charge")
		shockwave(target + Vector3.new(0, 0.25, 0), 7, PALETTE.deep, 0.5)
		burst(target + Vector3.new(0, 2.5, 0), tex("spark"), 18,
			READABILITY.SPARK_SIZE, NumberRange.new(0.4, 0.6),
			NumberRange.new(6, 9), 180) -- anticipation pull-in, 500 ms
		task.delay(0.5, function()
			if not alive(gen) then return end
			sound("warp")
			local centre = target + Vector3.new(0, 3.2, 0)
			flash(centre, READABILITY.FLASH_DIAMETER * 1.2)
			if opts.onStrike then opts.onStrike("warp") end
			-- Shape: vertical gear ring + clock dial inside, counter-rotating.
			local disc, face, hourHand, minuteHand = makeClock(READABILITY.WARP_DIAMETER)
			disc.CFrame = CFrame.lookAt(centre, centre + root.CFrame.LookVector)
			local gearHost = anchorAt(centre)
			local bb = Instance.new("BillboardGui")
			bb.Size = UDim2.fromScale(READABILITY.WARP_DIAMETER * 1.3,
				READABILITY.WARP_DIAMETER * 1.3)
			bb.Parent = gearHost
			local gearImg = Instance.new("ImageLabel")
			gearImg.BackgroundTransparency = 1
			gearImg.Size = UDim2.fromScale(1, 1)
			gearImg.Image = tex("gear")
			gearImg.ImageColor3 = PALETTE.deep
			gearImg.ImageTransparency = 0.25
			gearImg.Parent = bb
			local host = anchorAt(centre)
			local spiral = emitter(host, tex("spark"), READABILITY.SPARK_SIZE,
				NumberRange.new(0.7, 1.1), NumberRange.new(10, 15), 180)
			spiral.Shape = Enum.ParticleEmitterShape.Sphere
			spiral.Rate = 40 * quality
			spiral.Enabled = true
			burst(centre, tex("spark"), 32, READABILITY.SPARK_SIZE,
				NumberRange.new(0.6, 1.0), NumberRange.new(12, 18), 180)
			burst(centre, tex("glow"), 20, 0.8,
				NumberRange.new(0.9, 1.3), NumberRange.new(5, 8), 180)
			shockwave(target + Vector3.new(0, 0.3, 0), 9.5, PALETTE.rim, 0.55)
			debrisCards(centre, 12)
			lightFlash(centre, READABILITY.LIGHT_BRIGHTNESS + 2,
				READABILITY.LIGHT_RANGE + 6, 0.5)
			local started = os.clock()
			local conn: RBXScriptConnection
			conn = RunService.RenderStepped:Connect(function()
				local t = os.clock() - started
				if t > 1.25 or not alive(gen) then
					conn:Disconnect()
					return
				end
				minuteHand.Rotation = -t * 540 -- warp spin: 1.5 rev/s
				hourHand.Rotation = t * 120
				face.Rotation = t * 30
				gearImg.Rotation = -t * 45 -- gear counter-rotates the dial
			end)
			table.insert(connections, conn)
			task.delay(1.0, function()
				spiral.Enabled = false -- rates die before collapse burst
				tween(disc, 0.375, { Transparency = 1 })
				tween(gearImg, 0.375, { ImageTransparency = 1 })
				Debris:AddItem(disc, 0.45)
				Debris:AddItem(gearHost, 0.45)
				Debris:AddItem(host, 1.4)
				if alive(gen) then
					burst(centre, tex("spark"), 18, READABILITY.SPARK_SIZE,
						NumberRange.new(1.0, 1.6), NumberRange.new(2, 4), 180)
				end
			end)
		end)
	end

	-- 4) Rewind ghost trail --------------------------------------------------
	local function playRewind()
		local gen = generation
		if #snapshots < 5 then
			return -- not enough history; game should gate the ability too
		end
		sound("rewind")
		local history = table.clone(snapshots)
		local destination = history[1]
		-- Ghosts appear newest-first along the recorded path, gold
		-- silhouettes fading as the rewind passes them (750 ms total).
		local ghosts = math.min(#history, 15)
		for i = 0, ghosts - 1 do
			local cf = history[#history - i * 2]
			task.delay(i * 0.05, function()
				if not alive(gen) or not cf then return end
				local ghost = part(PALETTE.rim, 0.55)
				ghost.Size = Vector3.new(1.9, 4.6, 1.1) -- character silhouette
				ghost.CFrame = cf
				tween(ghost, 0.5, { Transparency = 1 })
				Debris:AddItem(ghost, 0.55)
				burst(cf.Position, tex("spark"), 2, READABILITY.SPARK_SIZE,
					NumberRange.new(0.4, 0.7), NumberRange.new(3, 6), 180)
			end)
		end
		task.delay(0.75, function()
			if not alive(gen) then return end
			flash(destination.Position + Vector3.new(0, 1, 0),
				READABILITY.FLASH_DIAMETER)
			shockwave(Vector3.new(destination.Position.X,
				destination.Position.Y - 2.6, destination.Position.Z),
				8, PALETTE.rim, 0.5)
			burst(destination.Position + Vector3.new(0, 1, 0), tex("spark"), 24,
				READABILITY.SPARK_SIZE, NumberRange.new(0.6, 1.0),
				NumberRange.new(9, 14), 180)
			lightFlash(destination.Position, READABILITY.LIGHT_BRIGHTNESS,
				READABILITY.LIGHT_RANGE, 0.4)
			if opts.onRewindTo then opts.onRewindTo(destination) end
			if opts.onStrike then opts.onStrike("rewind") end
		end)
	end

	-- 5) Slow-mo field -------------------------------------------------------
	local function playSlowMo(duration: number?, scale: number?): Handle
		local gen = generation
		local life = duration or 2.5
		local timeScale = math.clamp(scale or 0.35, 0.1, 0.9)
		sound("slowmo_in")
		if opts.onTimeScale then opts.onTimeScale(timeScale) end
		-- Desaturated gold grade while the field holds (client-local).
		local grade = Instance.new("ColorCorrectionEffect")
		grade.Saturation = -0.35
		grade.TintColor = Color3.fromRGB(255, 240, 210)
		grade.Parent = Lighting
		local ground = Vector3.new(root.Position.X, root.Position.Y - 2.6,
			root.Position.Z)
		shockwave(ground, READABILITY.SLOWMO_RING_RADIUS, PALETTE.accent, 0.75)
		local host = anchorAt(root.Position + Vector3.new(0, 2, 0))
		local drift = emitter(host, tex("spark"), READABILITY.SPARK_SIZE,
			NumberRange.new(1.4, 1.8), NumberRange.new(1.2, 2.4), 180)
		drift.Acceleration = Vector3.new(0, -0.6, 0) -- sparks hang in the field
		drift.Drag = 2.2
		drift.Shape = Enum.ParticleEmitterShape.Sphere
		drift.Rate = 18 * quality
		drift.Enabled = true
		burst(root.Position + Vector3.new(0, 2, 0), tex("glow"), 12, 0.7,
			NumberRange.new(1.2, 1.8), NumberRange.new(2, 4), 180)
		lightFlash(root.Position + Vector3.new(0, 2, 0), 6, 22, 0.6)
		-- Tick rings at stretched intervals: 500 ms / scale apart, the
		-- audible-visual proof time is dilated.
		local stopped = false
		local function tickLoop()
			while not stopped and alive(gen) do
				task.wait(0.5 / timeScale)
				if stopped or not alive(gen) then break end
				sound("tick_slow")
				shockwave(Vector3.new(root.Position.X, root.Position.Y - 2.6,
					root.Position.Z), READABILITY.SLOWMO_RING_RADIUS,
					PALETTE.deep, 0.9)
				host.Position = root.Position + Vector3.new(0, 2, 0)
			end
		end
		task.spawn(tickLoop)
		local function stop()
			if stopped then return end
			stopped = true
			sound("slowmo_out")
			if opts.onTimeScale then opts.onTimeScale(1) end -- always restore
			drift.Enabled = false
			tween(grade, 0.3, { Saturation = 0 })
			Debris:AddItem(grade, 0.35)
			Debris:AddItem(host, 2.0)
			flash(root.Position + Vector3.new(0, 1, 0),
				READABILITY.FLASH_DIAMETER * 0.8)
			burst(root.Position + Vector3.new(0, 1, 0), tex("spark"), 20,
				READABILITY.SPARK_SIZE, NumberRange.new(0.5, 0.9),
				NumberRange.new(10, 15), 180) -- time snaps back
		end
		task.delay(life, function()
			if alive(gen) then stop() end
		end)
		return { stop = stop }
	end

	local function destroy()
		generation += 1
		for _, conn in connections do
			conn:Disconnect()
		end
		table.clear(connections)
		folder:Destroy()
	end

	local _audit = { IDENTITY = IDENTITY, BUDGET = BUDGET }
	local _ = _audit

	return {
		playClockSummon = playClockSummon,
		playPulse = playPulse,
		playWarp = playWarp,
		playRewind = playRewind,
		playSlowMo = playSlowMo,
		destroy = destroy,
	}
end

return TimeSpellsKit
