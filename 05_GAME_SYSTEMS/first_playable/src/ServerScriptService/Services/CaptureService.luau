-- ตรวจและสุ่มผลการจับบนเซิร์ฟเวอร์ โอกาสมาจากอุปกรณ์ที่ผู้เล่นใช้
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CaptureDevices = require(ReplicatedStorage.Data.CaptureDevices)
local Rules = require(ReplicatedStorage.Rules)
local CombatService = require(script.Parent.CombatService)
local CreatureService = require(script.Parent.CreatureService)
local PlayerData = require(script.Parent.PlayerData)
local feedback = ReplicatedStorage.Remotes.Feedback

local CaptureService = {}
CaptureService.onCaptured = nil :: ((player: Player) -> ())?
local random = Random.new()
local nextTry: { [Player]: number } = {}

-- roll ใช้เฉพาะชุดทดสอบ
function CaptureService.try(player: Player, roll: number?): boolean
	local now = os.clock()
	if now < (nextTry[player] or 0) then return false end
	local profile = PlayerData.get(player)
	if not profile then
		feedback:FireClient(player, "Message", "Loading your data, one moment")
		return false
	end
	local _, root = CombatService.livingCharacter(player)
	if not root then return false end

	local wild = CreatureService.nearestWild(root.Position, Rules.CAPTURE_RANGE, true)
	if not wild then
		local healthy = CreatureService.nearestWild(root.Position, Rules.CAPTURE_RANGE, false)
		feedback:FireClient(player, "Message", if healthy then "Knock it out before catching it" else "Move closer to a wild creature")
		return false
	end
	nextTry[player] = now + Rules.CAPTURE_COOLDOWN

	local position = wild.root.Position
	if (roll or random:NextNumber()) >= CaptureDevices[profile.device].rate then
		feedback:FireAllClients("CaptureFail", position)
		return false
	end

	-- ไม่มีคำสั่งรอตั้งแต่เลือกตัวจนลบ สองคนจึงจับตัวเดียวกันไม่ได้
	local species = wild.species
	CreatureService.remove(wild)
	PlayerData.addCreature(player, species)
	feedback:FireAllClients("CaptureSuccess", position)
	if CaptureService.onCaptured then
		CaptureService.onCaptured(player)
	end
	feedback:FireClient(player, "Caught", species, #profile.creatures)
	return true
end

function CaptureService.forget(player: Player)
	nextTry[player] = nil
end

return CaptureService
