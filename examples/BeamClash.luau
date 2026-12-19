--!strict
--[[
	BeamClash — beam struggle with spring tug-of-war (client-side render).
	Server owns power values + winner; clients render the spring locally
	from replicated power. Never replicate the clash position per frame.

	Usage:
		local clash = BeamClash.start(handA, handB, {
			colorA = Color3.fromRGB(80, 170, 255),
			colorB = Color3.fromRGB(255, 70, 90),
			quality = 0.55,
			onBreakthrough = function(winner) end, -- "A" | "B"
		})
		clash.setPower(120, 80)  -- call when replicated power changes
		clash.stop()             -- collapse both beams, cleanup
]]

local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

-- READABILITY FLOORS (v1.5.0)
local READABILITY = {
	CORE_WIDTH = 0.9, -- white, always
	GLOW_WIDTH = 2.2, -- saturated
	GLOW_TRANSPARENCY = 0.45,
	ORB_DIAMETER = 4.5,
	ORB_MAX_DIAMETER = 7, -- never covers both fighters
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 30,
	SPARK_SIZE = 1.1,
	SCORCH_DIAMETER = 10,
	BREAKTHROUGH_RATIO = 0.85,
	BREAKTHROUGH_HOLD = 0.4,
}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(8, 8, 14)

export type Options = {
	colorA: Color3?,
	colorB: Color3?,
	quality: number?,
	onBreakthrough: ((string) -> ())?,
}
export type Handle = {
	setPower: (number, number) -> (),
	stop: () -> (),
}

local BeamClash = {}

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

-- Cylinder stretched between two points (axis = local X after roll).
local function stretch(p: Part, from: Vector3, to: Vector3, width: number)
	local mid = (from + to) / 2
	local length = (to - from).Magnitude
	p.Size = Vector3.new(length, width, width)
	p.CFrame = CFrame.lookAt(mid, to) * CFrame.Angles(0, math.pi / 2, 0)
end

local function makeBeam(parent: Instance, color: Color3): { shell: Part, glow: Part, core: Part }
	local shell = part(parent, BLACK, 0.7) -- daylight silhouette
	shell.Shape = Enum.PartType.Cylinder
	local glow = part(parent, color, READABILITY.GLOW_TRANSPARENCY)
	glow.Shape = Enum.PartType.Cylinder
	local core = part(parent, WHITE, 0.05)
	core.Shape = Enum.PartType.Cylinder
	return { shell = shell, glow = glow, core = core }
end

