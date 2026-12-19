--!strict
--[[
	SlashComboTrails — data-driven slash combo: blade Trails (rim + white
	core), tapered arc segments, afterimage ghosts, finisher impact frame.
	Combat code owns input buffering/damage; this module owns the look and
	fires onStrike(index) exactly on each flash frame. See
	skills/anime-ultimate-systems + anime-vfx-composition.

	Usage:
		local combo = SlashComboTrails.new(character, bladePart, {
			color = Color3.fromRGB(90, 200, 255), quality = 0.55,
			onStrike = function(i) end,
		})
		combo.playHit(1) -- call from animation marker / combat state
		combo.destroy()
]]

local TweenService = game:GetService("TweenService")
local Debris = game:GetService("Debris")

-- READABILITY FLOORS (v1.5.0) — arc Ø9-12 vs ~5-stud character
local READABILITY = {
	ARC_RADIUS = 4.6,
	ARC_BODY_THICK = 2.1,
	ARC_CORE_THICK = 0.75,
	ARC_LIFE = 0.34,
	FLASH_DIAMETER = 6.5,
	LIGHT_BRIGHTNESS = 8,
	LIGHT_RANGE = 26,
	BURST_COUNT = 40,
	BURST_SIZE = 1.35,
	TRAIL_LIFETIME = 0.22,
	GHOST_LIFE = 0.25,
}

local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.fromRGB(8, 8, 14)

-- Combo table: finisher is a different row, not "hit 3 but louder".
local COMBO = {
	{ roll = -35, scale = 1.0, trailWidth = 1.0, hitStop = 0.04, ghosts = 2 },
	{ roll = 40, scale = 1.05, trailWidth = 1.1, hitStop = 0.05, ghosts = 3 },
	{ roll = -80, scale = 1.15, trailWidth = 1.25, hitStop = 0.06, ghosts = 3 },
	{ roll = 0, scale = 1.45, trailWidth = 1.6, hitStop = 0.09, ghosts = 5 }, -- finisher
}

export type Options = {
	color: Color3?,
	quality: number?,
	reduceFlash: boolean?,
	onStrike: ((number) -> ())?,
	onHitStop: ((number) -> ())?, -- seconds; wire to ImpactFrame.hitStop
}
export type Combo = {
	playHit: (number) -> (),
	destroy: () -> (),
}

local SlashComboTrails = {}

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

local function makeTrail(blade: BasePart, color: Color3, width: number, transparency: number): Trail
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, -blade.Size.Y / 2, 0)
	a0.Parent = blade
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, blade.Size.Y / 2, 0)
	a1.Parent = blade
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Color = ColorSequence.new(color)
	trail.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, transparency),
		NumberSequenceKeypoint.new(1, 1),
	})
	trail.WidthScale = NumberSequence.new({
		NumberSequenceKeypoint.new(0, width),
		NumberSequenceKeypoint.new(1, 0),
	})
	trail.Lifetime = READABILITY.TRAIL_LIFETIME
	trail.FaceCamera = true
	trail.LightEmission = 1
	trail.Parent = blade
	return trail
end

