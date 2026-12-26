-- ค่าการขี่หมา ปุ่มเรียก (R) อยู่ใน Main.client
-- ปรับค่าได้ตามใจ แล้วกด Play ใหม่
return {
	RunKeys = { Enum.KeyCode.LeftShift, Enum.KeyCode.RightShift },
	SneakKeys = { Enum.KeyCode.LeftControl, Enum.KeyCode.RightControl },

	-- ความเร็วตอนขี่ (studs ต่อวินาที) ตัวละครปกติเดิน 16
	Speed = { Walk = 8, Run = 34, Sneak = 4 },
	-- ความเร็วที่เท้าพอดีกับพื้นตอนเล่นอนิเมชันความเร็วปกติ
	NaturalSpeed = { Walk = 4.5, Run = 34, Sneak = 2.8 },

	JumpHeight = 9,
	JumpWindup = 0.2, -- เวลาย่อตัวก่อนลอย
	TurnSpeed = 7, -- ยิ่งมากยิ่งเลี้ยวไว

	SummonSpeed = 1, -- 1 = เท่าที่อนุมัติใน Blender (ราว 11 วินาที), 1.5 = เร็วขึ้นครึ่งหนึ่ง
	WolfHeight = 0, -- ถ้าเท้าหมาลอยหรือจมพื้น ปรับทีละ 0.1
}
