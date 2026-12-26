-- ระบบขี่หมาฝั่งเซิร์ฟเวอร์: เรียก ขี่ และลง ท่าทางเล่นที่เครื่องผู้เล่นตาม attribute ของตัวละคร
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local folder = ReplicatedStorage.WolfMount
local Config = require(folder.Config)
local Shared = require(folder.Shared)
local Skeleton = require(folder.Clips.Skeleton)
local CombatService = require(script.Parent.CombatService)
local CreatureService = require(script.Parent.CreatureService)
local feedback = ReplicatedStorage.Remotes.Feedback

type Ride = {
	char: Model, hum: Humanoid, root: BasePart, wolf: Model?,
	saved: { [string]: any }, lock: boolean, busy: boolean,
}

local MountService = {}
local rides: { [Player]: Ride } = {}
local template: Model? = nil

local function say(player: Player, text: string)
	feedback:FireClient(player, "Message", text)
end

-- เลิกจำการขี่ และคืนปุ่มล็อกเมาส์
local function release(player: Player, ride: Ride)
	if rides[player] ~= ride then return end
	rides[player] = nil
	player.DevEnableMouseLock = ride.lock
end

local function restore(ride: Ride)
	for name, value in ride.saved do
		(ride.hum :: any)[name] = value
	end
end

local function rayParams(player: Player, char: Model): RaycastParams
	local ignore: { Instance } = { char }
	local companion = CreatureService.companionOf(player)
	if companion then table.insert(ignore, companion.model) end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignore
	return params
end

-- พื้นใต้จุดนี้ต้องสูงใกล้เคียงกับ height
local function hasFloor(position: Vector3, height: number, params: RaycastParams): boolean
	local top = Vector3.new(position.X, height + 4, position.Z)
	local hit = workspace:Raycast(top, Vector3.new(0, -6, 0), params)
	return hit ~= nil and math.abs(hit.Position.Y - height) <= 1.5
end

local function flat(root: BasePart): CFrame
	local _, yaw = root.CFrame:ToOrientation()
	return CFrame.new(root.Position) * CFrame.Angles(0, yaw, 0)
end

local function setPhase(char: Model, phase: string, origin: CFrame?)
	if origin then char:SetAttribute("MountOrigin", origin) end
	char:SetAttribute("MountStart", workspace:GetServerTimeNow())
	char:SetAttribute("MountPhase", phase)
end

local function summon(player: Player, char: Model, root: BasePart)
	local hum = char:FindFirstChildOfClass("Humanoid") :: Humanoid
	if not template then return say(player, "The wolf isn't available right now") end
	if hum.RigType ~= Enum.HumanoidRigType.R6 then return say(player, "Riding needs an R6 avatar") end
	if hum.Sit then return say(player, "Stand up first") end

	local origin = flat(root) * Skeleton.SummonHRP:Inverse()
	local params = rayParams(player, char)
	local wall = workspace:Raycast(root.Position, (origin.Position + Vector3.new(0, 4, 0) - root.Position) * 1.3, params)
	if wall or not hasFloor(origin.Position, origin.Position.Y, params) then
		return say(player, "Not enough room here. Find open, flat ground")
	end

	local ride: Ride = {
		char = char, hum = hum, root = root, wolf = nil, busy = true, lock = player.DevEnableMouseLock,
		saved = {
			WalkSpeed = hum.WalkSpeed, HipHeight = hum.HipHeight, UseJumpPower = hum.UseJumpPower,
			JumpHeight = hum.JumpHeight, JumpPower = hum.JumpPower, AutoRotate = hum.AutoRotate,
		},
	}
	rides[player] = ride
	hum.Died:Once(function() release(player, ride) end)

	root.Anchored = true
	hum:UnequipTools()
	hum.AutoRotate = false
	player.DevEnableMouseLock = false -- Shift ใช้วิ่งตอนขี่

	local wolf = template:Clone()
	ride.wolf = wolf
	local part = wolf.PrimaryPart :: BasePart
	part.Transparency = 1 -- เครื่องผู้เล่นเปิดให้เห็นหลังจัดท่าเฟรมแรก
	local joint = Instance.new("Motor6D")
	joint.Name = "WolfJoint"
	joint.Part0, joint.Part1 = root, part
	joint.C0 = Skeleton.RideHRP:Inverse() * CFrame.new(0, Config.WolfHeight, 0)
	joint.C1 = (Shared.fit(part) :: any).Origin
	joint.Parent = part
	wolf.Parent = char

	char:SetAttribute("MountMode", "Walk")
	char:SetAttribute("MountJump", 0)
	setPhase(char, "Summon", origin)
	task.wait(Shared.RideAt / (Shared.Fps * Config.SummonSpeed))
	if rides[player] ~= ride or not char.Parent then return end

	hum.HipHeight = ride.saved.HipHeight + Skeleton.RideHRP.Y - 3
	hum.WalkSpeed = Config.Speed.Walk
	hum.UseJumpPower = false
	hum.JumpHeight = Config.JumpHeight
	root.CFrame = origin * Skeleton.RideHRP
	char:SetAttribute("MountPhase", "Ride")
	root.Anchored = false
	root:SetNetworkOwner(player)
	ride.busy = false
