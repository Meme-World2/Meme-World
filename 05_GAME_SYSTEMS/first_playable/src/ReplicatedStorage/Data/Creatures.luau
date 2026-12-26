-- เพิ่มสัตว์ใหม่ที่นี่ ไม่ต้องแก้ระบบ ลำดับใน moves คือช่องสกิล
local Elements = require(script.Parent:WaitForChild("Elements"))

local function creature(displayName: string, element: string)
	return {
		displayName = displayName,
		element = element,
		color = Elements[element].color,
		maxHealth = 60,
		walkSpeed = 12,
		sellPrice = 50,
		moves = { "Charge" },
	}
end

return {
	TestBlob = creature("Fire Blob", "Fire"), -- รหัสเดิมอยู่ในข้อมูลเซฟแล้ว
	WaterBlob = creature("Water Blob", "Water"),
	PlantBlob = creature("Plant Blob", "Plant"),
}
