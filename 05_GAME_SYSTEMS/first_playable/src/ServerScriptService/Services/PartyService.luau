-- เลือกมอนที่พาไป เรียกออกมา ขาย และส่งรายการให้เครื่องผู้เล่น
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Creatures = require(ReplicatedStorage.Data.Creatures)
local CombatService = require(script.Parent.CombatService)
local CreatureService = require(script.Parent.CreatureService)
local PlayerData = require(script.Parent.PlayerData)
local remotes = ReplicatedStorage.Remotes

local COMPANION_RESPAWN = 6
local SELECT_COOLDOWN = 1

local PartyService = {}
local nextSelect: { [Player]: number } = {}

function PartyService.sync(player: Player)
	local profile = PlayerData.get(player)
	if not profile then return end
	player:SetAttribute("CreatureCount", #profile.creatures)
	player:SetAttribute("CaptureDevice", profile.device)
	player:SetAttribute("Coins", profile.coins)
	remotes.Party:FireClient(player, profile.creatures, profile.party[1])
end

-- มอนชนิดเดียวกันหน้าตาเหมือนกัน เลขนี้ตรงกับในรายการ
local function nameCompanion(creature: CreatureService.Creature, player: Player)
	local _, index = PlayerData.companion(player)
	creature.humanoid.DisplayName = `#{index} {Creatures[creature.species].displayName} ({player.DisplayName})`
end

function PartyService.spawnCompanion(player: Player)
	local saved = PlayerData.companion(player)
	local _, root = CombatService.livingCharacter(player)
	if not saved or not root or CreatureService.companionOf(player) then return end
	local creature = CreatureService.spawn(saved.species, root.CFrame * CFrame.new(4, 1, 4), player)
	nameCompanion(creature, player)
	creature.humanoid.Died:Once(function()
		task.wait(COMPANION_RESPAWN)
		CreatureService.remove(creature)
		if player.Parent then PartyService.spawnCompanion(player) end
	end)
end

function PartyService.select(player: Player, id: any): boolean
	local now = os.clock()
	local profile = PlayerData.get(player)
	if not profile or id == profile.party[1] or now < (nextSelect[player] or 0) then return false end
	local companion = CreatureService.companionOf(player)
	if not companion or not CreatureService.isActive(companion) or not CombatService.livingCharacter(player) then
		remotes.Feedback:FireClient(player, "Message", "Your creature is resting")
		return false
	end
	if CreatureService.isFighting(companion) then
		remotes.Feedback:FireClient(player, "Message", "Can't switch during a fight")
		return false
	end
	if not PlayerData.setCompanion(player, id) then return false end
	nextSelect[player] = now + SELECT_COOLDOWN

	local healthRatio = companion.humanoid.Health / companion.humanoid.MaxHealth
	CreatureService.remove(companion)
	PartyService.spawnCompanion(player)
	local fresh = CreatureService.companionOf(player)
	if fresh then
		fresh.humanoid.Health = fresh.humanoid.MaxHealth * healthRatio -- กันสลับเพื่อเติมเลือดฟรี
	end
	PartyService.sync(player)
	return true
end

-- ids มาจากเครื่องผู้เล่น คืนจำนวนที่ขายได้ ตัวที่ขายไม่ได้ข้ามไป ห้ามมีคำสั่งรอคั่น
function PartyService.sell(player: Player, ids: any): number
	local profile = PlayerData.get(player)
	if not profile or type(ids) ~= "table" then return 0 end
	local sold, total, name = 0, 0, ""
	for index = 1, #profile.creatures do -- วนไม่เกินจำนวนมอน กันรายการยาวผิดปกติ
		local id = ids[index]
		local species
		for _, creature in profile.creatures do
			if creature.id == id then species = creature.species end
		end
		local price = PlayerData.sellCreature(player, id)
		if price then
			sold += 1
			total += price
			name = Creatures[species].displayName
		end
	end
	if sold == 0 then return 0 end
	local companion = CreatureService.companionOf(player)
	if companion then nameCompanion(companion, player) end -- ลำดับในรายการอาจเลื่อน
	PartyService.sync(player)
	local what = if sold == 1 then name else `{sold} creatures`
	remotes.Feedback:FireClient(player, "Message", `Sold {what} for {total} coins`)
	return sold
end

function PartyService.forget(player: Player)
	nextSelect[player] = nil
end

return PartyService