end

local function dismount(player: Player, ride: Ride)
	local char, root = ride.char, ride.root
	local origin = flat(root) * Skeleton.RideHRP:Inverse()
	local ground = origin * Skeleton.GroundHRP
	local params = rayParams(player, char)
	local blocked = workspace:Blockcast(CFrame.new(root.Position), Vector3.new(2, 3.5, 2), ground.Position - root.Position, params)
	if blocked or not hasFloor(ground.Position, origin.Position.Y, params) then
		return say(player, "Not enough room to get off here")
	end

	ride.busy = true
	root.Anchored = true
	setPhase(char, "Dismount", origin)
	task.wait((Shared.OffFrom - Shared.OffTo) / Shared.Fps / Shared.OffSpeed)
	if rides[player] ~= ride or not char.Parent then return end

	restore(ride)
	root.CFrame = ground
	setPhase(char, "Dismiss")
	root.Anchored = false
	root:SetNetworkOwner(player)
	task.wait(Shared.SinkTime)
	if ride.wolf then ride.wolf:Destroy() end
	char:SetAttribute("MountPhase", nil)
	release(player, ride)
end

-- เรียกหมา หรือลงถ้าขี่อยู่
function MountService.toggle(player: Player)
	local char, root = CombatService.livingCharacter(player)
	if not char or not root then return end
	local ride = rides[player]
	if ride and ride.char ~= char then -- ได้ตัวละครใหม่โดยไม่ได้ตาย
		release(player, ride)
		ride = nil :: any
	end
	if ride and ride.busy then return end

	local ok, err
	if ride then
		ok, err = pcall(dismount, player, ride)
	else
		ok, err = pcall(summon, player, char, root)
	end
	if ok then return end
	warn("[MountService]", err)
	local broken = rides[player]
	if not broken then return end
	if broken.wolf then broken.wolf:Destroy() end
	restore(broken)
	root.Anchored = false
	char:SetAttribute("MountPhase", nil)
	release(player, broken)
end

local function riding(player: Player): Ride?
	local ride = rides[player]
	return if ride and not ride.busy and ride.char == player.Character then ride else nil
end

function MountService.setMode(player: Player, mode: any)
	local ride = riding(player)
	if not ride or type(mode) ~= "string" or not Config.Speed[mode] then return end
	ride.char:SetAttribute("MountMode", mode)
	ride.hum.WalkSpeed = Config.Speed[mode]
end

function MountService.jump(player: Player)
	local ride = riding(player)
	if ride then ride.char:SetAttribute("MountJump", (ride.char:GetAttribute("MountJump") or 0) + 1) end
end

function MountService.forget(player: Player)
	rides[player] = nil
end

-- เตรียมหมาต้นแบบจากโมเดล SnowWolf ที่ import ไว้ใน ReplicatedStorage
function MountService.start()
	local source = Shared.findWolf(ReplicatedStorage)
	if not source then
		warn("[MountService] ไม่พบ SnowWolf ใน ReplicatedStorage ให้ import SnowWolf.fbx ก่อน")
		return
	end
	local part = source:Clone()
	part.Name = "Wolf"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Massless = false, false, false, false, true
	for _, child in part:GetDescendants() do
		if child:IsA("JointInstance") or child:IsA("WeldConstraint") then child:Destroy() end
	end
	local model = Instance.new("Model")
	model.Name = "MountWolf"
	part.Parent = model
	model.PrimaryPart = part

	local fit = Shared.fit(part)
	if fit and math.abs(fit.Scale - 1) > 0.01 then
		model:ScaleTo(1 / fit.Scale)
		fit = Shared.fit(part)
	end
	if not fit then
		warn("[MountService] กระดูกหมาไม่ครบ ให้ import SnowWolf.fbx ใหม่")
		return
	end
	if fit.Error > 0.3 then
		warn("[MountService] โครงกระดูกหมาไม่ตรงกับอนิเมชัน ให้ import SnowWolf.fbx ใหม่ด้วยค่าเริ่มต้น")
	end
	template = model
end

return MountService
