--!strict
--[[
	SlashEffect — full anime slash, layered (client-side ModuleScript).
	v1.4.0 readability pass: v1.3.0 tested in Studio read tiny/dark/
	distant in a wide dark scene (arc was 4.6 studs wide — smaller than
	the ~5-stud character). Every size/brightness below now comes from
	the READABILITY constants: arc 9.2 studs wide (~1.85x character
	height), white-hot core + saturated rim, Brightness-8 light pulse,
	ground impact ring + disc, particles sized to read at 30-60 studs.
	See skills/vfx-readability-quality-gate for the floors and the
	screenshot test. Built/locally checked only — Studio test judges.

	The 8-layer recipe from skills/anime-vfx-composition:
	anticipation glow -> core flash -> tapered segment arc (+ white core
	arc + red/cyan chromatic ghosts) -> particle burst -> shockwave ring
	-> gravity debris -> point-light pulse -> afterglow motes, plus speed
	lines, hit-stop, and shake/sound hooks fired on the strike frame.

	Usage:
		local SlashEffect = require(ReplicatedStorage.SlashEffect)
		SlashEffect.play(character, {
			color = Color3.fromRGB(120, 200, 255),
			scale = 1,
			roll = -40,            -- arc plane tilt, degrees; flip per combo hit
			anticipation = 0.08,   -- gather glow before the strike (0 = instant)
			hitStop = 0.06,        -- freeze attacker anim 60ms on contact
			shake = CameraShake,   -- optional module with .add(amount)
			onImpact = function() -- play sound / damage feedback here
			end,
		})

	Arc/shockwave/speed-lines are Neon segment parts: they read with zero
	uploaded textures. Replace TEXTURES with your asset ids (white
	textures, tinted) for the particle layers.
]]

-- READABILITY FLOORS (v1.4.0) — do not tune below these without
-- re-running the screenshot test in vfx-readability-quality-gate.
-- Reference: character ~5 studs tall; gameplay camera 12-25 studs;
-- other players watch from 30-60 studs. At 40 studs / FOV 70 the
-- screen is ~56 studs tall, so 1 stud ~= 1.8% of screen height.
local READABILITY = {
	ARC_RADIUS = 4.6, -- arc diameter 9.2 studs = 1.85x character height (was 2.3)
	ARC_WIDTH = 2.1, -- fat body; thin arcs vanish at distance (was 1.15)
	CORE_RADIUS = 4.85, -- white-hot core sits proud of the colored body
	CORE_WIDTH = 0.75, -- core must survive Bloom threshold on its own
	ARC_SEGMENTS = 18, -- bigger circumference needs more segments (was 14)
	FLASH_DIAMETER = 6.5, -- core flash frame (was 3.4)
	SHOCKWAVE_END_RADIUS = 6.0, -- diameter 12 (was ~4)
	SHOCKWAVE_WIDTH = 0.35, -- was 0.16: the "thin ring" failure
	GROUND_RING_END_RADIUS = 7.0, -- ground impact ring, diameter 14
	GROUND_DISC_DIAMETER = 10, -- filled disc under the ring, alpha 0.45
	LIGHT_BRIGHTNESS = 8, -- was 4: invisible in a dark scene
	LIGHT_RANGE = 26, -- was 15
	BURST_COUNT = 40, -- was 26
	BURST_SIZE = 1.35, -- peak particle size in studs (was 0.85)
	DEBRIS_COUNT = 22,
	DEBRIS_SIZE = 0.55, -- was 0.32: sub-pixel at 40 studs
	MOTE_COUNT = 18,
	MOTE_SIZE = 0.65, -- peak (was 0.38)
	SPEED_LINE_COUNT = 16,
	SPEED_LINE_THICKNESS = 0.07, -- was 0.045
}

local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local TEXTURES = {
	Trail = "rbxassetid://0", -- gradient streak (bright head -> transparent tail)
	Spark = "rbxassetid://0", -- thin spark streak
	Glow = "rbxassetid://0", -- soft radial glow (motes / debris)
}

