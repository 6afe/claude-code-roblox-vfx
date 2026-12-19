--!strict
--[[
	BudgetGovernor — client-side live-particle ledger + admission control
	(v1.9.0). Per-effect budgets do not survive a team fight: ten
	"cheap" 80-particle M1s are 800 live particles. This governor owns
	the SCREEN budget (canonical caps: Low 250 / Mobile 450 / High 800 /
	Ultra 1200 live particles) and decides, per effect instance, what
	quality scalar it may render at — or whether it renders shape-only
	(core shape + ground ring + light, zero particles).

	Rules (roblox-vfx-performance, "Budget ledger"):
	- Protected effects are never shed: the local player's own effects
	  and gameplay telegraphs. They may exceed the cap; everything else
	  yields around them.
	- Distance scales first: >60 studs halves counts, >120 studs is
	  core-only (0.25), >300 studs shape-only unless protected.
	- Headroom scales second: quality = clamp(remaining / peak, ...)
	  with a 0.2 floor for admitted effects; below the floor the effect
	  goes shape-only instead of rendering unreadable specks.
	- Sizes, cores, ground rings and lights are NEVER scaled here.
	  Only particle counts (the quality scalar) move.

	Usage (client, once):
		local governor = BudgetGovernor.new("Mobile")
		local decision = governor:admit({
			peak = 146,          -- peak live particles at quality 1
			duration = 1.2,      -- seconds the peak roughly holds
			distance = 42,       -- studs from camera
			isLocal = false,
			isTelegraph = false,
			priority = 2,        -- 3 ult, 2 skill, 1 M1, 0 ambient
		})
		-- decision.quality 0..1 scalar for counts (0 = shape-only)
		-- decision.shapeOnly, decision.reason, decision.id
		-- call governor:release(decision.id) on early cleanup;
		-- otherwise the reservation expires after `duration`.
		-- governor:tick(dt) from one Heartbeat connection.

	Pure logic, no Instances: unit-testable outside Studio. The ledger
	is an estimate (peak x duration), not a particle census — Roblox
	does not expose live particle counts. Tune caps on real devices.
]]

export type Tier = "Low" | "Mobile" | "High" | "Ultra"

export type Request = {
	peak: number,
	duration: number,
	distance: number,
	isLocal: boolean?,
	isTelegraph: boolean?,
	priority: number?,
}

export type Decision = {
	id: number,
	quality: number, -- count scalar 0..1; 0 means shape-only
	shapeOnly: boolean,
	reason: string,
	reserved: number, -- live particles charged to the ledger
}

-- Canonical screen caps (live particles). One table for the whole
-- plugin; per-slot caps live in roblox-vfx-performance.
local CAPS: { [Tier]: number } = {
	Low = 250,
	Mobile = 450,
	High = 800,
	Ultra = 1200,
}

-- Tier quality scalar applied before distance/headroom scaling.
local TIER_QUALITY: { [Tier]: number } = {
	Low = 0.35,
	Mobile = 0.55,
	High = 0.85,
	Ultra = 1,
}

local MIN_ADMITTED_QUALITY = 0.2 -- below this: shape-only, not specks
local RESERVE_FRACTION = 0.25 -- headroom kept for local + telegraphs

type Reservation = { amount: number, expiresIn: number, priority: number }

local BudgetGovernor = {}
BudgetGovernor.CAPS = CAPS
BudgetGovernor.TIER_QUALITY = TIER_QUALITY

export type Governor = {
	admit: (Governor, Request) -> Decision,
	release: (Governor, number) -> (),
	tick: (Governor, number) -> (),
	liveEstimate: (Governor) -> number,
	setTier: (Governor, Tier) -> (),
}

function BudgetGovernor.new(tier: Tier): Governor
	local cap = CAPS[tier]
	local tierQuality = TIER_QUALITY[tier]
	local reservations: { [number]: Reservation } = {}
	local nextId = 0

	local function liveEstimate(): number
		local total = 0
		for _, r in reservations do
			total += r.amount
		end
		return total
	end

	local governor: Governor
	governor = {
		admit = function(_self: Governor, req: Request): Decision
			nextId += 1
			local id = nextId
			local protected = req.isLocal == true or req.isTelegraph == true

			-- Distance scaling (protected effects keep full counts:
			-- a telegraph you cannot see is a fairness bug).
			local distanceScale = 1
			if not protected then
				if req.distance > 300 then
					distanceScale = 0
				elseif req.distance > 120 then
					distanceScale = 0.25
				elseif req.distance > 60 then
					distanceScale = 0.5
				end
			end

			local quality = tierQuality * distanceScale
			local reason = "admitted"

			if distanceScale == 0 then
				quality = 0
				reason = "culled: beyond 300 studs, shape-only"
			elseif not protected then
				-- Non-protected effects may not spend the reserve.
				local spendable = cap * (1 - RESERVE_FRACTION) - liveEstimate()
				local wanted = req.peak * quality
				if wanted > spendable then
					quality = if req.peak > 0 then spendable / req.peak else 0
					reason = "scaled to remaining headroom"
				end
				if quality < MIN_ADMITTED_QUALITY then
					quality = 0
					reason = "shed: headroom below quality floor, shape-only"
				end
			elseif liveEstimate() + req.peak * quality > cap then
				reason = "protected: admitted over cap, others yield"
			end

			local reserved = math.floor(req.peak * quality + 0.5)
			if reserved > 0 then
				reservations[id] = {
					amount = reserved,
					expiresIn = math.max(req.duration, 0.1),
					priority = req.priority or 1,
				}
			end
			return {
				id = id,
				quality = quality,
				shapeOnly = quality == 0,
				reason = reason,
				reserved = reserved,
			}
		end,

		release = function(_self: Governor, id: number)
			reservations[id] = nil
		end,

		tick = function(_self: Governor, dt: number)
			for id, r in reservations do
				r.expiresIn -= dt
				if r.expiresIn <= 0 then
					reservations[id] = nil
				end
			end
		end,

		liveEstimate = function(_self: Governor): number
			return liveEstimate()
		end,

		setTier = function(_self: Governor, newTier: Tier)
			cap = CAPS[newTier]
			tierQuality = TIER_QUALITY[newTier]
			-- Existing reservations stand; new admissions use the
			-- new cap. Never retroactively kill a playing effect.
		end,
	}
	return governor
end

return BudgetGovernor
