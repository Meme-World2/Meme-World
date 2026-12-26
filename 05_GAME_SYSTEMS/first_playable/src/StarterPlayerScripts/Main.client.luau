-- ปุ่ม HUD และเอฟเฟกต์ ไม่ตัดสินผลเกม
local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Rules = require(ReplicatedStorage:WaitForChild("Rules"))
local CaptureDevices = require(ReplicatedStorage:WaitForChild("Data"):WaitForChild("CaptureDevices"))
local Creatures = require(ReplicatedStorage.Data:WaitForChild("Creatures"))
local Weapons = require(ReplicatedStorage.Data:WaitForChild("Weapons"))
local Moves = require(ReplicatedStorage.Data:WaitForChild("Moves"))
local Elements = require(ReplicatedStorage.Data:WaitForChild("Elements"))
local Hud = require(script.Parent:WaitForChild("Hud"))
local Menu = require(script.Parent:WaitForChild("Menu"))
local Bag = require(script.Parent:WaitForChild("Bag"))
local Warnings = require(script.Parent:WaitForChild("Warnings"))
local Mount = require(script.Parent:WaitForChild("Mount"))
local remotes = ReplicatedStorage:WaitForChild("Remotes")
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui")
gui.Name = "Hud"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling -- ค่าเริ่มต้นตอนสร้างจากโค้ดคือ Global ทำให้พื้นหลังบังเนื้อหา
gui.Parent = player:WaitForChild("PlayerGui")

local hud = Hud.new(gui)
Warnings.start(gui)
task.spawn(Mount.start)
local menu = Menu.new(hud.root, player.UserId, player.DisplayName)
local bag = Bag.new(hud.root)
table.insert(hud.fullScreens, menu.screen)
table.insert(hud.fullScreens, bag.screen)
for _, module in { menu, bag } do
	for _, entry in module.badges do
		hud.addBadge(entry[1], entry[2])
	end
end
StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false) -- ปุ่มปืนใน HUD ใช้แทน

local function currentWeapon(): (Tool?, boolean)
	local character = player.Character
	for _, container in { character, player:FindFirstChildOfClass("Backpack") } do
		for _, tool in container:GetChildren() do
			if tool:IsA("Tool") and Weapons[tool:GetAttribute("Weapon")] then
				return tool, container == character
			end
		end
	end
	return nil, false
end

local function toggleWeapon()
	local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
	local tool, holding = currentWeapon()
	if not humanoid or not tool then return end
	if holding then humanoid:UnequipTools() else humanoid:EquipTool(tool) end
end

-- มอนในกระเป๋าสร้างใหม่เฉพาะตอนได้รายการจากเซิร์ฟเวอร์
local creatureItems, companionIndex, partyVersion = {}, 1, 0

local function setCreatures(creatures: { { id: string, species: string } }, selected: string)
	creatureItems, partyVersion = {}, partyVersion + 1
	for index, creature in creatures do
		local data = Creatures[creature.species]
		local name = `{data.displayName} #{index}`
		local mine = creature.id == selected
		if mine then companionIndex = index end
		creatureItems[index] = {
			name = name,
			kind = "Creature",
			icon = "paw",
			species = creature.species,
			status = if mine then "With you" else `#{index}`,
			stats = {
				{ "Element", Elements[data.element].displayName },
				{ "Health", tostring(data.maxHealth) },
				{ "Walk speed", tostring(data.walkSpeed) },
				{ "Skill", `{data.moves[1]} · {Moves[data.moves[1]].damage} damage` },
				{ "Sell price", `{data.sellPrice} coins` },
			},
			note = if mine then "With you now. Take another creature to sell this one." else nil,
			action = if mine then nil else "Take with me",
			onAction = function()
				remotes.Party:FireServer(creature.id)
			end,
			sell = if mine then nil else { id = creature.id, name = name, price = data.sellPrice },
		}
	end
end

-- ของในกระเป๋ามาจากของที่ผู้เล่นมีจริงเท่านั้น
local function bagItems()
	local weapons = {}
	for _, container in { player.Character, player:FindFirstChildOfClass("Backpack") } do
		for _, tool in container:GetChildren() do
			local data = tool:IsA("Tool") and Weapons[tool:GetAttribute("Weapon")]
			if not data then continue end
			local holding = container == player.Character
			table.insert(weapons, {
				name = data.displayName,
				kind = "Weapon",
				icon = "weapon",
				status = if holding then "Held" else "In bag",
				stats = { { "Damage", tostring(data.damage) }, { "Range", `{data.range} studs` }, { "Cooldown", `{data.cooldown}s` } },
				description = data.description,
				source = data.source,
				action = if holding then "Put away" else "Hold",
				onAction = toggleWeapon,
			})
		end
	end
	local device = CaptureDevices[player:GetAttribute("CaptureDevice") or Rules.STARTER_DEVICE]
	return {
		Creatures = creatureItems,
		Weapons = weapons,
		Gear = { {
			name = device.displayName,
			kind = "Catching gear",
			icon = "capture",
			status = "In use",
			stats = { { "Catch chance", `{math.round(device.rate * 100)}%` }, { "Uses", "Unlimited" } },
			description = device.description,
			source = device.source,
		} },
	}
