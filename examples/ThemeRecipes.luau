--!strict
--[[
	ThemeRecipes — the theme-recipe system: one data row per theme drives
	texture generation (examples/generate_theme_textures.py, same recipe
	names/palettes), shape language, colour script, motion verb, and slot
	parameters. A new theme is a new row + regenerated textures, never a
	new hand-built effect. SakuraFloralKit.luau is the worked example of a
	kit derived from the "sakura" row; swap the row, keep the topology.

	Usage:
		local ThemeRecipes = require(path.to.ThemeRecipes)
		local recipe = ThemeRecipes.get("frost")
		local problems = ThemeRecipes.validate(recipe) -- {} when clean
		local slot = ThemeRecipes.deriveSlot(recipe, "skill") -- scaled params
		local kit = SakuraFloralKit.new(character, { recipe = recipe })

	Original design throughout: reference packs set the quality bar and
	effect list only; shapes/parameters/code are generated from primitives.
]]

export type Palette = {
	core: Color3, -- white-hot, strike frame only
	rim: Color3, -- identity colour, arc/ring body
	deep: Color3, -- ground/shadow/afterglow layer
	accent: Color3, -- secondary particle tint
	silhouette: Color3, -- near-black daylight-readability layer
}

export type Recipe = {
	name: string,
	motif: string, -- one noun, drawable in one stroke
	shapeAllowed: { string }, -- exactly 2
	shapeBanned: string, -- the ban IS the identity
	motionVerb: string, -- how energy moves in every slot
	palette: Palette,
	textures: { [string]: string }, -- primitive name -> rbxassetid (upload generated PNGs)
	timingScale: number, -- multiplies every beat ms (storm fast, void slow)
	particleScale: number, -- multiplies counts BEFORE the budget cap
	arcScale: number, -- multiplies arc radius (floors still bind, see deriveSlot)
	gravity: number, -- particle gravity studs/s^2 (petals float, shards fall)
	drag: number, -- particle drag 0..1 feel (petals high, sparks low)
	soundFamily: string, -- cue prefix; ids are the user's assets
}

export type SlotParams = {
	arcRadius: number,
	arcBodyThick: number,
	flashDiameter: number,
	burstCount: number,
	burstSize: number,
	lightBrightness: number,
	lightRange: number,
	anticipationMs: number,
	strikeMs: number,
	afterglowMs: number,
}

local BLACK = Color3.fromRGB(10, 8, 16)

