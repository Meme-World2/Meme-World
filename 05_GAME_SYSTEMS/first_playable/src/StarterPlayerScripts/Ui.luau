-- สีและตัวช่วยวาด UI ที่ Hud, Menu และ Bag ใช้ร่วมกัน
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Creatures = require(ReplicatedStorage:WaitForChild("Data"):WaitForChild("Creatures"))

local FONT = "rbxassetid://12187373592" -- Kanit
local CREAM = Color3.fromRGB(246, 240, 225)
local GOLD = Color3.fromRGB(230, 198, 126)
local INK = Color3.fromRGB(22, 33, 46)
local RED = Color3.fromRGB(201, 85, 60)
local WILD = Color3.fromRGB(255, 112, 88)
local YELLOW = Color3.fromRGB(255, 212, 103)
local GREEN = Color3.fromRGB(169, 220, 85)
local TEXT_SCALE = 1.3 -- Kanit ใน Roblox วาดเล็กกว่าขนาดที่ตั้ง

local Ui = {}

function Ui.font(weight: Enum.FontWeight?): Font
	return Font.new(FONT, weight or Enum.FontWeight.Regular)
end

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(class)
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
		instance.BackgroundTransparency = 1
	end
	for key, value in props do
		(instance :: any)[key] = value
	end
	instance.Parent = parent
	return instance
end

local function round(parent: Instance)
	make("UICorner", { CornerRadius = UDim.new(1, 0) }, parent)
end

local function border(parent: Instance, color: Color3, thickness: number, transparency: number?): UIStroke
	return make("UIStroke", {
		Color = color,
		Thickness = thickness,
		Transparency = transparency or 0,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
	}, parent)
end

local function label(parent: Instance, text: string, size: number, props: { [string]: any }): TextLabel
	local object = make("TextLabel", {
		Text = text,
		TextSize = size * TEXT_SCALE,
		TextColor3 = CREAM,
		FontFace = Ui.font(),
	}, parent)
	for key, value in props do
		object[key] = value
	end
	make("UIStroke", { Color = INK, Thickness = 2, Transparency = 0.35 }, object) -- อ่านออกบนฉากสว่าง
	return object
end

local function keyBadge(parent: Instance): TextLabel
	local badge = make("TextLabel", {
		Name = "Key",
		Size = UDim2.fromOffset(34, 30),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundColor3 = CREAM,
		BackgroundTransparency = 0,
		TextColor3 = INK,
		TextSize = 20 * TEXT_SCALE,
		FontFace = Ui.font(Enum.FontWeight.Medium),
	}, parent)
	make("UICorner", { CornerRadius = UDim.new(0, 8) }, badge)
	make("UIPadding", { PaddingLeft = UDim.new(0, 8), PaddingRight = UDim.new(0, 8) }, badge)
	return badge
end

-- ไอคอนวาดจากสี่เหลี่ยมมน: x, y, กว้าง, สูง เป็นสัดส่วนของกรอบ, หมุนองศา, true = เส้นขอบอย่างเดียว
local ICONS = {
	attack = {
		{ 0.24, 0.34, 0.15, 0.34, 0 }, { 0.41, 0.28, 0.15, 0.36, 0 }, { 0.58, 0.28, 0.15, 0.36, 0 }, { 0.75, 0.34, 0.15, 0.34, 0 },
		{ 0.5, 0.64, 0.66, 0.36, 0 }, { 0.17, 0.6, 0.16, 0.36, -28 },
	},
	capture = {
		{ 0.6, 0.38, 0.54, 0.54, 0, true }, { 0.6, 0.38, 0.05, 0.5, 45 }, { 0.6, 0.38, 0.05, 0.5, -45 },
		{ 0.24, 0.74, 0.1, 0.5, 45 },
	},
	paw = { { 0.12, 0.42, 0.2, 0.26, -20 }, { 0.37, 0.18, 0.2, 0.26, 0 }, { 0.63, 0.18, 0.2, 0.26, 0 }, { 0.88, 0.42, 0.2, 0.26, 20 }, { 0.5, 0.7, 0.5, 0.42, 0 } },
	weapon = { { 0.52, 0.38, 0.8, 0.2, 0 }, { 0.28, 0.6, 0.18, 0.4, 14 }, { 0.48, 0.53, 0.14, 0.12, 0 } },
	menu = { { 0.27, 0.27, 0.38, 0.38, 0 }, { 0.73, 0.27, 0.38, 0.38, 0 }, { 0.27, 0.73, 0.38, 0.38, 0 }, { 0.73, 0.73, 0.38, 0.38, 0 } },
	bag = { { 0.5, 0.17, 0.36, 0.26, 0, true }, { 0.5, 0.38, 0.9, 0.26, 0 }, { 0.5, 0.77, 0.9, 0.38, 0 }, { 0.5, 0.54, 0.18, 0.2, 0 } },
	coin = { { 0.5, 0.5, 0.86, 0.86, 0, true }, { 0.5, 0.5, 0.3, 0.3, 45 } },
	map = { { 0.2, 0.55, 0.24, 0.76, 0 }, { 0.5, 0.45, 0.24, 0.76, 0 }, { 0.8, 0.55, 0.24, 0.76, 0 } },
	quest = { { 0.5, 0.33, 0.2, 0.58, 0 }, { 0.5, 0.82, 0.22, 0.22, 0 } },
	friends = { { 0.33, 0.28, 0.28, 0.28, 0 }, { 0.33, 0.68, 0.46, 0.4, 0 }, { 0.74, 0.34, 0.22, 0.22, 0 }, { 0.77, 0.68, 0.3, 0.32, 0 } },
	trade = {
		{ 0.48, 0.3, 0.72, 0.11, 0 }, { 0.76, 0.21, 0.3, 0.11, 40 }, { 0.76, 0.39, 0.3, 0.11, -40 },
		{ 0.52, 0.72, 0.72, 0.11, 0 }, { 0.24, 0.63, 0.3, 0.11, -40 }, { 0.24, 0.81, 0.3, 0.11, 40 },
	},
	settings = {
		{ 0.5, 0.2, 0.9, 0.08, 0 }, { 0.5, 0.5, 0.9, 0.08, 0 }, { 0.5, 0.8, 0.9, 0.08, 0 },
		{ 0.68, 0.2, 0.22, 0.22, 0 }, { 0.3, 0.5, 0.22, 0.22, 0 }, { 0.6, 0.8, 0.22, 0.22, 0 },
	},
}

