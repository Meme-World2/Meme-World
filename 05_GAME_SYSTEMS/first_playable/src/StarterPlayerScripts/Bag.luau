-- หน้ากระเป๋า วาดตามรายการที่ส่งมา ไม่คุยกับเซิร์ฟเวอร์และไม่รับปุ่มเอง
local GuiService = game:GetService("GuiService")
local Lighting = game:GetService("Lighting")
local Ui = require(script.Parent:WaitForChild("Ui"))

local CREAM, GOLD, INK = Ui.CREAM, Ui.GOLD, Ui.INK
local make, round, border, label, inkLabel = Ui.make, Ui.round, Ui.border, Ui.label, Ui.inkLabel

local CATEGORIES = {
	{ id = "Weapons", title = "Weapons", icon = "weapon", color = Color3.fromRGB(74, 124, 150), empty = "No weapons yet", hint = "Pick one up at the blue pad near the spawn" },
	{ id = "Gear", title = "Catching gear", icon = "capture", color = Color3.fromRGB(94, 142, 98), empty = "No catching gear yet", hint = "" },
	{ id = "Creatures", title = "Creatures", icon = "paw", color = Color3.fromRGB(122, 98, 150), empty = "No creatures yet", hint = "" },
}
local COLUMNS, SLOTS = 7, 14 -- SLOTS คือจำนวนช่องขั้นต่ำ
local GRID_X, GRID_Y = 203, 130

local Bag = {}

export type Item = {
	name: string,
	kind: string,
	icon: string,
	status: string,
	stats: { { string } },
	description: string?,
	source: string?,
	species: string?, -- มีค่า = วาดหน้ามอนแทนไอคอน
	note: string?,
	action: string?,
	onAction: (() -> ())?,
	sell: { id: string, name: string, price: number }?,
}

-- มุมมนเฉพาะด้านบน: UICorner เลือกมุมไม่ได้ จึงปิดมุมล่างด้วยแผ่นเหลี่ยม
local function topBlock(parent: Instance, height: number, radius: number): Frame
	local block = make("Frame", { Name = "Top", Size = UDim2.new(1, 0, 0, height), BackgroundTransparency = 0 }, parent)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, block)
	make("Frame", { Name = "Flat", Position = UDim2.new(0, 0, 1, -radius), Size = UDim2.new(1, 0, 0, radius), BackgroundTransparency = 0 }, block)
	return block
end

local function paintBlock(block: Frame, color: Color3)
	block.BackgroundColor3 = color
	;(block:FindFirstChild("Flat") :: Frame).BackgroundColor3 = color
end

-- ไอคอนสร้างครั้งเดียวทุกแบบแล้วสลับการมองเห็น จะได้ไม่สร้างใหม่ตอนของเปลี่ยน
local function iconSet(parent: Instance, color: Color3): (name: string) -> ()
	local frames = {}
	for _, category in CATEGORIES do
		local frame = make("Frame", { Size = UDim2.fromScale(1, 1), Visible = false }, parent)
		Ui.icon(frame, category.icon)(color)
		frames[category.icon] = frame
	end
	return function(name)
		for key, frame in frames do
			frame.Visible = key == name
		end
	end
end

-- เหมือน iconSet แต่เป็นหน้ามอน สร้างเมื่อเจอชนิดนั้นครั้งแรก
local function faceSet(parent: Instance, size: number): (species: string?) -> ()
	local faces: { [string]: Frame } = {}
	return function(species)
		if species and not faces[species] then
			local face = Ui.portrait(parent, species, size, false)
			face.AnchorPoint = Vector2.new(0.5, 0.5)
			face.Position = UDim2.fromScale(0.5, 0.5)
			faces[species] = face
		end
		for key, face in faces do
			face.Visible = key == species
		end
	end
end

local function pill(parent: Instance, name: string, position: UDim2, width: number, edge: Color3): TextButton
	local button = make("TextButton", {
		Name = name,
		Text = name,
		Position = position,
		Size = UDim2.fromOffset(width, 72),
		BackgroundColor3 = CREAM,
		BackgroundTransparency = 0,
		TextColor3 = INK,
		TextSize = 27 * Ui.TEXT_SCALE,
		FontFace = Ui.font(),
	}, parent)
	round(button)
	border(button, edge, 3)
	return button
