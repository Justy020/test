--[[
	SpallMechanics
	Генерация осколков (spall) при пробитии брони
]]

local ServerStorage = game:GetService("ServerStorage")
local FXCore = require(ServerStorage:WaitForChild("FXCore"):WaitForChild("Manager"))

local SpallMechanics = {}
local rng = Random.new()

-- Константы
local SHRAPNEL_COUNT = 35
local MAX_SPREAD_ANGLE = 40
local MIN_RICOCHETS = 3
local MAX_RICOCHETS = 4
local MIN_SEGMENT = 6
local MAX_SEGMENT = 12
local SHRAPNEL_DAMAGE = 5
local AMMO_RACK_NAME = "Ammo_Rack"
local AMMO_RACK_HP_DEFAULT = 30
local BASEPLATE_NAME = "Baseplate"

local rad = math.rad

function SpallMechanics.generateSpallCone(exitPosition, baseDirection, hitPart, shellInstance)
	-- Находим родительскую модель танка
	local tankModel = hitPart.Parent
	if tankModel and not (tankModel:IsA("Model") or tankModel.Name:lower():find("tank")) then
		tankModel = hitPart.Parent.Parent
	end

	-- Поиск правильной модели танка (с Turret_Section)
	local current = hitPart
	while current and current ~= workspace do
		if current:IsA("Model") and current:FindFirstChild("Turret_Section") then
			tankModel = current
			break
		end
		current = current.Parent
	end

	local maxRicochets = rng:NextInteger(MIN_RICOCHETS, MAX_RICOCHETS)

	for i = 1, SHRAPNEL_COUNT do
		task.spawn(function()
			-- Случайное направление в конусе
			local angleX = rad(rng:NextNumber(-MAX_SPREAD_ANGLE, MAX_SPREAD_ANGLE))
			local angleY = rad(rng:NextNumber(-MAX_SPREAD_ANGLE, MAX_SPREAD_ANGLE))
			local shrapnelRotation = CFrame.Angles(angleX, angleY, 0)
			local currentDirection = (CFrame.lookAt(Vector3.new(), baseDirection) * shrapnelRotation).LookVector.Unit

			local currentPos = exitPosition
			local ricochetsDone = 0
			local isOskolokAlive = true
			local isInsideTank = true -- Начинаем внутри танка

			task.wait(rng:NextNumber(0.01, 0.04))

			while ricochetsDone <= maxRicochets and isOskolokAlive do
				local raycastParams = RaycastParams.new()
				raycastParams.FilterType = Enum.RaycastFilterType.Exclude
				raycastParams.FilterDescendantsInstances = {shellInstance, hitPart}

				local segmentDistance = rng:NextNumber(MIN_SEGMENT, MAX_SEGMENT)
				local raycastResult = workspace:Raycast(currentPos, currentDirection * segmentDistance, raycastParams)

				if raycastResult then
					local hitObject = raycastResult.Instance
					local hitPos = raycastResult.Position
					local normal = raycastResult.Normal

					-- Проверяем вышел ли осколок из танка
					local hitObjectTank = hitObject
					local currentCheck = hitObject
					while currentCheck and currentCheck ~= workspace do
						if currentCheck:IsA("Model") and currentCheck:FindFirstChild("Turret_Section") then
							hitObjectTank = currentCheck
							break
						end
						currentCheck = currentCheck.Parent
					end

					-- Если попал в стену СВОЕГО танка - остаёмся внутри
					-- Если попал в другой танк или внешний объект - ВЫШЛИ наружу
					if hitObjectTank ~= tankModel then
						isInsideTank = false
					end

					-- Проверка экипажа
					local humanoid = hitObject.Parent:FindFirstChildOfClass("Humanoid")
					if not humanoid and hitObject.Parent.Parent then
						humanoid = hitObject.Parent.Parent:FindFirstChildOfClass("Humanoid")
					end

					if humanoid then
						local char = humanoid.Parent
						if char:GetAttribute("IsDead") or humanoid.Health <= 0 then
							isOskolokAlive = false
							break
						end

						humanoid.Health = math.max(humanoid.Health - SHRAPNEL_DAMAGE, 0)
						FXCore.drawDebugLine(currentPos, hitPos, Color3.fromRGB(255, 0, 0))
						FXCore.playShrapnelPing(hitPos, isInsideTank and tankModel or nil)
						isOskolokAlive = false
						break
					end

					-- Проверка боеукладки
					if hitObject.Name == AMMO_RACK_NAME then
						local currentHP = hitObject:GetAttribute("HP") or AMMO_RACK_HP_DEFAULT
						local newHP = math.clamp(currentHP - SHRAPNEL_DAMAGE, 0, AMMO_RACK_HP_DEFAULT)
						hitObject:SetAttribute("HP", newHP)

						FXCore.drawDebugLine(currentPos, hitPos, Color3.fromRGB(255, 200, 0))
						FXCore.playShrapnelPing(hitPos, isInsideTank and tankModel or nil)

						if newHP <= 0 then
							-- Детонация через BindableEvent
							local modulesFolder = hitObject.Parent
							local currentTank = modulesFolder and modulesFolder.Parent

							if currentTank then
								local detonateEvent = currentTank:FindFirstChild("TriggerAmmoDetonation")
								if not detonateEvent then
									detonateEvent = Instance.new("BindableEvent")
									detonateEvent.Name = "TriggerAmmoDetonation"
									detonateEvent.Parent = currentTank
								end
								detonateEvent:Fire(hitObject)
							end
						end

						isOskolokAlive = false
						break
					end

					-- Другие модули танка
					local currentHP = hitObject:GetAttribute("HP") or (hitObject.Parent and hitObject.Parent:GetAttribute("HP"))
					if currentHP and hitObject.Name ~= AMMO_RACK_NAME then
						local target = hitObject:GetAttribute("HP") and hitObject or hitObject.Parent
						local newHP = math.clamp(currentHP - SHRAPNEL_DAMAGE, 0, 100)
						target:SetAttribute("HP", newHP)

						FXCore.drawDebugLine(currentPos, hitPos, Color3.fromRGB(255, 130, 0))
						FXCore.playShrapnelPing(hitPos, isInsideTank and tankModel or nil)
						isOskolokAlive = false
						break
					end

					-- Рикошет осколка
					if hitObject.Name ~= BASEPLATE_NAME and ricochetsDone < maxRicochets then
						ricochetsDone = ricochetsDone + 1
						local reflectDirection = currentDirection - 2 * currentDirection:Dot(normal) * normal
						currentDirection = reflectDirection.Unit

						FXCore.drawDebugLine(currentPos, hitPos, Color3.fromRGB(255, 45, 45))
						FXCore.playShrapnelPing(hitPos, isInsideTank and tankModel or nil)

						currentPos = hitPos + (normal * 0.05)
						task.wait(rng:NextNumber(0.02, 0.04))
					else
						FXCore.drawDebugLine(currentPos, hitPos, Color3.fromRGB(130, 130, 130))
						isOskolokAlive = false
					end
				else
					-- Если raycast не попал ни во что - осколок ВЫШЕЛ из танка
					isInsideTank = false

					local nextPos = currentPos + (currentDirection * segmentDistance)
					FXCore.drawDebugLine(currentPos, nextPos, Color3.fromRGB(255, 180, 50))
					currentPos = nextPos
					ricochetsDone = ricochetsDone + 1
					task.wait(0.03)
				end
			end
		end)
	end
end

return SpallMechanics
