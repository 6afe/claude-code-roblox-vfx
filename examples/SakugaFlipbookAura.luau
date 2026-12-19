--!strict
--[[
	SakugaFlipbookAura.luau (v1.14.1) — CLIENT-side runtime for the drawn flipbooks.

	Every texture is DRAWN by examples/sakuga_flipbook.py (first principles, any
	theme; no premade packs). This module only PLAYS the drawings, stepped:
	  body / inner / backer : BillboardGui ImageLabel, ImageRectOffset stepped
	                          (exact holds; never tweened), behind the character.
	                          Each billboard is adorned to its OWN invisible anchored
	                          part (client-only, in the Camera) moved behind the rig
	                          every frame. Studio 2026-12-17: a BillboardGui adorned to
	                          the HumanoidRootPart is depth-sorted at the root, so a
	                          StudsOffsetWorldSpace "behind" offset still drew OVER the
	                          character (a probe 4 studs behind hid the whole rig).
	  tongue (back + front) : ParticleEmitter Grid4x4 OneShot, FlipbookBlendFrames
	                          = false (instant swap = sakuga step), rising
	  crackle               : ParticleEmitter Grid4x4 Loop 15 fps, 8/16 cells empty
	  ground                : ParticleEmitter Grid4x4 OneShot, Emit(1) on eruption
	  burst                 : BillboardGui stepped by BURST_SCHEDULE (ms per cell)
	  flash / impact        : ScreenGui: white drawing, then inverted frame (aura
	                          drawing tinted black on white) — 1 drawing each

	Roblox facts used (docs 2026-12): FlipbookFramerate max 30; OneShot ignores
	framerate and spreads frames over Lifetime; FlipbookBlendFrames false swaps
	frames instantly; TextureContent / ImageContent accept Content (asset URI or
	EditableImage via Content.fromObject).

	Uploading the sheets is the OWNER's decision: no uploads (owner, 2026-12-17). The 7
	gold uploads of v1.14.1 were archived by the owner; Studio tests use the local content
	folder (rbxasset:// path or EditableImage Content), see
	examples/textures/sakuga_flipbooks/gold/asset_ids.json.
	Honest scope: ran in a Studio Client playtest (R15, night lobby); device FPS UNTESTED.
]]

local Lighting = game:GetService("Lighting")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local SakugaFlipbookAura = {}

local CELL, GRID = 256, 4
local N = GRID * GRID

-- Transformation beats (ms). MUST match TRANSFORM_TIMING in sakuga_flipbook.py.
SakugaFlipbookAura.TIMING = {
	{ beat = "calm", ms = 400 },
	{ beat = "gather", ms = 600 },
	{ beat = "anticipation", ms = 160 },
	{ beat = "flash", ms = 42 },
	{ beat = "impact", ms = 42 },
	{ beat = "smear", ms = 42 },
	{ beat = "eruption", ms = 500 },
	{ beat = "settle", ms = 250 },
	{ beat = "sustain", ms = 0 }, -- loops until stop()
}

-- Burst sheet cells per beat (cell index, ms). Holds = longer ms on one cell.
SakugaFlipbookAura.BURST_SCHEDULE = {
	gather = { { 0, 150 }, { 1, 150 }, { 2, 150 }, { 3, 150 } }, -- on 3s/4s
	anticipation = { { 4, 160 } }, -- squash hold x2
	smear = { { 7, 42 } }, -- 1 drawing
	eruption = { { 8, 125 }, { 9, 125 }, { 10, 125 }, { 11, 125 } }, -- on 3s
	settle = { { 12, 62 }, { 13, 62 }, { 14, 63 }, { 15, 63 } }, -- on 1s/2s
}

-- Drawings per second for the body/inner loop (anime: on 1s = 24, on 2s = 12, on 3s = 8).
SakugaFlipbookAura.DPS = { gather = 8, anticipation = 8, smear = 24, eruption = 24, settle = 12, sustain = 12 }
SakugaFlipbookAura.SCALE = { gather = 0.45, anticipation = 0.4, smear = 1.25, eruption = 1.08, settle = 1.04, sustain = 1.0 }

SakugaFlipbookAura.READABILITY = {
	BODY_STUDS = 12, INNER_STUDS = 10.5, BURST_STUDS = 10, HIT_STOP_MS = 75,
	SHAKE_TRAUMA = 0.55, FOV_PUNCH = -6, BACK_OFFSET = 1.5,
}

export type Sheet = string | Content
export type Sheets = {
	tongue: Sheet, body: Sheet, inner: Sheet, backer: Sheet?,
	crackle: Sheet, ground: Sheet, burst: Sheet,
}
export type Options = {
	quality: number?, -- 1 desktop, 0.6 mobile
	brightScene: boolean?, -- nil = auto from Lighting.ClockTime
	onHitStop: ((ms: number) -> ())?, onShake: ((trauma: number) -> ())?,
	onFovPunch: ((deg: number) -> ())?, onPose: ((pose: string) -> ())?,
	onBeat: ((beat: string) -> ())?,
}
export type Handle = { stop: () -> (), beat: () -> string }

local function isUploaded(s: Sheet?): boolean
	if s == nil then return false end
	if typeof(s) == "string" then
		return s ~= "" and s ~= "rbxassetid://0"
	end
	return true
end

local function setImage(label: ImageLabel, s: Sheet)
	if typeof(s) == "string" then label.Image = s else label.ImageContent = s :: Content end
end

local function setTexture(e: ParticleEmitter, s: Sheet)
	if typeof(s) == "string" then e.Texture = s else e.TextureContent = s :: Content end
end

local function cellOffset(i: number): Vector2
	local c = i % N
	return Vector2.new((c % GRID) * CELL, math.floor(c / GRID) * CELL)
end

-- Invisible anchored part a billboard is adorned to; moved behind the rig every frame.
local function anchorPart(name: string): BasePart
	local p = Instance.new("Part")
	p.Name = "SakugaAnchor_" .. name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = Vector3.new(0.2, 0.2, 0.2)
	p.Parent = workspace.CurrentCamera -- client-only, never replicated
	return p
end

local function billboard(parent: Instance, adornee: BasePart, name: string, studs: number, sheet: Sheet,
	brightness: number): (BillboardGui, ImageLabel)
	local g = Instance.new("BillboardGui")
	g.Name = name
	g.Adornee = adornee -- an anchorPart, never the root (depth bug, see header)
	g.Size = UDim2.fromScale(studs, studs) -- scale units on a BillboardGui = studs
	g.LightInfluence = 0
	g.Brightness = brightness
	g.AlwaysOnTop = false -- depth tested: character in front stays readable
	g.ResetOnSpawn = false
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromScale(1, 1)
	img.ImageRectSize = Vector2.new(CELL, CELL)
	img.ImageRectOffset = cellOffset(0)
	img.ResampleMode = Enum.ResamplerMode.Default
	setImage(img, sheet)
	img.Parent = g
	g.Parent = parent
	return g, img
end

local function emitter(parent: Instance, sheet: Sheet, props: { [string]: any }): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	setTexture(e, sheet)
	e.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	e.FlipbookBlendFrames = false -- instant swap: stepped drawings, never crossfaded
	e.LightInfluence = 0
	e.LightEmission = 1
	e.Orientation = Enum.ParticleOrientation.FacingCameraWorldUp -- tongues stay upright
	e.Rotation = NumberRange.new(0)
	e.RotSpeed = NumberRange.new(0)
	e.Rate = 0
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

-- Particle budget arithmetic: rate x max lifetime + bursts. Mobile cap 450 (plugin canon).
function SakugaFlipbookAura.budgetLedger(quality: number?)
	local q = quality or 1
	local rows = {
		{ "tongue back", 14 * q * 1.4 }, { "tongue front", 7 * q * 1.4 },
		{ "tongue eruption burst", 24 * q }, { "crackle", 3 * q * 0.6 }, { "ground", 1 },
	}
	local total = 0
	for _, r in rows do total += r[2] end
	return { rows = rows, peak = math.ceil(total), cap = 450, billboards = 4, sheetsMB = (q < 1) and 7 or 28 }
end

function SakugaFlipbookAura.audit(sheets: Sheets, quality: number?)
	local out = {}
	for _, k in { "tongue", "body", "inner", "crackle", "ground", "burst" } do
		if not isUploaded((sheets :: any)[k]) then
			table.insert(out, k .. ": UNUPLOADED (ask the owner before uploading; use EditableImage Content in Studio)")
		end
	end
	local led = SakugaFlipbookAura.budgetLedger(quality)
	table.insert(out, ("budget peak %d / cap %d particles"):format(led.peak, led.cap))
	local sum = 0
	for _, b in SakugaFlipbookAura.TIMING do sum += b.ms end
	table.insert(out, ("transformation %d ms before sustain"):format(sum))
	return out
end

function SakugaFlipbookAura.play(character: Model, sheets: Sheets, opts: Options?): Handle
	local o: Options = opts or {}
	local q = o.quality or 1
	local R = SakugaFlipbookAura.READABILITY
	local root = character:WaitForChild("HumanoidRootPart") :: BasePart
	local hum = character:FindFirstChildOfClass("Humanoid")
	local feetY = -(root.Size.Y / 2 + (if hum then hum.HipHeight else 2))
	local player = Players.LocalPlayer
	local guiParent: Instance = if player then player:WaitForChild("PlayerGui") else character
	local bright = if o.brightScene ~= nil then o.brightScene else (Lighting.ClockTime > 6.5 and Lighting.ClockTime < 17.5)

	local folder = Instance.new("Folder")
	folder.Name = "SakugaAura"
	folder.Parent = character

	-- billboards (behind the character, stepped)
	local anchors: { [string]: BasePart } = {
		body = anchorPart("Body"), inner = anchorPart("Inner"), burst = anchorPart("Burst"),
	}
	local backerG, backerI
	if bright and sheets.backer then
		anchors.backer = anchorPart("Backer")
		backerG, backerI = billboard(folder, anchors.backer, "Backer", R.BODY_STUDS, sheets.backer :: Sheet, 1)
	end
	local bodyG, bodyI = billboard(folder, anchors.body, "Body", R.BODY_STUDS, sheets.body, 1.6)
	local innerG, innerI = billboard(folder, anchors.inner, "Inner", R.INNER_STUDS, sheets.inner, 2.2)
	local burstG, burstI = billboard(folder, anchors.burst, "Burst", R.BURST_STUDS, sheets.burst, 2)
	for _, g in { backerG, bodyG, innerG, burstG } do
		if g then g.Enabled = false end
	end

	-- emitters on a feet attachment
	local feet = Instance.new("Attachment")
	feet.Name = "SakugaFeet"
	feet.Position = Vector3.new(0, feetY, 0)
	feet.Parent = root
	local chest = Instance.new("Attachment")
	chest.Name = "SakugaChest"
	chest.Position = Vector3.new(0, 1, 0)
	chest.Parent = root
	local up = Enum.NormalId.Top
	local tongueBack = emitter(feet, sheets.tongue, {
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot, Lifetime = NumberRange.new(1.1, 1.4),
		Speed = NumberRange.new(2.2, 3.0), EmissionDirection = up, SpreadAngle = Vector2.new(8, 8),
		Size = NumberSequence.new(3.2), ZOffset = -1.5,
	})
	local tongueFront = emitter(feet, sheets.tongue, {
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot, Lifetime = NumberRange.new(1.1, 1.4),
		Speed = NumberRange.new(2.2, 3.0), EmissionDirection = up, Size = NumberSequence.new(2.7),
		Transparency = NumberSequence.new(0.5), ZOffset = 0.6,
	})
	local crackle = emitter(chest, sheets.crackle, {
		FlipbookMode = Enum.ParticleFlipbookMode.Loop, FlipbookFramerate = NumberRange.new(15),
		FlipbookStartRandom = true, Lifetime = NumberRange.new(0.6), Speed = NumberRange.new(0),
		Size = NumberSequence.new(6.5), Rotation = NumberRange.new(0, 180), ZOffset = 0.8,
	})
	local ground = emitter(feet, sheets.ground, {
		FlipbookMode = Enum.ParticleFlipbookMode.OneShot, Lifetime = NumberRange.new(0.7),
		Speed = NumberRange.new(0), Size = NumberSequence.new(14), ZOffset = 0.4,
	})

	-- screen layer for FLASH / IMPACT (1 drawing each)
	local screen = Instance.new("ScreenGui")
	screen.Name = "SakugaImpact"
	screen.IgnoreGuiInset = true
	screen.ResetOnSpawn = false
	screen.DisplayOrder = 50
	screen.Enabled = false
	local white = Instance.new("Frame")
	white.Size = UDim2.fromScale(1, 1)
	white.BackgroundColor3 = Color3.new(1, 1, 1)
	white.BorderSizePixel = 0
	white.Parent = screen
	local sil = Instance.new("ImageLabel")
	sil.BackgroundTransparency = 1
	sil.AnchorPoint = Vector2.new(0.5, 1)
	sil.ImageColor3 = Color3.new(0, 0, 0) -- aura drawing tinted black = inverted impact frame
	sil.ImageRectSize = Vector2.new(CELL, CELL)
	setImage(sil, sheets.body)
	sil.Parent = white
	screen.Parent = guiParent

	-- state machine: one Heartbeat clock, everything stepped from it
	local t0 = os.clock()
	local beatIdx, beatStart = 1, t0
	local alive = true
	local current = "calm"
	local lastBodyDrawing = -1
	local ringAngle = 0
	local cam = workspace.CurrentCamera

	local function enter(beat: string)
		current = beat
		if o.onBeat then o.onBeat(beat) end
		if beat == "gather" then
			if o.onPose then o.onPose("crouch") end
			bodyG.Enabled, innerG.Enabled, burstG.Enabled = true, true, true
			if backerG then backerG.Enabled = true end
		elseif beat == "flash" then
			screen.Enabled = true
			white.BackgroundTransparency = 0.15
			sil.Visible = false
			if o.onHitStop then o.onHitStop(R.HIT_STOP_MS) end
		elseif beat == "impact" then
			white.BackgroundTransparency = 0
			sil.Visible = true
			if o.onShake then o.onShake(R.SHAKE_TRAUMA) end
			if o.onFovPunch then o.onFovPunch(R.FOV_PUNCH) end
		elseif beat == "smear" then
			screen.Enabled = false
			if o.onPose then o.onPose("burst") end
		elseif beat == "eruption" then
			ground:Emit(1)
			tongueBack:Emit(math.floor(24 * q))
			tongueBack.Rate, tongueFront.Rate, crackle.Rate = 14 * q, 7 * q, 3 * q
		elseif beat == "sustain" then
			burstG.Enabled = false
		end
	end

	local conn: RBXScriptConnection
	conn = RunService.RenderStepped:Connect(function()
		if not alive then return end
		local now = os.clock()
		local b = SakugaFlipbookAura.TIMING[beatIdx]
		if b.ms > 0 and (now - beatStart) * 1000 >= b.ms then
			beatIdx += 1
			beatStart = now
			enter(SakugaFlipbookAura.TIMING[beatIdx].beat)
		end
		local inBeat = (now - beatStart) * 1000
		-- body/inner/backer: drawing index from beat dps (stepped), scale per beat (stepped)
		local dps = SakugaFlipbookAura.DPS[current]
		if dps then
			local d = math.floor((now - t0) * dps) % N
			if d ~= lastBodyDrawing then
				lastBodyDrawing = d
				bodyI.ImageRectOffset = cellOffset(d)
				innerI.ImageRectOffset = cellOffset(d + 5) -- inner boils on its own offset
				if backerI then backerI.ImageRectOffset = cellOffset(d) end -- lockstep with body
				sil.ImageRectOffset = cellOffset(d)
				-- tongues come from a ring: jump the feet attachment to a new ring point per drawing (stepped)
				ringAngle += 2.4
				local r = 1.7
				feet.Position = Vector3.new(math.cos(ringAngle) * r * 0.6, feetY, math.sin(ringAngle) * r * 0.3)
			end
			local s = SakugaFlipbookAura.SCALE[current] or 1
			if current == "settle" then
				s = ({ 1.08, 1.04, 1.0 })[math.min(3, math.floor(inBeat / 84) + 1)]
			end
			bodyG.Size = UDim2.fromScale(R.BODY_STUDS * s, R.BODY_STUDS * s)
			innerG.Size = UDim2.fromScale(R.INNER_STUDS * s, R.INNER_STUDS * s)
			if backerG then backerG.Size = bodyG.Size end
		end
		-- keep billboards BEHIND the character, cell bottom on the feet: move the anchor parts
		cam = workspace.CurrentCamera
		if cam then
			local look = cam.CFrame.LookVector
			local flat = Vector3.new(look.X, 0, look.Z)
			local back = if flat.Magnitude > 1e-3 then flat.Unit * R.BACK_OFFSET else Vector3.zero
			local s = bodyG.Size.X.Scale
			local base = root.Position
			anchors.body.CFrame = CFrame.new(base + back + Vector3.new(0, feetY + s / 2 - 0.35, 0))
			anchors.inner.CFrame = CFrame.new(base + back * 0.8 + Vector3.new(0, feetY + innerG.Size.X.Scale / 2 - 0.2, 0))
			if anchors.backer then
				anchors.backer.CFrame = CFrame.new(base + back * 1.1 + Vector3.new(0, feetY + s / 2 - 0.35, 0))
			end
			anchors.burst.CFrame = CFrame.new(base + back * 0.5 + Vector3.new(0, 0.6, 0))
			if sil.Visible then
				local p, onScreen = cam:WorldToViewportPoint(root.Position + Vector3.new(0, feetY, 0))
				local top = cam:WorldToViewportPoint(root.Position + Vector3.new(0, feetY + R.BODY_STUDS * 1.3, 0))
				local hpx = math.abs(p.Y - top.Y)
				sil.Position = UDim2.fromOffset(p.X, p.Y)
				sil.Size = UDim2.fromOffset(hpx, hpx)
				sil.Visible = onScreen
			end
		end
		-- burst sheet: exact per-cell ms schedule
		local sched = SakugaFlipbookAura.BURST_SCHEDULE[current]
		if sched then
			local acc = 0
			for _, cellMs in sched do
				acc += cellMs[2]
				if inBeat < acc then
					burstI.ImageRectOffset = cellOffset(cellMs[1])
					break
				end
			end
			local big = current == "smear"
			burstG.Size = UDim2.fromScale(if big then 14 else R.BURST_STUDS, if big then 14 else R.BURST_STUDS)
		end
	end)
	enter("calm")

	local handle: Handle = {
		stop = function()
			alive = false
			conn:Disconnect()
			-- collapse: emitters stop, live tongues finish their drawn death (OneShot)
			tongueBack.Rate, tongueFront.Rate, crackle.Rate = 0, 0, 0
			for _, g in { bodyG, innerG, burstG, backerG } do
				if g then g.Enabled = false end
			end
			screen:Destroy()
			task.delay(1.5, function()
				folder:Destroy(); feet:Destroy(); chest:Destroy()
				for _, a in anchors do a:Destroy() end
			end)
		end,
		beat = function() return current end,
	}
	if not isUploaded(sheets.body) then
		warn("[SakugaFlipbookAura] sheets UNUPLOADED — ask the owner before uploading; using given Content")
	end
	return handle
end

return SakugaFlipbookAura
