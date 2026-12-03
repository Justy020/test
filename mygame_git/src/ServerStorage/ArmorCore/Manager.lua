--[[
	ArmorCore Manager
	Координатор всех операций с броней
	
	Ответственность:
	- Обнаружение соседних плит
	- Управление видимостью (оригинал → новый Union)
	- Координация CSG операций
	- Координация эффектов
	- Восстановление сварки
]]

local ServerStorage = game:GetService("ServerStorage")
local ArmorCoreFolder = script.Parent

local Manager = {}

-- Подключаем подмодули
local CSGKnives = require(ArmorCoreFolder:WaitForChild("CSGKnives"))
local ImpactEffects = require(ArmorCoreFolder:WaitForChild("ImpactEffects"))
local PlateDetector = require(ArmorCoreFolder:WaitForChild("PlateDetector"))

-- Подключаем утилиты
local UtilityCore = ServerStorage:WaitForChild("UtilityCore")
local JointRestorer = require(UtilityCore:WaitForChild("JointRestorer"))
local ArmorWelder = require(UtilityCore:WaitForChild("ArmorWelder"))

-- Защита от повторной обработки
local activeCuttingRegistry = {}

-- ЛОКАЛЬНЫЕ ФУНКЦИИ (объявляем ПЕРЕД использованием)

-- Обработка пробития
local function processPenetration(plate, position, bulletDirection, plateData, armorData)
	-- Создаём ножи
	local knives = CSGKnives.createPenetrationKnives(position, bulletDirection, plate)

	-- Выполняем CSG
	local finalUnion = CSGKnives.performCSGSequence(plate, knives, plateData)

	if finalUnion and finalUnion ~= plate then
		-- Запускаем эффекты параллельно
		ImpactEffects.createSmoke(finalUnion, position)
		ImpactEffects.createDebris(position, plateData.Color, plateData.Material)
	end

	return finalUnion
end

-- Обработка вмятины/рикошета
local function processDent(plate, position, bulletDirection, angleDeg, reflectDirection, plateData, armorData)
	local knives = {}

	-- Основной нож
	if reflectDirection then
		-- РИКОШЕТ
		table.insert(knives, CSGKnives.createRicochetKnife(position, reflectDirection))
		-- Шарик на конце
		table.insert(knives, CSGKnives.createRicochetBall(position, reflectDirection))
	else
		-- ВМЯТИНА
		table.insert(knives, CSGKnives.createDentKnife(position, bulletDirection, angleDeg, plateData.Thickness, plate))
		-- Трещины
		local cracks = CSGKnives.createCrackKnives(position, math.random(3, 6))
		for _, crack in ipairs(cracks) do
			table.insert(knives, crack)
		end
	end

	-- Выполняем CSG
	local finalUnion = CSGKnives.performCSGSequence(plate, knives, plateData)

	return finalUnion
end

-- ГЛАВНАЯ ФУНКЦИЯ: обработка повреждения брони
function Manager.processArmorDamage(hitPart, position, bulletDirection, isPenetrated, angleDeg, reflectDirection)
	if not hitPart or not hitPart.Parent then return end
	if hitPart.Name == "Baseplate" or hitPart:IsA("Terrain") then return end

	-- Защита от спама
	if activeCuttingRegistry[hitPart] then return end
	activeCuttingRegistry[hitPart] = true

	-- Сохраняем метаданные оригинала
	local armorData = {
		Thickness = hitPart:GetAttribute("Thickness") or 45,
		ArmorType = hitPart:GetAttribute("ArmorType") or "Steel",
		Color = hitPart.Color,
		Material = hitPart.Material,
		Name = hitPart.Name,
		Parent = hitPart.Parent,
		BasePartName = hitPart:GetAttribute("MyPhysicalBaseName")
	}

	-- Сохраняем снимок сварки
	local jointSnapshot = JointRestorer.captureSnapshot(hitPart, armorData.Parent)

	-- Сохраняем скорость танка
	local chassisRoot = armorData.Parent:FindFirstChild("Chassis_Root") or 
		(armorData.Parent.Parent and armorData.Parent.Parent:FindFirstChild("Chassis_Root"))
	local savedVelocity = {
		Linear = Vector3.new(0, 0, 0),
		Angular = Vector3.new(0, 0, 0)
	}
	if chassisRoot and chassisRoot:IsA("BasePart") then
		savedVelocity.Linear = chassisRoot.AssemblyLinearVelocity
		savedVelocity.Angular = chassisRoot.AssemblyAngularVelocity
	end

	-- Обнаруживаем соседние плиты
	local platesToCut = PlateDetector.findNearbyPlates(hitPart, position)

	-- Запускаем обработку в фоне
	task.spawn(function()
		for _, plate in ipairs(platesToCut) do
			if not plate or not plate.Parent then continue end

			-- Копируем данные плиты
			local plateData = {
				Thickness = plate:GetAttribute("Thickness") or armorData.Thickness,
				ArmorType = plate:GetAttribute("ArmorType") or armorData.ArmorType,
				Color = plate.Color,
				Material = plate.Material,
				Name = plate.Name,
				Parent = plate.Parent
			}

			-- Скрываем оригинал (но сохраняем физику)
			plate.Transparency = 1

			-- Выбираем режим обработки
			local finalUnion

			if isPenetrated then
				-- ПРОБИТИЕ: шар + цилиндр
				finalUnion = processPenetration(plate, position, bulletDirection, plateData, armorData)
			else
				-- ВМЯТИНА/РИКОШЕТ
				finalUnion = processDent(plate, position, bulletDirection, angleDeg, reflectDirection, plateData, armorData)
			end

			-- Финализация
			if finalUnion and finalUnion ~= plate and finalUnion.Parent then
				-- Копируем финальную позицию оригинала
				finalUnion.CFrame = plate.CFrame

				-- Восстанавливаем сварку
				ArmorWelder.weldToParentBase(finalUnion, armorData.BasePartName, plateData.Parent)
				JointRestorer.restoreAllJoints(finalUnion, jointSnapshot, plateData.Parent)

				-- ПОКАЗЫВАЕМ результат
				finalUnion.Transparency = 0
				finalUnion.CanCollide = true

				-- Удаляем оригинал ПОСЛЕ показа
				if plate.Parent then
					plate:Destroy()
				end
			else
				-- Откат при ошибке
				plate.Transparency = 0
				plate.CanCollide = true
			end
		end

		-- Снимаем блокировку
		activeCuttingRegistry[hitPart] = nil

		-- Восстанавливаем скорость танка
		if chassisRoot and chassisRoot:IsA("BasePart") and chassisRoot.Parent then
			chassisRoot.AssemblyLinearVelocity = savedVelocity.Linear
			chassisRoot.AssemblyAngularVelocity = savedVelocity.Angular
		end
	end)
end

return Manager