end

local bagKey = ""
local function refreshBag()
	local items = bagItems()
	-- วาดใหม่เฉพาะตอนของเปลี่ยน
	local key = `{items.Gear[1].name}|{partyVersion}`
	for _, item in items.Weapons do
		key ..= `|{item.name}:{item.status}`
	end
	if key == bagKey then return end
	bagKey = key
	bag.set(items)
end

local function currentPage(): string?
	if menu.screen.Visible then return "menu" end
	if bag.screen.Visible then return "bag" end
	return nil
end

local fromMenu = false -- หน้าที่เปิดจากเมนู ปิดแล้วต้องกลับเมนู

local function show(page: string?, category: string?, index: number?)
	local focus: GuiObject? = nil
	if page == "menu" then
		focus = menu.open()
	elseif page == "bag" then
		refreshBag()
		focus = bag.open(category, index)
	end
	if page ~= "menu" then menu.screen.Visible = false end
	if page ~= "bag" then bag.screen.Visible = false end
	GuiService.SelectedObject = if UserInputService.PreferredInput == Enum.PreferredInput.Gamepad then focus else nil
end

local function close()
	show(if fromMenu then "menu" else nil)
	fromMenu = false
end

-- ปุ่มของหน้าไหน: เปิดอยู่แล้วคือปิด ไม่งั้นสลับไปหน้านั้น
local function press(page: string)
	if hud.isCelebrating() then return end
	local current = currentPage()
	if current == page then
		close()
		return
	end
	fromMenu = page ~= "menu" and (current == "menu" or (current ~= nil and fromMenu))
	show(page)
end

menu.closeButton.Activated:Connect(close)
bag.closeButton.Activated:Connect(close)
menu.bagTile.Activated:Connect(function() press("bag") end)
hud.teamHeader.Activated:Connect(function()
	if hud.isCelebrating() then return end
	fromMenu = false
	show("bag", "Creatures", companionIndex)
end)
bag.onSell = function(ids)
	remotes:WaitForChild("SellCreature"):FireServer(ids)
end

local function showCoins()
	bag.setCoins(player:GetAttribute("Coins") or 0)
end
player:GetAttributeChangedSignal("Coins"):Connect(showCoins)
showCoins()

-- รายชื่อผู้เล่นและแชทของ Roblox อยู่เหนือ UI ของเราเสมอ จึงต้องซ่อนไม่ให้บังหน้าเต็มจอ
local coreShown = true
local function syncCoreGui()
	local shown = not hud.isBusy()
	if shown == coreShown then return end
	coreShown = shown
	hud.play.Visible = shown
	for _, kind in { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Chat } do
		StarterGui:SetCoreGuiEnabled(kind, shown)
	end
end
for _, screen in hud.fullScreens do
	-- รอจบจังหวะก่อน ตอนสลับหน้าจะได้ไม่กระพริบ
	screen:GetPropertyChangedSignal("Visible"):Connect(function() task.defer(syncCoreGui) end)
end

local function viewCaught()
	if not hud.endCelebration() then return end
	fromMenu = false
	show("bag", "Creatures", #creatureItems) -- ตัวใหม่อยู่ท้ายรายการเสมอ
end
hud.keepButton.Activated:Connect(function() hud.endCelebration() end)
hud.viewButton.Activated:Connect(viewCaught)

remotes:WaitForChild("Party").OnClientEvent:Connect(function(creatures: { { id: string, species: string } }, selected: string)
	hud.setParty(creatures, selected)
	setCreatures(creatures, selected)
	local summary = `{#creatures} {if #creatures == 1 then "creature" else "creatures"}`
	for index, creature in creatures do
		if creature.id == selected then summary ..= ` · #{index} is with you` end
	end
	menu.setSummary(summary)
end)

local context = Instance.new("InputContext")
context.Name = "CreatureActions"
context.Parent = gui

local function bind(name: string, key: Enum.KeyCode, gamepad: Enum.KeyCode?, onPress: () -> ())
	local action = Instance.new("InputAction")
	action.Name = name
	action.Type = Enum.InputActionType.Bool
	for _, code in { key, gamepad } do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = code
		binding.Parent = action
	end
	if hud.buttons[name] then
		local touch = Instance.new("InputBinding")
		touch.UIButton = hud.buttons[name]
		touch.Parent = action
	end
	action.Pressed:Connect(onPress)
	action.Parent = context
end
bind("Fight", Enum.KeyCode.F, Enum.KeyCode.ButtonX, function()
	if not hud.isBusy() then remotes.Fight:FireServer() end
end)
local SKILL_KEYS = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.C, Enum.KeyCode.V }
for slot = 1, Rules.SKILL_SLOTS do
	bind("Skill" .. slot, SKILL_KEYS[slot], if slot == 1 then Enum.KeyCode.ButtonL1 else nil, function()
		if not hud.isBusy() then remotes.UseMove:FireServer(slot) end
	end)