end

-- คั่นหลักพัน: กลับหลังแล้วเติมจุลภาคทุกสามตัว
local function thousands(value: number): string
	return (tostring(value):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end

function Bag.new(root: Frame)
	local bag = {}

	local screen = make("Frame", {
		Name = "BagScreen",
		Position = UDim2.fromOffset(0, -140),
		Size = UDim2.new(1, 0, 1, 140),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.35,
		ClipsDescendants = true,
		Active = true, -- คลิกบนหน้านี้แล้วไม่ยิงปืน
		Visible = false,
		ZIndex = 10,
	}, root)
	local page = make("Frame", {
		Name = "Page",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 70),
		Size = UDim2.fromOffset(1920, 1022),
	}, screen)

	local blur = make("BlurEffect", { Name = "BagBlur", Size = 18, Enabled = false }, Lighting)
	-- ผูกกับ Visible เพื่อให้ปิดเบลอทุกทางที่กระเป๋าถูกปิด
	screen:GetPropertyChangedSignal("Visible"):Connect(function()
		blur.Enabled = screen.Visible
	end)

	local mark = make("Frame", { Position = UDim2.fromOffset(40, -10), Size = UDim2.fromOffset(88, 88) }, page)
	Ui.icon(mark, "bag")(GOLD)
	local heading = label(page, "", 31, {
		Name = "Heading",
		Position = UDim2.fromOffset(132, 4),
		Size = UDim2.fromOffset(600, 60),
		TextXAlignment = Enum.TextXAlignment.Left,
		FontFace = Ui.font(Enum.FontWeight.Medium),
	})

	local closeButton = Ui.closeButton(page)
	closeButton.Position = UDim2.fromOffset(1804, 0)
	local closeBadge = Ui.keyBadge(page)
	closeBadge.AnchorPoint = Vector2.new(1, 0.5)
	closeBadge.Position = UDim2.fromOffset(1788, 34)

	local previousBadge, nextBadge = Ui.keyBadge(page), Ui.keyBadge(page)
	-- แท็บอยู่กึ่งกลางหน้า ป้าย Q/E อยู่สองข้าง
	local tabsWidth = (#CATEGORIES - 1) * 96 + 72
	local tabsX = 960 - tabsWidth / 2
	for badge, x in { [previousBadge] = tabsX - 40, [nextBadge] = tabsX + tabsWidth + 40 } do
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.fromOffset(x, 36)
	end

	local tabs = {}
	for index, category in CATEGORIES do
		local button = make("TextButton", {
			Name = "Tab" .. category.id,
			Text = "",
			Position = UDim2.fromOffset(tabsX + (index - 1) * 96, 0),
			Size = UDim2.fromOffset(72, 72),
		}, page)
		round(button)
		border(button, CREAM, 2, 0.4)
		local line = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 1, 10),
			Size = UDim2.fromOffset(48, 4),
			BackgroundColor3 = GOLD,
			BackgroundTransparency = 0,
		}, button)
		tabs[index] = { button = button, line = line, paint = Ui.icon(button, category.icon) }
	end

	local wallet = make("Frame", {
		Name = "Coins",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromOffset(1730, 34),
		Size = UDim2.fromOffset(0, 48),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.3,
	}, page)
	round(wallet)
	border(wallet, CREAM, 1, 0.4)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, wallet)
	make("UIPadding", { PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 20) }, wallet)
	local coinMark = make("Frame", { Size = UDim2.fromOffset(40, 40) }, wallet)
	Ui.icon(coinMark, "coin")(GOLD)
	local amount = label(wallet, "0", 24, { Name = "Amount", LayoutOrder = 1, Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X })
	-- ป้ายปุ่มปิดของจอยกว้างกว่า จึงขยับเงินหลบ
	closeBadge:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if page.AbsoluteSize.X < 1 then return end
		local width = closeBadge.AbsoluteSize.X * 1920 / page.AbsoluteSize.X
		wallet.Position = UDim2.fromOffset(math.min(1730, 1776 - width), 34)
	end)

	-- เผื่อขอบ 6 รอบตาราง ไม่งั้นเส้นขอบทองของช่องที่เลือกโดนตัด
	local grid = make("ScrollingFrame", {
		Name = "Grid",
		Position = UDim2.fromOffset(GRID_X - 6, GRID_Y - 6),
		Size = UDim2.fromOffset(1028, 1022 - GRID_Y + 6),
		ScrollBarThickness = 8,
		ScrollBarImageColor3 = CREAM,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		Selectable = false,
	}, page)
	make("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingBottom = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6) }, grid)

	local slots = {}
	local function addSlot(index: number)
		local column, row = (index - 1) % COLUMNS, (index - 1) // COLUMNS
		local button = make("TextButton", {
			Name = "Slot" .. index,
			Text = "",
			AutoButtonColor = false,
			Position = UDim2.fromOffset(column * 146, row * 172),
			Size = UDim2.fromOffset(130, 156),
		}, grid)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, button)
		local edge = border(button, GOLD, 4)
		local top = topBlock(button, 120, 14)
		local picture = make("Frame", { Position = UDim2.fromOffset(15, 10), Size = UDim2.fromOffset(100, 100) }, button)
		local status = inkLabel(button, "", 19, { Name = "Status", Position = UDim2.fromOffset(0, 120), Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = Ui.RED })
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, status)
		-- ม่านจางช่องที่เลือกขายไม่ได้
		local veil = make("Frame", { Name = "Veil", Size = UDim2.fromScale(1, 1), BackgroundColor3 = INK, BackgroundTransparency = 0.45, Visible = false, ZIndex = 2 }, button)
		make("UICorner", { CornerRadius = UDim.new(0, 14) }, veil)
		slots[index] = { button = button, edge = edge, top = top, picture = picture, setIcon = iconSet(picture, CREAM), setFace = faceSet(picture, 92), status = status, veil = veil }
	end

	local emptyTitle = label(page, "", 32, {
		Name = "EmptyTitle",
		Position = UDim2.fromOffset(GRID_X, GRID_Y + 110),
		Size = UDim2.fromOffset(1006, 52),
		ZIndex = 2,
	})
	local emptyHint = label(page, "", 23, {
		Name = "EmptyHint",
		Position = UDim2.fromOffset(GRID_X, GRID_Y + 166),
		Size = UDim2.fromOffset(1006, 40),
		ZIndex = 2,
	})

	local card = make("Frame", {
		Name = "Card",
		Position = UDim2.fromOffset(1257, GRID_Y),
		Size = UDim2.fromOffset(460, 620),
		BackgroundColor3 = CREAM,
		BackgroundTransparency = 0,
	}, page)
	make("UICorner", { CornerRadius = UDim.new(0, 20) }, card)
	local banner = topBlock(card, 260, 20)
	local itemName = label(card, "", 32, { Name = "ItemName", Position = UDim2.fromOffset(28, 16), Size = UDim2.new(1, -56, 0, 48), TextXAlignment = Enum.TextXAlignment.Left, FontFace = Ui.font(Enum.FontWeight.Medium) })
	local itemKind = label(card, "", 20, { Name = "ItemKind", Position = UDim2.fromOffset(28, 66), Size = UDim2.new(1, -56, 0, 30), TextXAlignment = Enum.TextXAlignment.Left })
	local big = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(230, 178), Size = UDim2.fromOffset(160, 160) }, card)
	local setBig, setBigFace = iconSet(big, CREAM), faceSet(big, 150)

	local rows = {}
	for index = 1, 5 do
		local row = make("Frame", { Name = "Stat" .. index, Position = UDim2.fromOffset(28, 270 + (index - 1) * 52), Size = UDim2.new(1, -56, 0, 52) }, card)
		make("Frame", { Position = UDim2.new(0, 0, 1, -2), Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = INK, BackgroundTransparency = 0.85 }, row)
		rows[index] = {
			frame = row,
			name = inkLabel(row, "", 21, { Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Left }),
			value = inkLabel(row, "", 21, { Name = "Value", Size = UDim2.fromScale(1, 1), TextXAlignment = Enum.TextXAlignment.Right, FontFace = Ui.font(Enum.FontWeight.Medium) }),
		}
	end
	local function paragraph(name: string, y: number, height: number): TextLabel
		return inkLabel(card, "", 18, {
			Name = name,
			Position = UDim2.fromOffset(28, y),
			Size = UDim2.new(1, -56, 0, height),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
		})
	end
	local description, source = paragraph("Description", 436, 112), paragraph("Source", 540, 64)
	source.TextTransparency = 0.3
	local note = paragraph("Note", 540, 64) -- ใต้แถวที่ 5 ใช้กับมอนซึ่งไม่มีคำอธิบาย

	local actionButton = pill(page, "Action", UDim2.fromOffset(1257, GRID_Y + 636), 460, GOLD)
	local sellButton = pill(page, "Sell", UDim2.fromOffset(1495, GRID_Y + 636), 222, Ui.RED)
	local sellEdge = sellButton:FindFirstChildOfClass("UIStroke") :: UIStroke
	local hint = label(page, "Click creatures to add or remove them", 19, { Name = "Hint", Position = UDim2.fromOffset(1257, GRID_Y + 720), Size = UDim2.fromOffset(460, 30), Visible = false })
	local totalText = label(page, "", 24, { Name = "Total", Position = UDim2.fromOffset(1257, GRID_Y + 754), Size = UDim2.fromOffset(460, 36), Visible = false })

	-- กล่องยืนยันการขาย ฉากเป็นปุ่มเพื่อกันคลิกทะลุไปถึงของข้างหลัง
	local confirm = make("TextButton", {
		Name = "Confirm",
		Text = "",
		AutoButtonColor = false,
		Active = true,
		Selectable = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0.4,
		Visible = false,
		ZIndex = 5,
	}, screen)
	local box = make("Frame", {
		Name = "Box",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 70),
		Size = UDim2.fromOffset(600, 300),
		BackgroundColor3 = CREAM,
		BackgroundTransparency = 0,
		SelectionGroup = true, -- จอยเลื่อนออกนอกกล่องไม่ได้
		SelectionBehaviorUp = Enum.SelectionBehavior.Stop,
		SelectionBehaviorDown = Enum.SelectionBehavior.Stop,
		SelectionBehaviorLeft = Enum.SelectionBehavior.Stop,
		SelectionBehaviorRight = Enum.SelectionBehavior.Stop,
	}, confirm)
	make("UICorner", { CornerRadius = UDim.new(0, 20) }, box)
	local question = inkLabel(box, "", 30, { Name = "Question", Position = UDim2.fromOffset(24, 36), Size = UDim2.new(1, -48, 0, 48), FontFace = Ui.font(Enum.FontWeight.Medium) })
	local warning = inkLabel(box, "", 20, { Name = "Warning", Position = UDim2.fromOffset(24, 104), Size = UDim2.new(1, -48, 0, 60), TextWrapped = true })
	local cancelButton = pill(box, "Cancel", UDim2.fromOffset(32, 196), 258, GOLD)
	local yesButton = pill(box, "Sell", UDim2.fromOffset(310, 196), 258, Ui.RED)

	local items: { [string]: { Item } } = {}
	local tab, picked = 1, 1
	local onCard: Item? = nil -- ของที่การ์ดแสดงอยู่
	local selecting = false -- โหมดเลือกขาย
	local chosen: { [string]: boolean } = {} -- จำด้วย id ไม่ใช้ลำดับช่อง
	local pending: { string } = {} -- id ที่กล่องยืนยันถามอยู่

	local function stopSelecting()
		selecting = false
		table.clear(chosen)
	end

	-- ตัวที่เลือกไว้ เรียงตามรายการ พร้อมราคารวมและชื่อตัวสุดท้าย
	local function selection(): ({ string }, number, string)
		local ids, total, name = {}, 0, ""
		for _, item in items.Creatures or {} do
			local sell = item.sell
			if sell and chosen[sell.id] then
				table.insert(ids, sell.id)
				total += sell.price
				name = sell.name
			end
		end
		return ids, total, name
	end

	local function closeConfirm()
		if not confirm.Visible then return end
		confirm.Visible = false
		if screen.Visible and GuiService.SelectedObject then GuiService.SelectedObject = slots[picked].button end
	end

	local draw: () -> ()

	local function connectSlot(index: number)
		slots[index].button.Activated:Connect(function()
			local item = (items[CATEGORIES[tab].id] or {})[index]
			if not item then return end
			picked = index
			if selecting and item.sell then
				chosen[item.sell.id] = if chosen[item.sell.id] then nil else true
			end
			draw()
		end)
	end

	function draw()
		local category = CATEGORIES[tab]
		local list = items[category.id] or {}
		picked = math.clamp(picked, 1, math.max(#list, 1))
		heading.Text = `Bag / {category.title}`
		for index, entry in tabs do
			local current = index == tab
			entry.button.BackgroundColor3 = if current then CREAM else INK
			entry.button.BackgroundTransparency = if current then 0 else 0.4
			entry.line.Visible = current
			entry.paint(if current then INK else CREAM)
		end
		local needed = math.max(SLOTS, math.ceil(#list / COLUMNS) * COLUMNS)
		for index = #slots + 1, needed do
			addSlot(index)
			connectSlot(index) -- ช่องสร้างเพิ่มได้ จึงต่อสัญญาณตอนสร้าง
		end
		for index, slot in slots do
			local item = list[index]
			slot.button.Visible = index <= needed
			slot.button.BackgroundColor3 = if item then CREAM else INK
			slot.button.BackgroundTransparency = if item then 0 else 0.6
			slot.button.Selectable = item ~= nil
			local selling = item ~= nil and item.sell ~= nil and chosen[item.sell.id] == true
			slot.edge.Enabled = selling or (item ~= nil and index == picked)
			slot.edge.Color = if selling then Ui.RED else GOLD
			slot.veil.Visible = selecting and item ~= nil and item.sell == nil
			slot.top.Visible = item ~= nil
			slot.picture.Visible = item ~= nil
			slot.status.Text = if selling then "Selling" elseif item then item.status else ""
			slot.status.TextColor3 = if selling then CREAM else INK
			slot.status.BackgroundTransparency = if selling then 0 else 1
			if item then
				paintBlock(slot.top, category.color)
				slot.setIcon(if item.species then "" else item.icon)
				slot.setFace(item.species)
			end
		end
		local item = list[picked]
		emptyTitle.Text = if item then "" else category.empty
		emptyHint.Text = if item then "" else category.hint
		emptyTitle.Visible, emptyHint.Visible = item == nil, item == nil
		card.Visible = item ~= nil
		onCard = item
		actionButton.Visible = selecting or (item ~= nil and item.action ~= nil)
		sellButton.Visible = selecting or (item ~= nil and item.sell ~= nil)
		hint.Visible, totalText.Visible = selecting, selecting
		-- ปุ่มที่จอยเลือกอยู่ถูกซ่อน ให้กลับไปที่ช่อง
		local selected = GuiService.SelectedObject
		if (selected == actionButton or selected == sellButton) and not (selected :: GuiObject).Visible then
			GuiService.SelectedObject = slots[picked].button
		end
		if not item then return end
		paintBlock(banner, category.color)
		itemName.Text, itemKind.Text = item.name, item.kind
		setBig(if item.species then "" else item.icon)
		setBigFace(item.species)
		for index, row in rows do
			local stat = item.stats[index]
			row.frame.Visible = stat ~= nil
			if stat then row.name.Text, row.value.Text = stat[1], stat[2] end
		end
		description.Text = item.description or ""
		source.Text = if item.source then `How to get: {item.source}` else ""
		note.Text = item.note or ""
		local ids, total = selection()
		totalText.Text = `Total: {thousands(total)} coins`
		actionButton.Text = if selecting then "Cancel" else item.action or ""
		actionButton.Size = UDim2.fromOffset(if sellButton.Visible then 222 else 460, 72)
		sellButton.Text = if selecting then `Sell {#ids}` else "Sell"
		local off = selecting and #ids == 0
		sellButton.Active, sellButton.AutoButtonColor = not off, not off
		local fade = if off then 0.6 else 0
		sellButton.BackgroundTransparency, sellButton.TextTransparency, sellEdge.Transparency = fade, fade, fade
	end

	-- เลื่อนให้เห็นช่องที่เลือก
	local function reveal()
		local slot = slots[picked].button
		task.defer(function() -- รอหนึ่งจังหวะให้คำนวณความสูงตารางเสร็จก่อน
			local offset = slot.AbsolutePosition.Y + slot.AbsoluteSize.Y / 2 - grid.AbsolutePosition.Y - grid.AbsoluteWindowSize.Y / 2
			local last = math.max(grid.AbsoluteCanvasSize.Y - grid.AbsoluteWindowSize.Y, 0)
			grid.CanvasPosition = Vector2.new(0, math.clamp(grid.CanvasPosition.Y + offset, 0, last))
		end)
	end

	for index, entry in tabs do
		entry.button.Activated:Connect(function()
			if index ~= tab then stopSelecting() end
			tab, picked = index, 1
			grid.CanvasPosition = Vector2.zero
			draw()
		end)
	end
	actionButton.Activated:Connect(function()
		if selecting then
			stopSelecting()
			draw()
		elseif onCard and onCard.onAction then
			onCard.onAction()
		end
	end)
	sellButton.Activated:Connect(function()
		if not selecting then
			local sell = onCard and onCard.sell
			if not sell then return end
			selecting = true
			chosen[sell.id] = true
			draw()
			return
		end
		local ids, total, name = selection()
		if #ids == 0 then return end
		pending = ids
		question.Text = if #ids == 1 then `Sell {name}?` else `Sell {#ids} creatures?`
		warning.Text = `You get {thousands(total)} coins. You can't undo this.`
		confirm.Visible = true
		if GuiService.SelectedObject then GuiService.SelectedObject = cancelButton end
	end)
	cancelButton.Activated:Connect(closeConfirm)
	yesButton.Activated:Connect(function()
		closeConfirm()
		stopSelecting()
		draw()
		if bag.onSell then bag.onSell(pending) end
	end)
	screen:GetPropertyChangedSignal("Visible"):Connect(function()
		if screen.Visible then return end
		closeConfirm()
		stopSelecting()
	end)

	bag.screen, bag.closeButton = screen, closeButton
	bag.badges = { { "Bag", closeBadge }, { "PreviousTab", previousBadge }, { "Capture", nextBadge } }
	bag.onSell = nil :: ((ids: { string }) -> ())?

	function bag.set(newItems: { [string]: { Item } })
		items = newItems
		-- ตัดตัวที่ไม่มีแล้วหรือขายไม่ได้แล้วออกจากที่เลือกไว้
		local sellable = {}
		for _, item in items.Creatures or {} do
			if item.sell then sellable[item.sell.id] = true end
		end
		for id in chosen do
			if not sellable[id] then chosen[id] = nil end
		end
		draw()
	end

	function bag.setCoins(coins: number)
		amount.Text = thousands(coins)
	end

	function bag.step(direction: number)
		if confirm.Visible then return end
		stopSelecting()
		tab, picked = (tab - 1 + direction) % #CATEGORIES + 1, 1
		grid.CanvasPosition = Vector2.zero
		draw()
	end

	-- ไม่ระบุหมวด = หมวดล่าสุด คืนช่องที่เลือกให้จอยเลือกต่อ
	function bag.open(categoryId: string?, index: number?): GuiObject
		for number, category in CATEGORIES do
			if category.id == categoryId then tab, picked = number, index or 1 end
		end
		screen.Visible = true
		draw()
		reveal()
		return if (items[CATEGORIES[tab].id] or {})[1] then slots[picked].button else tabs[tab].button
	end

	return bag
end

return Bag
