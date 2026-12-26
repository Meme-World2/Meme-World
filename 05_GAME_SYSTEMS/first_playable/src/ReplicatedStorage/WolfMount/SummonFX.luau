-- Scroll, rune ring, light, smoke and embers. Frame numbers match the Blender summon (30 fps).
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local SPARK = "rbxasset://textures/particles/sparkles_main.dds"
local RED, DEEP, BLACK = Color3.fromRGB(255, 40, 30), Color3.fromRGB(120, 5, 10), Color3.fromRGB(8, 4, 8)
local CENTER = Vector3.new(0.3, 0, 0)
local LAND, LENGTH = Vector3.new(-0.8, 0.18, 0), 2.3
local END = 260

-- keys(t, {frame, value, frame, value, ...}) with eased steps
local function keys(t: number, k: { number }): number
	if t <= k[1] then
		return k[2]
	end
	for i = 3, #k, 2 do
		if t <= k[i] then
			local u = (t - k[i - 2]) / (k[i] - k[i - 2])
			u = u * u * (3 - 2 * u)
			return k[i - 1] + (k[i + 1] - k[i - 1]) * u
		end
	end
	return k[#k]
end

local function part(parent, size: Vector3, color: Color3, material: Enum.Material, shape: Enum.PartType?): Part
	local p = Instance.new("Part")
	p.Size, p.Color, p.Material = size, color, material
	p.Shape = shape or Enum.PartType.Block
	p.Anchored, p.CanCollide, p.CanTouch, p.CanQuery, p.CastShadow = true, false, false, false, false
	p.TopSurface, p.BottomSurface = Enum.SurfaceType.Smooth, Enum.SurfaceType.Smooth
	p.Parent = parent
	return p
end

local function seq(...: number): NumberSequence
	local a, out = { ... }, {}
	for i = 1, #a, 2 do
		table.insert(out, NumberSequenceKeypoint.new(a[i], a[i + 1]))
	end
	return NumberSequence.new(out)
end

local function emitter(parent, props): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Enabled = false
	for k, v in props do
		(e :: any)[k] = v
	end
	e.Parent = parent
	return e
end

local function smokeProps(color: ColorSequence, size: number, glow: number)
	return {
		Texture = SMOKE, Color = color, LightEmission = glow, LightInfluence = if glow > 0 then 0 else 0.3,
		Size = seq(0, size * 0.35, 0.3, size, 1, size * 1.8), Transparency = seq(0, 1, 0.15, 0.35, 0.6, 0.6, 1, 1),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40), Drag = 1.2,
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(25, 25),
	}
end

local DARK = ColorSequence.new({
	ColorSequenceKeypoint.new(0, DEEP), ColorSequenceKeypoint.new(0.25, Color3.fromRGB(35, 8, 14)), ColorSequenceKeypoint.new(1, BLACK),
})

local FX = {}
FX.__index = FX