function SlashComboTrails.new(character: Model, blade: BasePart, options: Options?): Combo
	local opts: Options = options or {}
	local color = opts.color or Color3.fromRGB(90, 200, 255)
	local quality = math.clamp(opts.quality or 0.85, 0.2, 1)
	local rootPart = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	assert(rootPart, "SlashComboTrails: no HumanoidRootPart")

	-- Rim trail + thinner white core trail; silhouette trail behind.
	local rimTrail = makeTrail(blade, color, 1, 0.25)
	local coreTrail = makeTrail(blade, WHITE, 0.45, 0.05)
	local shellTrail = makeTrail(blade, BLACK, 1.3, 0.55)
	shellTrail.LightEmission = 0
	local trails = { rimTrail, coreTrail, shellTrail }
	for _, trail in trails do
		trail.Enabled = false
	end

	local function spawnGhosts(count: number)
		if quality < 0.4 then
			return -- Low tier: afterimages cut first
		end
		local n = math.max(1, math.floor(count * quality))
		for g = 1, n do
			task.delay(g * 0.03, function()
				if not rootPart.Parent then
					return
				end
				local ghostFolder = Instance.new("Folder")
				ghostFolder.Parent = workspace
				for _, child in character:GetChildren() do
					if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and child.Transparency < 1 then
						local copy = part(ghostFolder, color, 0.55)
						copy.Size = child.Size
						copy.CFrame = child.CFrame
						TweenService:Create(copy, TweenInfo.new(READABILITY.GHOST_LIFE),
							{ Transparency = 1 }):Play()
					end
				end
				Debris:AddItem(ghostFolder, READABILITY.GHOST_LIFE + 0.1)
			end)
		end
	end

	local function spawnArc(hit: typeof(COMBO[1]))
		if not rootPart.Parent then
			return
		end
		local folder = Instance.new("Folder")
		folder.Parent = workspace
		local center = rootPart.Position + rootPart.CFrame.LookVector * 3.2 + Vector3.new(0, 0.4, 0)
		local base = CFrame.lookAt(center, center + rootPart.CFrame.LookVector)
			* CFrame.Angles(0, 0, math.rad(hit.roll))
		local radius = READABILITY.ARC_RADIUS * hit.scale
		local segments = 18
		for i = 1, segments do
			local a0 = -1.15 + (i - 1) / segments * 2.3
			local a1 = -1.15 + i / segments * 2.3
			local amid = (a0 + a1) / 2
			-- Taper: thick in the middle, needle at both ends.
			local taper = math.sin((i - 0.5) / segments * math.pi)
			local pos = base * Vector3.new(math.cos(amid) * radius, math.sin(amid) * radius, 0)
			local segLen = radius * (a1 - a0) * 1.1
			local function segment(col: Color3, thick: number, transp: number, zOff: number)
				local p = part(folder, col, transp)
				p.Size = Vector3.new(segLen, thick * taper + 0.05, 0.12)
				p.CFrame = CFrame.lookAt(pos + base.LookVector * zOff, pos + base.LookVector * (zOff + 1))
					* CFrame.Angles(0, 0, amid + math.pi / 2)
				TweenService:Create(p, TweenInfo.new(READABILITY.ARC_LIFE, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Transparency = 1 }):Play()
			end
			segment(BLACK, READABILITY.ARC_BODY_THICK * 1.25 * hit.scale, 0.5, -0.18) -- silhouette
			segment(color, READABILITY.ARC_BODY_THICK * hit.scale, 0.12, 0) -- rim/body
			segment(WHITE, READABILITY.ARC_CORE_THICK * hit.scale, 0.02, 0.1) -- white core
			if quality >= 0.6 then -- chromatic ghosts cut before floors
				segment(Color3.fromRGB(255, 60, 80), READABILITY.ARC_BODY_THICK * 0.8, 0.7, -0.3)
				segment(Color3.fromRGB(60, 220, 255), READABILITY.ARC_BODY_THICK * 0.8, 0.7, 0.3)
			end
		end

		-- Flash + light + burst on the strike frame.
		local flash = part(folder, WHITE, if opts.reduceFlash then 0.55 else 0.08)
		flash.Shape = Enum.PartType.Ball
		flash.CFrame = CFrame.new(center)
		flash.Size = Vector3.one * 1.5
		TweenService:Create(flash, TweenInfo.new(0.18, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
			{ Size = Vector3.one * READABILITY.FLASH_DIAMETER * hit.scale, Transparency = 1 }):Play()

		local lightPart = part(folder, WHITE, 1)
		lightPart.CFrame = CFrame.new(center)
		local light = Instance.new("PointLight")
		light.Color = color
		light.Brightness = READABILITY.LIGHT_BRIGHTNESS
		light.Range = READABILITY.LIGHT_RANGE
		light.Shadows = false
		light.Parent = lightPart
		TweenService:Create(light, TweenInfo.new(0.3), { Brightness = 0 }):Play()

		local burst = Instance.new("ParticleEmitter")
		burst.Texture = "rbxassetid://0" -- replace: spark
		burst.Color = ColorSequence.new(WHITE, color)
		burst.Size = NumberSequence.new(READABILITY.BURST_SIZE, 0.15)
		burst.Transparency = NumberSequence.new(0.1, 1)
		burst.LightEmission = 1
		burst.LightInfluence = 0
		burst.Speed = NumberRange.new(16, 30)
		burst.Lifetime = NumberRange.new(0.35, 0.65)
		burst.SpreadAngle = Vector2.new(180, 180)
		burst.Rate = 0
		burst.Parent = lightPart
		burst:Emit(math.floor(READABILITY.BURST_COUNT * quality) + 14)

		-- Ground impact ring + disc (world reaction).
		local params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		local groundHit = workspace:Raycast(center, Vector3.new(0, -30, 0), params)
		if groundHit then
			local ringPart = part(folder, color, 0.2)
			ringPart.Shape = Enum.PartType.Cylinder
			ringPart.CFrame = CFrame.new(groundHit.Position + Vector3.new(0, 0.1, 0)) * CFrame.Angles(0, 0, math.pi / 2)
			ringPart.Size = Vector3.new(0.35, 3, 3)
			TweenService:Create(ringPart, TweenInfo.new(0.45, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
				{ Size = Vector3.new(0.35, 14 * hit.scale, 14 * hit.scale), Transparency = 1 }):Play()
		end
		Debris:AddItem(folder, 1.4)
	end

	return {
		playHit = function(index: number)
			local hit = COMBO[math.clamp(index, 1, #COMBO)]
			for _, trail in trails do
				trail.Enabled = true
			end
			rimTrail.WidthScale = NumberSequence.new(hit.trailWidth, 0)
			task.delay(0.28, function()
				for _, trail in trails do
					trail.Enabled = false
				end
			end)
			spawnGhosts(hit.ghosts)
			spawnArc(hit)
			if opts.onStrike then
				opts.onStrike(index)
			end
			if opts.onHitStop then
				opts.onHitStop(hit.hitStop)
			end
		end,
		destroy = function()
			for _, trail in trails do
				trail:Destroy()
			end
		end,
	}
end

return SlashComboTrails
