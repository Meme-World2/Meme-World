-- ใช้ผู้เล่นจริงใน Play เพิ่มมอนชั่วคราวแล้วคืนข้อมูลเดิม
return function(t)
	local services = game.ServerScriptService.Services
	local Creatures = require(services.CreatureService)
	local Party = require(services.PartyService)
	local Data = require(game.ReplicatedStorage.Data.Creatures)
	local PlayerData = require(services.PlayerData)
	local player = game.Players:GetPlayers()[1]
	local profile = PlayerData.get(player)
	local first = profile.party[1]

	local function reset()
		Party.forget(player)
		profile.party[1] = first
		local companion = Creatures.companionOf(player)
		if companion then Creatures.remove(companion) end
		Party.spawnCompanion(player)
		return Creatures.companionOf(player)
	end
	local function case(name, fn)
		t.test(name, function()
			-- เป็นเซฟจริง จึงจำทั้งรายการและเงินไว้ก่อน
			local owned, coins = table.clone(profile.creatures), profile.coins
			local second = PlayerData.addCreature(player, "TestBlob")
			local ok, err = pcall(fn, second, reset())
			table.clear(profile.creatures)
			table.move(owned, 1, #owned, 1, profile.creatures)
			profile.coins = coins
			reset()
			Party.sync(player) -- คืน attribute และรายการบนเครื่องผู้เล่น
			if not ok then error(err, 0) end
		end)
	end

	case("เลือกตัวที่สอง ตัวเก่าหายและตัวใหม่ออกมาตัวเดียว", function(second, old)
		t.expect.equal(Party.select(player, second), true)
		t.expect.equal(profile.party[1], second)
		t.expect.equal(Creatures.get(old.model), nil)
		local owned = 0
		for _, creature in Creatures.getAll() do
			if creature.owner == player then owned += 1 end
		end
		t.expect.equal(owned, 1)
	end)
	case("ชื่อบนหัวบอกลำดับของตัวที่เลือก", function(second)
		Party.select(player, second)
		local name = Creatures.companionOf(player).humanoid.DisplayName
		t.expect.equal(string.find(name, `#{#profile.creatures} `, 1, true) ~= nil, true)
	end)
	case("เลือกตัวที่ไม่ใช่ของเราหรือค่าปลอมไม่ได้", function(_, old)
		for _, id in { "fake", 5, {}, true } do
			t.expect.equal(Party.select(player, id), false)
		end
		t.expect.equal(Party.select(player, nil), false)
		t.expect.equal(profile.party[1], first)
		t.expect.equal(Creatures.companionOf(player), old)
	end)
	case("เลือกตัวเดิมแล้วไม่เกิดใหม่", function(_, old)
		t.expect.equal(Party.select(player, first), false)
		t.expect.equal(Creatures.companionOf(player), old)
	end)
	case("สลับระหว่างสู้ไม่ได้", function(second, old)
		local wild = Creatures.spawn("TestBlob", CFrame.new(200, 4, 200))
		Creatures.setTarget(old, wild.model)
		local whileAttacking = Party.select(player, second)
		Creatures.setTarget(old, nil)
		Creatures.setTarget(wild, old.model)
		local whileAttacked = Party.select(player, second)
		Creatures.remove(wild)
		t.expect.equal(whileAttacking, false)
		t.expect.equal(whileAttacked, false)
		t.expect.equal(Party.select(player, second), true) -- สู้จบแล้วสลับได้
	end)
	case("สลับตอนมอนพักไม่ได้", function(second, old)
		old.humanoid.Health = 0
		t.expect.equal(Party.select(player, second), false)
		t.expect.equal(profile.party[1], first)
	end)
	case("สลับแล้วเลือดไม่เต็มฟรี", function(second, old)
		old.humanoid.Health = 30
		Party.select(player, second)
		t.expect.equal(profile.party[1], second)
		t.expect.equal(Creatures.companionOf(player).humanoid.Health, 30)
	end)
	case("กดสลับรัวไม่ได้", function(second)
		t.expect.equal(Party.select(player, second), true)
		t.expect.equal(Party.select(player, first), false)
	end)
	case("ขายแล้วมอนหายและได้เงิน", function(second)
		local count, coins = #profile.creatures, profile.coins
		t.expect.equal(Party.sell(player, { second }), 1)
		t.expect.equal(#profile.creatures, count - 1)
		for _, creature in profile.creatures do
			t.expect.equal(creature.id ~= second, true)
		end
		t.expect.equal(profile.coins, coins + Data.TestBlob.sellPrice)
		t.expect.equal(player:GetAttribute("Coins"), profile.coins)
	end)
	case("ขาย id เดิมซ้ำไม่ได้เงินเพิ่ม", function(second)
		local start = profile.coins
		t.expect.equal(Party.sell(player, { second, second }), 1)
		local coins = profile.coins
		t.expect.equal(coins, start + Data.TestBlob.sellPrice)
		t.expect.equal(Party.sell(player, { second }), 0)
		t.expect.equal(profile.coins, coins)
	end)
	case("ขายตัวที่พาไปหรือค่าปลอมไม่ได้", function(_, old)
		local count, coins = #profile.creatures, profile.coins
		for _, id in { first, "fake", 5, {}, true } do
			t.expect.equal(Party.sell(player, { id }), 0)
		end
		for _, ids in { "fake", 5, true } do
			t.expect.equal(Party.sell(player, ids), 0)
		end
		t.expect.equal(Party.sell(player, nil), 0)
		t.expect.equal(#profile.creatures, count)
		t.expect.equal(profile.coins, coins)
		t.expect.equal(Creatures.companionOf(player), old)
	end)
	case("ขายหลายตัวครั้งเดียว ข้ามตัวที่พาไปและค่าปลอม", function(second)
		-- วนไม่เกินจำนวนมอน จึงต้องมีมอนไม่น้อยกว่าความยาวรายการ
		local third = PlayerData.addCreature(player, "TestBlob")
		PlayerData.addCreature(player, "TestBlob")
		local count, coins = #profile.creatures, profile.coins
		t.expect.equal(Party.sell(player, { second, first, "fake", third }), 2)
		t.expect.equal(#profile.creatures, count - 2)
		for _, creature in profile.creatures do
			t.expect.equal(creature.id ~= second and creature.id ~= third, true)
		end
		t.expect.equal(profile.coins, coins + 2 * Data.TestBlob.sellPrice)
		t.expect.equal(player:GetAttribute("Coins"), profile.coins)
	end)
	case("ขายตัวที่อยู่ก่อน เลขบนหัวเปลี่ยนตาม", function(second)
		local third = PlayerData.addCreature(player, "TestBlob")
		Party.select(player, third)
		Party.sell(player, { second })
		local name = Creatures.companionOf(player).humanoid.DisplayName
		t.expect.equal(string.find(name, `#{#profile.creatures} `, 1, true) ~= nil, true)
	end)
end
