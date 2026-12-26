-- สัญญาณเตือนก่อนมอนออกท่า: ตัวแดงทั้งตัวและชื่อท่าเหนือหัว
local CollectionService = game:GetService("CollectionService")
local Ui = require(script.Parent:WaitForChild("Ui"))

local RED = Color3.fromRGB(255, 40, 40)

local Warnings = {}

function Warnings.start(gui: ScreenGui)
	local watched: { [Instance]: { connection: RBXScriptConnection, clear: () -> () } } = {}

	local function watch(model: Instance)
		if watched[model] then return end
		local highlight: Highlight?, board: BillboardGui? = nil, nil
		local function clear()
			if highlight then highlight:Destroy() end
			if board then board:Destroy() end
			highlight, board = nil, nil
		end
		local function update()
			clear()
			local moveId = model:GetAttribute("Casting")
			if not moveId then return end
			highlight = Ui.make("Highlight", {
				Name = "CastWarning",
				Adornee = model,
				FillColor = RED,
				FillTransparency = 0.3,
				OutlineColor = RED,
			}, gui)
			board = Ui.make("BillboardGui", {
				Name = "CastName",
				Adornee = model,
				Size = UDim2.fromOffset(180, 40),
				StudsOffsetWorldSpace = Vector3.new(0, 4, 0),
				AlwaysOnTop = true,
				ResetOnSpawn = false,
			}, gui.Parent) -- BillboardGui ใต้ ScreenGui จะไม่ถูกวาด
			Ui.label(board :: BillboardGui, moveId, 24, {
				Size = UDim2.fromScale(1, 1),
				TextColor3 = Color3.fromRGB(255, 120, 100),
				FontFace = Ui.font(Enum.FontWeight.Bold),
			})
		end
		watched[model] = { connection = model:GetAttributeChangedSignal("Casting"):Connect(update), clear = clear }
		update()
	end

	CollectionService:GetInstanceAddedSignal("Creature"):Connect(watch)
	CollectionService:GetInstanceRemovedSignal("Creature"):Connect(function(model)
		local entry = watched[model]
		if not entry then return end
		watched[model] = nil
		entry.connection:Disconnect()
		entry.clear()
	end)
	for _, model in CollectionService:GetTagged("Creature") do
		watch(model)
	end
end

return Warnings