export type SlashOptions = {
	color: Color3?,
	scale: number?,
	blade: BasePart?, -- part to attach the trail to (defaults to RightHand)
	duration: number?, -- arc lifetime, default 0.34 (hold for readability)
	roll: number?, -- arc plane tilt in degrees, default -40
	quality: number?, -- 0.35 low / 0.65 medium / 1 high (default 1)
	anticipation: number?, -- seconds of gather glow before strike, default 0
	hitStop: number?, -- seconds to freeze attacker animation, default 0
	shake: { add: (amount: number) -> () }?, -- e.g. CameraShake module
	shakeAmount: number?, -- trauma added on strike, default 0.35
	groundRing: boolean?, -- ground impact ring+disc via raycast, default true
	soundId: string?, -- played on the strike frame if set
	onImpact: (() -> ())?, -- fired on the strike frame (sound/damage sync)
}

local SlashEffect = {}

local function makeAnchor(cframe: CFrame, parent: Instance): Part
	local anchor = Instance.new("Part")
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.CastShadow = false
	anchor.Transparency = 1
	anchor.Size = Vector3.zero
	anchor.CFrame = cframe
	anchor.Parent = parent
	return anchor
end

local function makeNeonPart(cframe: CFrame, size: Vector3, color: Color3, transparency: number, parent: Instance): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Color = color
	part.Transparency = transparency
	part.Size = size
	part.CFrame = cframe
	part.Parent = parent
	return part
end

local function tween(instance: Instance, duration: number, style: Enum.EasingStyle, delay: number, props: { [string]: any })
	TweenService:Create(
		instance,
		TweenInfo.new(duration, style, Enum.EasingDirection.Out, 0, false, delay),
		props
	):Play()
end

--[[
	Annular-sector arc from tapered Neon segment parts (see the math in
	skills/anime-vfx-composition). Segments sweep in with a per-segment
	delay, expand outward, and fade. fullCircle = shockwave ring (no
	taper, no seam duplicate).
]]
local function buildArc(
	center: CFrame,
	parent: Instance,
	radius: number,
	width: number,
	arcDegrees: number,
	segments: number,
	colorStart: Color3,
	colorEnd: Color3,
	transparency: number,
	expandFactor: number,
	duration: number,
	baseDelay: number,
	fullCircle: boolean
)
	local arcRadians = math.rad(arcDegrees)
	for i = 0, segments - 1 do
		local t = if fullCircle then i / segments else i / math.max(1, segments - 1)
		local angle = if fullCircle then arcRadians * t else -arcRadians / 2 + arcRadians * t
		local taper = if fullCircle then 1 else math.pow(math.sin(math.pi * t), 0.7)
		local segWidth = math.max(0.02, width * taper)
		local segLength = (arcRadians * radius / segments) * 1.15
		local localPos = Vector3.new(math.cos(angle), math.sin(angle), 0) * radius
		local segCFrame = center * CFrame.new(localPos) * CFrame.Angles(0, 0, angle + math.pi / 2)
		local segment = makeNeonPart(
			segCFrame,
			Vector3.new(segLength, segWidth, 0.09),
			colorStart:Lerp(colorEnd, t),
			transparency,
			parent
		)
		local endPos = Vector3.new(math.cos(angle), math.sin(angle), 0) * radius * expandFactor
		local endCFrame = center * CFrame.new(endPos) * CFrame.Angles(0, 0, angle + math.pi / 2)
		-- Stagger along the sweep so the arc draws itself, not pops.
		local delay = baseDelay + (if fullCircle then 0 else t * 0.05)
		tween(segment, duration, Enum.EasingStyle.Quint, delay, {
			CFrame = endCFrame,
			Transparency = 1,
		})
	end
end

-- Freeze a character's playing animation tracks for `seconds`
-- (hit-stop). Particles/camera keep moving; only the body holds.
function SlashEffect.hitStop(character: Model, seconds: number)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = if humanoid then humanoid:FindFirstChildOfClass("Animator") else nil
	if not animator or seconds <= 0 then
		return
	end
	local saved: { { track: AnimationTrack, speed: number } } = {}
	for _, track in animator:GetPlayingAnimationTracks() do
		table.insert(saved, { track = track, speed = track.Speed })
		track:AdjustSpeed(0.02)
	end
	task.delay(seconds, function()
		for _, entry in saved do
			if entry.track.Parent then
				entry.track:AdjustSpeed(entry.speed)
			end
		end
	end)