function FX.new(origin: CFrame, char: Model)
	local model = Instance.new("Model")
	model.Name = "SummonFX"
	local self = setmetatable({ Model = model, Origin = origin, Arm = char:FindFirstChild("Right Arm"), Bars = {}, Fired = {} }, FX)
	local mid = origin * CFrame.new(CENTER)
	self.Mid = mid

	self.Pool = part(model, Vector3.new(0.05, 1, 1), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)

	-- ring bars: { part, position, angle, spin }
	local neon = Enum.Material.Neon
	local function bar(size: Vector3, color: Color3, cf: CFrame, spin: number)
		table.insert(self.Bars, { Part = part(model, size, color, neon), CF = cf, Spin = spin })
	end
	local function ring(n: number, r: number, width: number, color: Color3, spin: number)
		for i = 1, n do
			bar(Vector3.new(2 * math.pi * r / n * 1.04, 0.06, width), color, CFrame.Angles(0, 2 * math.pi * i / n, 0) * CFrame.new(0, 0, -r), spin)
		end
	end
	ring(48, 4, 0.2, RED, 2.6)
	ring(36, 3.05, 0.09, RED, -3.6)
	for i = 0, 6 do -- seven pointed star
		local a, b = 2 * math.pi * i / 7, 2 * math.pi * (i + 3) / 7
		local p, q = Vector3.new(math.cos(a), 0, math.sin(a)) * 3, Vector3.new(math.cos(b), 0, math.sin(b)) * 3
		bar(Vector3.new(0.07, 0.05, (q - p).Magnitude), DEEP, CFrame.lookAt((p + q) / 2, q), -3.6)
	end
	local random = Random.new(11)
	for i = 1, 14 do -- runes between the rings
		local base = CFrame.Angles(0, 2 * math.pi * i / 14, 0) * CFrame.new(0, 0, -3.52)
		bar(Vector3.new(0.07, 0.05, 0.55), RED, base, 2.6)
		for _ = 1, 2 do
			bar(Vector3.new(0.06, 0.05, 0.32), RED, base * CFrame.new(random:NextNumber(-0.14, 0.14), 0, random:NextNumber(-0.2, 0.2))
				* CFrame.Angles(0, random:NextNumber(0.6, 2.4), 0), 2.6)
		end
	end
	self.Shock = {}
	for i = 1, 32 do
		self.Shock[i] = part(model, Vector3.new(0.1, 0.05, 0.12), RED, neon)
	end

	-- emitters and light sit in an invisible disc on the ground
	local pad = part(model, Vector3.new(7.4, 0.2, 7.4), BLACK, Enum.Material.SmoothPlastic)
	pad.Transparency = 1
	pad.CFrame = mid * CFrame.new(0, 0.2, 0)
	self.Pad = pad
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(255, 45, 35), 26, 0, false
	light.Parent = pad
	self.Light = light

	local low = smokeProps(DARK, 2.6, 0)
	low.Rate, low.Lifetime, low.Speed = 26, NumberRange.new(1.4, 2.2), NumberRange.new(0.6, 1.6)
	low.SpreadAngle = Vector2.new(80, 80)
	self.Low = emitter(pad, low)
	local up = smokeProps(DARK, 1.9, 0)
	up.Rate, up.Lifetime, up.Speed = 20, NumberRange.new(1.4, 2.4), NumberRange.new(3, 6)
	self.Up = emitter(pad, up)
	local glow = smokeProps(ColorSequence.new(RED, DEEP), 1.7, 0.8)
	glow.Rate, glow.Lifetime, glow.Speed = 10, NumberRange.new(0.8, 1.5), NumberRange.new(2, 4)
	glow.Transparency = seq(0, 1, 0.2, 0.75, 1, 1)
	self.Glow = emitter(pad, glow)
	self.Embers = emitter(pad, {
		Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 170, 90), RED), LightEmission = 1, LightInfluence = 0,
		Size = seq(0, 0.28, 0.5, 0.18, 1, 0), Transparency = seq(0, 0, 1, 0.4), Rate = 34, Lifetime = NumberRange.new(1, 1.8),
		Speed = NumberRange.new(3, 7), Acceleration = Vector3.new(0, 2, 0), SpreadAngle = Vector2.new(18, 18),
		EmissionDirection = Enum.NormalId.Top, Drag = 0.6,
	})
	local above = part(model, Vector3.new(2.4, 0.4, 6), BLACK, Enum.Material.SmoothPlastic)
	above.Transparency = 1
	above.CFrame = mid * CFrame.new(0, 2.4, 0)
	self.Drops = emitter(above, {
		Texture = SMOKE, Color = ColorSequence.new(BLACK), LightInfluence = 0.2, Size = seq(0, 0.35, 1, 0.15),
		Transparency = seq(0, 0.1, 1, 0.3), Rate = 26, Lifetime = NumberRange.new(0.3, 0.4), Speed = NumberRange.new(0, 0.5),
		Acceleration = Vector3.new(0, -30, 0), EmissionDirection = Enum.NormalId.Bottom,
	})

	-- shafts of light around the ring
	self.Beams = {}
	for i = 1, 12 do
		local a = 2 * math.pi * i / 12
		local a0, a1 = Instance.new("Attachment"), Instance.new("Attachment")
		a0.Position = Vector3.new(math.cos(a) * 3.3, 0, math.sin(a) * 3.3)
		a1.Position = a0.Position
		a0.Parent, a1.Parent = pad, pad
		local b = Instance.new("Beam")
		b.Attachment0, b.Attachment1, b.FaceCamera = a0, a1, true
		b.Width0, b.Width1, b.Segments = 0.9, 1.5, 1
		b.LightEmission, b.LightInfluence, b.Color = 1, 0, ColorSequence.new(RED, DEEP)
		b.Transparency, b.Enabled = seq(0, 0.65, 1, 1), false
		b.Parent = pad
		self.Beams[i] = { Beam = b, Top = a1, Height = 5 + (i * 5 % 7) * 0.6 }
	end

	-- scroll: rolls around its X axis
	local paper, wood, gold = Color3.fromRGB(205, 175, 120), Color3.fromRGB(70, 40, 22), Color3.fromRGB(190, 145, 60)
	local cyl = Enum.PartType.Cylinder
	self.Scroll = {
		{ part(model, Vector3.new(1.3, 0.34, 0.34), paper, Enum.Material.Fabric, cyl), 0 },
		{ part(model, Vector3.new(1.75, 0.11, 0.11), wood, Enum.Material.Wood, cyl), 0 },
		{ part(model, Vector3.new(0.1, 0.2, 0.2), gold, Enum.Material.Metal, cyl), -0.86 },
		{ part(model, Vector3.new(0.1, 0.2, 0.2), gold, Enum.Material.Metal, cyl), 0.86 },
	}
	self.Sheet = part(model, Vector3.new(0.05, 0.03, 1.3), paper, Enum.Material.Fabric)
	self.Burn = emitter(self.Sheet, {
		Texture = SPARK, Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), RED), LightEmission = 1, LightInfluence = 0,
		Size = seq(0, 0.22, 1, 0), Rate = 40, Lifetime = NumberRange.new(0.5, 1), Speed = NumberRange.new(1, 3),
		EmissionDirection = Enum.NormalId.Top, SpreadAngle = Vector2.new(20, 20),
	})
	self:Step(1)
	model.Parent = workspace
	return self
