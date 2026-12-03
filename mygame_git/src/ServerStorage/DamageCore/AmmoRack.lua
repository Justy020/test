--[[
	AmmoRack
	Обработка попаданий в боеукладку
]]

local ServerStorage = game:GetService("ServerStorage")
local TankCore = require(ServerStorage:WaitForChild("TankCore"):WaitForChild("Manager"))

local AmmoRack = {}

local AMMO_RACK_DAMAGE = 30

function AmmoRack.processHit(hitPart, shellData)
	local modulesFolder = hitPart.Parent
	local tankModel = modulesFolder and modulesFolder.Parent

	-- Создаём BindableEvent для детонации (если нет)
	if tankModel and not tankModel:FindFirstChild("TriggerAmmoDetonation") then
		local detonateEvent = Instance.new("BindableEvent")
		detonateEvent.Name = "TriggerAmmoDetonation"
		detonateEvent.Parent = tankModel

		detonateEvent.Event:Connect(function(rackPart)
			task.spawn(function()
				TankCore.detonateAmmoRack(rackPart)
			end)
		end)
	end

	-- Наносим урон боеукладке
	local currentHP = hitPart:GetAttribute("HP") or 30
	local newHP = math.clamp(currentHP - AMMO_RACK_DAMAGE, 0, 30)
	hitPart:SetAttribute("HP", newHP)

	if newHP <= 0 then
		task.spawn(function()
			TankCore.detonateAmmoRack(hitPart)
		end)
		return { Action = "DESTROY" }
	end

	return { Action = "THROUGH" }
end

return AmmoRack
