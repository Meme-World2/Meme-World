-- Plays the Blender clips on the wolf bones and the R6 joints. Runs on every client, for every rider.
local folder = script.Parent
local Config = require(folder.Config)
local Shared = require(folder.Shared)
local Skeleton = require(folder.Clips.Skeleton)

local BONES = #Skeleton.Bones
local QUATS = BONES + 6 -- wolf bones, torso, five limbs
local FRAME_BYTES = QUATS * 8 + 18
local SIZE = QUATS * 4 + 9
local LIMBS = {
	{ "Neck", Vector3.new(0, 1, 0) },
	{ "Left Shoulder", Vector3.new(-1, 0.5, 0) },
	{ "Right Shoulder", Vector3.new(1, 0.5, 0) },
	{ "Left Hip", Vector3.new(-1, -1, 0) },
	{ "Right Hip", Vector3.new(1, -1, 0) },
}

local lut = buffer.create(256)
for i = 1, 64 do
	local alphabet = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
	buffer.writeu8(lut, string.byte(alphabet, i), i - 1)
end
local function decode(text: string): buffer
	local src = buffer.fromstring(text)
	local groups = buffer.len(src) // 4
	local out = buffer.create(groups * 3)
	for i = 0, groups - 1 do
		local n = 0
		for j = 0, 3 do
			n = n * 64 + buffer.readu8(lut, buffer.readu8(src, i * 4 + j))
		end
		buffer.writeu8(out, i * 3, n // 65536)
		buffer.writeu8(out, i * 3 + 1, n // 256 % 256)
		buffer.writeu8(out, i * 3 + 2, n % 256)
	end
	return out
end

local clips = {}
local function clip(name: string)
	local c = clips[name]
	if not c then
		local m = require(folder.Clips[name])
		c = { Frames = m.Frames, Fps = m.Fps, Loop = m.Loop, TakeOff = m.TakeOff, Land = m.Land, Data = decode(m.Data) }
		clips[name] = c
	end
	return c
end

-- Adds one clip at a (fractional, zero based) frame to the pose, with a weight.
local function add(pose: { number }, name: string, frame: number, weight: number)
	local c = clip(name)
	local n = c.Frames
	if c.Loop then
		frame = frame % n
	else
		frame = math.clamp(frame, 0, n - 1)
	end
	local f0 = math.floor(frame)
	local u = frame - f0
	local f1 = if c.Loop then (f0 + 1) % n else math.min(f0 + 1, n - 1)
	local data, a, b = c.Data, f0 * FRAME_BYTES, f1 * FRAME_BYTES
	local read = buffer.readi16
	for i = 0, QUATS - 1 do
		local w0, x0, y0, z0 = read(data, a), read(data, a + 2), read(data, a + 4), read(data, a + 6)
		local w1, x1, y1, z1 = read(data, b), read(data, b + 2), read(data, b + 4), read(data, b + 6)
		a += 8
		b += 8
		local v = if w0 * w1 + x0 * x1 + y0 * y1 + z0 * z1 < 0 then -u else u
		local k = 1 - u
		w0, x0, y0, z0 = w0 * k + w1 * v, x0 * k + x1 * v, y0 * k + y1 * v, z0 * k + z1 * v
		local p = i * 4
		local s = weight / 32767
		if pose[p + 1] * w0 + pose[p + 2] * x0 + pose[p + 3] * y0 + pose[p + 4] * z0 < 0 then
			s = -s
		end
		pose[p + 1] += w0 * s
		pose[p + 2] += x0 * s
		pose[p + 3] += y0 * s
		pose[p + 4] += z0 * s
	end
	for i = 1, 9 do
		pose[QUATS * 4 + i] += (read(data, a) * (1 - u) + read(data, b) * u) * weight / 1000
		a += 2
		b += 2
	end
end

local function rot(pose, i): CFrame
	local p = i * 4
	local w, x, y, z = pose[p + 1], pose[p + 2], pose[p + 3], pose[p + 4]
	local m = math.sqrt(w * w + x * x + y * y + z * z)
	if m < 1e-6 then
		return CFrame.identity
	end
	return CFrame.new(0, 0, 0, x / m, y / m, z / m, w / m)
end
local function vec(pose, i): Vector3
	local p = QUATS * 4 + i * 3
	return Vector3.new(pose[p + 1], pose[p + 2], pose[p + 3])
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local Rig = {}
Rig.__index = Rig

function Rig.new(char: Model, isLocal: boolean)
	local wolf = char:FindFirstChild("MountWolf")
	local part = wolf and wolf:FindFirstChild("Wolf")
	local root = char:FindFirstChild("HumanoidRootPart")
	local torso = char:FindFirstChild("Torso")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local joint = part and part:FindFirstChild("WolfJoint")
	local rootJoint = root and root:FindFirstChild("RootJoint")
	if not (part and torso and hum and joint and rootJoint) then
		return nil
	end
	local fit = Shared.fit(part)
	if not fit then
		return nil
	end
	local bones = {}
	for i, b in Skeleton.Bones do
		local bone = fit.Bones[Shared.key(b.Name)]
		bones[i] = { Bone = bone, K = fit.Rot:Inverse() * Shared.rest(bone).Rotation }
	end
	local limbs = {}
	for i, l in LIMBS do
		limbs[i] = { Joint = torso:FindFirstChild(l[1]), Pivot = CFrame.new(l[2]) }
	end
	return setmetatable({
		Char = char, Part = part, Root = root, Hum = hum, Joint = joint, RootJoint = rootJoint,
		Bones = bones, Limbs = limbs, Scale = fit.Scale, IsLocal = isLocal,
		Weights = {}, Frame = { Idle = 0, Walk = 0, Run = 0, Sneak = 0, Jump = 0, Mount = 0 },
		Seated = char:GetAttribute("MountPhase") == "Ride",
		JumpSeen = char:GetAttribute("MountJump") or 0,
		RideTime = 0, Control = 0, Pose = table.create(SIZE, 0),
	}, Rig)
end

function Rig:StartJump()
	if not self.Jump then
		self.Jump = { Stage = "Windup", Time = 0 }
	end
end

-- Returns the wanted clip while riding, advancing the jump and the walk cycles.
function Rig:Move(dt: number): string
	local v = self.Root.AssemblyLinearVelocity
	local count = self.Char:GetAttribute("MountJump") or 0
	if count ~= self.JumpSeen then
		self.JumpSeen = count
		if not self.IsLocal then
			self:StartJump()
		end
	end
	local speed = Vector3.new(v.X, 0, v.Z).Magnitude
	local mode = self.Char:GetAttribute("MountMode") or "Walk"
	for _, m in { "Walk", "Run", "Sneak" } do
		if (self.Weights[m] or 0) > 0 or m == mode then
			self.Frame[m] += dt * clip(m).Fps * math.clamp(speed / Config.NaturalSpeed[m], 0.4, 2.2)
		end
	end
	self.Frame.Idle += dt * clip("Idle").Fps

	local jump = clip("Jump")
	local up, down = jump.TakeOff * jump.Fps, jump.Land * jump.Fps
	if not self.Jump and v.Y < -25 then
		self.Jump = { Stage = "Air", Time = 0, U = 0.6, Still = 0 }
	end
	local j = self.Jump
	if j then
		j.Time += dt
		if j.Stage == "Windup" then
			self.Frame.Jump = up * math.min(j.Time / Config.JumpWindup, 1)
			if j.Time >= Config.JumpWindup then
				j.Stage, j.Time, j.U, j.Still = "Air", 0, 0, 0
				if self.IsLocal then
					self.Hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
					self.Hum:ChangeState(Enum.HumanoidStateType.Jumping)
				end
			end
		elseif j.Stage == "Air" then
			local v0 = math.sqrt(2 * workspace.Gravity * Config.JumpHeight)
			if j.Time > 0.05 then
				j.U = math.max(j.U, math.clamp((v0 - v.Y) / (2 * v0), 0, 1))
			end
			self.Frame.Jump = up + (down - up) * j.U
			j.Still = if math.abs(v.Y) < 2 then j.Still + dt else 0
			if j.Time > 0.12 and j.Still > 0.05 then
				j.Stage = "Land"
				self.Frame.Jump = down
				if self.IsLocal then
					self.Hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false)
				end
			end
		else
			self.Frame.Jump += dt * jump.Fps * 1.2
			if self.Frame.Jump >= (if speed > 1 then down + 5 else jump.Frames - 1) then
				self.Jump = nil
			end
		end
	end
	if self.Jump then
		return "Jump"
	end
	return if speed > 0.6 then mode else "Idle"
end

function Rig:Step(dt: number)
	local char, root = self.Char, self.Root
	local phase = char:GetAttribute("MountPhase")
	local origin = char:GetAttribute("MountOrigin") :: CFrame
	local t = workspace:GetServerTimeNow() - (char:GetAttribute("MountStart") or 0)
	local pose, weights = self.Pose, self.Weights
	local want, fade, sink = "Idle", 0.22, 0

	if phase == "Summon" then
		local f = math.clamp(t * Shared.Fps * Config.SummonSpeed, 0, Shared.RideAt - 1)
		self.SummonFrame = f
		self.Frame.Summon, self.Frame.Mount = f, f - Shared.MountAt
		table.clear(weights)
		local m = smooth((f - Shared.MountAt) / 10)
		weights.Summon, weights.Mount = 1 - m, m
		want = nil
	elseif phase == "Ride" then
		self.RideTime += dt
		want = self:Move(dt)
		if want == "Jump" then
			fade = 0.1
		end
	elseif phase == "Dismount" then
		self.Frame.Mount = math.max(Shared.OffFrom - t * Shared.Fps * Shared.OffSpeed, Shared.OffTo)
		want = "Mount"
	else
		self.Frame.Idle += dt * clip("Idle").Fps
		sink = -9 * smooth(t / Shared.SinkTime)
	end

	if want then
		weights[want] = weights[want] or 0
		for k, w in weights do
			w = math.clamp(w + (if k == want then dt else -dt) / fade, 0, 1)
			weights[k] = if w <= 0 and k ~= want then nil else w
		end
	end
	local total = 0
	for _, w in weights do
		total += w
	end
	for i = 1, SIZE do
		pose[i] = 0
	end
	if total <= 0 then
		add(pose, "Idle", self.Frame.Idle, 1)
	else
		for k, w in weights do
			if w > 0 then
				add(pose, k, self.Frame[k], w / total)
			end
		end
	end

	-- Where the wolf stands: a fixed spot, or under the player once seated.
	if phase ~= "Ride" then
		self.Seated = false
		self.RideTime = 0
	elseif not self.Seated then
		self.Seated = self.RideTime > 0.6 or (root.Position - (origin * Skeleton.RideHRP).Position).Magnitude < 1.5
	end
	local seat = root.CFrame * Skeleton.RideHRP:Inverse()
	local base = if self.Seated then seat else origin
	self.Joint.Transform = (root.CFrame * self.Joint.C0):Inverse() * base
		* CFrame.new(0, sink + Config.WolfHeight, 0)

	for i, b in self.Bones do
		local shift = if i == 1 then vec(pose, 0) elseif i == 2 then vec(pose, 1) else Vector3.zero
		local inv = b.K:Inverse()
		b.Bone.Transform = CFrame.new(inv * (shift * self.Scale)) * (inv * rot(pose, i - 1) * b.K)
	end

	-- Rider. Control fades between the game's own animation and ours.
	local control = if phase == "Dismiss" then -1 else 1
	self.Control = math.clamp(self.Control + control * dt / 0.25, 0, 1)
	local c = smooth(self.Control)
	if c > 0 or not self.Released then
		local torso = base * CFrame.new(vec(pose, 2)) * rot(pose, BONES)
		local rj = self.RootJoint
		local target = rj.C0:Inverse() * (root.CFrame:Inverse() * torso) * rj.C1
		if phase == "Dismiss" then
			target = self.LastRoot or CFrame.identity
		else
			self.LastRoot = target
		end
		rj.Transform = CFrame.identity:Lerp(target, c)
		for i, l in self.Limbs do
			local joint = l.Joint
			if joint then
				local x = l.Pivot * rot(pose, BONES + i) * l.Pivot:Inverse() * joint.C0 * joint.C1:Inverse()
				local goal = joint.C0:Inverse() * x * joint.C1
				if phase == "Dismiss" then
					goal = l.Last or goal
				else
					l.Last = goal
				end
				joint.Transform = joint.Transform:Lerp(goal, c)
			end
		end
		self.Released = c <= 0
	end

	-- Keep the player's camera gliding while the character is moved onto and off the saddle.
	if self.IsLocal then
		if phase == "Summon" or (phase == "Ride" and not self.Seated) then
			local u = smooth(((self.SummonFrame or 0) - Shared.MountAt) / (Shared.RideAt - Shared.MountAt))
			local p = (origin * Skeleton.SummonHRP).Position:Lerp((origin * Skeleton.RideHRP).Position, u)
			self.Hum.CameraOffset = root.CFrame:PointToObjectSpace(p)
		elseif phase == "Dismount" then
			local u = smooth(t * Shared.Fps * Shared.OffSpeed / (Shared.OffFrom - Shared.OffTo))
			local p = (origin * Skeleton.RideHRP).Position:Lerp((origin * Skeleton.GroundHRP).Position, u)
			self.Hum.CameraOffset = root.CFrame:PointToObjectSpace(p)
		else
			self.Hum.CameraOffset = Vector3.zero
		end
	end
	self.Part.Transparency = 0
end

function Rig:Destroy()
	if self.Hum.Parent and self.Hum.Health > 0 then
		self.RootJoint.Transform = CFrame.identity
		if self.IsLocal then
			self.Hum.CameraOffset = Vector3.zero
		end
	end
end

return Rig
