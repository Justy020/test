--[[
	SoundFX
	Управление звуковыми эффектами
	+ Система внутренних приглушённых звуков для экипажа
]]

local ServerStorage = game:GetService("ServerStorage")
local Debris = game:GetService("Debris")

local SoundFX = {}
local rng = Random.new()

-- Константы
local RICOCHET_CHANCE = 4
local MIN_SPEED_RICOCHET = 2.4
local MAX_SPEED_RICOCHET = 3.9
local VOLUME_RICOCHET = 0.1 -- СНИЖЕНО с 0.25 до 0.1 (осколки тише!)

-- Кешируем звуки
local storageShell = ServerStorage:WaitForChild("AP_Shell")
local globalRicochetSound = storageShell:WaitForChild("Ricochet")
local globalPenSound = storageShell:FindFirstChild("Metal Crash 4 (SFX)") or storageShell:FindFirstChild("Metal Crash 4")
local globalNonPenSound = storageShell:FindFirstChild("Tank Impact 1 (SFX)") or storageShell:FindFirstChild("Tank Impact 1")
local globalAmmoBurnSound = storageShell:WaitForChild("Ammo_Burn")
local globalAmmoDetonationSound = storageShell:WaitForChild("Ammo_Detonation")

-- ЗВУКИ ПРОБИТИЯ
local pierceSound = ServerStorage:FindFirstChild("tank_hit_pierce-003") -- Внешний звук для наблюдателей
local insideSounds = {
	ServerStorage:FindFirstChild("tank_hit_inside_big-001"),
	ServerStorage:FindFirstChild("tank_hit_inside_big-002"),
	ServerStorage:FindFirstChild("tank_hit_inside_big-003"),
	ServerStorage:FindFirstChild("tank_hit_inside_big-004")
}

local function playSound(soundTemplate, position, volume, minSpeed, maxSpeed, forcedDuration)
	if not soundTemplate then return end

	local attachment = Instance.new("Attachment")
	attachment.Position = position
	attachment.Parent = workspace.Terrain

	local soundClone = soundTemplate:Clone()
	soundClone.Parent = attachment
	soundClone.Volume = volume or 0.7
	soundClone.PlaybackSpeed = rng:NextNumber(minSpeed or 0.9, maxSpeed or 1.1)
	soundClone:Play()

	if forcedDuration then
		task.delay(forcedDuration, function()
			if soundClone and soundClone.Parent then
				local tweenInfo = game:GetService("TweenService"):Create(soundClone, TweenInfo.new(0.05), {Volume = 0})
				tweenInfo:Play()
				Debris:AddItem(attachment, 0.06)
			end
		end)
	else
		Debris:AddItem(attachment, soundClone.TimeLength + 0.5)
	end

	return soundClone, attachment
end

-- Проигрывает звук удара (для внешних наблюдателей)
function SoundFX.playImpact(verdict, hitPosition, victimTank)
	if verdict == "PENETRATION" then
		-- ПРОБИТИЕ: Играем pierce для тех кто СНАРУЖИ (тихо 0.2)
		if pierceSound then
			local sound, attachment = playSound(pierceSound, hitPosition, 0.2, 0.95, 1.05)

			-- Назначаем в Exterior группу жертвы (чтобы глушилось когда внутри танка)
			if sound and victimTank then
				local SoundService = game:GetService("SoundService")
				local uniqueID = victimTank:GetAttribute("TankSoundID")
				if uniqueID then
					local exteriorGroupName = "TankExterior_" .. uniqueID
					local exteriorGroup = SoundService:FindFirstChild(exteriorGroupName)

					if exteriorGroup then
						sound.SoundGroup = exteriorGroup
					end
				end
			end
		end
	elseif verdict == "NON_PENETRATION" then
		playSound(globalNonPenSound, hitPosition, 1.0, 0.85, 1.05)
	end
	-- RICOCHET и PEN_EXIT не имеют звуков