end
bind("Capture", Enum.KeyCode.E, Enum.KeyCode.ButtonY, function()
	if bag.screen.Visible then bag.step(1) elseif hud.isCelebrating() then hud.endCelebration() elseif not hud.isBusy() then remotes.TryCapture:FireServer() end
end)
bind("PreviousTab", Enum.KeyCode.Q, Enum.KeyCode.DPadUp, function()
	if bag.screen.Visible then bag.step(-1) end
end)
bind("Menu", Enum.KeyCode.M, Enum.KeyCode.DPadLeft, function()
	press("menu")
end)
bind("Bag", Enum.KeyCode.B, Enum.KeyCode.DPadRight, function()
	if hud.isCelebrating() then viewCaught() else press("bag") end
end)
bind("Weapon", Enum.KeyCode.One, Enum.KeyCode.ButtonR1, function()
	if not hud.isBusy() then toggleWeapon() end
end)

bind("Mount", Enum.KeyCode.R, nil, function()
	if not hud.isBusy() then Mount.toggle() end
end)

-- ป้ายปุ่มเปลี่ยนตามคีย์บอร์ดหรือจอย และซ่อนบนจอสัมผัส
local KEY_NAMES = {
	[Enum.PreferredInput.KeyboardAndMouse] = { Fight = "F", Skill1 = "Z", Skill2 = "X", Skill3 = "C", Skill4 = "V", Capture = "E", PreviousTab = "Q", Weapon = "1", Menu = "M", Bag = "B" },
	[Enum.PreferredInput.Gamepad] = { Fight = "X", Skill1 = "L1", Capture = "Y", PreviousTab = "D-Pad ↑", Weapon = "R1", Menu = "D-Pad ←", Bag = "D-Pad →" },
}
local function updateKeys()
	local names = KEY_NAMES[UserInputService.PreferredInput]
	-- บางป้ายไม่มีปุ่มบน HUD จึงวนตามชื่อในตารางคีย์บอร์ดซึ่งมีครบ
	for name in KEY_NAMES[Enum.PreferredInput.KeyboardAndMouse] do
		hud.setKey(name, names and names[name] or "")
	end
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(updateKeys)
updateKeys()

local function popup(position: Vector3, text: string, color: Color3)
	local anchor = Instance.new("Attachment")
	anchor.WorldPosition = position + Vector3.new(0, 4, 0)
	anchor.Parent = workspace.Terrain
	local board = Instance.new("BillboardGui")
	board.Size = UDim2.fromOffset(160, 40)
	board.AlwaysOnTop = true
	board.Adornee = anchor
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Text, label.TextColor3 = text, color
	label.TextStrokeTransparency = 0
	label.FontFace = Hud.font(Enum.FontWeight.Bold)
	label.TextSize = 30
	label.Parent = board
	board.Parent = anchor
	TweenService:Create(board, TweenInfo.new(0.8), { StudsOffset = Vector3.new(0, 3, 0) }):Play()
	Debris:AddItem(anchor, 0.9)
end

local function tracer(from: Vector3, to: Vector3)
	local beam = Instance.new("Part")
	beam.Anchored, beam.CanCollide, beam.CanQuery, beam.CanTouch = true, false, false, false
	beam.Material = Enum.Material.Neon
	beam.Color = Color3.fromRGB(80, 220, 255)
	beam.Size = Vector3.new(0.15, 0.15, (to - from).Magnitude)
	beam.CFrame = CFrame.lookAt(from, to) * CFrame.new(0, 0, -beam.Size.Z / 2)
	beam.Parent = workspace
	Debris:AddItem(beam, 0.08)
end

