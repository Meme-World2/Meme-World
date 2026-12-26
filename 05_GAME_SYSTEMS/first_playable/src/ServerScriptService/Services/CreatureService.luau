-- สร้าง ลบ และค้นหาสัตว์ ไม่รู้จักดาเมจหรือการจับ
local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Creatures = require(ReplicatedStorage.Data.Creatures)
local Rules = require(ReplicatedStorage.Rules)

export type Creature = {
	species: string,
	model: Model,
	root: BasePart,
	humanoid: Humanoid,
	owner: Player?,
	home: CFrame,
	target: Model?, -- แก้ผ่าน setTarget เท่านั้น
	walkSpeed: number, -- ความเร็วปกติ ใช้คืนค่าหลังพุ่ง
	readyAt: { [string]: number }, -- เวลาเซิร์ฟเวอร์ที่ท่าใช้ได้อีก
	action: {}?, -- มีค่าระหว่างออกท่า
	queued: string?, -- ท่าที่สั่งไว้
	needStepBack: boolean,
	stepUntil: number?,
	nextAttack: number, -- ใช้กับมอนป่าเท่านั้น
	stuck: number,
	knockedUntil: number?, -- มีค่าเมื่อมอนป่าน็อค
	lastPosition: Vector3?,
}

local CreatureService = {}
local all: { [Model]: Creature } = {}

local function addPart(model: Model, name: string, size: Vector3, color: Color3, offset: CFrame, root: BasePart?)
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = if root then root.CFrame * offset else offset
	if root then
		part.CanCollide = false
		part.Massless = true
		local weld = Instance.new("WeldConstraint")
		weld.Part0, weld.Part1 = root, part
		weld.Parent = part
	end
	part.Parent = model
	return part
end

function CreatureService.spawn(species: string, cframe: CFrame, owner: Player?): Creature
	local data = Creatures[species]
	assert(data, "ไม่รู้จักสัตว์: " .. tostring(species))

	local model = Instance.new("Model")
	model.Name = species
	local root = addPart(model, "HumanoidRootPart", Vector3.new(3, 2.5, 3), data.color, cframe)
	addPart(model, "Head", Vector3.new(2.4, 1.4, 2.4), data.color, CFrame.new(0, 1.9, 0), root)
	for _, x in { -0.6, 0.6 } do
		-- ตาสองข้างไม่เท่ากันให้ดูเพี้ยน
		local size = if x < 0 then 1 else 0.7
		addPart(model, "Eye", Vector3.new(size, size, 0.3), Color3.new(1, 1, 1), CFrame.new(x, 2, -1.25), root)
		addPart(model, "Pupil", Vector3.new(0.3, 0.3, 0.2), Color3.new(0, 0, 0), CFrame.new(x, 1.9, -1.4), root)
	end
	model.PrimaryPart = root

	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R15 -- ให้ HipHeight นับจากก้น root ตัวผู้เล่นยังเป็น R6
	humanoid.HipHeight = 0.2
	humanoid.RequiresNeck = false
	humanoid.BreakJointsOnDeath = false
	humanoid.MaxHealth = data.maxHealth
	humanoid.Health = data.maxHealth
	humanoid.WalkSpeed = if owner then math.max(data.walkSpeed, 20) else data.walkSpeed -- คู่หูต้องตามผู้เล่น (16) ทัน
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOn
	humanoid.DisplayName = if owner then `{data.displayName} ({owner.DisplayName})` else data.displayName
	humanoid.Parent = model

	model:SetAttribute("Species", species)
	if owner then
		model:SetAttribute("OwnerId", owner.UserId)
	else
		humanoid:SetStateEnabled(Enum.HumanoidStateType.Dead, false) -- เลือดหมดแล้วน็อค ไม่ตาย
		CollectionService:AddTag(model, "WildCreature")
	end
	CollectionService:AddTag(model, "Creature")
	local fightTarget = Instance.new("ObjectValue") -- ให้เครื่องผู้เล่นรู้ว่าสู้กับตัวไหน
	fightTarget.Name = "FightTarget"
	fightTarget.Parent = model
	model.Parent = workspace
	root:SetNetworkOwner(nil) -- เซิร์ฟเวอร์คุมการเคลื่อนไหว

	local creature: Creature = {
		species = species,
		model = model,
		root = root,
		humanoid = humanoid,
		owner = owner,
		home = cframe,
		target = nil,
		walkSpeed = humanoid.WalkSpeed,
		readyAt = {},
		action = nil,
		queued = nil,
		needStepBack = false,
		stepUntil = nil,
		nextAttack = 0,
		stuck = 0,
		lastPosition = nil,
	}
	all[model] = creature
	return creature
