--!strict
--[[
	CharacterKitExample — complete original character move-set kit:
	"Rin, the Tideglass Duelist". One identity system driving every slot:
	M1 4-hit chain, 4 skills, ultimate, awakening transformation.
	See skills/character-move-set-kits for the design method + audits.

	IDENTITY (derive every move from this, never invent per move):
		motif          crescent moon + tide
		shape language crescents + rings ONLY (banned: spikes/shards)
		palette        white-hot core / cyan rim / deep-teal accent / black
		motion verb    sweeps and orbits (radial explosion = ultimate only)
		trail          fading crescent afterimage + rising motes
		awakening      cyan -> silver-violet, mirrored second crescent,
		               aura column, upgraded finisher + skill variants

	Combat code owns input/cooldowns/damage; the server validates moves
	and awakening state; clients render this kit locally from
	(moveId, origin, direction, awakened). Hooks fire on the strike frame
	so damage/sound/hit-stop share one code path.

	Usage:
		local kit = CharacterKitExample.new(character, {
			quality = 0.55, -- Mobile tier scalar
			onStrike = function(moveId) end,   -- "m1_1".."m1_4","skill1"..,"ultimate"
			onSound = function(cue) end,       -- named cue -> your asset ids
			onHitStop = function(seconds) end, -- wire to ImpactFrame.hitStop
		})
		kit.playM1(1) kit.playSkill(2) kit.playUltimate()
		kit.setAwakened(true) kit.destroy()
]]

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

-- READABILITY FLOORS (v1.6.0) — vs ~5-stud character, 40-stud gate
-- (60 studs for ultimate). See vfx-readability-quality-gate.
local READABILITY = {
	ARC_RADIUS = 4.6, -- arc diameter 9.2 studs
	ARC_BODY_THICK = 2.1,
	ARC_CORE_THICK = 0.75,
	ARC_LIFE = 0.34,
	FLASH_DIAMETER = 6.5,
	GROUND_RING_RADIUS = 7,
	GROUND_DISC_DIAMETER = 10,
	ORB_DIAMETER = 2.4,
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 26,
	AURA_COLUMN_HEIGHT = 14, -- awakened; base has no column (silhouette delta)
	AURA_RING_DIAMETER = 10,
	ULTIMATE_RING_RADIUS = 14,
	BURST_COUNT = 40,
	BURST_SIZE = 1.35,
	DEBRIS_COUNT = 22,
	DEBRIS_SIZE = 0.55,
	MOTE_COUNT = 18,
	MOTE_SIZE = 0.65,
	-- Canonical five-act ultimate timing (ms in protocol; seconds here).
	-- Silence 600 -> declaration 500 -> expansion 600 -> dominion >=2000
	-- -> collapse (flash + 120 ms hit-stop) -> afterglow 1500.
	ULT_SILENCE = 0.6,
	ULT_DECLARE = 0.5,
	ULT_EXPAND = 0.6,
	ULT_DOMINION = 2.2,
	ULT_FLASH_DIAMETER = 14,
	ULT_HIT_STOP = 0.12,
}

-- BUDGET LEDGER (v1.9.0, quality 1, peak live — see
-- roblox-vfx-performance): M1 hit burst 40 + debris 22 + motes 18 = 80
-- (staggered 20/60/120 ms, all alive together at +120 ms); skill
-- <=120; ultimate collapse 80 + 30 + 36 = 146, + awakening aura 54 =
-- 200 peak concurrent (cap 220); aura persistent (36+24) x 0.93 s =
-- ~54 (cap 70). Mobile quality 0.55: M1 ~44, ult+aura ~110.
local BUDGET = {
	M1_PEAK = 80,
	SKILL_CAP = 120,
	ULTIMATE_PEAK = 146,
	AURA_LIVE = 54,
	PEAK_CONCURRENT = 200,
	PEAK_CAP = 220,
}

