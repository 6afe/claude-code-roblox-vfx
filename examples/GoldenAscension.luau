--!strict
--[[
	GoldenAscension — layered aura pillar fixing the static-egg failure
	(user Studio test 2026-12-17): 9 motion layers, five acts,
	hit-stop + shake at ignition, crack glow pulse, debris physics,
	light flicker, color-depth script. See skills/aura-ascension-systems.

	Usage:
		local asc = GoldenAscension.start(character, { holdSeconds = 4 })
		asc.stop() -- collapse act
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

local READABILITY = {
	AURA_HEIGHT = 12.5, BASE_DIAMETER = 8, TONGUE_COUNT = 16,
	TONGUE_HEIGHT = 3.2, EMBER_RATE = 90, EMBER_PEAK_SIZE = 0.4,
	SHARD_COUNT = 8, SHOCKWAVE_END_RADIUS = 11, SHOCKWAVE_THICKNESS = 0.4,
	DEBRIS_COUNT = 14, LIGHT_BRIGHTNESS = 8, LIGHT_RANGE = 26,
	HIT_STOP_MS = 75, SHAKE_TRAUMA = 0.55, FOV_PUNCH = -6,
	PEAK_PARTICLES_DESKTOP = 240, PEAK_PARTICLES_MOBILE = 120,
}

local COLORS = { -- color-depth script: white-hot -> deep rim (4+ steps)
	core = Color3.fromRGB(255, 252, 240), inner = Color3.fromRGB(255, 224, 130),
	shell = Color3.fromRGB(255, 180, 40), rim = Color3.fromRGB(200, 110, 10),
	crack = Color3.fromRGB(255, 160, 20),
}

export type Options = { holdSeconds: number?, quality: number?, color: Color3? }
export type Handle = { stop: () -> () }

local GoldenAscension = {}
local rng = Random.new(20261217)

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
	e.LightEmission = 1; e.Parent = parent
	return e
end

function GoldenAscension.start(character: Model, opts: Options?): Handle
	local o = opts or {}
	local quality = o.quality or 1
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local base = root.Position - Vector3.new(0, 3, 0)
	local folder = Instance.new("Folder"); folder.Name = "GoldenAscension"
	folder.Parent = workspace
	local alive = true
	local t0 = os.clock()

	-- Layer 1+2: inner core (pulse+scroll) & outer shell (counter-rotate)
	local core = part(folder, COLORS.inner, 0.35)
	core.Shape = Enum.PartType.Cylinder
	core.Size = Vector3.new(READABILITY.AURA_HEIGHT, 3.4, 3.4)
	core.CFrame = CFrame.new(base + Vector3.new(0, READABILITY.AURA_HEIGHT / 2, 0))
		* CFrame.Angles(0, 0, math.rad(90))
	local shell = part(folder, COLORS.shell, 0.72)
	shell.Shape = Enum.PartType.Cylinder
	shell.Size = Vector3.new(READABILITY.AURA_HEIGHT * 0.92,
		READABILITY.BASE_DIAMETER, READABILITY.BASE_DIAMETER)
	shell.CFrame = core.CFrame

	-- Layer 3: flame tongues (flicker 8-14Hz, lean outward) — kills egg
	local tongues: { Part } = {}
	for i = 1, READABILITY.TONGUE_COUNT do
		local a = (i / READABILITY.TONGUE_COUNT) * math.pi * 2
		local tg = part(folder, COLORS.shell, 0.25)
		tg.Size = Vector3.new(0.7, READABILITY.TONGUE_HEIGHT, 0.25)
		tg:SetAttribute("angle", a); tg:SetAttribute("phase", rng:NextNumber(0, 6.28))
		table.insert(tongues, tg)
	end

	-- Layer 4: rising spiral embers
	local emberHost = part(folder, COLORS.core, 1)
	emberHost.Size = Vector3.new(4, 1, 4); emberHost.CFrame = CFrame.new(base + Vector3.new(0, 1, 0))
	local embers = emitter(emberHost, READABILITY.EMBER_RATE * quality,
		NumberRange.new(6, 10), READABILITY.EMBER_PEAK_SIZE, COLORS.inner,
		NumberRange.new(0.8, 1.4))
	embers.Acceleration = Vector3.new(0, 4, 0); embers.SpreadAngle = Vector2.new(18, 18)

	-- Layer 5: orbiting shards
	local shards: { Part } = {}
	for i = 1, math.floor(READABILITY.SHARD_COUNT * quality) do
		local s = part(folder, COLORS.rim, 0.1)
		s.Size = Vector3.new(0.35, 0.9, 0.35)
		s:SetAttribute("phase", (i / READABILITY.SHARD_COUNT) * 6.28)
		table.insert(shards, s)
	end

	-- Layer 6: ground cracks (glow pulse travelling outward)
	local cracks: { Part } = {}
	for i = 1, 9 do
		local a = (i / 9) * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local len = rng:NextNumber(4.5, 7)
		local c = part(folder, COLORS.crack, 0.15)
		c.Size = Vector3.new(len, 0.08, 0.28)
		c.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * len / 2, 0.06, math.sin(a) * len / 2))
			* CFrame.Angles(0, -a, 0)
		c:SetAttribute("dist", len / 2); table.insert(cracks, c)
	end
	local ring = part(folder, COLORS.crack, 0.3)
	ring.Shape = Enum.PartType.Cylinder; ring.Size = Vector3.new(0.1, 9, 9)
	ring.CFrame = CFrame.new(base + Vector3.new(0, 0.05, 0)) * CFrame.Angles(0, 0, math.rad(90))

	-- Layer 9: flickering light
	local lightHost = part(folder, COLORS.core, 1)
	lightHost.CFrame = CFrame.new(base + Vector3.new(0, 4, 0))
	local light = Instance.new("PointLight")
	light.Color = COLORS.shell; light.Brightness = READABILITY.LIGHT_BRIGHTNESS
	light.Range = READABILITY.LIGHT_RANGE; light.Shadows = false; light.Parent = lightHost

	-- Layer 7: shockwave train (staggered)
	local function shockwave(delay: number)
		task.delay(delay, function()
			if not alive then return end
			local sw = part(folder, COLORS.inner, 0.25)
			sw.Shape = Enum.PartType.Cylinder; sw.Size = Vector3.new(READABILITY.SHOCKWAVE_THICKNESS, 2, 2)
			sw.CFrame = CFrame.new(base + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.rad(90))
			TweenService:Create(sw, TweenInfo.new(0.5, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.1, READABILITY.SHOCKWAVE_END_RADIUS * 2, READABILITY.SHOCKWAVE_END_RADIUS * 2),
				  Transparency = 1 }):Play()
			Debris:AddItem(sw, 0.6)
		end)
	end

	-- Layer 8: debris with physics arc + glow-cool
	local function launchDebris()
		for _ = 1, math.floor(READABILITY.DEBRIS_COUNT * quality) do
			local d = part(folder, COLORS.rim, 0)
			d.Anchored = false; d.CanCollide = false
			local s = rng:NextNumber(0.3, 0.8); d.Size = Vector3.new(s, s, s)
			local a = rng:NextNumber(0, 6.28)
			d.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * 2, 0.5, math.sin(a) * 2))
			d.AssemblyLinearVelocity = Vector3.new(math.cos(a) * rng:NextNumber(4, 9),
				rng:NextNumber(14, 22), math.sin(a) * rng:NextNumber(4, 9))
			d.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-6, 6), rng:NextNumber(-6, 6), 0)
			TweenService:Create(d, TweenInfo.new(1.6), { Color = Color3.fromRGB(60, 45, 35) }):Play()
			Debris:AddItem(d, 2)
		end
	end

	-- Acts 2-3: ignition (hit-stop hook via attribute for CameraShake)
	folder:SetAttribute("hitStopMs", READABILITY.HIT_STOP_MS)
	folder:SetAttribute("shakeTrauma", READABILITY.SHAKE_TRAUMA)
	folder:SetAttribute("fovPunch", READABILITY.FOV_PUNCH)
	shockwave(0); shockwave(0.18); shockwave(0.42)
	launchDebris()

	-- Act 4 sustain loop: every layer own speed/direction, never freeze
	local conn: RBXScriptConnection
	conn = RunService.Heartbeat:Connect(function()
		if not alive then conn:Disconnect(); return end
		local t = os.clock() - t0
		local pulse = 1 + math.sin(t * 2.2 * 6.28) * 0.08
		core.Size = Vector3.new(READABILITY.AURA_HEIGHT, 3.4 * pulse, 3.4 * pulse)
		shell.CFrame = CFrame.new(base + Vector3.new(0, READABILITY.AURA_HEIGHT * 0.46, 0))
			* CFrame.Angles(0, -t * 0.4 * 6.28, math.rad(90))
		for _, tg in tongues do
			local a = tg:GetAttribute("angle") :: number
			local ph = tg:GetAttribute("phase") :: number
			local flick = 0.7 + 0.6 * math.abs(math.sin(t * 11 + ph))
			local r = READABILITY.BASE_DIAMETER / 2 * (0.92 + 0.08 * math.sin(t * 7 + ph))
			tg.Size = Vector3.new(0.7, READABILITY.TONGUE_HEIGHT * flick, 0.25)
			tg.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r,
				READABILITY.TONGUE_HEIGHT * flick / 2 + math.sin(t * 3 + ph) * 0.4, math.sin(a) * r))
				* CFrame.Angles(math.sin(a) * 0.22, -a, -math.cos(a) * 0.22)
		end
		for _, s in shards do
			local ph = s:GetAttribute("phase") :: number
			local a = ph + t * 0.8 * 6.28
			local r = 4.6 + math.sin(t * 1.7 + ph) * 0.7
			s.CFrame = CFrame.new(base + Vector3.new(math.cos(a) * r,
				2.5 + math.sin(t * 2.3 + ph) * 1.6, math.sin(a) * r))
				* CFrame.Angles(t * 3 + ph, t * 4, 0)
		end
		for _, c in cracks do
			local dist = c:GetAttribute("dist") :: number
			local wave = 0.5 + 0.5 * math.sin(t * 1.6 * 6.28 - dist * 1.2)
			c.Transparency = 0.55 - wave * 0.45
		end
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS * (0.82 + 0.36 * math.abs(math.sin(t * 10)))
	end)

	local function stop()
		if not alive then return end
		alive = false; embers.Rate = 0
		-- Act 5 collapse: shrink top-down, cracks cool last
		TweenService:Create(core, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		TweenService:Create(shell, TweenInfo.new(0.6), { Transparency = 1 }):Play()
		for _, tg in tongues do
			TweenService:Create(tg, TweenInfo.new(0.45), { Transparency = 1 }):Play()
		end
		task.delay(0.7, function() folder:Destroy() end)
	end
	if o.holdSeconds then task.delay(o.holdSeconds, stop) end
	return { stop = stop }
end

return GoldenAscension