end

function FX:PlaceScroll(cf: CFrame, alpha: number)
	for _, s in self.Scroll do
		s[1].CFrame = cf * CFrame.new(s[2], 0, 0)
		s[1].Transparency = alpha
	end
end

-- f is the summon frame. Returns false once everything has faded.
function FX:Step(f: number): boolean
	if f >= END then
		self:Destroy()
		return false
	end
	local mid = self.Mid

	-- scroll in the hand, thrown, then unrolling
	if f < 72 then
		if self.Arm then
			self.Hand = self.Arm.CFrame * CFrame.new(0, -1.1, 0)
			self:PlaceScroll(self.Hand, 1 - keys(f, { 50, 0, 60, 1 }))
		end
	elseif f < 132 then
		local face = CFrame.Angles(0, math.pi / 2, 0)
		local local0 = if self.Hand then self.Origin:PointToObjectSpace(self.Hand.Position) else LAND
		local u = math.clamp((f - 72) / 12, 0, 1)
		local pos = local0:Lerp(LAND, u) + Vector3.new(0, 3.6 * u * (1 - u) + keys(f, { 84, 0, 87, 0.32, 91, 0 }), 0)
		local along = keys(f, { 93, 0, 104, LENGTH })
		pos += Vector3.new(along, -0.08 * along / LENGTH, 0)
		self:PlaceScroll(self.Origin * CFrame.new(pos) * face * CFrame.Angles(keys(f, { 72, 0, 84, -9.42, 91, -12.57 }) - along / 0.17, 0, 0),
			keys(f, { 120, 0, 131, 1 }))
	else
		self:PlaceScroll(self.Origin * CFrame.new(0, -5, 0), 1)
	end
	local open = keys(f, { 93, 0.05, 104, LENGTH })
	self.Sheet.Size = Vector3.new(open, 0.03, 1.3)
	self.Sheet.CFrame = self.Origin * CFrame.new(LAND.X + open / 2, 0.09, 0)
	self.Sheet.Transparency = if f < 93 then 1 else keys(f, { 116, 0, 135, 1 })
	self.Sheet.Color = Color3.fromRGB(205, 175, 120):Lerp(Color3.fromRGB(255, 90, 40), keys(f, { 98, 0, 112, 1 })):Lerp(BLACK, keys(f, { 114, 0, 132, 1 }))
	self.Burn.Enabled = f > 100 and f < 130

	-- pool and rings
	local pool = keys(f, { 103, 0.05, 124, 8, 190, 8, 216, 0.05 })
	self.Pool.Size = Vector3.new(0.05, pool, pool)
	self.Pool.CFrame = mid * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.pi / 2)
	self.Pool.Transparency = if f < 103 or f > 216 then 1 else 0
	local grow = keys(f, { 104, 0.02, 117, 1.08, 124, 1, 190, 1, 214, 0.25 })
	local fade = 1 - keys(f, { 104, 0, 112, 1, 194, 1, 214, 0 })
	local turn = math.clamp((f - 104) / 108, 0, 1)
	for _, b in self.Bars do
		b.Part.CFrame = mid * CFrame.Angles(0, b.Spin * turn, 0) * (b.CF.Rotation + b.CF.Position * grow + Vector3.new(0, 0.08, 0))
		b.Part.Transparency = fade
	end

	local wave = keys(f, { 187, 0.6, 208, 8 })
	for i, s in self.Shock do
		s.Size = Vector3.new(2 * math.pi * wave / 32 * 1.04, 0.05, 0.16)
		s.CFrame = mid * CFrame.Angles(0, 2 * math.pi * i / 32, 0) * CFrame.new(0, 0.12, -wave)
		s.Transparency = if f < 187 then 1 else keys(f, { 189, 0.1, 208, 1 })
	end

	self.Light.Brightness = keys(f, { 100, 0, 116, 3, 150, 5, 184, 4, 189, 9, 198, 3, 218, 0 })
	local shaft = keys(f, { 110, 0, 128, 1, 182, 1, 204, 0 })
	for _, b in self.Beams do
		b.Beam.Enabled = shaft > 0.01
		b.Top.Position = Vector3.new(b.Top.Position.X, math.max(b.Height * shaft, 0.05), b.Top.Position.Z)
	end
	self.Low.Enabled = f > 106 and f < 196
	self.Up.Enabled = f > 112 and f < 186
	self.Glow.Enabled = f > 110 and f < 190
	self.Embers.Enabled = f > 108 and f < 192
	self.Drops.Enabled = f > 152 and f < 192
	if f >= 187 and not self.Fired.Burst then
		self.Fired.Burst = true
		self.Low:Emit(22)
		self.Embers:Emit(30)
	end
	return true
