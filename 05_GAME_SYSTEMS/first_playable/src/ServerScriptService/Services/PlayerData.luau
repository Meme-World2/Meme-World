-- โหลดและเซฟ มีตัวล็อกกันสองเซิร์ฟเวอร์เขียนทับกัน
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Creatures = require(ReplicatedStorage.Data.Creatures)
local Rules = require(ReplicatedStorage.Rules)

local LOCK_SECONDS = 180
local AUTOSAVE = 60
local SERVER_ID = if game.JobId ~= "" then game.JobId else "studio"

export type Profile = {
	version: number,
	creatures: { { id: string, species: string } },
	party: { string },
	device: string,
	weapon: string?,
	coins: number,
}

local PlayerData = {}
PlayerData.store = nil :: any -- ชุดทดสอบใส่ store จำลองได้
local sessions: { [Player]: { profile: Profile, canSave: boolean } } = {}

local function newProfile(): Profile
	return { version = 1, creatures = {}, party = {}, device = Rules.STARTER_DEVICE, coins = 0 }
end

local function keyOf(player: Player): string
	return "User_" .. player.UserId
end

-- คืน "ok", "locked" หรือ "error"
function PlayerData.acquire(key: string): (string, Profile?)
	local locked, profile = false, nil
	local ok, err = pcall(function()
		PlayerData.store:UpdateAsync(key, function(saved)
			locked = false
			saved = saved or {}
			local lock = saved.lock
			if lock and lock.server ~= SERVER_ID and os.time() - lock.time < LOCK_SECONDS then
				locked = true
				return nil -- ไม่เขียนอะไร
			end
			saved.lock = { server = SERVER_ID, time = os.time() }
			saved.profile = saved.profile or newProfile()
			saved.profile.device = saved.profile.device or Rules.STARTER_DEVICE
			saved.profile.coins = saved.profile.coins or 0
			profile = saved.profile
			return saved
		end)
	end)
	if not ok then
		warn("[PlayerData] โหลดไม่สำเร็จ:", err)
		return "error", nil
	end
	if locked then return "locked", nil end
	return "ok", profile
end

function PlayerData.write(key: string, profile: Profile, release: boolean): boolean
	local owned = false
	local ok, err = pcall(function()
		PlayerData.store:UpdateAsync(key, function(saved)
			owned = saved ~= nil and saved.lock ~= nil and saved.lock.server == SERVER_ID
			if not owned then return nil end -- เซิร์ฟเวอร์อื่นถือข้อมูลแล้ว ห้ามทับ
			return {
				profile = profile,
				lock = if release then nil else { server = SERVER_ID, time = os.time() },
			}
		end)
	end)
	if not ok then warn("[PlayerData] เซฟไม่สำเร็จ:", err) end
	return ok and owned
end

local function save(player: Player, release: boolean)
	local session = sessions[player]
	if not session or not session.canSave then return end
	for attempt = 1, 3 do
		if PlayerData.write(keyOf(player), session.profile, release) then return end
		task.wait(attempt)
	end
end

function PlayerData.load(player: Player): Profile?
	local status, profile = "error", nil
	for attempt = 1, 4 do
		if not PlayerData.store then break end
		status, profile = PlayerData.acquire(keyOf(player))
		if status == "ok" or player.Parent == nil then break end
		if status == "error" and RunService:IsStudio() then break end -- Studio ปิดสิทธิ์ DataStore ลองซ้ำก็ไม่ผ่าน
		task.wait(attempt * 2)
	end

	if player.Parent == nil then
		if profile then PlayerData.write(keyOf(player), profile, true) end
		return nil
	end
	if status == "ok" and profile then
		sessions[player] = { profile = profile, canSave = true }
	elseif RunService:IsStudio() then
		warn("[PlayerData] ใช้ข้อมูลชั่วคราวใน Studio จะไม่ถูกเซฟ")
		sessions[player] = { profile = newProfile(), canSave = false }
	else
		player:Kick("Couldn't load your data. Please rejoin. Your save is safe.")
		return nil
	end
	local loaded = sessions[player].profile
	if #loaded.creatures == 0 then
		PlayerData.addCreature(player, Rules.STARTER_CREATURE)
	end
	return loaded
end

function PlayerData.get(player: Player): Profile?
	local session = sessions[player]
	return session and session.profile
end

function PlayerData.addCreature(player: Player, species: string): string?
	local profile = PlayerData.get(player)
	if not profile then return nil end
	local id = HttpService:GenerateGUID(false)
	table.insert(profile.creatures, { id = id, species = species })
	if #profile.party == 0 then
		table.insert(profile.party, id)
	end
	return id
end

-- คืนมอนที่พาไป และลำดับในรายการ
function PlayerData.companion(player: Player): ({ id: string, species: string }?, number?)
	local profile = PlayerData.get(player)
	if not profile then return nil, nil end
	for index, creature in profile.creatures do
		if creature.id == profile.party[1] then
			return creature, index
		end
	end
	return nil, nil
end

-- เปลี่ยนมอนที่พาไป id มาจากเครื่องผู้เล่น จึงต้องตรวจว่าเป็นของผู้เล่นจริง
function PlayerData.setCompanion(player: Player, id: any): boolean
	local profile = PlayerData.get(player)
	if not profile then return false end
	for _, creature in profile.creatures do
		if creature.id == id then
			profile.party[1] = id
			return true
		end
	end
	return false
end

-- ขายมอน คืนราคาที่ได้ id มาจากเครื่องผู้เล่น ห้ามมีคำสั่งรอคั่นระหว่างลบกับบวกเงิน ไม่งั้นขายซ้ำได้
function PlayerData.sellCreature(player: Player, id: any): number?
	local profile = PlayerData.get(player)
	if not profile or id == profile.party[1] or #profile.creatures <= 1 then return nil end
	for index, creature in profile.creatures do
		if creature.id == id then
			local price = Creatures[creature.species].sellPrice
			table.remove(profile.creatures, index)
			profile.coins += price
			return price
		end
	end
	return nil
end

function PlayerData.release(player: Player)
	save(player, true)
	sessions[player] = nil
end

function PlayerData.start()
	if not PlayerData.store then
		local ok, result = pcall(function()
			return DataStoreService:GetDataStore("PlayerData")
		end)
		if ok then
			PlayerData.store = result
		else
			warn("[PlayerData] ใช้ DataStore ไม่ได้:", result)
		end
	end

	task.spawn(function()
		while true do
			task.wait(AUTOSAVE)
			for player in table.clone(sessions) do
				task.spawn(save, player, false)
			end
		end
	end)

	game:BindToClose(function()
		local remaining = 0
		for player in table.clone(sessions) do
			remaining += 1
			task.spawn(function()
				PlayerData.release(player)
				remaining -= 1
			end)
		end
		while remaining > 0 do task.wait() end
	end)
end

return PlayerData