local IDENTITY = {
	name = "Rin, the Tideglass Duelist",
	motif = "crescent moon + tide",
	allowedShapes = { "crescent", "ring" },
	bannedShape = "spike/shard",
	motionVerb = "sweep and orbit",
	-- Identity fingerprint (v1.8.0): the repeatable micro-beats a
	-- spectator learns. Signature glyph = crescent_pair emblem flashed
	-- 180 ms on every strike; tempo = M1 gaps shorten 420/380/340 ms
	-- into the finisher; negative space = dark disc centre inside
	-- every ring (the eye of the tide), never filled with glow.
	signatureGlyph = "crescent_pair",
	signatureGlyphLife = 0.18,
	tempo = "accelerating: 420/380/340 ms M1 gaps, finisher held",
	negativeSpace = "dark disc centre inside every ring",
	distinction = "M1 diagonal crescent / S1 horizontal streak / S2 ground ring / S3 arcing orb / S4 vertical mirrored pair / ult orbiting crescents + eclipse ring",
	base = {
		rim = Color3.fromRGB(90, 220, 255),
		accent = Color3.fromRGB(10, 60, 90),
	},
	awakened = {
		rim = Color3.fromRGB(190, 170, 255), -- silver-violet
		accent = Color3.fromRGB(45, 30, 90),
	},
	core = Color3.new(1, 1, 1), -- white-hot core never shifts
	silhouette = Color3.fromRGB(8, 10, 16), -- black layer for daylight
}

-- M1 chain as data: the finisher is a different row, not "hit 3 louder".
local M1 = {
	{ roll = -35, scale = 1.0, hitStop = 0.04, ghosts = 2, cue = "rin_swing_1" },
	{ roll = 40, scale = 1.05, hitStop = 0.05, ghosts = 3, cue = "rin_swing_2" },
	{ roll = -80, scale = 1.15, hitStop = 0.06, ghosts = 3, cue = "rin_swing_3" },
	{ roll = 0, scale = 1.45, hitStop = 0.09, ghosts = 5, cue = "rin_finisher" },
}

local SKILL_CUES = { "rin_crescent_step", "rin_tide_ring", "rin_moonfall", "rin_riposte" }

export type Options = {
	quality: number?,
	reduceFlash: boolean?,
	onStrike: ((string) -> ())?,
	onSound: ((string) -> ())?,
	onHitStop: ((number) -> ())?,
	onAct: ((string) -> ())?, -- ultimate acts: silence/declare/expand/dominion/collapse
}
export type Kit = {
	playM1: (number) -> (),
	playSkill: (number) -> (),
	playUltimate: () -> (),
	setAwakened: (boolean) -> (),
	isAwakened: () -> boolean,
	destroy: () -> (),
}

local CharacterKitExample = {}
CharacterKitExample.IDENTITY = IDENTITY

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

