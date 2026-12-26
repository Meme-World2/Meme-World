-- ข้อขี่จริงใช้เวลาราว 15 วินาที และต้อง import SnowWolf ไว้ใน ReplicatedStorage ก่อน
return function(t)
	local folder = game.ReplicatedStorage.WolfMount
	local Shared = require(folder.Shared)
	local Mount = require(game.ServerScriptService.Services.MountService)

	t.test("ข้อมูลท่าขี่ครบทุกเฟรม", function()
		local frameBytes = (#require(folder.Clips.Skeleton).Bones + 6) * 8 + 18
		for _, name in { "Idle", "Walk", "Run", "Sneak", "Jump", "Mount", "Summon" } do
			local clip = require(folder.Clips[name])
			t.expect.equal(#clip.Data * 3 / 4, clip.Frames * frameBytes)
		end
	end)

	t.test("เรียกหมา ขี่ แล้วลง ค่าตัวละครกลับเหมือนเดิม", function()
		if not Shared.findWolf(game.ReplicatedStorage) then error("ยังไม่ได้ import SnowWolf") end
		local player = game.Players:GetPlayers()[1]
		local character = player.Character
		local humanoid, root = character.Humanoid, character.HumanoidRootPart
		local start = root.CFrame
		local speed, hip, jump = humanoid.WalkSpeed, humanoid.HipHeight, humanoid.JumpHeight
		root.CFrame = CFrame.new(200, 3, 200)
		task.wait(0.5)
		local ok, err = pcall(function()
			Mount.toggle(player)
			t.expect.equal(character:GetAttribute("MountPhase"), "Ride")
			Mount.setMode(player, "Run")
			t.expect.equal(character:GetAttribute("MountMode"), "Run")
			Mount.toggle(player)
			t.expect.equal(character:GetAttribute("MountPhase"), nil)
			t.expect.equal(character:FindFirstChild("MountWolf"), nil)
			t.expect.equal(humanoid.WalkSpeed, speed)
			t.expect.equal(humanoid.HipHeight, hip)
			t.expect.equal(humanoid.JumpHeight, jump)
			t.expect.equal(root.Anchored, false)
		end)
		root.CFrame = start
		if not ok then error(err, 0) end
	end)
end
