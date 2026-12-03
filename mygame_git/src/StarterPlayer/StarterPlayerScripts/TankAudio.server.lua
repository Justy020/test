-- TankAudio (LocalScript)
-- Управление Interior/Exterior EQ танков + внутренние звуки пробития.
-- isInsideTank() вынесен в TankDetector (ModuleScript).

local Players           = game:GetService("Players")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local TankDetector = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("TankDetector"))

local player     = Players.LocalPlayer
local currentTank = nil

-- ════════════════════════════════════════════════════════
-- ГЛОБАЛЬНАЯ ГРУППА МИРОВЫХ ЗВУКОВ
-- ════════════════════════════════════════════════════════

local worldSoundsGroup = Instance.new("SoundGroup")
worldSoundsGroup.Name   = "WorldSounds"
worldSoundsGroup.Volume = 1.0
worldSoundsGroup.Parent = SoundService

local worldEQ = Instance.new("EqualizerSoundEffect")
worldEQ.Name   = "WallEffect"
worldEQ.Parent = worldSoundsGroup

local function isSoundInAnyTank(sound)
	local cur = sound.Parent
	while cur and cur ~= workspace do
		if cur:IsA("Model") and cur:FindFirstChild("Turret_Section") then return true end
		cur = cur.Parent
	end
	return false
end

local function isUISound(sound)
	return sound:FindFirstAncestorOfClass("PlayerGui") ~= nil
		or sound:FindFirstAncestorOfClass("ScreenGui") ~= nil
end

local function assignWorldSound(sound)
	if sound.SoundGroup then
		local n = sound.SoundGroup.Name
		if n:find("TankInterior") or n:find("TankExterior") then return end
	end
	if isSoundInAnyTank(sound) then return end
	if isUISound(sound) then return end
	sound.SoundGroup = worldSoundsGroup
end

-- Назначить все существующие звуки в мировую группу
for _, desc in ipairs(workspace:GetDescendants()) do
	if desc:IsA("Sound") then assignWorldSound(desc) end
end

-- Слушаем новые
workspace.DescendantAdded:Connect(function(desc)
	if not desc:IsA("Sound") then return end
	task.wait(0.1) -- даём TankSoundGroups назначить свои группы первым
	assignWorldSound(desc)
end)

-- ════════════════════════════════════════════════════════
-- УПРАВЛЕНИЕ EQ
-- ════════════════════════════════════════════════════════

local function setEQ(group, h, m, l)
	if not group then return end
	local eq = group:FindFirstChild("WallEffect")
	if eq then eq.HighGain, eq.MidGain, eq.LowGain = h, m, l end
end

local function updateSoundGroups()
	local inside, playerTank = TankDetector.checkLocalPlayer()

	if playerTank == currentTank then return end
	currentTank = playerTank

	-- Мировые звуки
	if playerTank then
		setEQ(worldSoundsGroup, -80, -40, -10)
	else
		setEQ(worldSoundsGroup, 0, 0, 0)
	end

	-- EQ всех танков
	for _, model in ipairs(workspace:GetChildren()) do
		if not (model:IsA("Model") and model:FindFirstChild("Turret_Section")) then continue end

		local uid = model:GetAttribute("TankSoundID")
		if not uid then
			warn(("[TankAudio] Танк '%s' не имеет TankSoundID"):format(model.Name))
			continue
		end

		local intGroup = SoundService:FindFirstChild("TankInterior_" .. uid)
		local extGroup = SoundService:FindFirstChild("TankExterior_" .. uid)

		if not intGroup or not extGroup then
			warn(("[TankAudio] SoundGroups не найдены для '%s'"):format(model.Name))
			continue
		end

		if playerTank then
			if model == playerTank then
				-- Свой танк изнутри: interior нормально, exterior приглушён
				setEQ(intGroup, 0, 0, 0)
				setEQ(extGroup, -80, -40, -10)
			else
				-- Чужой танк: всё приглушено
				setEQ(intGroup, -80, -40, -10)
				setEQ(extGroup, -80, -40, -10)
			end
		else
			-- Снаружи: interior приглушён, exterior нормально
			setEQ(intGroup, -80, -40, -10)
			setEQ(extGroup, 0, 0, 0)
		end
	end
end

-- ════════════════════════════════════════════════════════
-- ВНУТРЕННИЕ ЗВУКИ ПРОБИТИЯ
-- ════════════════════════════════════════════════════════

local interiorSoundEvent = ReplicatedStorage:WaitForChild("InteriorSoundEvent", 10)
if not interiorSoundEvent then
	warn("[TankAudio] InteriorSoundEvent не найден!")
	return
end

-- Кеш звуков из ReplicatedStorage
local insideSounds = {}
for i = 1, 4 do
	local name  = "tank_hit_inside_big-00" .. i
	local sound = ReplicatedStorage:FindFirstChild(name)
	if sound then insideSounds[name] = sound end
end

interiorSoundEvent.OnClientEvent:Connect(function(soundName)
	local template = insideSounds[soundName]
	if not template then return end

	local s = template:Clone()
	s.Volume        = 2.0
	s.PlaybackSpeed = 0.95 + math.random() * 0.2
	s.SoundGroup    = nil
	s.Parent        = player:WaitForChild("PlayerGui")
	s:Play()
	game:GetService("Debris"):AddItem(s, s.TimeLength + 0.5)
end)

-- ════════════════════════════════════════════════════════
-- ОСНОВНОЙ ЦИКЛ (опрос каждые 0.3 сек)
-- ════════════════════════════════════════════════════════

task.wait(1) -- ждём инициализацию сервера
updateSoundGroups()

while true do
	task.wait(0.3)
	updateSoundGroups()
end
