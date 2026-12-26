-- หน้าตา HUD ทั้งหมด วาดตามค่าที่ Main ส่งมา ไม่คุยกับเซิร์ฟเวอร์และไม่รับปุ่มเอง
-- ขนาดทุกตัวคิดบนจอ 1920x1080 แล้ว UIScale ย่อขยายให้พอดีจอจริง
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Ui = require(script.Parent:WaitForChild("Ui"))
local Creatures = require(ReplicatedStorage:WaitForChild("Data"):WaitForChild("Creatures"))
local Rules = require(ReplicatedStorage:WaitForChild("Rules"))

local CREAM, GOLD, INK, RED, WILD, YELLOW, GREEN = Ui.CREAM, Ui.GOLD, Ui.INK, Ui.RED, Ui.WILD, Ui.YELLOW, Ui.GREEN
local make, round, border, label = Ui.make, Ui.round, Ui.border, Ui.label
local keyBadge, icon, portrait = Ui.keyBadge, Ui.icon, Ui.portrait

local MIN_SCALE = 0.45
local MAP_STUDS = 90 -- ระยะจากกลางแผนที่ย่อถึงขอบ ตัวที่ไกลกว่านี้เกาะขอบไว้
local MAP_RADIUS = 92
local TEAM_TOP = 190
local TEAM_ROW = 86
local TEAM_MAX = 4
local BIG = { position = UDim2.new(1, -150, 1, -200), size = 152 }
local SMALL = { position = UDim2.new(1, -302, 1, -290), size = 96 }
local SLOT_SIZE, SLOT_GAP = 100, 14

export type State = {
	title: string,
	detail: string,
	target: { name: string, ratio: number, text: string, knocked: boolean }?,
	canAttack: boolean,
	fighting: boolean,
	skills: { [number]: { name: string, left: number, ratio: number } }, -- ช่องที่ว่างไม่มีค่า
	canCapture: boolean,
	captureRate: number,
	companion: { health: number, maxHealth: number }?,
	hasWeapon: boolean,
	holdingWeapon: boolean,
	map: { { offset: Vector3, kind: string } },
	facing: number,
}

local Hud = {}
Hud.CREAM, Hud.GOLD, Hud.YELLOW = CREAM, GOLD, YELLOW
Hud.font = Ui.font

local function bar(parent: Instance, color: Color3, props: { [string]: any }): Frame
	local back = make("Frame", { BackgroundColor3 = INK, BackgroundTransparency = 0.25 }, parent)
	for key, value in props do
		back[key] = value
	end
	round(back)
	border(back, CREAM, 2, 0.4)
	local fill = make("Frame", { Name = "Fill", BackgroundColor3 = color, BackgroundTransparency = 0, Size = UDim2.fromScale(1, 1) }, back)
	round(fill)
	return fill
end

local function setBar(fill: Frame, ratio: number)
	fill.Size = UDim2.fromScale(math.clamp(ratio, 0, 1), 1)
	fill.Visible = ratio > 0
end

local function skill(parent: Instance, name: string, text: string)
	local button = make("TextButton", {
		Name = name,
		Text = "",
		AutoButtonColor = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundColor3 = INK,
	}, parent)
	round(button)
	local edge = border(button, CREAM, 3)
	local caption = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 1, 22),
		Size = UDim2.fromOffset(200, 30),
	}, button)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, caption)
	local badge = keyBadge(caption)
	local captionText = label(caption, text, 23, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 30), AutomaticSize = Enum.AutomaticSize.X })
	local paint = icon(button, name)

	local slot
	local function place(target)
		if slot == target then return end
		local goal = { Position = target.position, Size = UDim2.fromOffset(target.size, target.size) }
		if slot then
			TweenService:Create(button, TweenInfo.new(0.15), goal):Play()
		else
			button.Position, button.Size = goal.Position, goal.Size
		end
		slot = target
	end
	local function style(enabled: boolean, color: Color3, iconColor: Color3)
		button.BackgroundColor3 = if enabled then color else INK
		button.BackgroundTransparency = if enabled then 0 else 0.55
		edge.Transparency = if enabled then 0 else 0.6
		paint(if enabled then iconColor else CREAM:Lerp(INK, 0.35))
	end
	return { button = button, badge = badge, caption = captionText, place = place, style = style }
