--[[
	DamageCore Manager
	Координатор обработки ударов снаряда
	
	Маршрутизирует удары по типам:
	- Боеукладка → AmmoRack
	- Экипаж → CrewDamage
	- Броня → ArmorCalculator
]]

local ServerStorage = game:GetService("ServerStorage")
local DamageCoreFolder = script.Parent

local Manager = {}

-- Подключаем подмодули
local AmmoRack = require(DamageCoreFolder:WaitForChild("AmmoRack"))
local CrewDamage = require(DamageCoreFolder:WaitForChild("CrewDamage"))
local ArmorCalculator = require(DamageCoreFolder:WaitForChild("ArmorCalculator"))

-- Кешируем типы для быстрой проверки
local AMMO_RACK_NAME = "Ammo_Rack"

-- Главная функция: обработка удара
function Manager.processImpact(hitPart, hitPosition, normal, shellData)
	-- Приоритет 1: Боеукладка
	if hitPart.Name == AMMO_RACK_NAME then
		return AmmoRack.processHit(hitPart, shellData)
	end

	-- Приоритет 2: Экипаж
	local humanoid = hitPart.Parent:FindFirstChildOfClass("Humanoid")
	if not humanoid and hitPart.Parent.Parent then
		humanoid = hitPart.Parent.Parent:FindFirstChildOfClass("Humanoid")
	end

	if humanoid then
		return CrewDamage.processHit(hitPart, hitPosition, normal, shellData, humanoid)
	end

	-- Приоритет 3: Броня танка
	local thickness = hitPart:GetAttribute("Thickness")
	if thickness then
		return ArmorCalculator.processHit(hitPart, hitPosition, normal, shellData, thickness)
	end

	-- Декорация (игнорируем)
	return { Action = "DESTROY_DECORATION" }
end

return Manager
