return function(t)
	local Rules = require(game.ReplicatedStorage.Rules)
	local Devices = require(game.ReplicatedStorage.Data.CaptureDevices)
	t.test("น็อคแล้วรอจับ 30 วินาที", function() t.expect.equal(Rules.KNOCKOUT_SECONDS, 30) end)
	t.test("ยังไม่น็อคจับไม่ได้", function() t.expect.equal(Rules.isKnocked(nil, 100), false) end)
	t.test("น็อคและยังไม่หมดเวลาจับได้", function() t.expect.equal(Rules.isKnocked(130, 129.9), true) end)
	t.test("หมดเวลาพอดีจับไม่ได้", function() t.expect.equal(Rules.isKnocked(130, 130), false) end)
	t.test("มอน 3 ชนิดมีธาตุ สีตามธาตุ และพุ่งชนในช่อง 1", function()
		local Creatures = require(game.ReplicatedStorage.Data.Creatures)
		local Elements = require(game.ReplicatedStorage.Data.Elements)
		local Moves = require(game.ReplicatedStorage.Data.Moves)
		for species, element in { TestBlob = "Fire", WaterBlob = "Water", PlantBlob = "Plant" } do
			local data = Creatures[species]
			t.expect.equal(data.element, element)
			t.expect.equal(data.color, Elements[element].color)
			t.expect.equal(data.moves[1], "Charge")
			t.expect.equal(Moves[data.moves[1]] ~= nil, true)
		end
	end)
	t.test("ทุกชนิดมีราคาขายเป็นจำนวนเต็มบวก", function()
		for _, data in require(game.ReplicatedStorage.Data.Creatures) do
			t.expect.equal(data.sellPrice > 0 and data.sellPrice % 1 == 0, true)
		end
	end)
	t.test("อุปกรณ์เริ่มต้น 60%", function() t.expect.equal(Devices[Rules.STARTER_DEVICE].rate, 0.6) end)
end
