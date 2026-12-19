--!strict
--[[
	CustomParticles — hand-rolled particle simulation for forces
	ParticleEmitter cannot express: attractors (soul absorb, charge-up
	convergence), vortex swirl, curl-noise flow. Pooled camera-facing
	parts, one Heartbeat connection, flat particle array, hard cap.

	Use ParticleEmitter instead when motion is purely ballistic —
	it is far cheaper. See skills/first-principles-generation §5 and
	skills/roblox-vfx-math §3.

	Client-side only. Replace TEXTURE_ID with your uploaded white
	soft-disc texture (see examples/generate_textures.py).

	Eye-checked only — not Studio-tested. Verify in Studio.
]]

local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local CurlNoiseField = require(script.Parent:WaitForChild("CurlNoiseField"))

local TEXTURE_ID = "rbxassetid://0" -- replace with your uploaded soft_circle.png id
local MAX_PARTICLES = 300 -- hard pool cap; oldest recycled beyond this

export type SpawnConfig = {
	count: number,
	life: NumberRange,
	speed: NumberRange,
	direction: Vector3, -- mean initial direction (unit)
	spreadDegrees: number,
	size: NumberRange, -- studs at peak
	colorStart: Color3,
	colorEnd: Color3,
	gravity: Vector3?,
	drag: number?,
	attractor: { getPosition: () -> Vector3, strength: number, falloff: number, absorbRadius: number }?,
	vortex: { center: Vector3, axis: Vector3, strength: number }?,
	flow: CurlNoiseField.FieldConfig?,
	seed: number?,
}

type Particle = {
	pos: Vector3,
	vel: Vector3,
	age: number,
	life: number,
	size: number,
	config: SpawnConfig,
	part: Part,
	decal: Decal,
	alive: boolean,
}

local CustomParticles = {}
local pool: { Particle } = {}
local folder: Folder? = nil
local connection: RBXScriptConnection? = nil
local oldestIndex = 1

local function ensureFolder(): Folder
	if folder and folder.Parent then
		return folder
	end
	local f = Instance.new("Folder")
	f.Name = "CustomParticles"
	f.Parent = Workspace
	folder = f
	return f
end

local function makeVisual(): (Part, Decal)
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	local decal = Instance.new("Decal")
	decal.Face = Enum.NormalId.Front
	decal.Texture = TEXTURE_ID
	decal.Parent = part
	part.Parent = ensureFolder()
	return part, decal
end

local function obtain(): Particle
	for _, p in pool do
		if not p.alive then
			return p
		end
	end
	if #pool < MAX_PARTICLES then
		local part, decal = makeVisual()
		local p: Particle = {
			pos = Vector3.zero,
			vel = Vector3.zero,
			age = 0,
			life = 1,
			size = 1,
			config = nil :: any,
			part = part,
			decal = decal,
			alive = false,
		}
		table.insert(pool, p)
		return p
	end
	-- Pool full: recycle oldest (round-robin approximation).
	local p = pool[oldestIndex]
	oldestIndex = oldestIndex % MAX_PARTICLES + 1
	return p
end

local function kill(p: Particle)
	p.alive = false
	p.part.Transparency = 1
	p.decal.Transparency = 1
	p.part.Position = Vector3.new(0, -1000, 0) -- park out of view
end

local function step(dtRaw: number)
	local dt = math.min(dtRaw, 1 / 30) -- clamp hitches
	local now = os.clock()
	local camera = Workspace.CurrentCamera
	local anyAlive = false

	for _, p in pool do
		if not p.alive then
			continue
		end
		anyAlive = true
		local cfg = p.config
		p.age += dt
		if p.age >= p.life then
			kill(p)
			continue
		end

		local force = cfg.gravity or Vector3.zero
		if cfg.attractor then
			local center = cfg.attractor.getPosition()
			local delta = center - p.pos
			local dist = delta.Magnitude
			if dist < cfg.attractor.absorbRadius then
				kill(p) -- absorbed
				continue
			end
			force += delta.Unit * (cfg.attractor.strength / (1 + dist * dist * cfg.attractor.falloff))
		end
		if cfg.vortex then
			local delta = p.pos - cfg.vortex.center
			local radial = delta - cfg.vortex.axis * delta:Dot(cfg.vortex.axis)
			if radial.Magnitude > 1e-4 then
				force += cfg.vortex.axis:Cross(radial.Unit) * cfg.vortex.strength
			end
		end

		p.vel = (p.vel + force * dt) * math.exp(-(cfg.drag or 0) * dt)
		if cfg.flow then
			-- Flow advects position directly (velocity field, not force).
			p.pos += CurlNoiseField.sample(cfg.flow, p.pos, now) * dt
		end
		p.pos += p.vel * dt

		local t = p.age / p.life
		-- Size: fast attack, gentle shrink. Alpha: in fast, out slow.
		local sizeScale = math.sin(math.min(t * 1.15, 1) * math.pi) ^ 0.7
		local alpha = math.min(t / 0.12, 1) * (1 - math.max((t - 0.6) / 0.4, 0) ^ 2)
		local s = math.max(p.size * sizeScale, 0.01)

		p.part.Size = Vector3.new(s, s, 0.01)
		p.decal.Color3 = cfg.colorStart:Lerp(cfg.colorEnd, t)
		p.decal.Transparency = 1 - alpha
		if camera then
			-- Camera-facing: look from camera to particle.
			p.part.CFrame = CFrame.lookAt(p.pos, camera.CFrame.Position)
		else
			p.part.Position = p.pos
		end
	end

	if not anyAlive and connection then
		connection:Disconnect()
		connection = nil
	end
end

--- Spawn a burst at `origin`. Seeded: same seed -> same variation on
--- every client (send the seed through your replication payload).
function CustomParticles.burst(origin: Vector3, config: SpawnConfig)
	local rng = Random.new(config.seed or math.random(1, 2 ^ 31 - 1))
	local spread = math.rad(config.spreadDegrees)
	for _ = 1, config.count do
		local p = obtain()
		-- Random direction within cone around config.direction.
		local dir = config.direction.Unit
		local axis = if math.abs(dir.Y) < 0.99 then Vector3.yAxis else Vector3.xAxis
		local u = dir:Cross(axis).Unit
		local v = dir:Cross(u)
		local angle = rng:NextNumber(0, spread)
		local phi = rng:NextNumber(0, math.pi * 2)
		local velDir = (dir * math.cos(angle)
			+ (u * math.cos(phi) + v * math.sin(phi)) * math.sin(angle)).Unit

		p.pos = origin
		p.vel = velDir * rng:NextNumber(config.speed.Min, config.speed.Max)
		p.age = 0
		p.life = rng:NextNumber(config.life.Min, config.life.Max)
		p.size = rng:NextNumber(config.size.Min, config.size.Max)
		p.config = config
		p.alive = true
		p.part.Transparency = 1 -- decal carries the visual
	end
	if not connection then
		connection = RunService.Heartbeat:Connect(step)
	end
end

function CustomParticles.activeCount(): number
	local n = 0
	for _, p in pool do
		if p.alive then
			n += 1
		end
	end
	return n
end

function CustomParticles.clear()
	for _, p in pool do
		if p.alive then
			kill(p)
		end
	end
end

return CustomParticles