remotes.Feedback.OnClientEvent:Connect(function(kind: string, value: any, amount: any)
	if kind == "Hit" then
		popup(value, "-" .. tostring(amount), Color3.fromRGB(255, 220, 90))
	elseif kind == "CaptureFail" then
		popup(value, "Got away!", Color3.fromRGB(255, 110, 110))
	elseif kind == "CaptureSuccess" then
		popup(value, "Caught!", Color3.fromRGB(120, 255, 150))
	elseif kind == "Caught" then -- ส่งให้เฉพาะคนที่จับได้
		hud.celebrate(value, amount)
	elseif kind == "Expired" then
		popup(value, "Gone", Color3.fromRGB(200, 200, 200))
	elseif kind == "Shot" then
		tracer(value, amount)
	elseif kind == "Message" then
		hud.message(value)
	end
end)

local highlight = Instance.new("Highlight")
highlight.FillTransparency = 1
highlight.OutlineColor = Color3.new(1, 1, 1)
highlight.Parent = gui

-- เลือกแบบเดียวกับเซิร์ฟเวอร์: ตัวที่น็อคในระยะจับมาก่อน แล้วค่อยตัวที่สั่งตีได้
local function nearest(position: Vector3, range: number, knocked: boolean): Model?
	local best, bestDistance = nil, range
	local now = workspace:GetServerTimeNow()
	for _, model in CollectionService:GetTagged("WildCreature") do
		local knockedUntil = model:GetAttribute("KnockedUntil")
		local matches = if knocked then Rules.isKnocked(knockedUntil, now) else knockedUntil == nil
		local distance = (model:GetPivot().Position - position).Magnitude
		if matches and distance <= bestDistance then
			best, bestDistance = model, distance
		end
	end
	return best
end

-- มอนของเราไม่มี tag จึงหาจากเจ้าของ และจำไว้จนกว่าจะหลุดจากแมพ
local companion: Model? = nil
local function findCompanion(): Model?
	if companion and companion.Parent then return companion end
	companion = nil
	for _, model in workspace:GetChildren() do
		if model:GetAttribute("OwnerId") == player.UserId then
			companion = model :: Model
			local humanoid = model:FindFirstChildOfClass("Humanoid")
			-- HUD มีชื่อกับเลือดของตัวนี้แล้ว ป้ายเหนือหัวจะไปทับป้ายจับ
			if humanoid then humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None end
			break
		end
	end
	return companion
end

-- คูลดาวน์ของแต่ละช่อง อ่านจาก attribute ที่เซิร์ฟเวอร์ตั้ง
local function skillStates(mine: Model?)
	local states = {}
	local species = mine and mine:GetAttribute("Species")
	if not species then return states end
	for slot = 1, Rules.SKILL_SLOTS do
		local moveId = Creatures[species].moves[slot]
		if moveId then
			local left = math.max((mine:GetAttribute("ReadyAt_" .. moveId) or 0) - workspace:GetServerTimeNow(), 0)
			states[slot] = { name = moveId, left = left, ratio = left / Moves[moveId].cooldown }
		end
	end
	return states
end

local function mapPoints(origin: Vector3)
	local points = {}
	for _, model in CollectionService:GetTagged("WildCreature") do
		local kind = if model:GetAttribute("KnockedUntil") then "knocked" else "wild"
		table.insert(points, { offset = model:GetPivot().Position - origin, kind = kind })
	end
	local pickups = workspace:FindFirstChild("WeaponPickups")
	if pickups and not currentWeapon() then
		for _, pad in pickups:GetChildren() do
			table.insert(points, { offset = pad:GetPivot().Position - origin, kind = "weapon" })
		end
	end
	return points
end

