--!strict
--[[
	CurlNoiseField — divergence-free turbulence for custom particles.

	Curl of a Perlin-noise potential field: flow swirls and streams
	without particles clumping into sinks (divergence-free by
	construction). Use for smoke drift, magic currents, underwater
	motes, aura wisps. See skills/roblox-vfx-math.

	Cost: ~18 math.noise calls per sample. Fine for a few hundred
	particles/frame; for thousands, precompute a grid (see `Grid`
	below) or sample at half rate.

	Eye-checked only — not Studio-tested. Verify in Studio.
]]

local CurlNoiseField = {}

local EPS = 0.1

local function potential(p: Vector3, t: number): Vector3
	return Vector3.new(
		math.noise(p.X, p.Y, p.Z + t),
		math.noise(p.X + 31.4, p.Y + 17.7, p.Z + t),
		math.noise(p.X + 57.1, p.Y + 43.9, p.Z + t)
	)
end

--- Raw curl at position p (already frequency-scaled), time t.
function CurlNoiseField.curl(p: Vector3, t: number): Vector3
	local dx = potential(p + Vector3.xAxis * EPS, t) - potential(p - Vector3.xAxis * EPS, t)
	local dy = potential(p + Vector3.yAxis * EPS, t) - potential(p - Vector3.yAxis * EPS, t)
	local dz = potential(p + Vector3.zAxis * EPS, t) - potential(p - Vector3.zAxis * EPS, t)
	local inv = 1 / (2 * EPS)
	return Vector3.new((dy.Z - dz.Y) * inv, (dz.X - dx.Z) * inv, (dx.Y - dy.X) * inv)
end

export type FieldConfig = {
	frequency: number, -- per stud; 0.05 broad currents .. 0.3 busy
	strength: number, -- studs/second at full flow
	flowSpeed: number, -- how fast the field itself evolves
	octaves: number?, -- 1 or 2 (2nd: freq x2, strength x0.5)
}

--- Flow velocity (studs/s) at world position for time `now`.
function CurlNoiseField.sample(config: FieldConfig, pos: Vector3, now: number): Vector3
	local t = now * config.flowSpeed
	local v = CurlNoiseField.curl(pos * config.frequency, t) * config.strength
	if (config.octaves or 1) >= 2 then
		v += CurlNoiseField.curl(pos * config.frequency * 2.03, t * 1.7 + 13.1) * (config.strength * 0.5)
	end
	return v
end

--- Cheap 2D variant for ground fog / flat auras: flow in XZ plane.
function CurlNoiseField.sample2D(config: FieldConfig, pos: Vector3, now: number): Vector3
	local t = now * config.flowSpeed
	local x, z = pos.X * config.frequency, pos.Z * config.frequency
	local dPsiDz = (math.noise(x, z + EPS, t) - math.noise(x, z - EPS, t)) / (2 * EPS)
	local dPsiDx = (math.noise(x + EPS, z, t) - math.noise(x - EPS, z, t)) / (2 * EPS)
	-- Perpendicular gradient: divergence-free in the plane.
	return Vector3.new(dPsiDz, 0, -dPsiDx) * config.strength
end

--[[
	Grid cache for high particle counts: precompute flow on a coarse
	3D grid around an origin, trilinear-interpolate per particle.
	Refresh when the field has evolved (e.g. every 0.25s) or the
	origin moves. Memory: (n+1)^3 Vector3s; n=8 -> 729 entries.
]]
export type Grid = {
	origin: Vector3,
	cell: number,
	n: number,
	data: { Vector3 },
}

function CurlNoiseField.buildGrid(config: FieldConfig, origin: Vector3, extent: number, n: number, now: number): Grid
	local cell = extent / n
	local data = table.create((n + 1) ^ 3)
	for iz = 0, n do
		for iy = 0, n do
			for ix = 0, n do
				local pos = origin + Vector3.new(ix * cell, iy * cell, iz * cell)
				table.insert(data, CurlNoiseField.sample(config, pos, now))
			end
		end
	end
	return { origin = origin, cell = cell, n = n, data = data }
end

function CurlNoiseField.sampleGrid(grid: Grid, pos: Vector3): Vector3
	local n = grid.n
	local local_ = (pos - grid.origin) / grid.cell
	local x = math.clamp(local_.X, 0, n - 0.001)
	local y = math.clamp(local_.Y, 0, n - 0.001)
	local z = math.clamp(local_.Z, 0, n - 0.001)
	local x0, y0, z0 = math.floor(x), math.floor(y), math.floor(z)
	local fx, fy, fz = x - x0, y - y0, z - z0
	local stride = n + 1
	local function at(ix: number, iy: number, iz: number): Vector3
		return grid.data[iz * stride * stride + iy * stride + ix + 1]
	end
	local c00 = at(x0, y0, z0):Lerp(at(x0 + 1, y0, z0), fx)
	local c10 = at(x0, y0 + 1, z0):Lerp(at(x0 + 1, y0 + 1, z0), fx)
	local c01 = at(x0, y0, z0 + 1):Lerp(at(x0 + 1, y0, z0 + 1), fx)
	local c11 = at(x0, y0 + 1, z0 + 1):Lerp(at(x0 + 1, y0 + 1, z0 + 1), fx)
	return c00:Lerp(c10, fy):Lerp(c01:Lerp(c11, fy), fz)
end

return CurlNoiseField
