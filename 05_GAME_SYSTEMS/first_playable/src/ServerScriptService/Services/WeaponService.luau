-- แจกอาวุธและตัดสินการยิง เครื่องผู้เล่นส่งมาแค่จุดที่เล็ง
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Weapons = require(ReplicatedStorage.Data.Weapons)
local CombatService = require(script.Parent.CombatService)
local CreatureService = require(script.Parent.CreatureService)
local PlayerData = require(script.Parent.PlayerData)
local feedback = ReplicatedStorage.Remotes.Feedback

local WeaponService = {}
local nextShot: { [Player]: number } = {}

local function buildTool(id: string): Tool
	local tool = Instance.new("Tool")
	tool.Name = Weapons[id].displayName
	tool.CanBeDropped = false
	tool.Grip = CFrame.new(0, -0.2, 0.5)
	tool:SetAttribute("Weapon", id)

	local handle = Instance.new("Part")
	handle.Name = "Handle"
	handle.Size = Vector3.new(0.4, 0.6, 1.8)
	handle.Color = Color3.fromRGB(60, 65, 80)
	handle.CanCollide = false
	handle.Massless = true
	handle.Parent = tool

	local tip = Instance.new("Part")
	tip.Name = "Tip"
	tip.Size = Vector3.new(0.3, 0.3, 0.4)
	tip.Color = Color3.fromRGB(80, 220, 255)
	tip.Material = Enum.Material.Neon
	tip.CanCollide = false
	tip.Massless = true
	tip.CFrame = handle.CFrame * CFrame.new(0, 0.1, -1.1)
	tip.Parent = tool
	local weld = Instance.new("WeldConstraint")
	weld.Part0, weld.Part1 = handle, tip
	weld.Parent = tip
	return tool
end

-- ใส่อาวุธที่ผู้เล่นมีลงกระเป๋า และ StarterGear เพื่อให้ได้คืนหลังเกิดใหม่
function WeaponService.equipSaved(player: Player)
	local profile = PlayerData.get(player)
	local id = profile and profile.weapon
	if not id or not Weapons[id] then return end
	for _, container in { player:FindFirstChild("StarterGear"), player:FindFirstChild("Backpack") } do
		buildTool(id).Parent = container
	end
end

function WeaponService.give(player: Player, id: string): boolean
	local profile = PlayerData.get(player)
	if not profile or not Weapons[id] or profile.weapon == id then return false end
	profile.weapon = id
	WeaponService.equipSaved(player)
	feedback:FireClient(player, "Message", `Got the {Weapons[id].displayName}. Press 1 to hold it`)
	return true
end

-- ผู้เล่นและมอนที่มีเจ้าของไม่บังและไม่โดนกระสุน
local function shotParams(): RaycastParams
	local ignore = {}
	for _, player in Players:GetPlayers() do
		if player.Character then table.insert(ignore, player.Character) end
	end
	for model, creature in CreatureService.getAll() do
		if creature.owner then table.insert(ignore, model) end
	end
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = ignore
	return params
end

function WeaponService.shoot(player: Player, aim: any): boolean
	local character, root = CombatService.livingCharacter(player)
	local tool = character and character:FindFirstChildOfClass("Tool")
	local weapon = tool and Weapons[tool:GetAttribute("Weapon")]
	if not weapon or typeof(aim) ~= "Vector3" then return false end

	local origin = root.Position + Vector3.new(0, 1.5, 0)
	local offset = aim - origin
	if not (offset.Magnitude > 0.1 and offset.Magnitude < 10000) then return false end -- กัน NaN และค่าไม่สิ้นสุด

	local now = os.clock()
	if now < (nextShot[player] or 0) then return false end
	nextShot[player] = now + weapon.cooldown * 0.9 -- เผื่อเน็ตแกว่ง

	local direction = offset.Unit * weapon.range
	local result = workspace:Raycast(origin, direction, shotParams())
	local handle = tool:FindFirstChild("Handle")
	feedback:FireAllClients("Shot", if handle then handle.Position else origin, if result then result.Position else origin + direction)

	local model = result and result.Instance:FindFirstAncestorOfClass("Model")
	local wild = model and CreatureService.get(model)
	if not wild then return false end
	if wild.knockedUntil then
		feedback:FireClient(player, "Message", "It's knocked out. Catch it!")
		return false
	end
	CombatService.damage(wild, character, weapon.damage)
	local companion = CreatureService.companionOf(player)
	if companion and not wild.knockedUntil then
		CreatureService.setTarget(wild, companion.model) -- มอนป่าไปเอาคืนกับมอนของคนยิง
	end
	return true
end

function WeaponService.forget(player: Player)
	nextShot[player] = nil
end

function WeaponService.start()
	for _, pad in workspace.WeaponPickups:GetChildren() do
		local id = pad:GetAttribute("Weapon")
		local board = Instance.new("BillboardGui")
		board.Size = UDim2.fromOffset(140, 30)
		board.StudsOffset = Vector3.new(0, 3, 0)
		board.MaxDistance = 80
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = Weapons[id].displayName
		label.TextColor3 = Color3.new(1, 1, 1)
		label.TextStrokeTransparency = 0
		label.Font = Enum.Font.GothamBold
		label.TextSize = 18
		label.Parent = board
		board.Parent = pad
		pad.Touched:Connect(function(hit)
			local player = Players:GetPlayerFromCharacter(hit.Parent)
			if player then WeaponService.give(player, id) end
		end)
	end
end

return WeaponService
