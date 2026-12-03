--[[
	FXCore Manager
	Координатор всех визуальных и звуковых эффектов
]]

local FXCoreFolder = script.Parent

local Manager = {}

-- Подключаем подмодули
local ParticleFX = require(FXCoreFolder:WaitForChild("ParticleFX"))
local SoundFX = require(FXCoreFolder:WaitForChild("SoundFX"))
local ContusionEffects = require(FXCoreFolder:WaitForChild("ContusionEffects"))

-- Главная функция: проигрывание эффекта удара
function Manager.playImpactFX(verdict, hitPosition, impactNormal, bulletDirection, victimTank)
	ParticleFX.playImpact(verdict, hitPosition, impactNormal, bulletDirection)
	SoundFX.playImpact(verdict, hitPosition, victimTank)
end

-- Звук рикошета
function Manager.playRicochetSound(ricochetSound, hitPosition)
	SoundFX.playRicochet(ricochetSound, hitPosition)
end

-- Звук пробития внутри танка
function Manager.playPenetrationInside(tankModel, hitPosition)
	SoundFX.playPenetrationInside(tankModel, hitPosition)
end

-- Звуки боеукладки
function Manager.playAmmoBurnWhistle(position)
	return SoundFX.playAmmoBurn(position)
end

function Manager.playAmmoFinalExplosion(position)
	SoundFX.playAmmoExplosion(position)
end

-- Осколки
function Manager.playShrapnelPing(position, tankModel)
	SoundFX.playShrapnelPing(position, tankModel)
end

-- Debug линии
function Manager.drawDebugLine(startPos, endPos, color)
	ParticleFX.drawDebugLine(startPos, endPos, color)
end

-- Контузия игроков
function Manager.applyContusionToPlayer(player, explosionPosition, intensity, duration)
	ContusionEffects.applyToPlayer(player, explosionPosition, intensity, duration)
end

function Manager.applyContusionInRadius(explosionPosition, maxRadius)
	ContusionEffects.applyToAllInRadius(explosionPosition, maxRadius)
end

function Manager.applyContusionFromArmorHit(hitPart, hitPosition)
	-- ИСПРАВЛЕНО: Ищем танк по hitPart (это должна быть БРОНЯ подбитого танка)
	-- hitPart.Parent должен быть Hull_Section или Turret_Section или их подпапка
	local tankModel = nil
	local current = hitPart

	-- Идём вверх по иерархии максимум 5 раз
	for i = 1, 5 do
		if not current then break end

		-- Проверяем это ли главная модель танка (содержит Turret_Section)
		if current:IsA("Model") and current:FindFirstChild("Turret_Section") then
			tankModel = current
			break
		end

		current = current.Parent
	end

	if tankModel then
		-- Играем звук пробития внутри ПОДБИТОГО танка + запускаем контузию
		SoundFX.playPenetrationInside(tankModel, hitPosition)

		-- КОНТУЗИЯ ТЕПЕРЬ ЗАПУСКАЕТСЯ ИЗ playPenetrationInside!
		-- (убрана отдельная отправка контузии для синхронизации со звуком)
	else
		print("⚠️ [CONTUSION] Не удалось найти модель танка для контузии")
	end
end

return Manager
