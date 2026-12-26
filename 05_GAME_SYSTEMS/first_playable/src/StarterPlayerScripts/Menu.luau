-- หน้าเมนูหลัก วาดตามค่าที่ส่งมา ไม่คุยกับเซิร์ฟเวอร์และไม่รับปุ่มเอง
local TweenService = game:GetService("TweenService")
local Ui = require(script.Parent:WaitForChild("Ui"))

local CREAM, GOLD, INK = Ui.CREAM, Ui.GOLD, Ui.INK
local make, round, border, inkLabel = Ui.make, Ui.round, Ui.border, Ui.inkLabel

local PANEL = Color3.fromRGB(243, 236, 219)
local LINE = Color3.fromRGB(185, 141, 58)
local WIDTH = 700

local Menu = {}

function Menu.new(root: Frame, userId: number, displayName: string)
	local menu = {}

	local screen = make("Frame", {
		Name = "MenuScreen",
		Position = UDim2.fromOffset(0, -140),
		Size = UDim2.new(1, 0, 1, 140),
		BackgroundColor3 = Color3.fromRGB(20, 34, 50),
		BackgroundTransparency = 0.5,
		ClipsDescendants = true,
		Active = true, -- คลิกบนหน้านี้แล้วไม่ยิงปืน
		Visible = false,
		ZIndex = 10,
	}, root)
	local panel = make("Frame", {
		Name = "Panel",
		Size = UDim2.new(0, WIDTH, 1, 0),
		BackgroundColor3 = PANEL,
		BackgroundTransparency = 0,
		Active = true,
	}, screen)
	-- y = 140 คือใต้แถบบนของ Roblox
	local body = make("Frame", { Name = "Body", Position = UDim2.fromOffset(56, 174), Size = UDim2.fromOffset(588, 750) }, panel)

	local head = make("ImageLabel", {
		Name = "Head",
		Image = `rbxthumb://type=AvatarHeadShot&id={userId}&w=150&h=150`,
		Size = UDim2.fromOffset(116, 116),
		BackgroundColor3 = Color3.fromRGB(53, 80, 106),
		BackgroundTransparency = 0,
	}, body)
	round(head)
	border(head, LINE, 4)
	inkLabel(body, displayName, 32, {
		Position = UDim2.fromOffset(140, 14),
		Size = UDim2.new(1, -140, 0, 48),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		FontFace = Ui.font(Enum.FontWeight.Medium),
	})
	local summary = inkLabel(body, "", 21, {
		Name = "Summary",
		Position = UDim2.fromOffset(140, 66),
		Size = UDim2.new(1, -140, 0, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTransparency = 0.2,
	})

	-- เส้นคั่นมีตากลมตรงกลาง
	for _, x in { 0, 312 } do
		make("Frame", { Position = UDim2.fromOffset(x, 152), Size = UDim2.fromOffset(276, 2), BackgroundColor3 = LINE, BackgroundTransparency = 0 }, body)
	end
	local eye = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(294, 153),
		Size = UDim2.fromOffset(18, 18),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 0,
	}, body)
	round(eye)
	border(eye, INK, 2)
	round(make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.6, 0.6),
		Size = UDim2.fromOffset(8, 8),
		BackgroundColor3 = INK,
		BackgroundTransparency = 0,
	}, eye))

	local badges = {}
	local function tile(index: number, iconName: string, text: string, keyName: string?): GuiObject
		local column, row = (index - 1) % 3, (index - 1) // 3
		local usable = keyName ~= nil
		local button = make(if usable then "TextButton" else "Frame", {
			Name = text,
			Position = UDim2.fromOffset(column * 202, 186 + row * 190),
			Size = UDim2.fromOffset(184, 172),
			BackgroundColor3 = if usable then Color3.fromRGB(255, 250, 240) else INK,
			BackgroundTransparency = if usable then 0 else 0.93,
		}, body)
		make("UICorner", { CornerRadius = UDim.new(0, 22) }, button)
		local picture = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, if usable then 20 else 12),
			Size = UDim2.fromOffset(88, 88),
		}, button)
		local color = if usable then INK else INK:Lerp(PANEL, 0.4)
		Ui.icon(picture, iconName)(color)
		inkLabel(button, text, 20, {
			Position = UDim2.fromOffset(0, if usable then 112 else 96),
			Size = UDim2.new(1, 0, 0, 34),
			TextColor3 = color,
		})
		if not keyName then
			inkLabel(button, "Coming soon", 15, { Position = UDim2.fromOffset(0, 130), Size = UDim2.new(1, 0, 0, 28), TextColor3 = color })
			return button
		end
		button.Text = ""
		button.AutoButtonColor = false -- สีเข้มตอนชี้เมาส์ทำให้ดูเหมือนกดไม่ได้
		local edge = border(button, INK, 2, 0.82)
		local function hover(on: boolean)
			edge.Color = if on then GOLD else INK
			edge.Thickness = if on then 4 else 2
			edge.Transparency = if on then 0 else 0.82
		end
		button.MouseEnter:Connect(function() hover(true) end)
		button.MouseLeave:Connect(function() hover(false) end)
		button.SelectionGained:Connect(function() hover(true) end)
		button.SelectionLost:Connect(function() hover(false) end)
		local badge = Ui.keyBadge(button)
		badge.Position = UDim2.fromOffset(10, 10)
		badge.BackgroundColor3, badge.TextColor3 = INK, CREAM
		table.insert(badges, { keyName, badge })
		return button
	end
	menu.bagTile = tile(1, "bag", "Bag", "Bag")
	for index, entry in { { "map", "Map" }, { "quest", "Quests" }, { "friends", "Friends" }, { "trade", "Trade" }, { "settings", "Settings" } } do
		tile(index + 1, entry[1], entry[2])
	end

	local closeButton = Ui.closeButton(screen)
	closeButton.Position = UDim2.new(1, -116, 0, 140)
	local closeBadge = Ui.keyBadge(screen)
	closeBadge.AnchorPoint = Vector2.new(1, 0.5)
	closeBadge.Position = UDim2.new(1, -132, 0, 174)
	table.insert(badges, { "Menu", closeBadge })

	menu.screen, menu.closeButton, menu.badges = screen, closeButton, badges

	function menu.setSummary(text: string)
		summary.Text = text
	end

	-- คืนช่องแรกให้จอยเลือกต่อ
	function menu.open(): GuiObject
		if not screen.Visible then
			screen.Visible = true
			panel.Position = UDim2.fromOffset(-WIDTH, 0)
			TweenService:Create(panel, TweenInfo.new(0.2), { Position = UDim2.fromOffset(0, 0) }):Play()
		end
		return menu.bagTile
	end

	return menu
end

return Menu