end

function SlashEffect.play(character: Model, options: SlashOptions?)
	local opts: SlashOptions = options or {}
	local color = opts.color or Color3.fromRGB(160, 220, 255)
	local scale = opts.scale or 1
	local duration = opts.duration or 0.34
	local quality = math.clamp(opts.quality or 1, 0.1, 1)
	local anticipation = opts.anticipation or 0
	local white = Color3.new(1, 1, 1)

	local root = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not root then
		return
	end
	local blade = opts.blade or (character:FindFirstChild("RightHand") :: BasePart?) or root

	-- Blade trail (runs through anticipation + strike) -----------------------
	local baseAttachment = Instance.new("Attachment")
	baseAttachment.Position = Vector3.new(0, -0.4 * scale, 0)
	baseAttachment.Parent = blade

	local tipAttachment = Instance.new("Attachment")
	tipAttachment.Position = Vector3.new(0, 3.4 * scale, 0)
	tipAttachment.Parent = blade

	local trail = Instance.new("Trail")
	trail.Attachment0 = baseAttachment
	trail.Attachment1 = tipAttachment
	trail.Texture = TEXTURES.Trail
	trail.Lifetime = 0.22
	trail.MinLength = 0.05
	trail.FaceCamera = false -- keep the swing plane readable
	trail.LightEmission = 1
	trail.LightInfluence = 0
	trail.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, white),
		ColorSequenceKeypoint.new(0.4, color),
		ColorSequenceKeypoint.new(1, color),
	})
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Parent = blade
	local trailLife = anticipation + duration + 0.3
	Debris:AddItem(trail, trailLife)
	Debris:AddItem(baseAttachment, trailLife)
	Debris:AddItem(tipAttachment, trailLife)

	-- Layer 1: anticipation glow gathering on the blade -----------------------
	if anticipation > 0 then
		local glow = makeNeonPart(blade.CFrame, Vector3.one * 0.5 * scale, color, 0.3, workspace)
		glow.Shape = Enum.PartType.Ball
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = glow
		weld.Part1 = blade
		weld.Parent = glow
		-- Quad In: the gather accelerates into the strike.
		TweenService:Create(
			glow,
			TweenInfo.new(anticipation, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
			{ Size = Vector3.one * 2.6 * scale, Transparency = 0.02 }
		):Play()
		Debris:AddItem(glow, anticipation + 0.03)
	end

	local function strike()
		if not root.Parent then
			return
		end
		-- Strike-frame hooks: everything syncs to this instant.
		local hitStopSeconds = opts.hitStop
		if hitStopSeconds and hitStopSeconds > 0 then
			SlashEffect.hitStop(character, hitStopSeconds)
		end
		local shake = opts.shake
		if shake then
			shake.add(opts.shakeAmount or 0.35)
		end
		local onImpact = opts.onImpact
		if onImpact then
			onImpact()
		end

		local roll = math.rad(opts.roll or -40)
		local center = root.CFrame * CFrame.new(0, 0.6, -3.2 * scale) * CFrame.Angles(0, 0, roll)
		local anchor = makeAnchor(center, workspace)
		Debris:AddItem(anchor, 1.8) -- outlives the slowest layer (motes)

		local soundId = opts.soundId
		if soundId and soundId ~= "" then
			local sound = Instance.new("Sound")
			sound.SoundId = soundId
			sound.Volume = 0.6
			sound.Parent = anchor
			sound:Play()
		end

		-- Layer 2: core flash frame (near-white, gone in ~0.14s) ------------
		local flash = makeNeonPart(center, Vector3.one * 1.2 * scale, white, 0, anchor)
		flash.Shape = Enum.PartType.Ball
		tween(flash, 0.16, Enum.EasingStyle.Quint, 0, {
			Size = Vector3.one * READABILITY.FLASH_DIAMETER * scale,
			Transparency = 1,
		})

		-- Layer 3: slash arc — fat colored body, thin white core, ghosts ----
		local arcSegments = math.max(10, math.round(READABILITY.ARC_SEGMENTS * quality))
		-- Saturated rim body + white-hot core: on a dark background the
		-- core crosses the Bloom threshold, the rim carries the color.
		buildArc(center, anchor, READABILITY.ARC_RADIUS * scale, READABILITY.ARC_WIDTH * scale, 165, arcSegments,
			white, color, 0.02, 1.22, duration, 0, false)
		buildArc(center, anchor, READABILITY.CORE_RADIUS * scale, READABILITY.CORE_WIDTH * scale, 165, arcSegments,
			white, white, 0.0, 1.22, duration * 0.85, 0, false)
		if quality >= 0.5 then
			-- Chromatic-aberration ghosts: red/cyan copies offset along the
			-- swing, fading a beat behind the main arc.
			local ghostSegments = math.ceil(arcSegments / 2)
			buildArc(center * CFrame.new(0.18 * scale, 0, -0.06), anchor, READABILITY.ARC_RADIUS * scale,
				READABILITY.ARC_WIDTH * scale, 165, ghostSegments, Color3.fromRGB(255, 40, 40),
				Color3.fromRGB(255, 40, 40), 0.62, 1.22, duration, 0.02, false)
			buildArc(center * CFrame.new(-0.18 * scale, 0, 0.06), anchor, READABILITY.ARC_RADIUS * scale,
				READABILITY.ARC_WIDTH * scale, 165, ghostSegments, Color3.fromRGB(40, 220, 255),
				Color3.fromRGB(40, 220, 255), 0.62, 1.22, duration, 0.02, false)
		end

		-- Speed lines: radial streaks in the arc plane -----------------------
		local rng = Random.new()
		local lineCount = math.max(6, math.round(READABILITY.SPEED_LINE_COUNT * quality))
		for _ = 1, lineCount do
			local angle = rng:NextNumber(0, math.pi * 2)
			local length = rng:NextNumber(2.5, 5.5) * scale
			local startRadius = rng:NextNumber(1.2, 2.6) * scale
			local travel = rng:NextNumber(4, 8) * scale
			local dir = Vector3.new(math.cos(angle), math.sin(angle), 0)
			local startCF = center * CFrame.new(dir * (startRadius + length / 2)) * CFrame.Angles(0, 0, angle)
			local endCF = center * CFrame.new(dir * (startRadius + travel + length / 2)) * CFrame.Angles(0, 0, angle)
			local line = makeNeonPart(startCF, Vector3.new(length, READABILITY.SPEED_LINE_THICKNESS, READABILITY.SPEED_LINE_THICKNESS), white, 0.12, anchor)
			tween(line, rng:NextNumber(0.12, 0.2), Enum.EasingStyle.Quint, rng:NextNumber(0, 0.03), {
				CFrame = endCF,
				Transparency = 1,
			})
		end

		-- Layer 5: shockwave ring expanding in the arc plane -----------------
		buildArc(center, anchor, 2.0 * scale, READABILITY.SHOCKWAVE_WIDTH * scale, 360, 24,
			white, color, 0.18, READABILITY.SHOCKWAVE_END_RADIUS / 2.0, 0.45, 0.02, true)

		-- Layer 5b: ground impact ring + filled disc. Anchors the effect
		-- to the world; in a wide shot this is often the most readable
		-- layer. Raycast down from the character (skip airborne/high).
		if opts.groundRing ~= false then
			local params = RaycastParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { character, anchor }
			local hit = workspace:Raycast(root.Position, Vector3.new(0, -14, 0), params)
			if hit then
				local groundY = hit.Position.Y + 0.08
				local groundCenter = CFrame.new(root.Position.X, groundY, root.Position.Z)
					* CFrame.Angles(math.pi / 2, 0, 0)
				buildArc(groundCenter, anchor, 1.5 * scale, 0.45 * scale, 360, 28,
					white, color, 0.12, READABILITY.GROUND_RING_END_RADIUS / 1.5, 0.5, 0, true)
				local disc = makeNeonPart(
					CFrame.new(root.Position.X, groundY - 0.02, root.Position.Z)
						* CFrame.Angles(0, 0, math.pi / 2),
					Vector3.new(0.06, READABILITY.GROUND_DISC_DIAMETER * scale,
						READABILITY.GROUND_DISC_DIAMETER * scale),
					color, 0.55, anchor
				)
				disc.Shape = Enum.PartType.Cylinder
				tween(disc, 0.55, Enum.EasingStyle.Quad, 0, { Transparency = 1 })
			end
		end

		-- Layer 7: point-light pulse ------------------------------------------
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS
		light.Range = READABILITY.LIGHT_RANGE * scale
		light.Shadows = false
		light.Parent = anchor
		tween(light, 0.38, Enum.EasingStyle.Quint, 0, { Brightness = 0, Range = 8 * scale })

		-- Layer 4: particle burst (sparks off the arc) ------------------------
		local burst = Instance.new("ParticleEmitter")
		burst.Texture = TEXTURES.Spark
		burst.Rate = 0
		burst.EmissionDirection = Enum.NormalId.Front
		burst.Lifetime = NumberRange.new(0.3, 0.6)
		burst.Speed = NumberRange.new(22, 42)
		burst.SpreadAngle = Vector2.new(65, 65)
		burst.Drag = 5
		burst.LightEmission = 1
		burst.LightInfluence = 0
		burst.Color = ColorSequence.new(white, color)
		burst.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, READABILITY.BURST_SIZE * scale),
			NumberSequenceKeypoint.new(1, 0.12),
		})
		burst.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.18),
			NumberSequenceKeypoint.new(1, 1),
		})
		burst.Parent = anchor
		burst:Emit(math.max(8, math.round(READABILITY.BURST_COUNT * quality)))

		-- Layer 6: debris sparks with gravity (the "something falls" layer) --
		local debris = Instance.new("ParticleEmitter")
		debris.Texture = TEXTURES.Glow
		debris.Rate = 0
		debris.EmissionDirection = Enum.NormalId.Top
		debris.Lifetime = NumberRange.new(0.6, 1.2)
		debris.Speed = NumberRange.new(9, 18)
		debris.SpreadAngle = Vector2.new(55, 55)
		debris.Acceleration = Vector3.new(0, -32, 0)
		debris.Drag = 1.2
		debris.LightEmission = 1
		debris.LightInfluence = 0
		debris.Color = ColorSequence.new(color, color)
		debris.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, READABILITY.DEBRIS_SIZE * scale),
			NumberSequenceKeypoint.new(1, 0.05),
		})
		debris.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.15),
			NumberSequenceKeypoint.new(0.75, 0.4),
			NumberSequenceKeypoint.new(1, 1),
		})
		debris.Parent = anchor
		debris:Emit(math.max(5, math.round(READABILITY.DEBRIS_COUNT * quality)))

		-- Layer 8: afterglow motes, delayed, slow rise ------------------------
		local motes = Instance.new("ParticleEmitter")
		motes.Texture = TEXTURES.Glow
		motes.Rate = 0
		motes.EmissionDirection = Enum.NormalId.Top
		motes.Lifetime = NumberRange.new(1.1, 2.0)
		motes.Speed = NumberRange.new(1.2, 2.6)
		motes.SpreadAngle = Vector2.new(35, 35)
		motes.Acceleration = Vector3.new(0, 1.6, 0)
		motes.LightEmission = 1
		motes.LightInfluence = 0
		motes.Color = ColorSequence.new(white, color)
		motes.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.1),
			NumberSequenceKeypoint.new(0.3, READABILITY.MOTE_SIZE * scale),
			NumberSequenceKeypoint.new(1, 0.06),
		})
		motes.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.35),
			NumberSequenceKeypoint.new(0.3, 0.12),
			NumberSequenceKeypoint.new(1, 1),
		})
		motes.Parent = anchor
		task.delay(0.12, function()
			if motes.Parent then
				motes:Emit(math.max(5, math.round(READABILITY.MOTE_COUNT * quality)))
			end
		end)
	end

	if anticipation > 0 then
		task.delay(anticipation, strike)
	else
		strike()
	end
end

return SlashEffect