-- Texture placeholders: upload examples/textures/*.png (or a generated
-- theme folder) and paste ids here. Keys match generate_theme_textures.py
-- primitive names so recipe <-> generator stay in lockstep.
local function tex(names: { string }): { [string]: string }
	local out: { [string]: string } = {}
	for _, n in names do
		out[n] = "rbxassetid://0"
	end
	return out
end

local RECIPES: { [string]: Recipe } = {
	sakura = {
		name = "sakura",
		motif = "notched petal",
		shapeAllowed = { "petal", "ring" },
		shapeBanned = "hard shards / straight bolts",
		motionVerb = "drift-and-swirl",
		palette = {
			core = Color3.fromRGB(255, 255, 255),
			rim = Color3.fromRGB(255, 150, 190),
			deep = Color3.fromRGB(122, 36, 74),
			accent = Color3.fromRGB(255, 205, 225),
			silhouette = BLACK,
		},
		textures = tex({ "petal", "leaf", "blossom", "thorn", "slash_arc",
			"ring_shockwave", "spark", "smoke", "glow", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 1.0,
		particleScale = 1.0,
		arcScale = 1.0,
		gravity = -2.5, -- petals settle, never plummet
		drag = 0.65,
		soundFamily = "sakura",
	},
	ember = {
		name = "ember",
		motif = "flame tongue",
		shapeAllowed = { "flame", "spark" },
		shapeBanned = "soft round petals",
		motionVerb = "rise-and-erode",
		palette = {
			core = Color3.fromRGB(255, 248, 232),
			rim = Color3.fromRGB(255, 122, 40),
			deep = Color3.fromRGB(94, 26, 8),
			accent = Color3.fromRGB(255, 190, 80),
			silhouette = BLACK,
		},
		textures = tex({ "flame", "spark", "slash_arc", "ring_shockwave",
			"smoke", "glow", "shard", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 0.92,
		particleScale = 1.05,
		arcScale = 1.02,
		gravity = 3.0, -- heat rises (positive = upward in kit convention)
		drag = 0.35,
		soundFamily = "ember",
	},
	frost = {
		name = "frost",
		motif = "crystal shard",
		shapeAllowed = { "shard", "snowflake" },
		shapeBanned = "curved petals / smoke hero",
		motionVerb = "crystallise-and-shatter",
		palette = {
			core = Color3.fromRGB(255, 255, 255),
			rim = Color3.fromRGB(140, 220, 255),
			deep = Color3.fromRGB(18, 58, 102),
			accent = Color3.fromRGB(205, 240, 255),
			silhouette = BLACK,
		},
		textures = tex({ "shard", "snowflake", "slash_arc", "ring_shockwave",
			"spark", "smoke", "glow", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 0.95,
		particleScale = 0.9,
		arcScale = 0.98,
		gravity = -9.0, -- shards fall hard
		drag = 0.15,
		soundFamily = "frost",
	},
	storm = {
		name = "storm",
		motif = "branching bolt",
		shapeAllowed = { "bolt", "spark" },
		shapeBanned = "slow drifting round particles",
		motionVerb = "strike-and-branch",
		palette = {
			core = Color3.fromRGB(255, 255, 240),
			rim = Color3.fromRGB(255, 214, 64),
			deep = Color3.fromRGB(70, 52, 6),
			accent = Color3.fromRGB(150, 190, 255),
			silhouette = BLACK,
		},
		textures = tex({ "bolt", "spark", "slash_arc", "ring_shockwave",
			"smoke", "glow", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 0.72, -- everything lands sooner
		particleScale = 0.85,
		arcScale = 1.04,
		gravity = -1.0,
		drag = 0.1,
		soundFamily = "storm",
	},
	void = {
		name = "void",
		motif = "collapsing ring",
		shapeAllowed = { "ring", "shard" },
		shapeBanned = "warm colours / outward-only bursts",
		motionVerb = "collapse-inward",
		palette = {
			core = Color3.fromRGB(240, 230, 255),
			rim = Color3.fromRGB(150, 90, 255),
			deep = Color3.fromRGB(26, 10, 54),
			accent = Color3.fromRGB(90, 230, 255),
			silhouette = BLACK,
		},
		textures = tex({ "shard", "blossom", "crescent", "slash_arc", "ring_shockwave",
			"smoke", "glow", "spark", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 1.18, -- dread is slow
		particleScale = 1.1,
		arcScale = 1.06,
		gravity = 0.0, -- pulled to centre by attractor, not gravity
		drag = 0.5,
		soundFamily = "void",
	},
	tide = {
		name = "tide",
		motif = "droplet crescent",
		shapeAllowed = { "droplet", "ring" },
		shapeBanned = "spikes/shards",
		motionVerb = "sweep-and-orbit",
		palette = {
			core = Color3.fromRGB(255, 255, 255),
			rim = Color3.fromRGB(60, 200, 230),
			deep = Color3.fromRGB(8, 62, 92),
			accent = Color3.fromRGB(170, 245, 225),
			silhouette = BLACK,
		},
		textures = tex({ "droplet", "crescent", "slash_arc", "ring_shockwave", "smoke",
			"glow", "spark", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 1.05,
		particleScale = 1.0,
		arcScale = 1.0,
		gravity = -3.5,
		drag = 0.55,
		soundFamily = "tide",
	},
	time = {
		name = "time",
		motif = "roman clock face",
		shapeAllowed = { "clock ring", "straight hand" },
		shapeBanned = "organic petals / soft smoke hero",
		motionVerb = "tick-pulse-and-rewind",
		palette = {
			core = Color3.fromRGB(255, 250, 230),
			rim = Color3.fromRGB(255, 196, 64),
			deep = Color3.fromRGB(92, 58, 8),
			accent = Color3.fromRGB(255, 226, 150),
			silhouette = BLACK,
		},
		textures = tex({ "clock_face", "clock_hand", "gear", "spark",
			"ring_shockwave", "slash_arc", "smoke", "glow", "vortex_spiral", "beam_core",
			"shield_dome", "rune_ring" }),
		timingScale = 0.9, -- ticks land on a grid, slightly urgent
		particleScale = 0.95,
		arcScale = 1.0,
		gravity = -6.0, -- golden sparks fall like filings
		drag = 0.25,
		soundFamily = "time",
	},
}

-- Canonical slot defaults (medium-effort protocol floors). deriveSlot
-- scales them by recipe, then re-applies floors and budget caps: a recipe
-- may make an effect bigger/slower, never smaller than readability or
-- heavier than its slot budget (M1 80, skill 120 peak live particles).
local SLOT_BASE: { [string]: SlotParams } = {
	m1 = {
		arcRadius = 4.6, arcBodyThick = 2.1, flashDiameter = 6.5,
		burstCount = 40, burstSize = 1.35,
		lightBrightness = 8, lightRange = 26,
		anticipationMs = 90, strikeMs = 120, afterglowMs = 420,
	},
	finisher = {
		arcRadius = 6.7, arcBodyThick = 2.8, flashDiameter = 9.0,
		burstCount = 56, burstSize = 1.6,
		lightBrightness = 10, lightRange = 32,
		anticipationMs = 160, strikeMs = 150, afterglowMs = 650,
	},
	skill = {
		arcRadius = 5.6, arcBodyThick = 2.4, flashDiameter = 8.0,
		burstCount = 64, burstSize = 1.5,
		lightBrightness = 9, lightRange = 30,
		anticipationMs = 280, strikeMs = 180, afterglowMs = 800,
	},
}

local SLOT_BUDGET: { [string]: number } = { m1 = 80, finisher = 80, skill = 120 }

local ThemeRecipes = {}

function ThemeRecipes.get(name: string): Recipe
	local recipe = RECIPES[name]
	assert(recipe, `ThemeRecipes: unknown theme "{name}"`)
	return recipe
end

function ThemeRecipes.names(): { string }
	local out = {}
	for name in RECIPES do
		table.insert(out, name)
	end
	table.sort(out)
	return out
end

-- Structural validation of a recipe row (custom themes included). Returns
-- a list of problems; empty = the row can drive generation + a kit.
function ThemeRecipes.validate(recipe: Recipe): { string }
	local problems: { string } = {}
	if #recipe.shapeAllowed ~= 2 then
		table.insert(problems, "shapeAllowed must hold exactly 2 shapes")
	end
	if recipe.shapeBanned == "" then
		table.insert(problems, "shapeBanned is empty (the ban is the identity)")
	end
	if recipe.motif == "" or recipe.motionVerb == "" then
		table.insert(problems, "motif and motionVerb are required")
	end
	if recipe.timingScale < 0.6 or recipe.timingScale > 1.4 then
		table.insert(problems, "timingScale outside 0.6..1.4 (beats stop reading)")
	end
	if recipe.particleScale < 0.5 or recipe.particleScale > 1.3 then
		table.insert(problems, "particleScale outside 0.5..1.3 (budget caps bind anyway)")
	end
	for _, required in { "slash_arc", "ring_shockwave", "glow" } do
		if recipe.textures[required] == nil then
			table.insert(problems, `textures missing core primitive "{required}"`)
		end
	end
	return problems
end

function ThemeRecipes.deriveSlot(recipe: Recipe, slot: string): SlotParams
	local base = SLOT_BASE[slot]
	assert(base, `ThemeRecipes: unknown slot "{slot}"`)
	local budget = SLOT_BUDGET[slot]
	return {
		-- Floors bind after scaling: arc Ø9.2 / flash Ø6.5 / light 8-26.
		arcRadius = math.max(4.6, base.arcRadius * recipe.arcScale),
		arcBodyThick = math.max(2.1, base.arcBodyThick * recipe.arcScale),
		flashDiameter = math.max(6.5, base.flashDiameter),
		-- Burst is one layer of the peak; cap it at 70% of slot budget so
		-- motif rain + debris + afterglow still fit the ledger.
		burstCount = math.min(
			math.floor(budget * 0.7),
			math.floor(base.burstCount * recipe.particleScale)
		),
		burstSize = math.max(1.35, base.burstSize),
		lightBrightness = math.max(8, base.lightBrightness),
		lightRange = math.max(26, base.lightRange),
		anticipationMs = math.floor(base.anticipationMs * recipe.timingScale),
		strikeMs = math.floor(base.strikeMs * recipe.timingScale),
		afterglowMs = math.floor(base.afterglowMs * recipe.timingScale),
	}
end

-- Colour script: gradient stops over a particle's life, derived from the
-- palette roles. Core exists only at t=0 (strike frame), rim carries the
-- body, deep owns the tail. Feed to ParticleEmitter.Color directly.
function ThemeRecipes.colorScript(recipe: Recipe): ColorSequence
	local p = recipe.palette
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, p.core),
		ColorSequenceKeypoint.new(0.18, p.rim),
		ColorSequenceKeypoint.new(0.65, p.accent),
		ColorSequenceKeypoint.new(1, p.deep),
	})
end


-- Timing curves: named, formula-defined, shared by every slot so a theme
-- feels like one animator. t in 0..1 -> shaped 0..1. Layer beats pick a
-- curve by JOB, never by taste: anticipation gathers (easeInQuad),
-- strike snaps (expoOut), shockwave expands then brakes (easeOutCubic),
-- afterglow decays (sineOut), pulse breathes (sineInOut), tick steps
-- (quantised -- time theme), collapse accelerates inward (easeInCubic).
local CURVES: { [string]: (number) -> number } = {
	easeInQuad = function(t) return t * t end,
	easeInCubic = function(t) return t * t * t end,
	easeOutCubic = function(t) local u = 1 - t return 1 - u * u * u end,
	expoOut = function(t) return if t >= 1 then 1 else 1 - 2 ^ (-10 * t) end,
	sineOut = function(t) return math.sin(t * math.pi / 2) end,
	sineInOut = function(t) return 0.5 - 0.5 * math.cos(t * math.pi) end,
	tick = function(t) return math.floor(t * 8) / 8 end, -- 8 steps, clockwork
	overshoot = function(t)
		local c = 1.70158
		local u = t - 1
		return 1 + (c + 1) * u * u * u + c * u * u
	end,
}

function ThemeRecipes.timingCurve(name: string, t: number): number
	local fn = CURVES[name]
	assert(fn, `ThemeRecipes: unknown timing curve "{name}"`)
	return fn(math.clamp(t, 0, 1))
end

-- Which curve each layer job uses (composition contract, Stage 6).
ThemeRecipes.LAYER_CURVES = {
	anticipation = "easeInQuad",
	flash = "expoOut",
	arc = "expoOut",
	particles = "easeOutCubic",
	shockwave = "easeOutCubic",
	debris = "sineOut",
	light = "expoOut",
	afterglow = "sineOut",
	pulse = "sineInOut",
	collapse = "easeInCubic",
}

-- Colour-script variants by phase. Strike script (colorScript) spends
-- the white core in the first 18% of life; ambient/afterglow scripts
-- never touch core (a glowing aura with white particles reads as a bug),
-- ground script is deep->silhouette for scorch/shadow layers.
function ThemeRecipes.colorScriptPhase(recipe: Recipe, phase: string): ColorSequence
	local p = recipe.palette
	if phase == "strike" then
		return ThemeRecipes.colorScript(recipe)
	elseif phase == "ambient" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, p.accent),
			ColorSequenceKeypoint.new(0.45, p.rim),
			ColorSequenceKeypoint.new(1, p.deep),
		})
	elseif phase == "ground" then
		return ColorSequence.new({
			ColorSequenceKeypoint.new(0, p.deep),
			ColorSequenceKeypoint.new(1, p.silhouette),
		})
	end
	error(`ThemeRecipes: unknown colour phase "{phase}"`)
end

-- Budget ledger for a derived slot at a quality tier. Peak = burst +
-- motif rain + debris + afterglow overlapping in the strike window.
-- Mobile screen cap is 450: one skill (<=120) + one M1 (80) + auras
-- (70) still leaves headroom; shedding order is debris -> afterglow ->
-- motif rain, NEVER arc/flash/ring (shape-only shedding).
local SCREEN_CAPS = { Low = 250, Mobile = 450, High = 800, Ultra = 1200 }
ThemeRecipes.SCREEN_CAPS = SCREEN_CAPS

function ThemeRecipes.budgetLedger(recipe: Recipe, slot: string, quality: number)
	local params = ThemeRecipes.deriveSlot(recipe, slot)
	local burst = math.floor(params.burstCount * quality)
	local motifRain = math.floor(28 * recipe.particleScale * quality)
	local debris = if quality >= 0.6 then math.floor(16 * quality) else 0
	local afterglow = math.floor(18 * quality)
	local peak = burst + motifRain + debris + afterglow
	local cap = SLOT_BUDGET[slot]
	return {
		burst = burst, motifRain = motifRain, debris = debris,
		afterglow = afterglow, peak = peak, cap = cap,
		withinCap = peak <= cap,
		mobileScreenShare = peak / SCREEN_CAPS.Mobile,
	}
end

return ThemeRecipes
