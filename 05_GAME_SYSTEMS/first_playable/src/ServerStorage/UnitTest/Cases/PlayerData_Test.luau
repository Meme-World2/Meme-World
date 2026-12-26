return function(t)
	local HttpService = game:GetService("HttpService")
	local PlayerData = require(game.ServerScriptService.Services.PlayerData)

	local function copy(value)
		return if value == nil then nil else HttpService:JSONDecode(HttpService:JSONEncode(value))
	end
	-- ใช้ store จำลอง แล้วคืนของจริงเสมอ
	local function withStore(data, fn)
		local real = PlayerData.store
		PlayerData.store = {
			UpdateAsync = function(_, key, transform)
				local result = transform(copy(data[key]))
				if result ~= nil then data[key] = copy(result) end
			end,
		}
		local ok, err = pcall(fn)
		PlayerData.store = real
		if not ok then error(err, 0) end
	end

	t.test("ผู้เล่นใหม่ได้ข้อมูลว่างและถูกล็อก", function()
		local data = {}
		withStore(data, function()
			local status, profile = PlayerData.acquire("k")
			t.expect.equal(status, "ok")
			t.expect.equal(#profile.creatures, 0)
			t.expect.equal(profile.coins, 0)
			t.expect.equal(data.k.lock ~= nil, true)
		end)
	end)
	t.test("เซฟแล้วโหลดใหม่สัตว์ยังอยู่", function()
		withStore({}, function()
			local _, profile = PlayerData.acquire("k")
			table.insert(profile.creatures, { id = "a", species = "TestBlob" })
			t.expect.equal(PlayerData.write("k", profile, true), true)
			local _, again = PlayerData.acquire("k")
			t.expect.equal(again.creatures[1].species, "TestBlob")
		end)
	end)
	t.test("เซฟเก่าไม่มีเงิน โหลดแล้วเป็น 0", function()
		withStore({ k = { profile = { version = 1, creatures = {}, party = {} } } }, function()
			local _, profile = PlayerData.acquire("k")
			t.expect.equal(profile.coins, 0)
		end)
	end)
	t.test("เซฟแล้วโหลดใหม่เงินยังอยู่", function()
		withStore({}, function()
			local _, profile = PlayerData.acquire("k")
			profile.coins = 150
			PlayerData.write("k", profile, true)
			local _, again = PlayerData.acquire("k")
			t.expect.equal(again.coins, 150)
		end)
	end)
	t.test("เซิร์ฟเวอร์อื่นถืออยู่ โหลดไม่ได้", function()
		withStore({ k = { lock = { server = "other", time = os.time() } } }, function()
			t.expect.equal(PlayerData.acquire("k"), "locked")
		end)
	end)
	t.test("ล็อกหมดอายุแล้วโหลดได้", function()
		withStore({ k = { lock = { server = "other", time = os.time() - 999 } } }, function()
			t.expect.equal(PlayerData.acquire("k"), "ok")
		end)
	end)
	t.test("ห้ามเขียนทับข้อมูลของเซิร์ฟเวอร์อื่น", function()
		local data = { k = { profile = { version = 1, creatures = { { id = "x" } }, party = {} }, lock = { server = "other", time = os.time() } } }
		withStore(data, function()
			t.expect.equal(PlayerData.write("k", { version = 1, creatures = {}, party = {} }, true), false)
			t.expect.equal(#data.k.profile.creatures, 1)
		end)
	end)
end
