-- ขี่หมาฝั่งเครื่องผู้เล่น: คุมการเดินตอนขี่ และเล่นท่ากับเอฟเฟกต์ของทุกคน
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local remote = ReplicatedStorage:WaitForChild("Remotes"):WaitForChild("Mount")
local player = Players.LocalPlayer

local Mount = {}
local Config, Rig, SummonFX
local rigs = {}
local wasRiding, leaving = false, false

local function myRig()
	local character = player.Character
	local rig = character and rigs[character]
	return if rig and character:GetAttribute("MountPhase") == "Ride" then rig else nil
end

function Mount.toggle()
	if leaving then return end
	local rig = myRig()
	if not rig then
		remote:FireServer("Toggle")
		return
	end
	if rig.Jump then return end
	leaving = true
	rig.Hum.WalkSpeed = 0 -- หยุดก่อนเซิร์ฟเวอร์รับช่วง
	task.delay(0.25, function()
		remote:FireServer("Toggle")
		task.wait(1)
		leaving = false
	end)
end

local function held(keys: { Enum.KeyCode }): boolean
	if UserInputService:GetFocusedTextBox() then return false end
	for _, key in keys do
		if UserInputService:IsKeyDown(key) then return true end
	end
	return false
end

local function control(rig, dt: number)
	local hum, root, char = rig.Hum, rig.Root, rig.Char
	if not wasRiding then
		wasRiding = true
		hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, false) -- ท่ากระโดดเป็นตัวกำหนดจังหวะลอย
		hum:SetStateEnabled(Enum.HumanoidStateType.Seated, false)
	end
	if leaving then return end
	local dir = hum.MoveDirection
	if dir.Magnitude > 0.05 then
		local _, yaw = root.CFrame:ToOrientation()
		local goal = math.atan2(-dir.X, -dir.Z)
		local diff = (goal - yaw + math.pi) % (2 * math.pi) - math.pi
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, yaw + diff * (1 - math.exp(-Config.TurnSpeed * dt)), 0)
	end
	local mode = if held(Config.SneakKeys) then "Sneak" elseif held(Config.RunKeys) then "Run" else "Walk"
	if char:GetAttribute("MountMode") ~= mode then
		char:SetAttribute("MountMode", mode)
		remote:FireServer("Mode", mode)
	end
	hum.WalkSpeed = Config.Speed[mode]
end

local function step(dt: number)
	for _, other in Players:GetPlayers() do
		local char = other.Character
		if char and char:GetAttribute("MountPhase") and not rigs[char] then
			local rig = Rig.new(char, other == player)
			if rig then
				rigs[char] = rig
				if char:GetAttribute("MountPhase") == "Summon" then
					rig.FX = SummonFX.new(char:GetAttribute("MountOrigin"), char)
				end
			end
		end
	end
	for char, rig in rigs do
		local phase = char:GetAttribute("MountPhase")
		if char.Parent and rig.Part.Parent and rig.Hum.Health > 0 and phase then
			if rig.IsLocal then
				if phase == "Ride" then
					control(rig, dt)
				elseif wasRiding then
					wasRiding = false
					rig.Hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
					rig.Hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
				end
			end
			rig:Step(dt)
			if rig.FX and not rig.FX:Step((rig.SummonFrame or 0) + 1) then
				rig.FX = nil
			end
			if phase == "Dismiss" and not rig.Smoked then
				rig.Smoked = true
				SummonFX.puff(char:GetAttribute("MountOrigin"))
			end
		else
			if rig.FX then rig.FX:Destroy() end
			if rig.IsLocal then
				if wasRiding then -- หลุดจากการขี่กลางทาง ต้องกลับมากระโดดได้
					rig.Hum:SetStateEnabled(Enum.HumanoidStateType.Jumping, true)
					rig.Hum:SetStateEnabled(Enum.HumanoidStateType.Seated, true)
				end
				wasRiding = false
			end
			rig:Destroy()
			rigs[char] = nil
		end
	end
end

function Mount.start()
	if not game:IsLoaded() then game.Loaded:Wait() end -- โมดูลข้างล่าง require กันเองโดยไม่รอ
	local folder = ReplicatedStorage:WaitForChild("WolfMount")
	Config = require(folder.Config)
	Rig = require(folder.MountAnimator)
	SummonFX = require(folder.SummonFX)

	UserInputService.JumpRequest:Connect(function()
		local rig = myRig()
		if rig and not rig.Jump and not leaving and rig.Hum.FloorMaterial ~= Enum.Material.Air then
			rig:StartJump()
			remote:FireServer("Jump")
		end
	end)
	RunService.PreSimulation:Connect(step)
end

return Mount