end

-- Проверяет находится ли игрок внутри танка (Region3 или Distance check)
local function isPlayerInsideTank(player, tankModel)
	if not player or not player.Character then return false end

	local rootPart = player.Character:FindFirstChild("HumanoidRootPart")
	if not rootPart then return false end

	local hullSection = tankModel:FindFirstChild("Hull_Section")
	local turretSection = tankModel:FindFirstChild("Turret_Section")

	-- Проверяем расстояние до центра корпуса и башни
	if hullSection then
		local hullBase = hullSection:FindFirstChild("Hull_Base") or hullSection:FindFirstChildOfClass("BasePart")
		if hullBase then
			local distance = (rootPart.Position - hullBase.Position).Magnitude
			if distance < 12 then -- Расширен радиус до 12 стадов
				return true
			end
		end
	end

	if turretSection then
		local turretBase = turretSection:FindFirstChild("Turret_Base") or turretSection:FindFirstChildOfClass("BasePart")
		if turretBase then
			local distance = (rootPart.Position - turretBase.Position).Magnitude
			if distance < 10 then
				return true
			end
		end
	end

	return false
end

-- НОВАЯ ФУНКЦИЯ: Проигрывает звук пробития ВНУТРИ танка (для экипажа)
-- Использует RemoteEvent для клиента + запускает контузию
function SoundFX.playPenetrationInside(tankModel, hitPosition)
	if not tankModel then 
		warn("⚠️ [INSIDE_SOUND] tankModel = nil")
		return 
	end

	-- Выбираем случайный звук из 4-х
	local validSounds = {}
	for i, sound in ipairs(insideSounds) do
		if sound then
			table.insert(validSounds, sound)
			print(string.format("✅ [INSIDE_SOUND] Звук #%d доступен: %s", i, sound.Name))
		else
			warn(string.format("⚠️ [INSIDE_SOUND] Звук #%d = nil", i))
		end
	end

	if #validSounds == 0 then 
		warn("⚠️ [INSIDE_SOUND] Нет доступных звуков tank_hit_inside_big-XXX в ServerStorage!")
		return 
	end

	local randomIndex = rng:NextInteger(1, #validSounds)
	local randomSound = validSounds[randomIndex]

	print(string.format("🎲 [INSIDE_SOUND] Выбран звук %d/%d: %s", randomIndex, #validSounds, randomSound.Name))

	-- Находим центр танка (приоритет Hull_Section)
	local hullSection = tankModel:FindFirstChild("Hull_Section")
	local turretSection = tankModel:FindFirstChild("Turret_Section")

	local targetSection = hullSection or turretSection
	if not targetSection then 
		warn("⚠️ [INSIDE_SOUND] Нет Hull_Section/Turret_Section в танке:", tankModel.Name)
		return 
	end

	local anyPart = targetSection:FindFirstChildOfClass("BasePart") or targetSection:FindFirstChildWhichIsA("BasePart", true)
	if not anyPart then 
		warn("⚠️ [INSIDE_SOUND] Нет BasePart внутри секции")
		return 
	end

	local interiorPos = anyPart.Position

	-- Находим RemoteEvent для клиентских звуков (создан в InitializeRemotes.lua)
	local ReplicatedStorage = game:GetService("ReplicatedStorage")
	local interiorSoundEvent = ReplicatedStorage:FindFirstChild("InteriorSoundEvent")
	if not interiorSoundEvent then
		warn("⚠️ [INSIDE_SOUND] InteriorSoundEvent не найден! Убедитесь что InitializeRemotes.lua запущен.")
		return
	end

	-- Находим ContusionEvent (создан в InitializeRemotes.lua)
	local contusionEvent = ReplicatedStorage:FindFirstChild("ContusionEvent")
	if not contusionEvent then
		warn("⚠️ [INSIDE_SOUND] ContusionEvent не найден!")
	end

	-- Отправляем звук + контузию ТОЛЬКО игрокам ВНУТРИ танка
	local Players = game:GetService("Players")
	local playersAffected = 0

	for _, player in ipairs(Players:GetPlayers()) do
		if isPlayerInsideTank(player, tankModel) then
			playersAffected = playersAffected + 1

			-- 1. ЗВУК (сразу)
			interiorSoundEvent:FireClient(player, randomSound.Name, interiorPos)

			-- 2. КОНТУЗИЯ (через 0.05 сек для синхронизации)
			task.delay(0.05, function()
				if contusionEvent then
					-- Рассчитываем интенсивность от расстояния
					local char = player.Character
					if char then
						local head = char:FindFirstChild("Head")
						if head and hitPosition then
							local distance = (head.Position - hitPosition).Magnitude
							local maxDistance = 40
							local intensity = math.clamp(1 - (distance / maxDistance), 0.3, 1.0)
							local duration = 3 + (5 * intensity)

							print(string.format("📤 [INSIDE_SOUND] Отправка ContusionEvent игроку %s (intensity: %.2f, duration: %.1f)", 
								player.Name, intensity, duration))

							contusionEvent:FireClient(player, intensity, duration)

							print(string.format("💥 [INSIDE_SOUND] Контузия отправлена игроку %s (intensity: %.2f, duration: %.1fs)", 
								player.Name, intensity, duration))
						else
							warn("⚠️ [INSIDE_SOUND] Нет head или hitPosition для расчёта контузии")
						end
					else
						warn("⚠️ [INSIDE_SOUND] Нет Character для игрока", player.Name)
					end
				else
					warn("⚠️ [INSIDE_SOUND] ContusionEvent = nil!")
				end
			end)

			print(string.format("🔊 [INSIDE_SOUND] Отправлен звук '%s' + контузия игроку %s (внутри танка '%s')", 
				randomSound.Name, player.Name, tankModel.Name))
		end
	end

	if playersAffected == 0 then
		print("⚠️ [INSIDE_SOUND] Нет игроков внутри танка", tankModel.Name)
	else
		print(string.format("✅ [INSIDE_SOUND] Затронуто игроков: %d", playersAffected))
	end
end

-- Звук рикошета
function SoundFX.playRicochet(ricochetSound, hitPosition)
	local soundToPlay = ricochetSound or globalRicochetSound
	if soundToPlay then
		-- Увеличиваем громкость для рикошета (было 0.8, стало 1.2)
		playSound(soundToPlay, hitPosition, 1.2, 0.85, 1.1)
	end
end

-- Звук горения боеукладки
function SoundFX.playAmmoBurn(position)
	if not globalAmmoBurnSound then return end
	return playSound(globalAmmoBurnSound, position, 1.0, 0.95, 1.05)
end

-- Звук взрыва боеукладки
function SoundFX.playAmmoExplosion(position)
	if not globalAmmoDetonationSound then return end
	playSound(globalAmmoDetonationSound, position, 1.0, 0.85, 1.0)
end

-- Звук пинга осколков
function SoundFX.playShrapnelPing(position, tankModel)
	if not globalRicochetSound then return end
	if rng:NextInteger(1, RICOCHET_CHANCE) ~= 1 then return end

	local sound, attachment = playSound(globalRicochetSound, position, VOLUME_RICOCHET, MIN_SPEED_RICOCHET, MAX_SPEED_RICOCHET)

	-- Назначаем в Interior группу танка (звук осколков внутри)
	if sound and tankModel then
		local SoundService = game:GetService("SoundService")
		local uniqueID = tankModel:GetAttribute("TankSoundID")
		if uniqueID then
			local interiorGroupName = "TankInterior_" .. uniqueID
			local interiorGroup = SoundService:FindFirstChild(interiorGroupName)

			if interiorGroup then
				sound.SoundGroup = interiorGroup
			end
		end
	end
end

return SoundFX
