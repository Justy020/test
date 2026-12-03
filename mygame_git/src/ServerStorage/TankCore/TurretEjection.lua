--[[
	TurretEjection
	Выброс башни при детонации боеукладки
]]

local Debris = game:GetService("Debris")

local TurretEjection = {}
local rng = Random.new()

-- Константы
local TURRET_IMPULSE_MIN = 75
local TURRET_IMPULSE_MAX = 95
local TURRET_SIDE_MIN = -15
local TURRET_SIDE_MAX = 15

function TurretEjection.ejectTurret(tankModel, turretSection, mainTurretPart, explosionPosition)
	if not turretSection then return end

	-- 1. Хирургически удаляем HingeConstraint в Turret_Pivot
	local turretPivot = turretSection:FindFirstChild("Turret_Pivot")
	if turretPivot then
		local hinge = turretPivot:FindFirstChild("HingeConstraint")
		if hinge then
			hinge:Destroy()
		end
	end

	-- Подчищаем велды погона башни
	for _, object in ipairs(tankModel:GetDescendants()) do
		if (object:IsA("JointInstance") or object:IsA("Constraint")) and 
			(object.Name:lower():find("turret") or object.Name:lower():find("weld")) then
			if object.Parent and (object.Parent == turretPivot or object.Parent.Parent == turretSection) then
				object:Destroy()
			end
		end
	end

	-- 2. Отрываем башню и запускаем в воздух
	if mainTurretPart and mainTurretPart:IsA("BasePart") then
		-- Удаляем все Seat/VehicleSeat которые могут мешать
		for _, seat in ipairs(turretSection:GetDescendants()) do
			if seat:IsA("Seat") or seat:IsA("VehicleSeat") then
				seat:Destroy()
			end
		end

		-- Размораживаем физику всех деталей внутри башни
		for _, part in ipairs(turretSection:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = false
				part.CanCollide = true
				-- Добавляем небольшой случайный импульс каждой детали
				part.AssemblyLinearVelocity = Vector3.new(
					rng:NextNumber(-10, 10),
					rng:NextNumber(5, 15),
					rng:NextNumber(-10, 10)
				)
			end
		end

		-- Стабильный импульс для основной башни
		local pushUp = Vector3.new(0, rng:NextNumber(TURRET_IMPULSE_MIN, TURRET_IMPULSE_MAX), 0)
		local pushSide = Vector3.new(rng:NextNumber(TURRET_SIDE_MIN, TURRET_SIDE_MAX), 0, rng:NextNumber(TURRET_SIDE_MIN, TURRET_SIDE_MAX))

		mainTurretPart.AssemblyLinearVelocity = pushUp + pushSide
		mainTurretPart.AssemblyAngularVelocity = Vector3.new(
			rng:NextNumber(-5, 5), 
			rng:NextNumber(5, 10), 
			rng:NextNumber(-5, 5)
		)
	end
end

return TurretEjection
