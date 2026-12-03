local RunService = game:GetService("RunService")

local seat = script.Parent -- Сиденье наводчика (VehicleSeat)

-- 🚀 ЖЁСТКИЙ ФИКС ПУТИ ДЛЯ МУЛЬТИКРУ-БАШHИ:
-- Находим общую модель танка (Tiger) и ищем приводы глубоко внутри секций по именам!
-- Теперь скрипт никогда не зависнет на старте, в какую бы папку ты ни положил сидушку!
local tankModel = seat:FindFirstAncestorOfClass("Model")

local turretPivot = tankModel:FindFirstChild("Turret_Pivot", true)
local horizontalHinge = turretPivot and (turretPivot:FindFirstChild("TurretMotor") or turretPivot:FindFirstChildOfClass("HingeConstraint"))

local gunPivot = tankModel:FindFirstChild("Gun_Pivot", true)
local verticalHinge = gunPivot and (gunPivot:FindFirstChild("VerticalGunMotor") or gunPivot:FindFirstChildOfClass("HingeConstraint"))

-- ХАРАКТЕРИСТИКИ ТЯЖЁЛОГО ВООРУЖЕНИЯ «ТИГРА» (KwK 36)
local MAX_HORIZONTAL_SPEED = 0.35 -- Башня «Тигра» крутится монументально
local MAX_VERTICAL_SPEED = 0.22   -- Ствол поднимается чинно и плавно

local HORIZ_ACCEL = 0.5
local VERT_ACCEL = 0.4

local currentHorizSpeed = 0
local currentVertSpeed = 0

-- НАСТРОЙКА ИНИЦИАЛИЗАЦИИ И СИЛЫ ДВИГАТЕЛЕЙ
if horizontalHinge then
	horizontalHinge.ActuatorType = Enum.ActuatorType.Motor
	horizontalHinge.AngularVelocity = 0
	print("⚙️ [TURRET_FIXED] Горизонтальный шарнир башни успешно подключён к наводчику.")
else
	warn("⚠️ [TURRET_FIXED] Горизонтальный шарнир башни не найден в модели!")
end

if verticalHinge then
	verticalHinge.ActuatorType = Enum.ActuatorType.Motor
	verticalHinge.AngularVelocity = 0
	print("🔫 [GUN_FIXED] Вертикальный шарнир маски пушки успешно подключён к наводчику.")
else
	warn("⚠️ [GUN_FIXED] Вертикальный шарнир маски пушки не найден в модели!")
end

-- ПОКАДРОВЫЙ ЦИКЛ НАВОДКИ ОРУДИЯ ИЗ КРЕСЛА БАШНИ
RunService.Heartbeat:Connect(function(deltaTime)
	if not seat then return end

	-- Считываем инпут наводчика: A/D - Вращение башни, W/S - Подъем ствола
	local horizInput = seat.SteerFloat    -- Влево-Вправо
	local vertInput = -seat.ThrottleFloat -- Вверх-Вниз (Инвертировано под каноничные кнопки)

	-- 1. Горизонтальное сглаживание массы башни на погоне
	if horizontalHinge then
		local targetHoriz = horizInput * -MAX_HORIZONTAL_SPEED
		if currentHorizSpeed < targetHoriz then
			currentHorizSpeed = math.min(currentHorizSpeed + (HORIZ_ACCEL * deltaTime), targetHoriz)
		elseif currentHorizSpeed > targetHoriz then
			currentHorizSpeed = math.max(currentHorizSpeed - (HORIZ_ACCEL * deltaTime), targetHoriz)
		end
		horizontalHinge.AngularVelocity = currentHorizSpeed
	end

	-- 2. Вертикальное сглаживание массы маски пушки и ствола
	if verticalHinge then
		local targetVert = vertInput * MAX_VERTICAL_SPEED
		if currentVertSpeed < targetVert then
			currentVertSpeed = math.min(currentVertSpeed + (VERT_ACCEL * deltaTime), targetVert)
		elseif currentVertSpeed > targetVert then
			currentVertSpeed = math.max(currentVertSpeed - (VERT_ACCEL * deltaTime), targetVert)
		end
		verticalHinge.AngularVelocity = currentVertSpeed
	end
end)

print("🐅 [TURRET_ENGINE_FIXED] Боевой пост наводчика башни полностью готов к работе!")