end

function FX:Destroy()
	self.Model:Destroy()
end

-- short dark puff for sending the mount away
function FX.puff(origin: CFrame)
	local model = Instance.new("Model")
	local pool = part(model, Vector3.new(0.05, 0.1, 0.1), Color3.new(0, 0, 0), Enum.Material.SmoothPlastic, Enum.PartType.Cylinder)
	pool.CFrame = origin * CFrame.new(CENTER) * CFrame.new(0, 0.03, 0) * CFrame.Angles(0, 0, math.pi / 2)
	local pad = part(model, Vector3.new(6, 0.2, 6), BLACK, Enum.Material.SmoothPlastic)
	pad.Transparency = 1
	pad.CFrame = origin * CFrame.new(CENTER)
	local props = smokeProps(DARK, 2.6, 0)
	props.Rate, props.Lifetime, props.Speed = 34, NumberRange.new(1, 1.8), NumberRange.new(1, 3)
	local e = emitter(pad, props)
	e.Enabled = true
	model.Parent = workspace
	TweenService:Create(pool, TweenInfo.new(0.35), { Size = Vector3.new(0.05, 8, 8) }):Play()
	task.delay(1.2, function()
		e.Enabled = false
		TweenService:Create(pool, TweenInfo.new(0.5), { Size = Vector3.new(0.05, 0.1, 0.1), Transparency = 1 }):Play()
	end)
	Debris:AddItem(model, 3.5)
end

return FX
