--[[
	TankCore Manager
	Координатор модулей танка (башня, боеукладка)
]]

local TankCoreFolder = script.Parent

local Manager = {}

-- Подключаем подмодули
local TurretEjection = require(TankCoreFolder:WaitForChild("TurretEjection"))
local AmmoDetonation = require(TankCoreFolder:WaitForChild("AmmoDetonation"))

-- Детонация боеукладки
function Manager.detonateAmmoRack(ammoRackPart)
	AmmoDetonation.detonate(ammoRackPart)
end

return Manager