function BeamClash.start(fromA: Vector3, fromB: Vector3, options: Options?): Handle
	local opts: Options = options or {}
	local colorA = opts.colorA or Color3.fromRGB(80, 170, 255)
	local colorB = opts.colorB or Color3.fromRGB(255, 70, 90)
	local quality = math.clamp(opts.quality or 0.85, 0.2, 1)

	local root = Instance.new("Folder")
	root.Name = "BeamClash"
	root.Parent = workspace

	local beamA = makeBeam(root, colorA)
	local beamB = makeBeam(root, colorB)

	local orb = part(root, WHITE, 0.08)
	orb.Shape = Enum.PartType.Ball
	local orbGlow = part(root, colorA:Lerp(colorB, 0.5), 0.4)
	orbGlow.Shape = Enum.PartType.Ball

	local lightPart = part(root, WHITE, 1)
	local light = Instance.new("PointLight")
	light.Brightness = READABILITY.LIGHT_BRIGHTNESS
	light.Range = READABILITY.LIGHT_RANGE
	light.Shadows = false
	light.Parent = lightPart

	-- Perpendicular spark spray from the clash point.
	local sparkAnchor = part(root, WHITE, 1)
	local sparks = Instance.new("ParticleEmitter")
	sparks.Texture = "rbxassetid://0" -- replace: spark
	sparks.Color = ColorSequence.new(WHITE, colorA:Lerp(colorB, 0.5))
	sparks.Size = NumberSequence.new(READABILITY.SPARK_SIZE, 0.15)
	sparks.Transparency = NumberSequence.new(0.1, 1)
	sparks.LightEmission = 1
	sparks.LightInfluence = 0
	sparks.Speed = NumberRange.new(18, 34)
	sparks.Lifetime = NumberRange.new(0.3, 0.6)
	sparks.SpreadAngle = Vector2.new(180, 180)
	sparks.Rate = 90 * quality
	sparks.Parent = sparkAnchor

	-- Scorch disc under clash point (ground reaction).
	local scorch = part(root, BLACK, 0.45)
	scorch.Shape = Enum.PartType.Cylinder

	local powerA, powerB = 100, 100
	local clash = (fromA + fromB) / 2
	local velocity = Vector3.zero
	local breakthroughTimer = 0
	local finished = false
	local t = 0

	local connection: RBXScriptConnection
	connection = RunService.Heartbeat:Connect(function(dt)
		if finished then
			return
		end
		t += dt
		-- Spring tug-of-war: overshoot is the drama.
		local ratio = powerA / math.max(1, powerA + powerB)
		local target = fromA:Lerp(fromB, ratio)
		velocity += (target - clash) * 8 * dt
		velocity *= math.exp(-3.5 * dt)
		clash += velocity * dt

		local flicker = 1 + 0.12 * math.sin(t * 47) + 0.06 * math.sin(t * 113)
		local function draw(beam: { shell: Part, glow: Part, core: Part }, from: Vector3)
			stretch(beam.shell, from, clash, READABILITY.GLOW_WIDTH * 1.35 * flicker)
			stretch(beam.glow, from, clash, READABILITY.GLOW_WIDTH * flicker)
			stretch(beam.core, from, clash, READABILITY.CORE_WIDTH * flicker)
		end
		draw(beamA, fromA)
		draw(beamB, fromB)

		local orbSize = math.min(READABILITY.ORB_MAX_DIAMETER,
			READABILITY.ORB_DIAMETER * (1 + 0.1 * math.sin(t * 31)) + velocity.Magnitude * 0.05)
		orb.Size = Vector3.one * orbSize
		orb.CFrame = CFrame.new(clash)
		orbGlow.Size = Vector3.one * orbSize * 1.5
		orbGlow.CFrame = CFrame.new(clash)
		orbGlow.Color = colorA:Lerp(colorB, ratio)
		light.Color = orbGlow.Color
		lightPart.CFrame = CFrame.new(clash)
		sparkAnchor.CFrame = CFrame.new(clash)
		sparks.Rate = (60 + velocity.Magnitude * 4) * quality

		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local hit = workspace:Raycast(clash, Vector3.new(0, -60, 0), params)
		if hit then
			scorch.Size = Vector3.new(0.1, READABILITY.SCORCH_DIAMETER, READABILITY.SCORCH_DIAMETER)
			scorch.CFrame = CFrame.new(hit.Position + Vector3.new(0, 0.07, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			scorch.Transparency = 0.45
		else
			scorch.Transparency = 1
		end

		-- Breakthrough: sustained dominance ends the struggle.
		if ratio > READABILITY.BREAKTHROUGH_RATIO or ratio < 1 - READABILITY.BREAKTHROUGH_RATIO then
			breakthroughTimer += dt
			if breakthroughTimer >= READABILITY.BREAKTHROUGH_HOLD then
				finished = true
				local winner = if ratio > 0.5 then "A" else "B"
				local loserBeam = if winner == "A" then beamB else beamA
				local winnerBeam = if winner == "A" then beamA else beamB
				local winnerFrom = if winner == "A" then fromA else fromB
				local loserPos = if winner == "A" then fromB else fromA
				for _, p in { loserBeam.shell, loserBeam.glow, loserBeam.core } do
					TweenService:Create(p, TweenInfo.new(0.15), { Transparency = 1 }):Play()
				end
				-- Winner beam punches through to the loser position.
				local startClash = clash
				local startT = os.clock()
				local punch: RBXScriptConnection
				punch = RunService.Heartbeat:Connect(function()
					local a = math.min(1, (os.clock() - startT) / 0.18)
					local tip = startClash:Lerp(loserPos, a)
					stretch(winnerBeam.glow, winnerFrom, tip, READABILITY.GLOW_WIDTH * 1.4)
					stretch(winnerBeam.core, winnerFrom, tip, READABILITY.CORE_WIDTH * 1.4)
					stretch(winnerBeam.shell, winnerFrom, tip, READABILITY.GLOW_WIDTH * 1.8)
					if a >= 1 then
						punch:Disconnect()
					end
				end)
				sparks.Rate = 0
				sparks:Emit(math.floor(80 * quality) + 20)
				if opts.onBreakthrough then
					opts.onBreakthrough(winner) -- impact frame / hit-stop / damage hook
				end
				connection:Disconnect()
				Debris:AddItem(root, 0.9)
			end
		else
			breakthroughTimer = 0
		end
	end)

	return {
		setPower = function(a: number, b: number)
			powerA, powerB = math.max(0, a), math.max(0, b)
		end,
		stop = function()
			if finished then
				return
			end
			finished = true
			connection:Disconnect()
			for _, child in root:GetDescendants() do
				if child:IsA("BasePart") and child.Transparency < 1 then
					TweenService:Create(child, TweenInfo.new(0.3), { Transparency = 1 }):Play()
				elseif child:IsA("ParticleEmitter") then
					child.Enabled = false
				end
			end
			Debris:AddItem(root, 0.8)
		end,
	}
end

return BeamClash
