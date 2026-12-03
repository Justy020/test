-- DeathRespawn (LocalScript)
-- Объединяет:
--   • DeathScreenClient.lua  — чёрный экран при смерти
--   • ClearBaseRobloxDeathSound.lua — удаляет стандартный звук смерти Roblox
--   • Respawn.lua — звук при респавне
--
-- ЗВУК СМЕРТИ: 3 варианта на выбор (вставь свои SoundId ниже).
-- Выбери нужный, остальные закомментируй.

local Players      = game:GetService("Players")
local StarterGui   = game:GetService("StarterGui")
local SoundService = game:GetService("SoundService")
local Debris       = game:GetService("Debris")

local player = Players.LocalPlayer

-- ════════════════════════════════════════════════════════
-- 🔊 ЗВУКИ СМЕРТИ (вставь свои rbxassetid)
-- Раскомментируй нужный вариант
-- ════════════════════════════════════════════════════════

local DEATH_SOUNDS = {
	-- Вариант 1: Тяжёлый удар / хрипение
	-- { id = "rbxassetid://XXXXXXXXX", volume = 0.9, pitch = 1.0 },

	-- Вариант 2: Короткий звук
	-- { id = "rbxassetid://XXXXXXXXX", volume = 0.8, pitch = 0.95 },

	-- Вариант 3: Атмосферный / звон
	-- { id = "rbxassetid://XXXXXXXXX", volume = 0.7, pitch = 1.05 },
}

-- Звук респавна (из ReplicatedStorage)
local RESPAWN_SOUND_NAME = "respawn" -- или "Respawn", "RespawnSound"

-- ════════════════════════════════════════════════════════
-- ЧЁМ ЭКРАН СМЕРТИ
-- ════════════════════════════════════════════════════════

local deathGui = Instance.new("ScreenGui")
deathGui.Name          = "DeathBlackout"
deathGui.IgnoreGuiInset = true
deathGui.DisplayOrder  = 999
deathGui.ResetOnSpawn  = false
deathGui.Enabled       = false
deathGui.Parent        = player:WaitForChild("PlayerGui")

local blackFrame = Instance.new("Frame")
blackFrame.Size                   = UDim2.new(1, 0, 1, 0)
blackFrame.BackgroundColor3       = Color3.new(0, 0, 0)
blackFrame.BackgroundTransparency = 0
blackFrame.BorderSizePixel        = 0
blackFrame.Parent                 = deathGui

local function setCoreGuiVisible(visible)
	pcall(function() StarterGui:SetCore("TopbarEnabled", visible) end)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health,     visible)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack,   visible)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, visible)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Chat,       visible)
end

-- ════════════════════════════════════════════════════════
-- ОЧИСТКА СТАНДАРТНОГО ЗВУКА СМЕРТИ ROBLOX
-- ════════════════════════════════════════════════════════

local function clearRobloxDeathSounds(instance)
	if not instance:IsA("Sound") then return end
	local name = instance.Name:lower()
	if name == "died" or name == "death" or name == "ouch" then
		instance:Destroy()
	end
end

local function hookCharacterSounds(character)
	for _, desc in ipairs(character:GetDescendants()) do
		clearRobloxDeathSounds(desc)
	end
	character.DescendantAdded:Connect(clearRobloxDeathSounds)
end

-- ════════════════════════════════════════════════════════
-- ВОСПРОИЗВЕДЕНИЕ СВОЕГО ЗВУКА СМЕРТИ
-- ════════════════════════════════════════════════════════

local function playDeathSound()
	if #DEATH_SOUNDS == 0 then return end

	-- Случайный из трёх вариантов
	local choice = DEATH_SOUNDS[math.random(1, #DEATH_SOUNDS)]

	local sound = Instance.new("Sound")
	sound.SoundId       = choice.id
	sound.Volume        = choice.volume or 0.8
	sound.PlaybackSpeed = choice.pitch  or 1.0
	sound.Parent        = SoundService
	sound:Play()
	Debris:AddItem(sound, 6)
end

-- ════════════════════════════════════════════════════════
-- ЗВУК РЕСПАВНА
-- ════════════════════════════════════════════════════════

local respawnTemplate = nil
for _, name in ipairs({ RESPAWN_SOUND_NAME, "Respawn", "RespawnSound" }) do
	respawnTemplate = game:GetService("ReplicatedStorage"):FindFirstChild(name)
	if respawnTemplate then break end
end

if not respawnTemplate then
	warn("[DeathRespawn] Звук респавна не найден в ReplicatedStorage (ищу: " .. RESPAWN_SOUND_NAME .. ")")
end

local function playRespawnSound()
	if not respawnTemplate then return end
	local sound = respawnTemplate:Clone()
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, sound.TimeLength + 1)
end

-- ════════════════════════════════════════════════════════
-- ОСНОВНАЯ ЛОГИКА
-- ════════════════════════════════════════════════════════

local isFirstSpawn = true

local function onCharacterAdded(character)
	-- Звук и экран появляются только на респавне, не на первом спавне
	if isFirstSpawn then
		isFirstSpawn = false
	else
		-- Убираем чёрный экран + возвращаем UI
		task.wait(0.1)
		deathGui.Enabled = false
		setCoreGuiVisible(true)
		playRespawnSound()
	end

	-- Чистим стандартные звуки Roblox
	hookCharacterSounds(character)

	-- Следим за смертью
	local humanoid = character:WaitForChild("Humanoid")
	humanoid.Died:Connect(function()
		playDeathSound()
		deathGui.Enabled = true
		setCoreGuiVisible(false)
	end)
end

player.CharacterAdded:Connect(onCharacterAdded)
if player.Character then
	onCharacterAdded(player.Character)
end
