-- ใช้ผู้เล่นจริงใน Play ย้ายไปมุมว่างก่อนแล้วพากลับ
return function(t)
	local services = game.ServerScriptService.Services
	local Capture = require(services.CaptureService)
	local Combat = require(services.CombatService)
	local CreatureAI = require(services.CreatureAI)
	local Creatures = require(services.CreatureService)
	local PlayerData = require(services.PlayerData)
	local Weapon = require(services.WeaponService)
	local player = game.Players:GetPlayers()[1]
	local character = player.Character
	local root = character.HumanoidRootPart
	local start = root.CFrame
	local arena = CFrame.new(200, 4, 200)
	local companion = Creatures.companionOf(player)

	local RunService = game:GetService("RunService")
	local move = require(game.ReplicatedStorage.Data.Moves).Charge

	-- มอนเรากลับสู่สภาพพร้อมรบ ไม่มีคำสั่งหรือคูลดาวน์ค้าง
	local function rest()
		Creatures.cancelAction(companion)
		Creatures.setTarget(companion, nil)
		companion.readyAt = {}
		companion.model:SetAttribute("ReadyAt_Charge", nil)
		companion.needStepBack = false
		companion.nextAttack = 0
		companion.humanoid.Health = companion.humanoid.MaxHealth
		companion.root.AssemblyLinearVelocity = Vector3.zero
	end

	local function case(name, fn)
		t.test(name, function()
			root.CFrame = arena
			Capture.forget(player)
			Weapon.forget(player)
			rest()
			companion.root.CFrame = arena * CFrame.new(3, 0, -3)
			local wild = Creatures.spawn("TestBlob", arena * CFrame.new(0, 0, -6))
			wild.nextAttack = math.huge -- มอนป่าอยู่เฉยจนกว่าเทสต์จะให้ตี
			local profile = PlayerData.get(player)
			local owned = #profile.creatures
			local callback = Capture.onCaptured
			Capture.onCaptured = nil
			local ok, err = pcall(fn, wild)
			Capture.onCaptured = callback
			while #profile.creatures > owned do -- เซฟจริงต้องไม่มีมอนเกินแม้เทสต์ตก
				table.remove(profile.creatures)
			end
			if Creatures.get(wild.model) then Creatures.remove(wild) end
			rest()
			root.CFrame = start
			companion.root.CFrame = start * CFrame.new(4, 1, 4)
			if not ok then error(err, 0) end
		end)
	end

	local function waitFor(condition)
		local deadline = os.clock() + 3
		while not condition() do
			assert(os.clock() < deadline, "รอนานเกินไป")
			RunService.Heartbeat:Wait()
		end
	end

	-- สั่งพุ่งชน 1 ครั้งแล้วรอจนจบท่า
	local function strike()
		assert(Combat.useSkill(player, 1), "สั่งท่าไม่ได้")
		waitFor(function() return companion.queued == nil and companion.action == nil end)
	end

	local function knock(wild)
		Combat.damage(wild, companion.model, wild.humanoid.Health)
	end

	case("ผู้เล่นมีมอนเริ่มต้นเสมอ", function()
		t.expect.equal(#PlayerData.get(player).creatures >= 1, true)
		t.expect.equal(companion ~= nil, true)
	end)
	case("กด Z ตอนยังไม่เข้าสู้ = เข้าสู้แล้วพุ่งชน", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		t.expect.equal(wild.humanoid.Health, 60)
		t.expect.equal(companion.target, wild.model)
		t.expect.equal(companion.model.FightTarget.Value, wild.model)
		waitFor(function() return wild.humanoid.Health < 60 end)
		t.expect.equal(wild.humanoid.Health, 50)
		t.expect.equal(wild.target, companion.model)
	end)
	case("เข้าสู้แล้วไม่สั่ง 4 วินาที เลือดมอนป่าไม่ลด", function(wild)
		t.expect.equal(Combat.toggleFight(player), true)
		t.expect.equal(companion.target, wild.model)
		task.wait(4)
		t.expect.equal(wild.humanoid.Health, 60)
		t.expect.equal(companion.target, wild.model)
		t.expect.equal(companion.action, nil)
	end)
	case("กด F ซ้ำเรียกกลับ", function(wild)
		t.expect.equal(Combat.toggleFight(player), true)
		t.expect.equal(Combat.toggleFight(player), true)
		t.expect.equal(companion.target, nil)
		t.expect.equal(companion.model.FightTarget.Value, nil)
		t.expect.equal(wild.humanoid.Health, 60)
	end)
	case("สั่ง 1 ครั้ง เลือดลด 10 ครั้งเดียว แม้รอเกินคูลดาวน์", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		task.wait(move.cooldown + move.windup + 1)
		t.expect.equal(wild.humanoid.Health, 50)
		t.expect.equal(companion.queued, nil)
	end)
	case("ช่วงเตือนมี Casting และดาเมจยังไม่เข้า", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		t.expect.equal(companion.model:GetAttribute("Casting"), "Charge")
		t.expect.near(companion.model:GetAttribute("ReadyAt_Charge") - workspace:GetServerTimeNow(), move.cooldown, 0.1)
		task.wait(move.windup / 2)
		t.expect.equal(wild.humanoid.Health, 60)
		waitFor(function() return companion.action == nil end)
		t.expect.equal(companion.model:GetAttribute("Casting"), nil)
		t.expect.equal(wild.humanoid.Health, 50)
		t.expect.equal(companion.humanoid.WalkSpeed, companion.walkSpeed)
	end)
	case("เป้าย้ายออกนอกแนวตอนเตือน พุ่งพลาด", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		local from = companion.root.Position
		wild.home = arena * CFrame.new(12, 0, -6) -- ย้ายบ้านด้วย ไม่งั้นเดินกลับเข้าแนว
		wild.root.CFrame = wild.home
		waitFor(function() return companion.action == nil end)
		t.expect.equal((companion.root.Position - from).Magnitude > 10, true) -- พุ่งออกไปจริง
		t.expect.equal(wild.humanoid.Health, 60)
		t.expect.equal(companion.humanoid.WalkSpeed, companion.walkSpeed)
	end)
	case("หลังตีถอย 1 ก้าวแล้วหยุดนิ่ง", function(wild)
		wild.root.Anchored = true
		strike()
		local function gap()
			return (companion.root.Position - wild.root.Position) * Vector3.new(1, 0, 1)
		end
		local atHit = gap().Magnitude
		task.wait(1.5)
		local after = companion.root.Position
		t.expect.near(gap().Magnitude - atHit, 5, 2)
		task.wait(1)
		t.expect.near((companion.root.Position - after).Magnitude, 0, 0.5)
		t.expect.equal(companion.root.CFrame.LookVector:Dot(-gap().Unit) > 0.9, true)
	end)
	case("มอนป่าน็อคตอนเตือน ไม่มีดาเมจ ความเร็วกลับปกติ", function(wild)
		wild.nextAttack = 0
		Creatures.setTarget(wild, companion.model)
		CreatureAI.think(wild)
		t.expect.equal(wild.model:GetAttribute("Casting"), "Charge")
		Combat.damage(wild, companion.model, wild.humanoid.Health)
		task.wait(1)
		t.expect.equal(companion.humanoid.Health, 60)
		t.expect.equal(wild.model:GetAttribute("Casting"), nil)
		t.expect.equal(wild.action, nil)
		t.expect.equal(wild.humanoid.WalkSpeed, wild.walkSpeed)
	end)
	case("เรียกกลับตอนเตือน ไม่มีดาเมจ ความเร็วกลับปกติ", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		t.expect.equal(companion.model:GetAttribute("Casting"), "Charge")
		t.expect.equal(Combat.toggleFight(player), true)
		task.wait(1)
		t.expect.equal(wild.humanoid.Health, 60)
		t.expect.equal(companion.model:GetAttribute("Casting"), nil)
		t.expect.equal(companion.humanoid.WalkSpeed, companion.walkSpeed)
	end)
	case("เรียกกลับตอนกำลังพุ่ง ความเร็วกลับปกติ", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		wild.home = arena * CFrame.new(12, 0, -6) -- ให้พุ่งพลาด จะได้มีช่วงพุ่งนานพอ
		wild.root.CFrame = wild.home
		waitFor(function() return companion.humanoid.WalkSpeed == move.dashSpeed end)
		t.expect.equal(Combat.toggleFight(player), true)
		t.expect.equal(companion.humanoid.WalkSpeed, companion.walkSpeed)
		task.wait(0.5)
		t.expect.equal(wild.humanoid.Health, 60)
		t.expect.equal(companion.action, nil)
	end)
	case("ท่ารอบเก่าที่ถูกยกเลิกไม่ล้างรอบใหม่", function(wild)
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		task.wait(0.3)
		Combat.toggleFight(player)
		companion.readyAt = {}
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		local token = companion.action
		t.expect.equal(token ~= nil, true)
		task.wait(0.3) -- เลยเวลาเตือนของรอบเก่าแล้ว
		t.expect.equal(companion.action, token)
		t.expect.equal(companion.model:GetAttribute("Casting"), "Charge")
		t.expect.equal(wild.humanoid.Health, 60)
		waitFor(function() return companion.action == nil end)
		t.expect.equal(wild.humanoid.Health, 50)
	end)
	case("คูลดาวน์ ช่องว่าง และ slot ปลอมถูกปฏิเสธ", function(wild)
		for _, slot in { 2, 3, 4, 0, 5, 1.5, 0 / 0, "1", {} } do
			t.expect.equal(Combat.useSkill(player, slot), false)
		end
		t.expect.equal(Combat.useSkill(player, nil), false)
		t.expect.equal(companion.target, nil)
		t.expect.equal(companion.queued, nil)
		t.expect.equal(Combat.useSkill(player, 1), true)
		CreatureAI.think(companion)
		t.expect.equal(Combat.useSkill(player, 1), false) -- กำลังออกท่า
		waitFor(function() return companion.action == nil end)
		t.expect.equal(Combat.useSkill(player, 1), false) -- คูลดาวน์
		t.expect.equal(companion.queued, nil)
		t.expect.equal(wild.humanoid.Health, 50)
	end)
	case("เรียกกลับขณะมอนป่ายังเล็งอยู่ เลือดไม่ฟื้น", function(wild)
		Creatures.setTarget(wild, companion.model)
		companion.humanoid.Health = 30
		CreatureAI.think(companion)
		task.wait(1)
		t.expect.equal(wild.target, companion.model)
		t.expect.equal(companion.humanoid.Health, 30)
		Creatures.setTarget(wild, nil)
		task.wait(0.5)
		t.expect.equal(companion.humanoid.Health > 30, true)
	end)
	case("มอนป่าพุ่งชนมอนเราเองได้", function(wild)
		local health = character.Humanoid.Health
		wild.nextAttack = 0
		Creatures.setTarget(wild, companion.model)
		waitFor(function() return companion.humanoid.Health < 60 end)
		t.expect.equal(companion.humanoid.Health, 50)
		t.expect.equal(wild.nextAttack > os.clock() + move.cooldown, true)
		t.expect.equal(companion.target, nil) -- โดนตีแล้วไม่เข้าสู้เอง
		task.wait(1)
		t.expect.equal(wild.humanoid.Health, 60)
		t.expect.equal(character.Humanoid.Health, health)
	end)
	case("เรียกกลับแล้วโดนตี ไม่กลับเข้าสู้ และตามผู้เล่น", function(wild)
		t.expect.equal(Combat.toggleFight(player), true)
		t.expect.equal(Combat.toggleFight(player), true)
		wild.nextAttack = 0
		Creatures.setTarget(wild, companion.model)
		waitFor(function() return companion.humanoid.Health < 60 end)
		t.expect.equal(companion.target, nil)
		root.CFrame = arena * CFrame.new(0, 0, 20)
		task.wait(2)
		t.expect.equal(companion.target, nil)
		t.expect.equal((companion.root.Position - root.Position).Magnitude <= 8.5, true)
		t.expect.equal(wild.humanoid.Health, 60)
	end)
	case("ตอนถอยยังหันหน้าหาคู่ต่อสู้ แล้วคืน AutoRotate", function(wild)
		wild.root.Anchored = true
		strike()
		waitFor(function() return companion.stepUntil ~= nil end)
		task.wait(0.2)
		local toEnemy = ((wild.root.Position - companion.root.Position) * Vector3.new(1, 0, 1)).Unit
		t.expect.equal(companion.stepUntil ~= nil, true)
		t.expect.equal(companion.humanoid.AutoRotate, false)
		t.expect.equal(companion.root.CFrame.LookVector:Dot(toEnemy) > 0.9, true)
		waitFor(function() return companion.stepUntil == nil end)
		t.expect.equal(companion.humanoid.AutoRotate, true)
	end)
	case("เรียกกลับตอนกำลังถอย คืน AutoRotate", function(wild)
		wild.root.Anchored = true
		strike()
		waitFor(function() return companion.stepUntil ~= nil end)
		t.expect.equal(Combat.toggleFight(player), true)
		t.expect.equal(companion.humanoid.AutoRotate, true)
	end)
	case("มีตัวน็อคอยู่ใกล้ กด Z ไม่เข้าสู้ตัวใหม่ แต่ F ได้", function(wild)
		local other = Creatures.spawn("TestBlob", arena * CFrame.new(0, 0, -20))
		other.nextAttack = math.huge
		local ok, err = pcall(function()
			knock(wild)
			t.expect.equal(Combat.useSkill(player, 1), false)
			t.expect.equal(companion.target, nil)
			t.expect.equal(companion.queued, nil)
			t.expect.equal(Combat.toggleFight(player), true)
			t.expect.equal(companion.target, other.model)
		end)
		Creatures.remove(other)
		if not ok then error(err, 0) end
	end)
	case("มอนป่าไม่ตีผู้เล่น", function(wild)
		local health = character.Humanoid.Health
		wild.nextAttack = 0
		Creatures.setTarget(wild, character)
		CreatureAI.think(wild)
		t.expect.equal(wild.target, nil)
		t.expect.equal(character.Humanoid.Health, health)
	end)
	case("เลือดเหลือ 1 ยังสู้ต่อและจับไม่ได้", function(wild)
		wild.humanoid.Health = 11
		strike()
		t.expect.equal(wild.humanoid.Health, 1)
		t.expect.equal(companion.target, wild.model)
		t.expect.equal(Capture.try(player, 0), false)
		t.expect.equal(Creatures.isActive(wild), true)
	end)
	case("มอนเราตีจนเลือดหมด มอนป่าน็อคแต่ไม่ตาย", function(wild)
		local died = false
		wild.humanoid.Died:Connect(function() died = true end)
		wild.humanoid.Health = 10
		t.expect.equal(Combat.useSkill(player, 1), true)
		waitFor(function() return wild.knockedUntil ~= nil end)
		task.wait(0.5)
		t.expect.equal(died, false)
		t.expect.equal(Creatures.get(wild.model), wild)
		t.expect.equal(wild.humanoid.Health, 0)
		t.expect.near(wild.model:GetAttribute("KnockedUntil") - workspace:GetServerTimeNow(), 29.5, 0.3)
		t.expect.equal(companion.target, nil) -- มอนเราเลิกตีเอง
	end)
	case("น็อคแล้วไม่ตี ไม่เดิน ไม่ฟื้น", function(wild)
		knock(wild)
		Creatures.setTarget(wild, companion.model)
		task.wait(0.3)
		local position = wild.root.Position
		task.wait(0.5)
		t.expect.equal(wild.target, nil)
		t.expect.equal(wild.humanoid.Health, 0)
		t.expect.equal(companion.humanoid.Health, 60)
		t.expect.near((wild.root.Position - position).Magnitude, 0, 0.2)
	end)
	case("ตีซ้ำตอนน็อคไม่ต่อเวลา", function(wild)
		knock(wild)
		local untilTime = wild.knockedUntil
		task.wait(0.1)
		Combat.damage(wild, companion.model, move.damage)
		t.expect.equal(untilTime ~= nil, true)
		t.expect.equal(wild.knockedUntil, untilTime)
	end)
	case("ดาเมจเกินเลือดที่เหลือ เลือดไม่ติดลบ", function(wild)
		wild.humanoid.Health = 4
		Combat.damage(wild, companion.model, move.damage)
		t.expect.equal(wild.humanoid.Health, 0)
	end)
	case("หมดเวลาน็อคแล้วจับไม่ได้และหายไป", function(wild)
		knock(wild)
		wild.knockedUntil = 0
		t.expect.equal(Capture.try(player, 0), false)
		CreatureAI.think(wild)
		t.expect.equal(Creatures.get(wild.model), nil)
		t.expect.equal(wild.model.Parent, nil)
	end)
	case("เลือดยังเยอะจับไม่ได้แม้สุ่มได้ดีสุด", function(wild)
		t.expect.equal(Capture.try(player, 0), false)
		t.expect.equal(Creatures.isActive(wild), true)
	end)
	case("สุ่มได้ 0.60 จับพลาด", function(wild)
		knock(wild)
		local before = #PlayerData.get(player).creatures
		t.expect.equal(Capture.try(player, 0.6), false)
		t.expect.equal(Creatures.get(wild.model), wild)
		t.expect.equal(#PlayerData.get(player).creatures, before)
	end)
	case("สุ่มได้ 0.59 จับได้และเพิ่มครั้งเดียว", function(wild)
		knock(wild)
		local profile = PlayerData.get(player)
		local before = #profile.creatures
		t.expect.equal(Capture.try(player, 0.59), true)
		t.expect.equal(Creatures.get(wild.model), nil)
		t.expect.equal(Capture.try(player, 0), false)
		t.expect.equal(#profile.creatures, before + 1) -- case() คืนข้อมูลเดิมให้
	end)
	case("ไม่มีอาวุธยิงไม่ได้", function(wild)
		character.Humanoid:UnequipTools()
		t.expect.equal(Weapon.shoot(player, wild.root.Position), false)
		t.expect.equal(wild.humanoid.Health, 60)
	end)

	-- ให้ปืนชั่วคราว แล้วคืนสภาพเดิมหลังทดสอบ
	local function armed(name, fn)
		case(name, function(wild)
			local profile = PlayerData.get(player)
			local owned = profile.weapon
			if not owned then Weapon.give(player, "Blaster") end
			for _, item in player.Backpack:GetChildren() do
				if item:GetAttribute("Weapon") then character.Humanoid:EquipTool(item) end
			end
			local ok, err = pcall(fn, wild)
			character.Humanoid:UnequipTools()
			if not owned then
				profile.weapon = nil
				player.Backpack:ClearAllChildren()
				player.StarterGear:ClearAllChildren()
			end
			if not ok then error(err, 0) end
		end)
	end
	armed("ยิงโดนลดเลือด 5 และมอนป่าไปเอาคืนกับมอนเรา", function(wild)
		t.expect.equal(Weapon.shoot(player, wild.root.Position), true)
		t.expect.equal(wild.humanoid.Health, 55)
		t.expect.equal(wild.target, companion.model)
		t.expect.equal(Weapon.shoot(player, wild.root.Position), false) -- ติดคูลดาวน์
		t.expect.equal(wild.humanoid.Health, 55)
	end)
	armed("ยิงจนเลือดหมดทำให้น็อค และยิงซ้ำไม่ได้ผล", function(wild)
		wild.humanoid.Health = 5
		t.expect.equal(Weapon.shoot(player, wild.root.Position), true)
		t.expect.equal(wild.knockedUntil ~= nil, true)
		t.expect.equal(wild.target, nil)
		Weapon.forget(player)
		t.expect.equal(Weapon.shoot(player, wild.root.Position), false)
		t.expect.equal(Creatures.get(wild.model), wild)
	end)
	armed("กำแพงบังกระสุน แต่มอนเราไม่บัง", function(wild)
		companion.root.CFrame = arena * CFrame.new(0, 0, -3)
		t.expect.equal(Weapon.shoot(player, wild.root.Position), true)
		Weapon.forget(player)
		local wall = Instance.new("Part")
		wall.Anchored = true
		wall.Size = Vector3.new(12, 12, 0.5)
		wall.CFrame = arena * CFrame.new(0, 0, -3)
		wall.Parent = workspace
		local hit = Weapon.shoot(player, wild.root.Position)
		wall:Destroy()
		t.expect.equal(hit, false)
	end)
	armed("ค่าเล็งแปลกปลอมถูกปฏิเสธ", function(wild)
		for _, aim in { 0 / 0 * Vector3.one, math.huge * Vector3.one, "x" } do
			t.expect.equal(Weapon.shoot(player, aim), false)
		end
		t.expect.equal(wild.humanoid.Health, 60)
	end)
	armed("ได้ปืนซ้ำไม่ได้", function()
		t.expect.equal(Weapon.give(player, "Blaster"), false)
	end)
	case("มอนเราเดินเร็วกว่าผู้เล่น", function()
		t.expect.equal(companion.humanoid.WalkSpeed > character.Humanoid.WalkSpeed, true)
	end)
end