RunService.Heartbeat:Connect(function()
	if bag.screen.Visible then refreshBag() end
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local position = if root then root.Position else Vector3.zero
	local device = CaptureDevices[player:GetAttribute("CaptureDevice") or Rules.STARTER_DEVICE]
	local rate = math.round(device.rate * 100)

	local catchable = root and nearest(position, Rules.CAPTURE_RANGE, true)
	local fightable = root and nearest(position, Rules.ORDER_RANGE, false)
	local mine = findCompanion()
	local mineHumanoid = mine and mine:FindFirstChildOfClass("Humanoid")
	local ready = mineHumanoid ~= nil and mineHumanoid.Health > 0
	-- ระหว่างสู้ แถบบนต้องเป็นตัวที่มอนเราสู้อยู่ ไม่ใช่ตัวใกล้สุด
	local value = mine and mine:FindFirstChild("FightTarget") :: ObjectValue?
	local opponent = value and value.Value :: Model?
	local fighting = ready and opponent ~= nil and opponent.Parent ~= nil and opponent:GetAttribute("KnockedUntil") == nil
	local best = if fighting then opponent else catchable or (root and nearest(position, Rules.ORDER_RANGE, true)) or fightable
	local skills = skillStates(mine)

	local title, detail = "Find a wild creature", "Head for the red dots on the map"
	local target = nil
	if best then
		local name = Creatures[best:GetAttribute("Species")].displayName
		local knockedUntil = best:GetAttribute("KnockedUntil")
		if knockedUntil then
			local left = math.max(knockedUntil - workspace:GetServerTimeNow(), 0)
			target = { name = `{name} (knocked out)`, ratio = left / Rules.KNOCKOUT_SECONDS, text = `Gone in {math.ceil(left)}s`, knocked = true }
			title = if catchable then "Catch it before it's gone" else "Move closer to catch it"
			detail = `{device.displayName}: {rate}% chance`
		else
			local humanoid = best:FindFirstChildOfClass("Humanoid")
			local health, maxHealth = if humanoid then humanoid.Health else 0, if humanoid then humanoid.MaxHealth else 1
			target = { name = `{name} (wild)`, ratio = health / maxHealth, text = `{math.ceil(health)} / {maxHealth}`, knocked = false }
			title, detail = "Knock out the wild creature", "Press Fight to send your creature in"
			if fighting and skills[1] then
				local names = KEY_NAMES[UserInputService.PreferredInput]
				title = "Waiting for your order"
				detail = if names then `Press {names.Skill1} to use {skills[1].name}` else `Use {skills[1].name}`
			end
		end
	end

	if target and not target.knocked and not ready then detail = "Your creature is resting" end
	local tool, holding = currentWeapon()
	local look = if root then root.CFrame.LookVector else -Vector3.zAxis
	hud.setPrompt(if hud.isBusy() then nil else catchable or nil)
	hud.render({
		title = title,
		detail = detail,
		target = target,
		canAttack = ready and (fighting or fightable ~= nil),
		fighting = fighting,
		skills = skills,
		canCapture = catchable ~= nil,
		captureRate = device.rate,
		companion = if mineHumanoid then { health = mineHumanoid.Health, maxHealth = mineHumanoid.MaxHealth } else nil,
		hasWeapon = tool ~= nil,
		holdingWeapon = holding,
		map = if root then mapPoints(position) else {},
		facing = math.deg(math.atan2(look.X, -look.Z)),
	})
	-- ตัวที่กำลังเตือนมี Highlight สีแดงอยู่แล้ว โมเดลเดียวห้ามมีสองอัน
	highlight.Adornee = if best and best:GetAttribute("Casting") then nil else best
	highlight.OutlineColor = if target and target.knocked then Hud.YELLOW else Color3.new(1, 1, 1)
end)

local AIM_ASSIST = 50 -- พิกเซล ช่วยให้แตะบนมือถือโดนง่ายขึ้น

local function aimPoint(screen: Vector2): Vector3
	local camera = workspace.CurrentCamera
	local best, bestDistance = nil, AIM_ASSIST
	for _, model in CollectionService:GetTagged("WildCreature") do
		local center = model:GetPivot().Position
		local point, visible = camera:WorldToViewportPoint(center)
		local distance = (Vector2.new(point.X, point.Y) - screen).Magnitude
		if visible and distance <= bestDistance then
			best, bestDistance = center, distance
		end
	end
	if best then return best end

	local ray = camera:ViewportPointToRay(screen.X, screen.Y)
	local params = RaycastParams.new()
	params.FilterDescendantsInstances = { player.Character }
	local result = workspace:Raycast(ray.Origin, ray.Direction * 500, params)
	return if result then result.Position else ray.Origin + ray.Direction * 500
end

local nextShot = 0
local function shoot(screen: Vector2)
	if hud.isBusy() then return end
	local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
	local weapon = tool and Weapons[tool:GetAttribute("Weapon")]
	if not weapon or os.clock() < nextShot then return end
	nextShot = os.clock() + weapon.cooldown
	remotes.Shoot:FireServer(aimPoint(screen))
end

-- ใช้ UserInputService เพราะต้องรู้ว่าคลิกโดนปุ่ม UI หรือไม่
UserInputService.InputBegan:Connect(function(input, onGui)
	if onGui then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		shoot(UserInputService:GetMouseLocation())
	elseif input.KeyCode == Enum.KeyCode.ButtonR2 then
		shoot(workspace.CurrentCamera.ViewportSize / 2)
	end
end)
UserInputService.TouchTapInWorld:Connect(function(position, onGui)
	if not onGui then
		shoot(position) -- ค่านี้รวมขอบบนของจอมาแล้ว
	end
end)
