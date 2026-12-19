--!strict
-- Local presentation only. Pass an existing Attachment and an authorized texture ID.
local Fx = {}
local live=0
local function skipped() end
local profiles = {
	aura = { 6, 18, 3 },
	explosion = { 10, 24, 1 },
	slash = { 7, 30, 1 },
	beam = { 8, 24, 1 },
	heal = { 5, 18, 2 },
	sakura = { 8, 16, 2 },
	time = { 9, 24, 1 },
}
function Fx.play(anchor, kind, texture, scale)
	assert(anchor:IsA("Attachment") and anchor.Parent, "Parent the attachment first")
	local p = assert(profiles[kind], "Unknown effect")
	assert(type(texture) == "string" and texture:match("^rbxassetid://[1-9]%d*$"), "Use approved image ID")
	scale = scale or 1
	assert(scale > 0 and scale <= 4, "Invalid visual scale")
	local loop = p[3] > 1
	local duration = 16 * p[3] / p[2]
	if live>=8 then return skipped,0 end
    local camera=workspace.CurrentCamera
    if camera and anchor.Parent then
        local distance=(camera.CFrame.Position-anchor.WorldPosition).Magnitude
        if distance>110 or (distance>60 and live>=4) then return skipped,0 end
    end
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Phoenix_" .. kind
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = texture
	emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.Grid4x4
	emitter.FlipbookMode = if loop then Enum.ParticleFlipbookMode.Loop else Enum.ParticleFlipbookMode.OneShot
	emitter.FlipbookStartRandom = false
	emitter.FlipbookFramerate = NumberRange.new(p[2])
	emitter.Lifetime = NumberRange.new(duration)
	emitter.Speed = NumberRange.new(0)
	emitter.Acceleration = Vector3.zero
	emitter.VelocityInheritance = 0
	emitter.LockedToPart = loop or kind == "beam"
	emitter.Size = NumberSequence.new(p[1] * scale)
	emitter.LightInfluence = 0
	emitter.LightEmission = 0.28
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if loop then 1 else 0),
		NumberSequenceKeypoint.new(0.08, 0),
		NumberSequenceKeypoint.new(0.82, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Parent = anchor
	live+=1
	local stopped = false
	local function cancel()
		if stopped then
			return
		end
		stopped = true
		live-=1
		emitter:Destroy()
	end
	task.delay(duration + 0.15, cancel)
	emitter:Emit(1)
	return cancel, duration
end
return Fx
