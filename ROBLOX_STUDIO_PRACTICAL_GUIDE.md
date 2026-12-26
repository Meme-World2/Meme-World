# คู่มือลงมือทำ MEME WORLD ใน Roblox Studio

สถานะ: **Draft / PROPOSAL** (วันที่ 2026-12-22)

คู่มือนี้แปลงความรู้ใน repo ให้เป็นขั้นตอนที่ทำตามได้ และเทียบกับเอกสาร Roblox ปัจจุบัน

- **โค้ดทั้งหมดยังไม่ได้รันใน Studio** ให้ลองใน place สำเนาก่อน
- ตัวเลขที่ไม่มีแหล่งกำกับเป็นค่าเริ่มสำหรับจูน
- เวลาในคลิปอ้างอิงอยู่ใน [REFERENCE_CLIP_BREAKDOWN.md](03_MOVEMENT_ANIMATION/REFERENCE_CLIP_BREAKDOWN.md)

## 1. Rig: ใช้ R6

**เจ้าของโปรเจกต์ตัดสินใจแล้ว (2026-12-22): ใช้ R6**

ตั้งค่าที่แท็บ **Avatar → Avatar Settings → ปุ่ม ⋯ → R6 Only** เพื่อไม่ให้ผู้เล่นเกิดเป็น R15 แล้วแอนิเมชันไม่ตรง

สิ่งที่ต้องทำตาม:
- R6 มี 6 ชิ้น: `Head`, `Torso`, `Left Arm`, `Right Arm`, `Left Leg`, `Right Leg` (ชื่อแขนขามีเว้นวรรค)
- แขนขาไม่มีข้อศอกและเข่า ต้องสื่อท่าด้วยการหมุนทั้งแขนขา ลำตัว และเงาร่าง
- ข้อต่อเป็น `Motor6D` ถ้าขยับด้วยโค้ดให้ใช้ `Transform` ไม่ใช่ `C0`/`C1`
- ใช้ rig R6 ทั้งใน Blender และ Studio คลิปแอนิเมชัน R6 ใน repo จึงใช้อ้างอิงได้ตรง

ข้อแลกเปลี่ยนที่ควรรู้: ระหว่างที่ผู้เล่นเกิดเป็น R6 ได้ เกมจะไม่เข้าเงื่อนไขอัตรา DevEx ที่สูงขึ้นสำหรับผู้เล่นสหรัฐฯ 18+

## 2. ตั้งโปรเจกต์ทดสอบ

1. สร้าง place แยก เช่น `MovementTest` อย่าเริ่มในแผนที่จริง
2. วางพื้นเรียบ ทางลาด กำแพงสูง ขอบสูงระดับอก ทางแคบ เพดานต่ำ และหน้าผาสำหรับร่อน
3. จัดโฟลเดอร์ตามนี้

```text
ReplicatedStorage
  Abilities        (ModuleScript ของ Dash, Glide)
  VFX              (ต้นแบบเอฟเฟกต์)
  Remotes          (UseSkill, PlayVFX)
ServerScriptService
  RegisterAbilities
  SkillServer
StarterPlayer/StarterPlayerScripts
  ContextCamera
  VFXClient
```

## 3. การเคลื่อนไหว

### เลือกระบบ
**Character Controller Library (CCL)** ตรงกับงานนี้ เพราะแยกความสามารถเป็นโมดูล และมีวิธีจัดการท่าที่ชนกันให้แล้ว แต่ยังเป็น **beta** และเอกสารที่อ่านไม่ได้ระบุว่ารองรับ R6 หรือไม่

**ทดสอบข้อนี้เป็นอย่างแรก:** เปิด CCL ใน place เปล่าที่ตั้ง R6 Only แล้วลองเดิน กระโดด และปีน
- ใช้ได้: ทำตามโค้ดด้านล่าง
- ใช้ไม่ได้: ใช้ `Humanoid` เดิม แล้วเขียน dash และ glide แยกเอง โค้ด Ability ด้านล่างจะใช้ไม่ได้

เปิดใช้:
1. **File → Beta Features → AvatarAbilities Character Controller Library**
2. **Avatar → Avatar Settings → Movement → Classic Movement**

### Dash
ปรับจากตัวอย่างทางการ ตัวอย่างเดิมใช้บนพื้นเท่านั้น

