-- Timing and rig maths used by both the server and the client.
local Skeleton = require(script.Parent.Clips.Skeleton)
local Shared = {}

Shared.Fps = 30
Shared.MountAt = 200 -- Mount starts on this frame of the summon, 10 frames of overlap
Shared.RideAt = 335
Shared.OffFrom, Shared.OffTo, Shared.OffSpeed = 100, 34, 1.4 -- dismount = end of Mount played backwards
Shared.SinkTime = 1.4

function Shared.key(name: string): string
	return (string.gsub(string.lower(name), "%W", ""))
end

-- The mesh part that owns the wolf bones, whatever the importer called it.
function Shared.findWolf(root: Instance): BasePart?
	for _, d in root:GetDescendants() do
		if d:IsA("Bone") and Shared.key(d.Name) == "fronttoel" then
			return d:FindFirstAncestorWhichIsA("BasePart")
		end
	end
	return nil
end

function Shared.bones(part: BasePart): { [string]: Bone }
	local out = {}
	for _, d in part:GetDescendants() do
		if d:IsA("Bone") then
			out[Shared.key(d.Name)] = d
		end
	end
	return out
end

local function rest(bone: Bone): CFrame
	local cf = bone.CFrame
	local p = bone.Parent
	while p and p:IsA("Bone") do
		cf = p.CFrame * cf
		p = p.Parent
	end
	return cf
end
Shared.rest = rest

-- Finds how the imported mesh is turned, moved and scaled compared with the Blender rig.
-- Returns nil while bones are still missing.
function Shared.fit(part: BasePart)
	local bones = Shared.bones(part)
	local pos = {}
	for _, b in Skeleton.Bones do
		if not bones[Shared.key(b.Name)] then
			return nil
		end
		pos[b.Name] = b.Pos
	end
	local function at(name)
		return rest(bones[Shared.key(name)]).Position
	end
	local a, b, c = "tail1", "head", "frontToe.L"
	local canon = CFrame.lookAt(pos[a], pos[b], pos[a] - pos[c])
	local mesh = CFrame.lookAt(at(a), at(b), at(a) - at(c))
	local scale = (at(b) - at(a)).Magnitude / (pos[b] - pos[a]).Magnitude
	local rot = mesh.Rotation * canon.Rotation:Inverse()
	local origin = CFrame.new(mesh * (canon:PointToObjectSpace(Vector3.zero) * scale)) * rot
	local err = (origin * (pos["rearToe.R"] * scale) - at("rearToe.R")).Magnitude / scale
	return { Bones = bones, Scale = scale, Rot = rot, Origin = origin, Error = err }
end

return Shared
