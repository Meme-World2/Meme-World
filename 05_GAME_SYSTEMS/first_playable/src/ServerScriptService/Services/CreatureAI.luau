-- สมองของมอน: มอนป่าตีกลับเมื่อโดนตี, มอนเราเดินตามและสู้เมื่อถูกสั่ง
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Creatures = require(ReplicatedStorage.Data.Creatures)
local Moves = require(ReplicatedStorage.Data.Moves)
local CombatService = require(script.Parent.CombatService)
local CreatureService = require(script.Parent.CreatureService)
local MoveService = require(script.Parent.MoveService)

local STEP = 0.2
local LEASH = 60 -- สัตว์ป่าเลิกไล่เมื่อไกลจากบ้าน
local TELEPORT = 70 -- คู่หูวาร์ปกลับเมื่อห่างเกิน
local FOLLOW = 8
local REGEN = 0.1 -- สัดส่วนเลือดที่ฟื้นต่อวินาทีเมื่อไม่ได้สู้
local BACK_TRIGGER = 10 -- ใกล้กว่านี้หลังตีหรือโดนตีจะถอย
local BACK_STEP = 5
local BACK_SECONDS = 0.8
local WILD_DELAY = 1.5 -- มอนป่าสั่งตัวเองช้ากว่าผู้เล่น

local feedback = ReplicatedStorage.Remotes.Feedback

local CreatureAI = {}

-- เดินไปหาเป้าหมาย ถ้าขยับได้น้อยกว่า 1/4 ของที่ควรหลายรอบติด ให้กระโดดข้าม
local function walk(creature, goal: Vector3)
	local position = creature.root.Position
	local moved = if creature.lastPosition then (position - creature.lastPosition).Magnitude else math.huge
	creature.lastPosition = position
	creature.stuck = if moved < creature.humanoid.WalkSpeed * STEP * 0.25 then creature.stuck + 1 else 0
	if creature.stuck > 2 then
		creature.stuck = 0
		creature.humanoid:ChangeState(Enum.HumanoidStateType.Jumping)
	end
	creature.humanoid:MoveTo(goal)
end

-- เลิกสู้กลางคัน
local function disengage(creature)
	CreatureService.setTarget(creature, nil)
	if creature.action or creature.queued then
		CreatureService.cancelAction(creature)
	end
end

local function stand(creature, goal: Vector3)
	creature.lastPosition, creature.stuck = nil, 0
	creature.humanoid:MoveTo(creature.root.Position)
	CreatureService.face(creature, goal)
end

-- โจมตีเมื่อถูกสั่งเท่านั้น ไม่งั้นถอย 1 ก้าวแล้วรอ
local function fight(creature, target)
	local species = Creatures[creature.species]
	if not creature.owner and not creature.queued and os.clock() >= creature.nextAttack then
		local moveId = species.moves[1]
		if workspace:GetServerTimeNow() >= (creature.readyAt[moveId] or 0) then
			creature.queued = moveId
		end
	end

	local position = creature.root.Position
	local goal = target.root.Position
	local distance = (goal - position).Magnitude
	local move = Moves[creature.queued or species.moves[1]]

	if creature.queued then
		CreatureService.setStep(creature, nil)
		if distance > move.range * 0.9 then
			walk(creature, goal)
		elseif MoveService.use(creature, creature.queued, target) then
			creature.queued = nil
			if not creature.owner then
				creature.nextAttack = os.clock() + move.cooldown + WILD_DELAY
			end
		else
			stand(creature, goal)
		end
		return
	end

	if creature.stepUntil then
		if os.clock() < creature.stepUntil then
			CreatureService.face(creature, goal)
			return
		end
		CreatureService.setStep(creature, nil)
	end
	if distance > move.range then
		walk(creature, goal)
		return
	end
	if creature.needStepBack then
		creature.needStepBack = false -- ถอยครั้งเดียว
		if distance < BACK_TRIGGER then
			local away = Vector3.new(position.X - goal.X, 0, position.Z - goal.Z)
			away = if away.Magnitude > 0.1 then away.Unit else -creature.root.CFrame.LookVector
			CreatureService.face(creature, goal)
			CreatureService.setStep(creature, os.clock() + BACK_SECONDS)
			creature.humanoid:MoveTo(position + away * BACK_STEP)
			return
		end
	end
	stand(creature, goal)
end

function CreatureAI.think(creature)
	local position = creature.root.Position
	local humanoid = creature.humanoid

	if creature.knockedUntil then
		CreatureService.setTarget(creature, nil)
		if workspace:GetServerTimeNow() >= creature.knockedUntil then
			feedback:FireAllClients("Expired", position)
			CreatureService.remove(creature) -- ไม่มีใครจับทัน
		end
		return
	end

	local target = CreatureService.validTarget(creature)
	if not target then
		disengage(creature)
	end
	-- มีตัวอื่นเล็งอยู่ก็ยังไม่ฟื้น กันเรียกกลับเพื่อเติมเลือดฟรี
	if not CreatureService.isFighting(creature) then
		humanoid.Health = math.min(humanoid.MaxHealth, humanoid.Health + humanoid.MaxHealth * REGEN * STEP)
	end

	if creature.owner then
		local _, ownerRoot = CombatService.livingCharacter(creature.owner)
		if not ownerRoot then return end
		local distance = (ownerRoot.Position - position).Magnitude
		if distance > TELEPORT then
			disengage(creature)
			creature.model:PivotTo(ownerRoot.CFrame * CFrame.new(4, 1, 4))
			return
		end
		if not target then
			if distance > FOLLOW then
				walk(creature, (ownerRoot.CFrame * CFrame.new(4, 0, 4)).Position)
			end
			return
		end
	elseif not target or (position - creature.home.Position).Magnitude > LEASH then
		disengage(creature)
		if (position - creature.home.Position).Magnitude > 6 then
			walk(creature, creature.home.Position)
		end
		return
	end

	if not creature.action then
		fight(creature, target)
	end
end

function CreatureAI.start()
	task.spawn(function()
		while true do
			task.wait(STEP)
			-- คัดลอกก่อน เพราะสัตว์อาจถูกลบระหว่างวน
			for _, creature in table.clone(CreatureService.getAll()) do
				if CreatureService.isActive(creature) or creature.knockedUntil then
					CreatureAI.think(creature)
				end
			end
		end
	end)
end

return CreatureAI