local function icon(parent: Instance, name: string): (color: Color3) -> ()
	local frame = make("Frame", {
		Name = "Icon",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.52, 0.52),
	}, parent)
	local solids, strokes = {}, {}
	for _, shape in ICONS[name] do
		local part = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(shape[1], shape[2]),
			Size = UDim2.fromScale(shape[3], shape[4]),
			Rotation = shape[5],
		}, frame)
		make("UICorner", { CornerRadius = UDim.new(if shape[6] then 1 else 0.3, 0) }, part)
		if shape[6] then
			table.insert(strokes, border(part, CREAM, 5))
		else
			part.BackgroundTransparency = 0
			table.insert(solids, part)
		end
	end
	return function(color)
		for _, part in solids do part.BackgroundColor3 = color end
		for _, stroke in strokes do stroke.Color = color end
	end
end

-- หน้ามอนแบบง่าย: สีตามข้อมูลสัตว์ ตาสองข้างไม่เท่ากันเหมือนโมเดลในเกม
local function portrait(parent: Instance, species: string, size: number, chosen: boolean): Frame
	local face = make("Frame", {
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Creatures[species].color,
		BackgroundTransparency = 0,
	}, parent)
	round(face)
	border(face, if chosen then GOLD else CREAM, if chosen then 5 else 2, if chosen then 0 else 0.3)
	for _, eye in { { 0.33, 0.42, 0.34 }, { 0.68, 0.38, 0.24 } } do
		local white = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(eye[1], eye[2]),
			Size = UDim2.fromScale(eye[3], eye[3]),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BackgroundTransparency = 0,
		}, face)
		round(white)
		local pupil = make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.62, 0.6),
			Size = UDim2.fromScale(0.42, 0.42),
			BackgroundColor3 = INK,
			BackgroundTransparency = 0,
		}, white)
		round(pupil)
	end
	local mouth = make("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.52, 0.72),
		Size = UDim2.fromScale(0.3, 0.07),
		Rotation = -10,
		BackgroundColor3 = INK,
		BackgroundTransparency = 0,
	}, face)
	round(mouth)
	return face
end

-- label บนพื้นครีม: ขอบ INK ทำให้ตัวหนังสือเข้มดูเลอะ
local function inkLabel(parent: Instance, text: string, size: number, props: { [string]: any }): TextLabel
	local object = label(parent, text, size, props)
	object.TextColor3 = INK
	object:FindFirstChildOfClass("UIStroke"):Destroy()
	return object
end

-- ปุ่มกากบาทของหน้าเต็มจอ
local function closeButton(parent: Instance): TextButton
	local button = make("TextButton", {
		Name = "Close",
		Text = "",
		Size = UDim2.fromOffset(68, 68),
		BackgroundColor3 = CREAM,
		BackgroundTransparency = 0,
	}, parent)
	round(button)
	border(button, GOLD, 3)
	for _, angle in { 45, -45 } do
		round(make("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(32, 4),
			Rotation = angle,
			BackgroundColor3 = INK,
			BackgroundTransparency = 0,
		}, button))
	end
	return button
end

Ui.CREAM, Ui.GOLD, Ui.INK, Ui.RED, Ui.WILD, Ui.YELLOW, Ui.GREEN = CREAM, GOLD, INK, RED, WILD, YELLOW, GREEN
Ui.TEXT_SCALE = TEXT_SCALE
Ui.make, Ui.round, Ui.border, Ui.label, Ui.inkLabel = make, round, border, label, inkLabel
Ui.keyBadge, Ui.icon, Ui.portrait, Ui.closeButton = keyBadge, icon, portrait, closeButton

return Ui
