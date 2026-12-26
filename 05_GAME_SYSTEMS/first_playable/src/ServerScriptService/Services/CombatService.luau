-- ตัดสินดาเมจทั้งหมด ผู้เล่นตีเองไม่ได้ ทำได้แค่สั่งมอนของตัวเอง
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Creatures = require(ReplicatedStorage.Data.Creatures)
local Rules = require(ReplicatedStorage.Rules)
local CreatureService = require(script.Parent.CreatureService)
local feedback = ReplicatedStorage.Remotes.Feedback

local CombatService = {}

function CombatService.livingCharacter(player: Player): (Model?, BasePart?)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid and root and humanoid.Health > 0 then
		return character, root :: BasePart
	end
	return nil, nil
end

-- ระบบอาวุธในอนาคตเรียกฟังก์ชันนี้ หลังตรวจบนเซิร์ฟเวอร์ว่าผู้เล่นมีอาวุธ
function CombatService.damage(target: CreatureService.Creature, attacker: Model, amount: number)
	if not CreatureService.isActive(target) then return end
	target.humanoid:TakeDamage(amount)
	if target.humanoid.Health <= 0 then
		if target.owner then -- มอนเราแพ้: เลิกสู้ ระหว่างรอเกิดใหม่
			CreatureService.cancelAction(target)
			CreatureService.setTarget(target, nil)
		else
			CreatureService.knockOut(target)
		end
	elseif CreatureService.get(attacker) then
		-- มอนป่าเอาคืนเอง มอนเราเข้าสู้เมื่อผู้เล่นสั่งเท่านั้น เรียกกลับแล้วต้องไม่วกกลับไปสู้
		if not target.owner and not CreatureService.validTarget(target) then
			CreatureService.setTarget(target, attacker)
		end
		if target.target then
			target.needStepBack = true
		end
	end
	feedback:FireAllClients("Hit", target.root.Position, amount)
end

-- มอนของผู้เล่นที่พร้อมรับคำสั่ง
local function readyCompanion(player: Player): (CreatureService.Creature?, BasePart?)
	local _, root = CombatService.livingCharacter(player)
	if not root then return nil, nil end
	local companion = CreatureService.companionOf(player)
	if not companion or not CreatureService.isActive(companion) then
		feedback:FireClient(player, "Message", "Your creature is resting")
		return nil, nil
	end
	return companion, root
end

local function startFight(player: Player, companion: CreatureService.Creature, root: BasePart): boolean
	local wild = CreatureService.nearestWild(root.Position, Rules.ORDER_RANGE, false)
	if not wild then
		local knocked = CreatureService.nearestWild(root.Position, Rules.ORDER_RANGE, true)
		feedback:FireClient(player, "Message", if knocked then "It's knocked out. Catch it!" else "No wild creatures nearby")
		return false
	end
	CreatureService.setTarget(companion, wild.model)
	return true
end

-- กดครั้งแรกเข้าสู้ กดอีกครั้งเรียกกลับ
function CombatService.toggleFight(player: Player): boolean
	local companion, root = readyCompanion(player)
	if not companion or not root then return false end
	if CreatureService.validTarget(companion) then
		CreatureService.cancelAction(companion)
		CreatureService.setTarget(companion, nil)
		return true
	end
	return startFight(player, companion, root)
end

-- สั่ง 1 ครั้ง = ออกท่า 1 ครั้ง slot มาจากเครื่องผู้เล่น จึงต้องตรวจ
function CombatService.useSkill(player: Player, slot: any): boolean
	if type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Rules.SKILL_SLOTS then return false end
	local companion, root = readyCompanion(player)
	if not companion or not root then return false end
	local moveId = Creatures[companion.species].moves[slot]
	if not moveId then
		feedback:FireClient(player, "Message", "No skill in this slot yet")
		return false
	end
	local fighting = CreatureService.validTarget(companion) ~= nil
	-- กด Z ซ้ำหลังน็อค ต้องไม่พุ่งไปหาตัวใหม่เอง
	if not fighting and CreatureService.nearestWild(root.Position, Rules.CAPTURE_RANGE, true) then
		feedback:FireClient(player, "Message", "It's knocked out. Catch it!")
		return false
	end
	if companion.action or workspace:GetServerTimeNow() < (companion.readyAt[moveId] or 0) then return false end
	if not fighting and not startFight(player, companion, root) then return false end
	companion.queued = moveId -- AI เดินเข้าระยะแล้วใช้
	return true
end

return CombatService