```lua
-- ReplicatedStorage/Abilities/Dash (ModuleScript) — ยังไม่ได้ทดสอบ
local AvatarAbilities = require("@rbx/AvatarAbilities")
local Rule = AvatarAbilities.Rule

local Dash: AvatarAbilities.AbilityDefinition = {
	Name = "Dash",
	Labels = { "Dashing" },
	Stops = { "Glide" }, -- dash ระหว่างร่อนจะหุบร่ม ต้องกดร่อนใหม่
	StartsWhen = Rule.Not("DashCooldown"),
	RunsWhile = "DashWindow",
	Input = { InputName = "Dash", Mode = "Press", ActionSlot = 6 },
	TimedLabels = {
		OnStart = { DashWindow = 0.2 },
		OnStop = { DashCooldown = 1.0 },
	},
}

function Dash.OnStart(managerCtx, abilityCtx)
	local root = managerCtx.AbilityOwner.PrimaryPart
	if not root then return end
	root:ApplyImpulse(managerCtx.RootLookVector * 80 * root.AssemblyMass)
	managerCtx.AbilityOwner:SetAttribute("CameraMode", "Dash")
end

function Dash.OnStop(managerCtx, abilityCtx)
	-- คืนกล้องเฉพาะเมื่อยังเป็นโหมดของตัวเอง กันทับโหมดของท่าอื่น
	if managerCtx.AbilityOwner:GetAttribute("CameraMode") == "Dash" then
		managerCtx.AbilityOwner:SetAttribute("CameraMode", "Explore")
	end
end

return Dash
```

โค้ดนี้ยังไม่จำกัดจำนวน dash กลางอากาศ มีเพียงคูลดาวน์

### Glide

```lua
-- ReplicatedStorage/Abilities/Glide (ModuleScript) — ยังไม่ได้ทดสอบ
local AvatarAbilities = require("@rbx/AvatarAbilities")
local Rule = AvatarAbilities.Rule
local Sensor = AvatarAbilities.Identifiers.Sensor

local MAX_FALL_SPEED = 10 -- studs/วินาที

local Glide: AvatarAbilities.AbilityDefinition = {
	Name = "Glide",
	Labels = { "Gliding" },
	StartsWhen = Rule.Not(Sensor.Ground),
	RunsWhile = Rule.Not(Sensor.Ground),
	Input = { InputName = "Glide", Mode = "Hold", ActionSlot = 7 },
}

function Glide.OnStart(managerCtx, abilityCtx)
	managerCtx.AbilityOwner:SetAttribute("CameraMode", "Glide")
end

function Glide.OnUpdate(managerCtx, abilityCtx)
	local root = managerCtx.AbilityOwner.PrimaryPart
	if not root then return end
	local v = root.AssemblyLinearVelocity
	if v.Y < -MAX_FALL_SPEED then
		root.AssemblyLinearVelocity = Vector3.new(v.X, -MAX_FALL_SPEED, v.Z)
	end
end

function Glide.OnStop(managerCtx, abilityCtx)
	if managerCtx.AbilityOwner:GetAttribute("CameraMode") == "Glide" then
		managerCtx.AbilityOwner:SetAttribute("CameraMode", "Explore")
	end
end

return Glide
```

นี่คือแกนหลักเท่านั้น ยังต้องเพิ่มโมเดลร่ม ท่าร่อน การเลี้ยว และท่าลงพื้น

### ลงทะเบียนบนเซิร์ฟเวอร์

```lua
-- ServerScriptService/RegisterAbilities (Script) — ยังไม่ได้ทดสอบ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AvatarAbilities = require("@rbx/AvatarAbilities")
local abilities = ReplicatedStorage:WaitForChild("Abilities")

local function onCharacter(character)
	local manager = AvatarAbilities.waitForAbilityManager(character, 10)
	if not manager then
		warn("ไม่พบ AbilityManager ของ", character.Name)
		return
	end
	manager:AddAbility(abilities.Dash)
	manager:AddAbility(abilities.Glide)
end

local function onPlayer(player)
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then onCharacter(player.Character) end
end

Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do task.spawn(onPlayer, player) end
```