end

function CreatureService.remove(creature: Creature)
	all[creature.model] = nil
	creature.model:Destroy()
end

function CreatureService.get(model: Model): Creature?
	return all[model]
end

function CreatureService.getAll()
	return all
end

function CreatureService.isActive(creature: Creature): boolean
	return all[creature.model] == creature and creature.humanoid.Health > 0
end

-- ที่เดียวที่แก้ stepUntil ระหว่างถอยปิด AutoRotate จะได้ไม่หันหลังให้คู่ต่อสู้
function CreatureService.setStep(creature: Creature, untilTime: number?)
	creature.stepUntil = untilTime
	creature.humanoid.AutoRotate = untilTime == nil
end

function CreatureService.setTarget(creature: Creature, model: Model?)
	if creature.target == model then return end
	creature.target = model
	creature.queued = nil
	creature.needStepBack = true
	CreatureService.setStep(creature, nil)
	local value = creature.model:FindFirstChild("FightTarget") :: ObjectValue?
	if value then value.Value = model end
end

-- ยกเลิกท่าที่กำลังออกหรือที่สั่งไว้ รอบที่ค้างอยู่เห็นว่า action เปลี่ยนแล้วจะหยุดเอง
function CreatureService.cancelAction(creature: Creature)
	creature.action = nil
	creature.queued = nil
	CreatureService.setStep(creature, nil)
	creature.model:SetAttribute("Casting", nil)
	creature.humanoid.WalkSpeed = creature.walkSpeed
	creature.humanoid:MoveTo(creature.root.Position)
end

-- มอนสู้กับมอนเท่านั้น: มอนเราสู้มอนป่าที่ยังไม่น็อค มอนป่าสู้มอนที่มีเจ้าของ
function CreatureService.validTarget(creature: Creature): Creature?
	local other = creature.target and all[creature.target]
	if not other or not CreatureService.isActive(other) then return nil end
	if (creature.owner == nil) == (other.owner == nil) then return nil end
	return other
end

function CreatureService.isFighting(creature: Creature): boolean
	if creature.target then return true end
	for _, other in all do
		if other.target == creature.model then return true end
	end
	return false
end

-- หันหน้าแนวราบ ข้ามถ้าหันถูกอยู่แล้ว จะได้ไม่ตั้ง CFrame ทุกรอบ
function CreatureService.face(creature: Creature, position: Vector3)
	local origin = creature.root.Position
	local flat = Vector3.new(position.X, origin.Y, position.Z)
	if (flat - origin).Magnitude < 0.1 then return end
	if creature.root.CFrame.LookVector:Dot((flat - origin).Unit) < 0.98 then
		creature.root.CFrame = CFrame.lookAt(origin, flat)
	end
end

function CreatureService.knockOut(creature: Creature)
	creature.knockedUntil = workspace:GetServerTimeNow() + Rules.KNOCKOUT_SECONDS
	creature.humanoid.Health = 0 -- ปิด Dead แล้ว TakeDamage ทำให้ติดลบได้
	CreatureService.cancelAction(creature)
	CreatureService.setTarget(creature, nil)
	creature.model:SetAttribute("KnockedUntil", creature.knockedUntil) -- ให้เครื่องผู้เล่นนับถอยหลัง
end

function CreatureService.companionOf(player: Player): Creature?
	for _, creature in all do
		if creature.owner == player then
			return creature
		end
	end
	return nil
end

-- knocked = true หาเฉพาะตัวที่น็อคและยังไม่หมดเวลา, false หาเฉพาะตัวที่ยังสู้ได้
function CreatureService.nearestWild(position: Vector3, range: number, knocked: boolean): Creature?
	local best, bestDistance = nil, range
	local now = workspace:GetServerTimeNow()
	for _, creature in all do
		local matches = if knocked then Rules.isKnocked(creature.knockedUntil, now) else CreatureService.isActive(creature)
		if not creature.owner and matches then
			local distance = (creature.root.Position - position).Magnitude
			if distance <= bestDistance then
				best, bestDistance = creature, distance
			end
		end
	end
	return best
end

return CreatureService
