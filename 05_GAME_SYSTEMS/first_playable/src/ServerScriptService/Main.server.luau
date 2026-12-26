-- เริ่มทุกระบบและเชื่อมเข้าด้วยกัน
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local services = script.Parent.Services
local CaptureService = require(services.CaptureService)
local CombatService = require(services.CombatService)
local CreatureAI = require(services.CreatureAI)
local CreatureService = require(services.CreatureService)
local MountService = require(services.MountService)
local PartyService = require(services.PartyService)
local PlayerData = require(services.PlayerData)
local WeaponService = require(services.WeaponService)
local remotes = ReplicatedStorage.Remotes

local WILD_RESPAWN = 8

local function spawnWild(species: string, home: CFrame)
	local creature = CreatureService.spawn(species, home)
	-- ถูกจับ หมดเวลาน็อค หรือตกแมพ root จะหลุดจากแมพเสมอ จึงเกิดใหม่จากจุดนี้ที่เดียว
	creature.root.AncestryChanged:Once(function()
		CreatureService.remove(creature)
		task.wait(WILD_RESPAWN)
		spawnWild(species, home)
	end)
end

CaptureService.onCaptured = PartyService.sync

local function onPlayer(player: Player)
	player.CharacterAdded:Connect(function(character)
		character:WaitForChild("HumanoidRootPart", 10)
		PartyService.spawnCompanion(player)
	end)
	if not PlayerData.load(player) then return end
	WeaponService.equipSaved(player)
	PartyService.sync(player)
	PartyService.spawnCompanion(player)
end

PlayerData.start()
Players.PlayerAdded:Connect(onPlayer)
for _, player in Players:GetPlayers() do
	task.spawn(onPlayer, player)
end
Players.PlayerRemoving:Connect(function(player)
	local companion = CreatureService.companionOf(player)
	if companion then CreatureService.remove(companion) end
	CaptureService.forget(player)
	MountService.forget(player)
	PartyService.forget(player)
	WeaponService.forget(player)
	PlayerData.release(player)
end)

remotes.UseMove.OnServerEvent:Connect(function(player, slot) CombatService.useSkill(player, slot) end)
remotes.Fight.OnServerEvent:Connect(function(player) CombatService.toggleFight(player) end)
remotes.TryCapture.OnServerEvent:Connect(function(player) CaptureService.try(player) end)
remotes.Party.OnServerEvent:Connect(function(player, id) PartyService.select(player, id) end)
remotes.SellCreature.OnServerEvent:Connect(function(player, ids) PartyService.sell(player, ids) end)
remotes.Mount.OnServerEvent:Connect(function(player, action, value)
	if action == "Toggle" then MountService.toggle(player)
	elseif action == "Mode" then MountService.setMode(player, value)
	elseif action == "Jump" then MountService.jump(player) end
end)
remotes.Shoot.OnServerEvent:Connect(function(player, aim) WeaponService.shoot(player, aim) end)

for _, point in workspace.CreatureSpawns:GetChildren() do
	spawnWild(point:GetAttribute("Species"), point.CFrame)
end
WeaponService.start()
MountService.start()
CreatureAI.start()
