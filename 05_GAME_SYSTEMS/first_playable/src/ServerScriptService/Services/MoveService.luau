-- ออกท่าของมอน: เตือน แล้วพุ่ง แล้วจบ
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Moves = require(ReplicatedStorage.Data.Moves)
local CombatService = require(script.Parent.CombatService)
local CreatureService = require(script.Parent.CreatureService)

local MoveService = {}

function MoveService.use(creature: CreatureService.Creature, moveId: string, target: CreatureService.Creature): boolean
	local move = Moves[moveId]
	if not move or creature.action then return false end
	if not CreatureService.isActive(creature) or not CreatureService.isActive(target) then return false end
	local now = workspace:GetServerTimeNow()
	if now < (creature.readyAt[moveId] or 0) then return false end
	local offset = target.root.Position - creature.root.Position
	if offset.Magnitude > move.range then return false end

	creature.readyAt[moveId] = now + move.cooldown
	creature.model:SetAttribute("ReadyAt_" .. moveId, now + move.cooldown)
	local token = {}
	creature.action = token
	CreatureService.setStep(creature, nil)
	creature.humanoid:MoveTo(creature.root.Position)
	CreatureService.face(creature, target.root.Position)
	creature.model:SetAttribute("Casting", moveId)
	-- ล็อกทิศตั้งแต่เริ่มเตือน เป้าที่ขยับออกระหว่างเตือนจึงหลบพ้น
	local flat = Vector3.new(offset.X, 0, offset.Z)
	local direction = if flat.Magnitude > 0.1 then flat.Unit else creature.root.CFrame.LookVector

	local function active(): boolean
		return CreatureService.isActive(creature) and CreatureService.isActive(target)
	end
	local function finish()
		creature.action = nil
		creature.model:SetAttribute("Casting", nil)
		creature.humanoid.WalkSpeed = creature.walkSpeed
		creature.humanoid:MoveTo(creature.root.Position)
		creature.needStepBack = true
	end

	task.spawn(function()
		task.wait(move.windup)
		-- action เปลี่ยนแปลว่าถูกยกเลิกแล้ว ห้ามแตะค่าของรอบใหม่
		if creature.action ~= token then return end
		if not active() then return finish() end

		creature.model:SetAttribute("Casting", nil)
		creature.humanoid.WalkSpeed = move.dashSpeed
		creature.humanoid:MoveTo(creature.root.Position + direction * move.dashDistance)
		local left = move.dashDistance / move.dashSpeed
		while active() do
			if (target.root.Position - creature.root.Position).Magnitude <= move.hitRange then
				CombatService.damage(target, creature.model, move.damage)
				break
			end
			if left <= 0 then break end
			left -= RunService.Heartbeat:Wait()
			if creature.action ~= token then return end
		end
		-- ดาเมจอาจยกเลิกรอบนี้ไปแล้ว
		if creature.action == token then finish() end
	end)
	return true
end

return MoveService