### กฎของ callback ใน CCL
- ห้ามมีคำสั่งรอ เช่น `task.wait()` หรือ `WaitForChild()`
- ห้ามใช้ `Destroy()` ให้ตั้ง attribute แล้วให้สคริปต์ปกติจัดการต่อ
- callback รันทั้งฝั่งผู้เล่นและเซิร์ฟเวอร์ ผลลัพธ์ต้องเหมือนกัน
- เก็บค่าที่ต้องซิงก์ใน `abilityCtx.State` และค่าชั่วคราวใน `abilityCtx.Local`

### ปีนกำแพงและขึ้นขอบ
CCL มี `Climbing` และ `Sensor.Climb` มาให้ ลองของเดิมก่อน ส่วนการขึ้นขอบต้องทำเอง:
1. ยิง ray จากอกไปข้างหน้าเพื่อหากำแพง
2. ยิง ray ลงจากเหนือขอบเพื่อหาพื้น
3. ตรวจว่าพื้นไม่ชันเกินไป
4. ตรวจว่ามีที่ว่างพอให้ตัวละครยืน
5. ผ่านทุกข้อจึงเล่นท่าขึ้นขอบ

## 4. แอนิเมชันจาก Blender

### เตรียม
- ปลั๊กอิน [Blender-Animations-Plugin](https://github.com/Cautioned/Blender-Animations-Plugin/releases) รุ่นล่าสุดที่ตรวจคือ **3.1.3** (2026-11-06) คลิปสอนใช้ 2.4.1–2.5.0 หน้าตาเมนูจึงอาจต่างกัน
- รุ่นใหม่อยู่ในแท็บ **RBXMonkey** (กด `N`) และซิงก์กับ Studio โดยตรงได้
- เครื่องนี้มี Blender 5.3 ส่วนหมายเหตุรุ่นที่อ่านกล่าวถึงการแก้ให้ใช้กับ 5.2 จึงต้องลองกับไฟล์เปล่าก่อน

### ขั้นตอน
1. ตั้ง FPS เป็น 60 ก่อนวางคีย์ ที่ 60 FPS 120 เฟรมเท่ากับ 2 วินาที
2. เข้า **Pose Mode** วางท่าหลักก่อน เริ่มที่ลำตัวแล้วค่อยแขนขา
3. ท่าวนซ้ำ: คัดลอกคีย์แรกไปไว้เฟรมสุดท้าย
4. เลื่อนคีย์แขนขาให้ช้ากว่าลำตัวเล็กน้อย
5. แก้เส้นโค้งใน Graph Editor
6. ส่งออก แล้วนำเข้าบน rig **ชนิดเดียวกัน** ใน Studio
7. ตรวจความยาว ตั้ง Priority แล้วอัปโหลด

| ท่า | Priority |
|---|---|
| ยืน | Idle |
| เดิน วิ่ง ร่อน | Movement |
| dash โจมตี ลงพื้นหนัก | Action |

**อาวุธ:** สร้าง Part ใสเล็ก ๆ ชื่อ `Handle` ตรงจุดจับ เชื่อมแขนกับ `Handle` ด้วย Motor6D และ Weld `Handle` กับตัวอาวุธ วิธีนี้ทำให้หมุนอาวุธในมือได้ ถ้าต้องโยนอาวุธ ให้ใช้ Unparent/Reparent ในปลั๊กอิน หรือ Dynamic Parent ใน Blender

**ท่าไม่เล่นในเกม:** ตรวจเจ้าของก่อน เกมของกลุ่มต้องอัปโหลดแอนิเมชันในชื่อกลุ่มเดียวกัน

### Marker
ใน Animation Editor เปิด **Show Animation Events** แล้วเพิ่ม event ชื่อ `Release` ชื่อในโค้ดต้องตรงทุกตัวอักษร

## 5. กล้อง

รุ่นแรกควรปรับระยะและ FOV ของกล้องเดิม เพราะยังได้การหมุน การแตะจอ และการกันทะลุกำแพงของ Roblox

```lua
-- StarterPlayerScripts/ContextCamera (LocalScript) — ยังไม่ได้ทดสอบ
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local player = Players.LocalPlayer

local MODES = {
	Explore = { distance = 12, fov = 70 },
	Sprint = { distance = 14, fov = 76 },
	Dash = { distance = 15, fov = 78 },
	Climb = { distance = 13, fov = 70 },
	Glide = { distance = 20, fov = 78 },
	Combat = { distance = 17, fov = 72 },
}
local TIME_OUT, TIME_BACK = 0.25, 0.6

local distance, fov = MODES.Explore.distance, MODES.Explore.fov

local function setDistance(value)
	-- ลำดับสำคัญ: ค่าต่ำสุดต้องไม่เกินค่าสูงสุด
	if value > player.CameraMaxZoomDistance then
		player.CameraMaxZoomDistance = value
		player.CameraMinZoomDistance = value
	else
		player.CameraMinZoomDistance = value
		player.CameraMaxZoomDistance = value
	end
end

RunService.RenderStepped:Connect(function(dt)
	local character = player.Character
	local camera = workspace.CurrentCamera
	if not character or not camera then return end

	local mode = MODES[character:GetAttribute("CameraMode")] or MODES.Explore
	local motion = player:GetAttribute("CameraMotion") or 1 -- 0 = ลดการเคลื่อนไหว
	local targetFov = MODES.Explore.fov + (mode.fov - MODES.Explore.fov) * motion

	local duration = if mode.distance > distance then TIME_OUT else TIME_BACK
	local alpha = 1 - math.exp(-3 * dt / duration)
	distance += (mode.distance - distance) * alpha
	fov += (targetFov - fov) * alpha

	setDistance(distance)
	camera.FieldOfView = fov
end)
```

ตอนนี้มีเพียง Dash และ Glide ที่ตั้ง `CameraMode` ให้ โหมด Sprint, Climb และ Combat ต้องให้ระบบนั้น ๆ ตั้งเองเมื่อสร้างแล้ว

**ข้อจำกัด:** ผู้เล่นซูมเองไม่ได้ และยังไม่จัดเฟรมศัตรูกับสัตว์คู่หู ถ้าต้องการครบตามเอกสารกล้อง ต้องทำกล้อง `Scriptable` ซึ่งต้องจัดการการบัง การหมุนทุกอุปกรณ์ และอัปเดต `Camera.Focus` เอง

## 6. VFX

### โครงเอฟเฟกต์ฟัน
จากคลิป VFX Part 2: Part โปร่งใส 1 ชิ้น มี Attachment 2 จุด

```text
Slash1
  Attachment: Slash, SlashWind (2 ตัว), Wind1–3
  Hit:        Dots1, Light, Shards, Shards1, Shards2
```

| ชั้น | หน้าที่ | ค่าที่เห็นในคลิป |
|---|---|---|
| SlashWind | แนวลม | Brightness 15, LightEmission 1, LightInfluence 0, `VelocityPerpendicular`, ZOffset 0.3 |
| Dots1 | จุดกระจาย | Brightness 4.59, `FacingCamera`, มีเส้นโค้ง Squash |
| Shards2 | เศษพุ่ง | Brightness 2.7, `VelocityParallel`, Transparency 0.9 |

### วิธีสร้าง
1. ทำเส้นฟันหลักให้อ่านออกก่อน
2. เพิ่มจุดปะทะ แล้วค่อยเพิ่มลมและเศษ
3. ปิด `Enabled` และสั่ง `:Emit(จำนวน)` สำหรับเอฟเฟกต์ครั้งเดียว
4. เก็บ `EmitCount` และ `EmitDelay` เป็น Attribute

```lua
-- เรียกใน LocalScript — ยังไม่ได้ทดสอบ
local function playVFX(container: Instance)
	for _, item in container:GetDescendants() do
		if item:IsA("ParticleEmitter") then
			task.delay(item:GetAttribute("EmitDelay") or 0, function()
				if item.Parent then item:Emit(item:GetAttribute("EmitCount") or 1) end
			end)
		end
	end
end
```

- **Dash:** `Trail` ต้องมี Attachment 2 จุด เปิดเฉพาะช่วงพุ่ง
- **Flipbook:** ใช้ 2×2, 4×4, 8×8 หรือกำหนดเอง เว้นช่องว่างระหว่างเฟรม ความเร็วสูงสุด 30 เฟรมต่อวินาที
- **Mesh VFX:** Emission และ Modifier ของ Blender ไม่ตามมาเอง ต้อง Apply ก่อนส่งออก แล้วใช้วัสดุ Neon หรือ texture ใน Studio
- **มือถือ:** flipbook ใช้หน่วยความจำมาก และอาจถูกปิดเมื่อเครื่องหน่วยความจำต่ำ ชั้นโปร่งใสที่ซ้อนกันก็ทำให้เฟรมตก

## 7. สกิลที่ปลอดภัย

คลิป *Create Amazing Abilities* ให้ลำดับที่ดี: กดปุ่ม → ชาร์จ → marker `Release` → เอฟเฟกต์และดาเมจ แต่โค้ดในคลิปมีจุดที่ต้องแก้ก่อนใช้จริง

| ในคลิป | ปัญหา | ให้ใช้ |
|---|---|---|
| เซิร์ฟเวอร์รับ `Release` โดยไม่จำกัดผู้ส่ง | คนโกงยิงรัวได้ | คูลดาวน์ต่อผู้เล่นบนเซิร์ฟเวอร์ |
| Hitbox ชิ้นเดียวใช้ร่วมกัน | หลายคนใช้พร้อมกันแย่งตำแหน่ง | คำนวณกล่องต่อครั้ง |
| เอฟเฟกต์เล่นในเครื่องคนกด | คนอื่นไม่เห็น | ให้เซิร์ฟเวอร์แจ้งทุกเครื่อง |
| รับปุ่มด้วย `UserInputService` | ต้องทำจอยและมือถือแยก | Input Action System |

```lua
-- ServerScriptService/SkillServer (Script) — ยังไม่ได้ทดสอบ
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local remotes = ReplicatedStorage:WaitForChild("Remotes")

local COOLDOWN, DAMAGE = 1.5, 20
local BOX = Vector3.new(8, 6, 10)
local lastUse: { [Player]: number } = {}

remotes.UseSkill.OnServerEvent:Connect(function(player)
	local now = os.clock()
	if now - (lastUse[player] or -math.huge) < COOLDOWN then return end

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character.PrimaryPart
	if not root or not humanoid or humanoid.Health <= 0 then return end
	lastUse[player] = now

	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }

	local boxCFrame = root.CFrame * CFrame.new(0, 0, -BOX.Z / 2 - 1)
	local hit = {}
	for _, part in workspace:GetPartBoundsInBox(boxCFrame, BOX, params) do
		local model = part:FindFirstAncestorOfClass("Model")
		local target = model and model:FindFirstChildOfClass("Humanoid")
		-- ตีเฉพาะตัวที่ตั้ง Attribute Enemy ไว้ จึงไม่โดนผู้เล่นอื่น
		if target and not hit[target] and model:GetAttribute("Enemy") then
			hit[target] = true
			target:TakeDamage(DAMAGE)
		end
	end
	remotes.PlayVFX:FireAllClients("Slash", root.CFrame)
end)

Players.PlayerRemoving:Connect(function(player) lastUse[player] = nil end)
```

โค้ดนี้ยังไม่ตรวจกำแพงบัง และดาเมจเกิดเมื่อเซิร์ฟเวอร์ได้รับสัญญาณ ไม่ได้ตรวจว่าท่าถึง marker จริง

## 8. โมเดล เสื้อผ้า และผ้าคลุม

### กฎก่อนส่งออก
- ไม่เกิน 20,000 สามเหลี่ยมต่อ mesh ควรตั้งงบต่ำกว่านี้มากสำหรับของที่มีหลายชิ้น
- mesh ปิดสนิทและมีความหนา ใช้ **Solidify** กับผ้าที่เริ่มจากแผ่นแบน
- แต่ละจุดผูกกับกระดูกไม่เกิน 4 ชิ้น
- FBX: **Path Mode = Copy** และเปิด Embed Textures, **Apply Scalings = FBX Unit Scale**, ปิด **Add Leaf Bones** และปิด **Bake Animation** ถ้าไม่มีแอนิเมชัน

### เสื้อผ้าแบบบล็อก
จากคลิปเสื้อผ้าและตัวละครอนิเมะ:
1. ทำสำเนาแขนขาและลำตัว แล้วขยายเล็กน้อย
2. ใช้ Mirror ทำครึ่งเดียว
3. ใช้ Subdivision ร่วมกับ Edge Crease (`Shift+E`) คุมขอบคม
4. เชือกใช้ Array กับ Curve แล้วตรวจจำนวนสามเหลี่ยม เพราะเพิ่มเร็วมาก
5. Apply modifier ในไฟล์สำเนา แล้วส่งออก

คลิปทั้งสองใช้ตัวละครจาก Naruto เป็นแบบ ให้เรียนเฉพาะเทคนิค ห้ามนำชุดนั้นมาใส่เกม

### ผ้าคลุม
จาก `Blender tutorial.mp4`:
1. จำลองผ้า แปลงเป็น mesh แล้วลดจำนวนสามเหลี่ยม
2. ทำกระดูก 3 สาย จากขอบบนลงล่าง
3. ให้แถวบนมีน้ำหนักจากกระดูกต้นสายเท่านั้น ไม่เช่นนั้นผ้าจะหลุดจากไหล่
4. นำเข้า แล้ว Weld กับ `Torso` (ในคลิปใช้ `UpperTorso` เพราะเป็น R15)
5. ใช้โมดูล SmartBone: tag `SmartBone` และ Attribute `Roots` เช่น `Bone,Bone.001,Bone.002`

### มังกร
[เอกสารมังกร](02_CREATURES/DRAGON_TURNAROUND_REFERENCE.md) มีคำบรรยาย แต่ไม่มีภาพต้นฉบับใน repo ต้องเพิ่มภาพก่อนจึงจะทำโมเดลให้ตรงแบบได้

## 9. ลำดับงานที่แนะนำ

| ขั้น | ทำ | ผ่านเมื่อ |
|---|---|---|
| 0 | ตั้ง R6 Only แล้วลอง CCL กับ R6 | เดินและกระโดดได้ ไม่มี error |
| 1 | ท่ายืน เดิน วิ่ง กระโดด ลงพื้น | เปลี่ยนท่าไม่กระตุก |
| 2 | Dash | ใช้ได้ทั้งคีย์บอร์ด จอย มือถือ |
| 3 | Glide และกล้อง | เห็นจุดลงพื้นตลอด |
| 4 | ปีนและขึ้นขอบ | ไม่ทะลุหรือค้างที่มุม |
| 5 | สกิล 1 ท่า | ยิงรัวไม่ได้ และคนอื่นเห็นเอฟเฟกต์ |
| 6 | สัตว์คู่หู 1 ตัว | กล้องเห็นครบ 3 ฝ่าย |

### เช็กทุกขั้น
- [ ] ทดสอบ 2 ผู้เล่นขึ้นไป
- [ ] ทดสอบแบบมี latency
- [ ] ทดสอบมือถือและจอย
- [ ] ทดสอบกราฟิกระดับต่ำสุดและสูงสุด
- [ ] ตายและเกิดใหม่แล้วระบบยังทำงาน
- [ ] บันทึกผลตามแบบใน `07_TESTING_REPORTS`

## 10. เรื่องที่ต้องจัดการใน repo

1. **ลิขสิทธิ์:** repo เป็นสาธารณะและมีวิดีโอของผู้อื่น โดย `vfx_beginner_guide` มีลายน้ำ Udemy ควรแทนด้วยลิงก์ต้นทาง หรือย้ายไปที่ส่วนตัว การลบไฟล์อย่างเดียวไม่ลบออกจากประวัติ git
2. **README ล้าสมัย:** เขียนว่ามี MP4 2 ไฟล์ แต่ในโฟลเดอร์มีมากกว่านั้น
3. **ไม่มีไฟล์เกม:** ไม่มี place, `.blend` หรือโค้ด จึงยังตรวจของจริงไม่ได้

## แหล่งอ้างอิง
- [Character Controller Library](https://create.roblox.com/docs/characters/character-controller-library)
- [ความต่างของ R6 และ R15](https://create.roblox.com/docs/characters/r6-only-to-r15-only)
- [Input Action System](https://create.roblox.com/docs/input/input-action-system)
- [ใช้แอนิเมชัน](https://create.roblox.com/docs/animation/using)
- [Particle emitters](https://create.roblox.com/docs/effects/particle-emitters)
- [ค่าส่งออกโมเดล](https://create.roblox.com/docs/art/modeling/export-requirements)
