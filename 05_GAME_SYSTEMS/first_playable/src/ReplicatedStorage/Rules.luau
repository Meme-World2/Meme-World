-- กติกากลาง ใช้ร่วมกันทั้งเซิร์ฟเวอร์และเครื่องผู้เล่น
local Rules = {
	STARTER_CREATURE = "TestBlob",
	STARTER_DEVICE = "Basic",
	SKILL_SLOTS = 4,
	ORDER_RANGE = 30, -- ระยะสั่งมอนไปสู้
	CAPTURE_RANGE = 16,
	CAPTURE_COOLDOWN = 1.5,
	KNOCKOUT_SECONDS = 30, -- เลือดหมด = น็อค ไม่ถูกจับภายในเวลานี้จะหายไป
}

-- เวลาทั้งคู่มาจาก workspace:GetServerTimeNow() เซิร์ฟเวอร์กับผู้เล่นจึงนับตรงกัน
function Rules.isKnocked(knockedUntil: number?, now: number): boolean
	return knockedUntil ~= nil and now < knockedUntil
end

return Rules