end

local function skillSlot(parent: Instance, index: number)
	local button = make("TextButton", {
		Name = "Slot" .. index,
		Text = "",
		AutoButtonColor = false,
		Position = UDim2.fromOffset((index - 1) * (SLOT_SIZE + SLOT_GAP), 0),
		Size = UDim2.fromOffset(SLOT_SIZE, SLOT_SIZE),
		BackgroundColor3 = INK,
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, button)
	local edge = border(button, CREAM, 3)
	local name = label(button, "", 21, { Name = "MoveName", Position = UDim2.fromScale(0, 0.56), Size = UDim2.fromScale(1, 0.38) })
	-- เงาหดลงตามคูลดาวน์ที่เหลือ
	local shade = make("Frame", {
		Name = "Cooldown",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(0, 0, 0),
		BackgroundTransparency = 0.35,
		Visible = false,
	}, button)
	make("UICorner", { CornerRadius = UDim.new(0, 18) }, shade)
	local number = label(button, "", 27, { Name = "Seconds", Position = UDim2.fromScale(0, 0.18), Size = UDim2.fromScale(1, 0.4), FontFace = Ui.font(Enum.FontWeight.Bold) })
	local badge = keyBadge(button)
	badge.Position = UDim2.fromOffset(-6, -8)

	local function render(state: { name: string, left: number, ratio: number }?)
		button.BackgroundTransparency = if state then 0.15 else 0.65
		edge.Transparency = if state then 0 else 0.7
		name.Text = if state then state.name else "Empty"
		name.TextTransparency = if state then 0 else 0.45
		local left = if state then state.left else 0
		shade.Visible = left > 0
		shade.Size = UDim2.fromScale(1, math.clamp(if state then state.ratio else 0, 0, 1))
		number.Text = if left > 0 then tostring(math.ceil(left)) else ""
	end
	return { button = button, badge = badge, render = render }
end

function Hud.new(gui: ScreenGui)
	local hud = {}
	local root = make("Frame", { Name = "Root" }, gui)
	hud.root = root
	-- ของที่เห็นตอนเล่นอยู่ในกรอบเดียว จะได้ซ่อนพร้อมกันตอนเปิดหน้าเต็มจอ
	local play = make("Frame", { Name = "Play", Size = UDim2.fromScale(1, 1) }, root)
	hud.play = play
	local scale = make("UIScale", {}, root)

	-- แผนที่ย่อ
	local map = make("Frame", {
		Name = "Map",
		Position = UDim2.fromOffset(48, 28),
		Size = UDim2.fromOffset(MAP_RADIUS * 2 + 16, MAP_RADIUS * 2 + 16),
		BackgroundColor3 = Color3.fromRGB(110, 168, 120),
		BackgroundTransparency = 0.15,
	}, play)
	round(map)
	border(map, CREAM, 5)
	local mapRing = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.5, 0.5),
	}, map)
	round(mapRing)
	border(mapRing, CREAM, 2, 0.65)
	local arrow = label(map, "▲", 30, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(34, 34),
		ZIndex = 3,
	})
	local dots: { Frame } = {}

	-- ปุ่มเมนูและกระเป๋าข้างแผนที่ย่อ
	local function shortcut(name: string, x: number): (TextButton, TextLabel)
		local button = make("TextButton", {
			Name = name,
			Text = "",
			Position = UDim2.fromOffset(x, 36),
			Size = UDim2.fromOffset(60, 60),
			BackgroundColor3 = INK,
			BackgroundTransparency = 0.2,
		}, play)
		round(button)
		border(button, CREAM, 3)
		icon(button, string.lower(name))(CREAM)
		local badge = keyBadge(button)
		badge.AnchorPoint = Vector2.new(0.5, 0)
		badge.Position = UDim2.new(0.5, 0, 1, 8)
		return button, badge
	end
	local menuShortcut, menuBadge = shortcut("Menu", 268)
	local bagShortcut, bagBadge = shortcut("Bag", 344)

	-- เป้าหมายตอนนี้
	local objective = make("Frame", { Name = "Objective", Position = UDim2.fromOffset(48, 254), Size = UDim2.fromOffset(460, 70) }, play)
	local marker = make("Frame", {
		Position = UDim2.fromOffset(4, 9),
		Size = UDim2.fromOffset(16, 16),
		Rotation = 45,
		BackgroundColor3 = GOLD,
		BackgroundTransparency = 0,
	}, objective)
	border(marker, INK, 2, 0.35)
	local title = label(objective, "", 27, {
		Name = "Title",
		Position = UDim2.fromOffset(36, 0),
		Size = UDim2.new(1, -36, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Hud.font(Enum.FontWeight.Medium),
	})
	local detail = label(objective, "", 22, {
		Name = "Detail",
		Position = UDim2.fromOffset(36, 36),
		Size = UDim2.new(1, -36, 0, 30),
		TextXAlignment = Enum.TextXAlignment.Left,
	})

	-- มอนป่าที่เล็งอยู่
	local target = make("Frame", {
		Name = "Target",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 0),
		Size = UDim2.fromOffset(620, 96),
		Visible = false,
	}, play)
	local targetName = label(target, "", 29, { Size = UDim2.new(1, 0, 0, 38), FontFace = Hud.font(Enum.FontWeight.Medium) })
	local targetFill = bar(target, WILD, { Position = UDim2.fromOffset(0, 42), Size = UDim2.new(1, 0, 0, 18) })
	local targetText = label(target, "", 22, { Position = UDim2.fromOffset(0, 64), Size = UDim2.new(1, 0, 0, 30) })

	local toast = label(root, "", 25, {
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 116),
		Size = UDim2.fromOffset(0, 50),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.2,
		Visible = false,
		ZIndex = 15, -- เหนือกระเป๋า ใต้หน้าฉลอง
	})
	round(toast)
	make("UIPadding", { PaddingLeft = UDim.new(0, 28), PaddingRight = UDim.new(0, 28) }, toast)

	-- มอนที่พาไป
	local companion = make("Frame", {
		Name = "Companion",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -18),
		Size = UDim2.fromOffset(520, 92),
	}, play)
	local companionName = label(companion, "", 23, { Size = UDim2.new(1, 0, 0, 32) })
	local companionFill = bar(companion, GREEN, { Position = UDim2.fromOffset(0, 36), Size = UDim2.new(1, 0, 0, 22) })
	local companionText = label(companion, "", 21, { Position = UDim2.fromOffset(0, 62), Size = UDim2.new(1, 0, 0, 28) })

	-- ช่องสกิล อยู่เหนือเลือดมอนเรา
	local skillBar = make("Frame", {
		Name = "Skills",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -122),
		Size = UDim2.fromOffset(Rules.SKILL_SLOTS * (SLOT_SIZE + SLOT_GAP) - SLOT_GAP, SLOT_SIZE),
	}, play)
	local slots = {}
	for index = 1, Rules.SKILL_SLOTS do
		slots[index] = skillSlot(skillBar, index)
	end

	-- รายชื่อมอนด้านขวา เริ่มใต้รายชื่อผู้เล่นของ Roblox
	local team = make("Frame", {
		Name = "Team",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -44, 0, TEAM_TOP),
		Size = UDim2.fromOffset(330, 0),
	}, play)
	make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right, Padding = UDim.new(0, 12) }, team)
	local header = make("TextButton", { Name = "OpenParty", Text = "", Size = UDim2.new(1, 0, 0, 40) }, team)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Right,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 10),
	}, header)
	local count = label(header, "", 23, { Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X })
	hud.teamHeader = header

	-- ปุ่มวงกลม
	local attack = skill(play, "attack", "Fight")
	local capture = skill(play, "capture", "Catch")
	local weapon = skill(play, "weapon", "Blaster")
	weapon.place({ position = UDim2.new(1, -372, 1, -136), size = 96 })
	local ring = make("Frame", {
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 20, 1, 20),
		Visible = false,
	}, capture.button)
	round(ring)
	border(ring, INK, 8, 0.45)
	local ringLeft = make("Frame", { Size = UDim2.fromScale(1, 1) }, ring)
	round(ringLeft)
	border(ringLeft, YELLOW, 8)
	local ringGradient = make("UIGradient", { Type = Enum.GradientType.Conical, Rotation = -90 }, ringLeft:FindFirstChildOfClass("UIStroke"))

	-- ป้ายใต้มอนที่จับได้
	local prompt = make("BillboardGui", {
		Name = "CapturePrompt",
		AlwaysOnTop = true,
		Size = UDim2.fromOffset(260, 64),
		StudsOffsetWorldSpace = Vector3.new(0, -2.6, 0),
		Enabled = false,
		ResetOnSpawn = false,
	}, gui.Parent)
	local promptScale = make("UIScale", {}, prompt)
	local pill = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(236, 56),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.2,
	}, prompt)
	round(pill)
	border(pill, GOLD, 2)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 12),
	}, pill)
	local promptBadge = keyBadge(pill)
	label(pill, "Catch", 25, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X })
	local promptRate = label(pill, "", 25, { LayoutOrder = 2, Size = UDim2.fromOffset(0, 36), AutomaticSize = Enum.AutomaticSize.X, TextColor3 = YELLOW })

	-- หน้าฉลองตอนจับได้ บังทั้งจอรวมแถบบนของ Roblox
	local party = make("Frame", {
		Name = "Celebration",
		Position = UDim2.fromOffset(0, -140),
		Size = UDim2.new(1, 0, 1, 140),
		BackgroundColor3 = Color3.fromRGB(34, 56, 77),
		ClipsDescendants = true,
		Active = true, -- คลิกบนหน้านี้แล้วไม่ยิงปืน
		Visible = false,
		ZIndex = 20,
	}, root)
	local stage = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 70),
		Size = UDim2.fromOffset(1920, 1022),
	}, party)
	-- แสงรอบตัวมอน: gradient หนึ่งแผ่นใส่ได้แค่ 4 แฉก (จำกัด 20 จุด) จึงซ้อน 3 แผ่น
	local points = {}
	for ray = 0, 3 do
		local start = ray / 4 + 0.02
		for _, point in { { 0, 1 }, { 0.002, 0.88 }, { 0.042, 0.88 }, { 0.044, 1 } } do
			table.insert(points, NumberSequenceKeypoint.new(start + point[1], point[2]))
		end
	end
	table.insert(points, 1, NumberSequenceKeypoint.new(0, 1))
	table.insert(points, NumberSequenceKeypoint.new(1, 1))
	local rays = {}
	for sheet = 1, 3 do
		local light = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(960, 430),
			Size = UDim2.fromOffset(4000, 4000),
			BackgroundColor3 = Color3.fromRGB(255, 227, 160),
			BackgroundTransparency = 0,
		}, stage)
		rays[sheet] = make("UIGradient", { Type = Enum.GradientType.Conical, Transparency = NumberSequence.new(points) }, light)
	end
	label(stage, "Caught!", 64, { Position = UDim2.fromOffset(0, 24), Size = UDim2.new(1, 0, 0, 100), FontFace = Hud.font(Enum.FontWeight.Medium) })
	local halo = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(960, 430),
		Size = UDim2.fromOffset(540, 540),
		BackgroundColor3 = Color3.fromRGB(255, 217, 138),
		BackgroundTransparency = 0.8,
	}, stage)
	round(halo)
	border(halo, GOLD, 3)
	local pop = make("UIScale", {}, halo)
	local caughtName = label(stage, "", 40, { Position = UDim2.fromOffset(0, 726), Size = UDim2.new(1, 0, 0, 60), FontFace = Hud.font(Enum.FontWeight.Medium) })
	make("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromOffset(960, 800), Size = UDim2.fromOffset(420, 2), BackgroundColor3 = GOLD, BackgroundTransparency = 0 }, stage)
	local function choice(name: string, text: string, x: number, main: boolean)
		local button = make("TextButton", {
			Name = name,
			Text = "",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(x, 834),
			Size = UDim2.fromOffset(310, 76),
			BackgroundColor3 = if main then CREAM else INK,
			BackgroundTransparency = if main then 0 else 0.4,
		}, stage)
		round(button)
		border(button, if main then GOLD else CREAM, 3, if main then 0 else 0.5)
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 12),
		}, button)
		local badge = keyBadge(button)
		if main then badge.BackgroundColor3, badge.TextColor3 = INK, CREAM end
		local caption = label(button, text, 27, { LayoutOrder = 1, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X })
		if main then
			caption.TextColor3 = INK
			caption:FindFirstChildOfClass("UIStroke"):Destroy()
		end
		return button, badge
	end
	local keepButton, keepBadge = choice("KeepPlaying", "Keep playing", 790, false)
	local viewButton, viewBadge = choice("ViewCreature", "View creature", 1130, true)
	hud.keepButton, hud.viewButton = keepButton, viewButton

	local openedAt = 0
	function hud.celebrate(species: string, index: number)
		for _, screen in hud.fullScreens do
			if screen ~= party then screen.Visible = false end
		end
		local old = halo:FindFirstChild("Face")
		if old then old:Destroy() end
		local face = portrait(halo, species, 380, false)
		face.Name = "Face"
		face.AnchorPoint = Vector2.new(0.5, 0.5)
		face.Position = UDim2.fromScale(0.5, 0.5)
		caughtName.Text = `{Creatures[species].displayName} #{index}`
		openedAt = os.clock()
		party.Visible = true
		party.BackgroundTransparency = 1
		pop.Scale = 0.3
		TweenService:Create(party, TweenInfo.new(0.2), { BackgroundTransparency = 0 }):Play()
		TweenService:Create(pop, TweenInfo.new(0.5, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		for sheet, light in rays do
			light.Rotation = sheet * 30
			TweenService:Create(light, TweenInfo.new(60, Enum.EasingStyle.Linear, Enum.EasingDirection.In, -1), { Rotation = sheet * 30 + 360 }):Play()
		end
	end

	function hud.isCelebrating(): boolean
		return party.Visible
	end

	-- มีหน้าเต็มจอบังอยู่ ห้ามสั่งสู้ จับ ยิง หรือสลับปืน
	function hud.isBusy(): boolean
		for _, screen in hud.fullScreens do
			if screen.Visible then return true end
		end
		return false
	end

	-- คืน false ถ้ายังปิดไม่ได้ เพราะคนที่กดจับรัวจะปิดหน้านี้ก่อนทันได้เห็น
	function hud.endCelebration(): boolean
		if not party.Visible or os.clock() - openedAt < 0.8 then return false end
		party.Visible = false
		for _, light in rays do
			TweenService:Create(light, TweenInfo.new(0), { Rotation = 0 }):Play() -- แทนที่การหมุนที่วนไม่จบ
		end
		return true
	end

	hud.fullScreens = { party } -- Menu และ Bag ต่อท้ายจาก Main
	hud.buttons = { Fight = attack.button, Capture = capture.button, Weapon = weapon.button, Menu = menuShortcut, Bag = bagShortcut }
	local badges = { Fight = { attack.badge }, Capture = { capture.badge, promptBadge, keepBadge }, Weapon = { weapon.badge }, PreviousTab = {}, Menu = { menuBadge }, Bag = { bagBadge, viewBadge } }
	for index, slot in slots do
		hud.buttons["Skill" .. index] = slot.button
		badges["Skill" .. index] = { slot.badge }
	end

	function hud.addBadge(name: string, badge: TextLabel)
		table.insert(badges[name], badge)
	end

	function hud.setKey(name: string, text: string)
		for _, badge in badges[name] do
			badge.Text = text
			badge.Visible = text ~= ""
		end
	end

	local creatures: { { id: string, species: string } }, selected = {}, ""

	local function drawTeam()
		for _, child in team:GetChildren() do
			if child.Name == "Row" then child:Destroy() end
		end
		count.Text = `My creatures {#creatures}`
		companionName.Text = ""
		local space = root.AbsoluteSize.Y / scale.Scale - TEAM_TOP - 390 -- เว้นที่ให้ปุ่มวงกลม
		local rows = math.clamp(math.floor(space / TEAM_ROW), 1, TEAM_MAX)
		local shown = 0
		for index, creature in creatures do
			local chosen = creature.id == selected
			local name = `{Creatures[creature.species].displayName} #{index}`
			if chosen then companionName.Text = name end
			-- ตัวที่พาไปต้องเห็นเสมอ จึงกันที่ไว้ให้หนึ่งแถว
			if not chosen and shown >= rows - 1 then continue end
			if not chosen then shown += 1 end
			local row = make("Frame", { Name = "Row", LayoutOrder = index, Size = UDim2.fromOffset(330, TEAM_ROW - 12) }, team)
			local size = if chosen then 74 else 60
			local face = portrait(row, creature.species, size, chosen)
			face.AnchorPoint = Vector2.new(1, 0.5)
			face.Position = UDim2.new(1, -6, 0.5, 0)
			label(row, name, if chosen then 24 else 21, {
				Size = UDim2.new(1, -98, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextColor3 = if chosen then YELLOW else CREAM,
			})
		end
	end

	function hud.setParty(newCreatures, newSelected: string)
		creatures, selected = newCreatures, newSelected
		drawTeam()
	end

	local toastId = 0
	function hud.message(text: string)
		toastId += 1
		local id = toastId
		toast.Text = text
		toast.Visible = true
		task.delay(1.8, function()
			if toastId == id then toast.Visible = false end
		end)
	end

	local function drawMap(state: State)
		arrow.Rotation = state.facing
		for index, point in state.map do
			local dot = dots[index]
			if not dot then
				dot = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Size = UDim2.fromOffset(18, 18), BackgroundTransparency = 0, ZIndex = 2 }, map)
				round(dot)
				border(dot, INK, 3)
				dots[index] = dot
			end
			local offset = Vector2.new(point.offset.X, point.offset.Z) / MAP_STUDS
			if offset.Magnitude > 1 then offset = offset.Unit end
			dot.Position = UDim2.new(0.5, offset.X * (MAP_RADIUS - 10), 0.5, offset.Y * (MAP_RADIUS - 10))
			dot.BackgroundColor3 = if point.kind == "knocked" then YELLOW elseif point.kind == "weapon" then Color3.fromRGB(80, 220, 255) else WILD
			dot.Visible = true
		end
		for index = #state.map + 1, #dots do
			dots[index].Visible = false
		end
	end

	local lastRing
	local function drawRing(ratio: number)
		local step = math.clamp(math.round(ratio * 120) / 120, 0.004, 0.99)
		if step == lastRing then return end -- เปลี่ยน gradient ทุกเฟรมเปลืองเครื่อง
		lastRing = step
		ringGradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(step, 0),
			NumberSequenceKeypoint.new(step + 0.003, 1),
			NumberSequenceKeypoint.new(1, 1),
		})
	end

	function hud.render(state: State)
		title.Text, detail.Text = state.title, state.detail
		drawMap(state)

		local focus = state.target
		local knocked = focus ~= nil and focus.knocked
		target.Visible = focus ~= nil
		if focus then
			targetName.Text, targetText.Text = focus.name, focus.text
			targetFill.BackgroundColor3 = if knocked then YELLOW else WILD
			setBar(targetFill, focus.ratio)
		end

		attack.place(if knocked then SMALL else BIG)
		capture.place(if knocked then BIG else SMALL)
		attack.caption.Text = if state.fighting then "Call back" else "Fight"
		attack.style(state.canAttack, RED, Color3.new(1, 1, 1))
		capture.style(state.canCapture, YELLOW, INK)
		ring.Visible = knocked
		if focus and knocked then drawRing(focus.ratio) end
		promptRate.Text = `{math.round(state.captureRate * 100)}%`

		weapon.button.Visible = state.hasWeapon
		weapon.style(true, if state.holdingWeapon then CREAM else INK, if state.holdingWeapon then INK else CREAM)

		for index, slot in slots do
			slot.render(state.skills[index])
		end

		local mine = state.companion
		local alive = mine ~= nil and mine.health > 0
		setBar(companionFill, if mine then mine.health / mine.maxHealth else 0)
		companionText.Text = if mine and alive then `{math.ceil(mine.health)} / {mine.maxHealth}` else "Resting"
	end

	function hud.setPrompt(adornee: Instance?)
		prompt.Adornee = adornee
		prompt.Enabled = adornee ~= nil
	end

	local function resize()
		local size = gui.AbsoluteSize
		if size.X < 1 or size.Y < 1 then return end
		local value = math.max(math.min(size.X / 1920, size.Y / 1022), MIN_SCALE) -- 1022 = 1080 ลบแถบบนของ Roblox
		scale.Scale = value
		root.Size = UDim2.fromScale(1 / value, 1 / value)
		promptScale.Scale = value
		prompt.Size = UDim2.fromOffset(260 * value, 64 * value)
		drawTeam()
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(resize)
	resize()
	return hud
end

return Hud