local function fadeOut(p: Part, life: number, grow: number?)
	local goal: { [string]: any } = { Transparency = 1 }
	if grow then
		goal.Size = p.Size * grow
	end
	TweenService:Create(p, TweenInfo.new(life, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal):Play()
	Debris:AddItem(p, life + 0.05)
end

function CharacterKitExample.new(character: Model, options: Options?): Kit
	local opts: Options = options or {}
	local quality = math.clamp(opts.quality or 1, 0.15, 1)
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local humanoid = character:WaitForChild("Humanoid") :: Humanoid

	local folder = Instance.new("Folder")
	folder.Name = "RinKitVFX"
	folder.Parent = Workspace

	local awakened = false
	local auraGeneration = 0 -- invalidates stale follow loops on re-awaken
	local diedConnection: RBXScriptConnection? = nil
	local destroyed = false
	local auraParts: { Instance } = {}

	local function palette()
		return if awakened then IDENTITY.awakened else IDENTITY.base
	end
	local function strike(moveId: string, cue: string, hitStop: number?)
		if opts.onStrike then
			opts.onStrike(moveId)
		end
		if opts.onSound then
			opts.onSound(cue)
		end
		if hitStop and opts.onHitStop then
			opts.onHitStop(hitStop)
		end
	end

	-- Crescent arc: tapered Neon segments along an annular sweep.
	-- Black silhouette copy sits slightly behind for daylight readability.
	local function crescentArc(cframe: CFrame, scale: number, mirrored: boolean)
		local pal = palette()
		local segments = math.max(12, math.floor(18 * quality)) -- shape segments never cut below 12
		local radius = READABILITY.ARC_RADIUS * scale
		local sweep = math.rad(150)
		for layer = 1, 3 do -- 1 silhouette, 2 rim body, 3 white core
			local color = if layer == 1 then IDENTITY.silhouette elseif layer == 2 then pal.rim else IDENTITY.core
			local thick = if layer == 3
				then READABILITY.ARC_CORE_THICK
				elseif layer == 1 then READABILITY.ARC_BODY_THICK * 1.25 -- silhouette 1.25x
				else READABILITY.ARC_BODY_THICK
			local back = if layer == 1 then 0.35 else 0
			for i = 1, segments do
				local t = i / segments
				local ang = -sweep / 2 + sweep * t
				local taper = math.sin(math.pi * t) ^ 0.8
				local seg = part(folder, color, if layer == 1 then 0.25 else 0.1)
				seg.Size = Vector3.new(thick * scale * (0.35 + 0.65 * taper), radius * sweep / segments * 1.15, 0.18)
				local localPos = Vector3.new(math.cos(ang) * radius, math.sin(ang) * radius, back)
				if mirrored then
					localPos = Vector3.new(-localPos.X, localPos.Y, back)
				end
				seg.CFrame = cframe * CFrame.new(localPos) * CFrame.Angles(0, 0, ang + math.pi / 2)
				fadeOut(seg, READABILITY.ARC_LIFE, 1.12)
			end
		end
	end

	local function flash(position: Vector3, diameter: number, color: Color3)
		if opts.reduceFlash then
			diameter *= 0.6
		end
		local p = part(folder, color, 0.15)
		p.Shape = Enum.PartType.Ball
		p.Size = Vector3.one * diameter
		p.Position = position
		fadeOut(p, 0.22, 1.5)
	end

	local function lightPulse(position: Vector3, brightness: number, range: number, life: number)
		local anchor = part(folder, palette().rim, 1)
		anchor.Size = Vector3.one * 0.2
		anchor.Position = position
		local light = Instance.new("PointLight")
		light.Color = palette().rim
		light.Brightness = brightness
		light.Range = range
		light.Shadows = false
		light.Parent = anchor
		TweenService:Create(light, TweenInfo.new(life), { Brightness = 0 }):Play()
		Debris:AddItem(anchor, life + 0.05)
	end

	local function burst(position: Vector3, count: number, speed: number)
		local anchor = part(folder, palette().rim, 1)
		anchor.Size = Vector3.one * 0.2
		anchor.Position = position
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxassetid://0" -- upload examples/textures/ember.png
		emitter.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, IDENTITY.core),
			ColorSequenceKeypoint.new(0.35, palette().rim),
			ColorSequenceKeypoint.new(1, palette().accent),
		})
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, READABILITY.BURST_SIZE),
			NumberSequenceKeypoint.new(1, 0.15),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Speed = NumberRange.new(speed * 0.6, speed)
		emitter.Lifetime = NumberRange.new(0.35, 0.7)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Parent = anchor
		emitter:Emit(math.max(6, math.floor(count * quality)))
		Debris:AddItem(anchor, 1.2)
	end

	-- Gravity debris (something must fall) + afterglow motes (something
	-- must linger): separate layers, staggered +60/+120 ms by callers.
	local function debris(position: Vector3, count: number)
		local anchor = part(folder, palette().accent, 1)
		anchor.Size = Vector3.one * 0.2
		anchor.Position = position
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxassetid://0" -- upload examples/textures/ember.png
		emitter.Color = ColorSequence.new(palette().rim, palette().accent)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, READABILITY.DEBRIS_SIZE),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Speed = NumberRange.new(9, 18)
		emitter.Lifetime = NumberRange.new(0.6, 1.2)
		emitter.Acceleration = Vector3.new(0, -32, 0)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.LightEmission = 0.7
		emitter.LightInfluence = 0
		emitter.Parent = anchor
		emitter:Emit(math.max(6, math.floor(count * quality)))
		Debris:AddItem(anchor, 1.6)
	end

	local function motes(position: Vector3, count: number)
		local anchor = part(folder, palette().rim, 1)
		anchor.Size = Vector3.one * 0.2
		anchor.Position = position
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxassetid://0" -- upload examples/textures/soft_circle.png
		emitter.Color = ColorSequence.new(IDENTITY.core, palette().rim)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(0.4, READABILITY.MOTE_SIZE),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.7, 0.35),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Speed = NumberRange.new(1.2, 2.6)
		emitter.Lifetime = NumberRange.new(1.1, 2.0)
		emitter.Acceleration = Vector3.new(0, 1.5, 0) -- buoyancy: tide rises
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Parent = anchor
		emitter:Emit(math.max(6, math.floor(count * quality)))
		Debris:AddItem(anchor, 2.4)
	end

	-- Signature micro-beat: crescent_pair emblem, 180 ms, every strike.
	-- This is the learned fingerprint; size 3 studs reads as a blink of
	-- identity at 40 studs without competing with the main shape.
	local function signatureGlyph(position: Vector3)
		local anchor = part(folder, palette().rim, 1)
		anchor.Size = Vector3.one * 0.2
		anchor.Position = position
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(3, 3)
		gui.AlwaysOnTop = false
		gui.Parent = anchor
		local img = Instance.new("ImageLabel")
		img.Size = UDim2.fromScale(1, 1)
		img.BackgroundTransparency = 1
		img.Image = "rbxassetid://0" -- upload examples/textures/crescent_pair.png
		img.ImageColor3 = palette().rim
		img.Parent = gui
		TweenService:Create(img, TweenInfo.new(IDENTITY.signatureGlyphLife), {
			ImageTransparency = 1,
		}):Play()
		Debris:AddItem(anchor, IDENTITY.signatureGlyphLife + 0.05)
	end

	-- Ground ring + disc, raycast to floor. The ring is SEGMENTED and
	-- hollow (28 tangent boxes, 0.45 thick): a solid cylinder reads as a
	-- filled disc and kills the negative-space centre. Disc is deep
	-- accent at 0.55 transparency so the ring body stays the bright read.
	local function groundRing(position: Vector3, radius: number, life: number)
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { character, folder }
		local hit = Workspace:Raycast(position + Vector3.new(0, 6, 0), Vector3.new(0, -40, 0), params)
		if not hit then
			return -- airborne: no ring floating in mid-air (stated tier rule)
		end
		local groundY = hit.Position.Y
		local pal = palette()
		local disc = part(folder, pal.accent, 0.55)
		disc.Shape = Enum.PartType.Cylinder
		disc.Size = Vector3.new(0.12, radius * 2 * 0.72, radius * 2 * 0.72)
		disc.CFrame = CFrame.new(position.X, groundY + 0.06, position.Z) * CFrame.Angles(0, 0, math.pi / 2)
		fadeOut(disc, life, 1.15)
		local segments = 28
		for i = 1, segments do
			local a = (i / segments) * math.pi * 2
			local seg = part(folder, pal.rim, 0.1)
			seg.Size = Vector3.new(0.45, 0.18, (2 * math.pi * radius / segments) * 1.12)
			seg.CFrame = CFrame.new(position.X + math.cos(a) * radius, groundY + 0.1, position.Z + math.sin(a) * radius)
				* CFrame.Angles(0, -a, 0)
			fadeOut(seg, life, 1.18)
		end
		-- White core ring inside the rim ring (core/rim/silhouette stack).
		local coreSegs = 20
		for i = 1, coreSegs do
			local a = (i / coreSegs) * math.pi * 2
			local seg = part(folder, IDENTITY.core, 0.15)
			seg.Size = Vector3.new(0.22, 0.2, (2 * math.pi * radius * 0.82 / coreSegs) * 1.12)
			seg.CFrame = CFrame.new(position.X + math.cos(a) * radius * 0.82, groundY + 0.12, position.Z + math.sin(a) * radius * 0.82)
				* CFrame.Angles(0, -a, 0)
			fadeOut(seg, life * 0.8, 1.15)
		end
	end

	local function frontCFrame(rollDeg: number): CFrame
		local cf = root.CFrame
		return CFrame.new(cf.Position + cf.LookVector * 2.2 + Vector3.new(0, 0.4, 0))
			* (cf - cf.Position)
			* CFrame.Angles(0, 0, math.rad(rollDeg))
	end

	-- ------------------------------------------------------------ M1 chain
	local function playM1(index: number)
		if destroyed then
			return
		end
		local row = M1[math.clamp(index, 1, 4)]
		local scale = row.scale * (if awakened and index == 4 then 1.25 else 1)
		local cf = frontCFrame(row.roll)
		crescentArc(cf, scale, false)
		if awakened then -- mirrored second crescent = awakening shape delta
			crescentArc(cf, scale * 0.82, true)
		end
		-- Flash never below the 6.5 floor (v1.7 scaled it to 4.55: defect).
		flash(cf.Position, math.max(READABILITY.FLASH_DIAMETER, READABILITY.FLASH_DIAMETER * scale), IDENTITY.core)
		signatureGlyph(cf.Position + Vector3.new(0, 1.2, 0))
		task.delay(0.02, function()
			if not destroyed then burst(cf.Position, READABILITY.BURST_COUNT, 26) end
		end)
		task.delay(0.06, function()
			if not destroyed then debris(cf.Position, READABILITY.DEBRIS_COUNT) end
		end)
		task.delay(0.12, function()
			if not destroyed then motes(cf.Position, READABILITY.MOTE_COUNT) end
		end)
		lightPulse(cf.Position, READABILITY.LIGHT_BRIGHTNESS, READABILITY.LIGHT_RANGE, 0.38)
		if index == 4 then -- finisher: ground layer + crack disc read
			groundRing(root.Position, READABILITY.GROUND_RING_RADIUS * 1.28, 0.63)
		end
		strike("m1_" .. index, row.cue, row.hitStop)
	end

	-- ------------------------------------------------------------ Skills
	local function skill1CrescentStep() -- mobility: streak + afterimage crescents
		local cf = root.CFrame
		for i = 1, 3 do
			task.delay(i * 0.05, function()
				if not destroyed then
					crescentArc(frontCFrame(-20 + i * 20), 0.8, i % 2 == 0)
				end
			end)
		end
		-- Horizontal streak (distinction: S1 is the only horizontal read)
		local streak = part(folder, palette().rim, 0.2)
		streak.Size = Vector3.new(1.6, 1.6, 12)
		streak.CFrame = root.CFrame * CFrame.new(0, 0.4, -4)
		fadeOut(streak, 0.3, 1.05)
		burst(root.Position, 24, 16)
		motes(root.Position, READABILITY.MOTE_COUNT)
		groundRing(root.Position, 5, 0.45)
		signatureGlyph(root.Position + Vector3.new(0, 2, 0))
		strike("skill1", SKILL_CUES[1], nil)
	end

	local function skill2TideRing() -- AoE: telegraph ring BEFORE strike hook
		local pos = root.Position + root.CFrame.LookVector * 7
		groundRing(pos, READABILITY.GROUND_RING_RADIUS, 0.45) -- telegraph
		if opts.onSound then
			opts.onSound("rin_tide_ring_charge")
		end
		task.delay(0.45, function()
			if destroyed then
				return
			end
			groundRing(pos, READABILITY.GROUND_RING_RADIUS * 1.2, 0.6)
			if awakened then -- variant: second counter ring
				groundRing(pos, READABILITY.GROUND_RING_RADIUS * 0.6, 0.6)
			end
			flash(pos + Vector3.new(0, 2, 0), READABILITY.FLASH_DIAMETER, IDENTITY.core)
			burst(pos + Vector3.new(0, 1.5, 0), 60, 34)
			debris(pos + Vector3.new(0, 1, 0), 30)
			motes(pos + Vector3.new(0, 1.5, 0), READABILITY.MOTE_COUNT)
			signatureGlyph(pos + Vector3.new(0, 3, 0))
			lightPulse(pos, READABILITY.LIGHT_BRIGHTNESS, READABILITY.LIGHT_RANGE, 0.4)
			strike("skill2", SKILL_CUES[2], 0.06)
		end)
	end

	local function skill3Moonfall() -- projectile: charge orb -> crescent orb -> impact
		local handPos = root.Position + root.CFrame.LookVector * 2 + Vector3.new(0, 1.6, 0)
		local orb = part(folder, palette().rim, 0.1)
		orb.Shape = Enum.PartType.Ball
		local orbCore = part(folder, IDENTITY.core, 0)
		orbCore.Shape = Enum.PartType.Ball
		orbCore.Size = Vector3.one * 0.3
		orbCore.Position = handPos
		local orbTrail = Instance.new("ParticleEmitter")
		orbTrail.Texture = "rbxassetid://0" -- upload examples/textures/crescent.png
		orbTrail.Color = ColorSequence.new(IDENTITY.core, palette().rim)
		orbTrail.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1.4),
			NumberSequenceKeypoint.new(1, 0.3),
		})
		orbTrail.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 1),
		})
		orbTrail.Speed = NumberRange.new(0.5, 1.5)
		orbTrail.Lifetime = NumberRange.new(0.3, 0.45)
		orbTrail.Rate = math.floor(40 * quality) -- scaled: was unscaled in v1.8
		orbTrail.LightEmission = 1
		orbTrail.LightInfluence = 0
		orbTrail.Parent = orb
		orb.Size = Vector3.one * 0.6
		orb.Position = handPos
		TweenService:Create(orb, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.one * READABILITY.ORB_DIAMETER,
		}):Play()
		TweenService:Create(orbCore, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
			Size = Vector3.one * (READABILITY.ORB_DIAMETER * 0.5),
		}):Play()
		if opts.onSound then
			opts.onSound("rin_moonfall_charge")
		end
		task.delay(0.32, function() -- charge >= 0.25 s telegraph
			if destroyed then
				orb:Destroy()
				orbCore:Destroy()
				return
			end
			local target = root.Position + root.CFrame.LookVector * 34 + Vector3.new(0, 1.5, 0)
			TweenService:Create(orb, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = target,
			}):Play()
			TweenService:Create(orbCore, TweenInfo.new(0.42, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
				Position = target,
			}):Play()
			task.delay(0.42, function()
				if destroyed then
					return
				end
				flash(target, READABILITY.FLASH_DIAMETER, IDENTITY.core)
				burst(target, 56, 38)
				debris(target, 26)
				motes(target, READABILITY.MOTE_COUNT)
				signatureGlyph(target + Vector3.new(0, 2.4, 0))
				groundRing(target, READABILITY.GROUND_RING_RADIUS, 0.55)
				lightPulse(target, READABILITY.LIGHT_BRIGHTNESS, READABILITY.LIGHT_RANGE, 0.4)
				orb:Destroy()
				orbCore:Destroy()
				strike("skill3", SKILL_CUES[3], 0.06)
			end)
		end)
	end

	local function skill4Riposte() -- counter: unique vertical crescent shell
		local cf = CFrame.new(root.Position + Vector3.new(0, 0.4, 0)) * (root.CFrame - root.CFrame.Position)
		crescentArc(cf, 1.1, false)
		crescentArc(cf, 1.1, true) -- mirrored pair = "guard" read, unlike M1
		flash(root.Position + Vector3.new(0, 1, 0), READABILITY.FLASH_DIAMETER, palette().rim)
		burst(root.Position + Vector3.new(0, 1, 0), 36, 24)
		motes(root.Position, READABILITY.MOTE_COUNT)
		groundRing(root.Position, 5.5, 0.5)
		lightPulse(root.Position, READABILITY.LIGHT_BRIGHTNESS, READABILITY.LIGHT_RANGE, 0.38)
		signatureGlyph(root.Position + Vector3.new(0, 3.4, 0))
		strike("skill4", SKILL_CUES[4], 0.05)
	end

	local skills = { skill1CrescentStep, skill2TideRing, skill3Moonfall, skill4Riposte }
	local function playSkill(index: number)
		if not destroyed and skills[index] then
			skills[index]()
		end
	end

	-- ------------------------------------------------------------ Ultimate
	-- Canonical five-act scene (v1.8.0, protocol ms): silence 600
	-- (inward convergence, fight stops breathing) -> declaration 500
	-- (eclipse ring ignites, glyph held) -> expansion 600 (orbiting
	-- crescents past character scale) -> dominion 2200 (breathing ring
	-- pulses, motes own the space) -> collapse (flash Ø14, hit-stop
	-- 120 ms, second shockwave) -> afterglow 1500. Server locks the
	-- caster for silence+declaration and decides interruptibility;
	-- clients render acts from onAct. Climax = collapse, not declaration.
	local function playUltimate()
		if destroyed then
			return
		end
		local pos = root.Position
		local function act(name: string)
			if opts.onAct then
				opts.onAct(name)
			end
		end
		-- ACT 0 silence: particles converge INWARD (negative speed).
		act("silence")
		if opts.onSound then
			opts.onSound("rin_eclipse_tide_silence")
		end
		local convergeAnchor = part(folder, palette().rim, 1)
		convergeAnchor.Size = Vector3.new(20, 8, 20)
		convergeAnchor.Position = pos + Vector3.new(0, 3, 0)
		local converge = Instance.new("ParticleEmitter")
		converge.Texture = "rbxassetid://0" -- upload examples/textures/soft_circle.png
		converge.Color = ColorSequence.new(palette().rim, IDENTITY.core)
		converge.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.7),
			NumberSequenceKeypoint.new(1, 0.25),
		})
		converge.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(1, 0.6),
		})
		converge.Shape = Enum.ParticleEmitterShape.Box
		converge.Speed = NumberRange.new(-16, -10)
		converge.Lifetime = NumberRange.new(0.35, 0.5)
		converge.Rate = 72 * quality
		converge.LightEmission = 1
		converge.LightInfluence = 0
		converge.Parent = convergeAnchor
		Debris:AddItem(convergeAnchor, READABILITY.ULT_SILENCE + 0.5)
		local tDeclare = READABILITY.ULT_SILENCE
		local tExpand = tDeclare + READABILITY.ULT_DECLARE
		local tDominion = tExpand + READABILITY.ULT_EXPAND
		local tCollapse = tDominion + READABILITY.ULT_DOMINION
		task.delay(tDeclare, function() -- ACT 1 declaration
			if destroyed then return end
			act("declare")
			converge.Enabled = false
			groundRing(pos, READABILITY.ULTIMATE_RING_RADIUS, READABILITY.ULT_DECLARE + READABILITY.ULT_EXPAND)
			signatureGlyph(pos + Vector3.new(0, 6, 0))
			lightPulse(pos, 5, 36, 0.8)
			if opts.onSound then opts.onSound("rin_eclipse_tide_declare") end
		end)
		task.delay(tExpand, function() -- ACT 2 expansion: orbiting crescents
			if destroyed then return end
			act("expand")
			for i = 1, 4 do
				task.delay((i - 1) * 0.14, function()
					if destroyed then return end
					local ang = i * math.pi / 2
					local cf = CFrame.new(pos + Vector3.new(math.cos(ang) * 9, 3.5, math.sin(ang) * 9))
						* CFrame.Angles(0, -ang, math.rad(30))
					crescentArc(cf, 1.7, i % 2 == 0)
					burst(cf.Position, 36, 30)
				end)
			end
		end)
		task.delay(tDominion, function() -- ACT 3 dominion: breathing hold
			if destroyed then return end
			act("dominion")
			groundRing(pos, READABILITY.ULTIMATE_RING_RADIUS, READABILITY.ULT_DOMINION)
			motes(pos + Vector3.new(0, 2, 0), 36)
			for pulse = 1, 2 do
				task.delay(pulse * 0.9, function()
					if not destroyed then
						groundRing(pos, READABILITY.ULTIMATE_RING_RADIUS * (0.7 + pulse * 0.15), 0.7)
					end
				end)
			end
		end)
		task.delay(tCollapse, function() -- ACT 4 collapse = climax frame
			if destroyed then return end
			act("collapse")
			flash(pos + Vector3.new(0, 3, 0), READABILITY.ULT_FLASH_DIAMETER, IDENTITY.core)
			groundRing(pos, READABILITY.ULTIMATE_RING_RADIUS * 1.15, 0.8) -- second shockwave
			burst(pos + Vector3.new(0, 2, 0), 80, 42)
			debris(pos + Vector3.new(0, 1, 0), 30)
			task.delay(0.12, function()
				if not destroyed then motes(pos + Vector3.new(0, 2, 0), 36) end -- afterglow 1.5 s+
			end)
			lightPulse(pos, READABILITY.LIGHT_BRIGHTNESS, 32, 0.4)
			signatureGlyph(pos + Vector3.new(0, 6, 0))
			strike("ultimate", "rin_eclipse_tide_collapse", READABILITY.ULT_HIT_STOP)
		end)
	end

	-- ------------------------------------------------------------ Awakening
	local function clearAura()
		for _, inst in auraParts do
			inst:Destroy()
		end
		table.clear(auraParts)
	end

	local function buildAura()
		clearAura()
		local pal = IDENTITY.awakened
		local column = part(folder, pal.rim, 0.78) -- domain_wall.png decal in production
		column.Shape = Enum.PartType.Cylinder
		column.Size = Vector3.new(READABILITY.AURA_COLUMN_HEIGHT, 5.2, 5.2)
		column.CFrame = CFrame.new(root.Position + Vector3.new(0, READABILITY.AURA_COLUMN_HEIGHT / 2 - 2.5, 0))
			* CFrame.Angles(0, 0, math.pi / 2)
		table.insert(auraParts, column)
		local emitterAnchor = part(folder, pal.rim, 1)
		emitterAnchor.Size = Vector3.one * 0.2
		emitterAnchor.Position = root.Position
		-- Core column (white centre) + rim streaks: two roles, two emitters.
		-- Rates 36/24 at lifetime ~0.9 s = ~54 live persistent (kit budget).
		local emitter = Instance.new("ParticleEmitter")
		emitter.Texture = "rbxassetid://0" -- upload examples/textures/aura_column.png
		emitter.Color = ColorSequence.new(IDENTITY.core, pal.rim)
		emitter.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 2.0),
			NumberSequenceKeypoint.new(0.6, 1.6),
			NumberSequenceKeypoint.new(1, 0.5),
		})
		emitter.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.25),
			NumberSequenceKeypoint.new(1, 1),
		})
		emitter.Speed = NumberRange.new(5, 9)
		emitter.Lifetime = NumberRange.new(0.7, 1.15)
		emitter.Acceleration = Vector3.new(0, 7, 0)
		emitter.Rate = math.floor(36 * quality)
		emitter.LightEmission = 1
		emitter.LightInfluence = 0
		emitter.Parent = emitterAnchor
		local streaks = Instance.new("ParticleEmitter")
		streaks.Texture = "rbxassetid://0" -- upload examples/textures/spark.png
		streaks.Color = ColorSequence.new(pal.rim, pal.accent)
		streaks.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.6),
			NumberSequenceKeypoint.new(1, 0.2),
		})
		streaks.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.2),
			NumberSequenceKeypoint.new(1, 1),
		})
		streaks.Speed = NumberRange.new(11, 18)
		streaks.Lifetime = NumberRange.new(0.7, 1.15)
		streaks.Rate = math.floor(24 * quality)
		streaks.LightEmission = 1
		streaks.LightInfluence = 0
		streaks.Parent = emitterAnchor
		local highlight = Instance.new("Highlight")
		highlight.FillColor = pal.rim
		highlight.FillTransparency = 0.6
		highlight.OutlineColor = IDENTITY.core
		highlight.OutlineTransparency = 0.25
		highlight.Parent = character
		table.insert(auraParts, highlight)
		table.insert(auraParts, emitterAnchor)
		local lightAnchor = part(folder, pal.rim, 1)
		lightAnchor.Size = Vector3.one * 0.2
		lightAnchor.Position = root.Position + Vector3.new(0, 2, 0)
		local light = Instance.new("PointLight") -- the 1 persistent light slot
		light.Color = pal.rim
		light.Brightness = 3.6
		light.Range = 18
		light.Shadows = false
		light.Parent = lightAnchor
		table.insert(auraParts, lightAnchor)
		-- Follow the character while awakened (client-local, no replication).
		-- Generation token: rapid off->on must not leave two loops running.
		auraGeneration += 1
		local generation = auraGeneration
		task.spawn(function()
			while awakened and not destroyed and generation == auraGeneration do
				column.CFrame = CFrame.new(
					root.Position + Vector3.new(0, READABILITY.AURA_COLUMN_HEIGHT / 2 - 2.5, 0)
				) * CFrame.Angles(0, 0, math.pi / 2)
				emitterAnchor.Position = root.Position
				lightAnchor.Position = root.Position + Vector3.new(0, 2, 0)
				task.wait()
			end
		end)
	end

	local function setAwakened(state: boolean)
		if destroyed or state == awakened then
			return
		end
		awakened = state
		if state then
			flash(root.Position + Vector3.new(0, 3, 0), 11, IDENTITY.core)
			groundRing(root.Position, READABILITY.AURA_RING_DIAMETER / 2, 0.9)
			burst(root.Position + Vector3.new(0, 2, 0), 64, 36)
			lightPulse(root.Position, READABILITY.LIGHT_BRIGHTNESS, READABILITY.LIGHT_RANGE, 0.5)
			buildAura()
			strike("awakening", "rin_awaken", 0.07)
		else -- designed collapse: downward burst, palette returns, no hard cut
			clearAura()
			burst(root.Position + Vector3.new(0, 1, 0), 36, 14)
			groundRing(root.Position, READABILITY.GROUND_RING_RADIUS * 0.8, 0.7)
			if opts.onSound then
				opts.onSound("rin_awakening_end")
			end
		end
	end

	local function destroy()
		if destroyed then
			return
		end
		destroyed = true
		if diedConnection then
			diedConnection:Disconnect()
		end
		awakened = false
		clearAura()
		folder:Destroy()
	end

	diedConnection = humanoid.Died:Connect(destroy)

	return {
		playM1 = playM1,
		playSkill = playSkill,
		playUltimate = playUltimate,
		setAwakened = setAwakened,
		isAwakened = function()
			return awakened
		end,
		destroy = destroy,
	}
end

return CharacterKitExample
