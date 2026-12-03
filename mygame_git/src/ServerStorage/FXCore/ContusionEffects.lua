--[[
	ContusionEffects
	Система контузии экипажа при близких взрывах
	
	СЕРВЕРНАЯ ЧАСТЬ: определяет кто должен получить контузию
	КЛИЕНТСКАЯ ЧАСТЬ: применяет визуальные/звуковые эффекты
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ContusionEffects = {}

-- Находим или ожидаем RemoteEvent для контузии (создаётся в InitializeRemotes.lua)
local contusionEvent = ReplicatedStorage:FindFirstChild("ContusionEvent")
if not contusionEvent then
	warn("⚠️ [CONTUSION] ContusionEvent не найден при загрузке, ожидание...")
	contusionEvent = ReplicatedStorage:WaitForChild("ContusionEvent", 10)
	if not contusionEvent then
		error("❌ [CONTUSION] ContusionEvent не найден! Убедитесь что InitializeRemotes.lua работает!")
	end
end

-- Находит всех игроков ВНУТРИ указанного танка
local function getPlayersInsideTank(tankModel)
	local playersInside = {}

	if not tankModel then return playersInside end

	-- Находим Hull_Section и Turret_Section для проверки
	local hullSection = tankModel:FindFirstChild("Hull_Section")
	local turretSection = tankModel:FindFirstChild("Turret_Section")

	if not hullSection and not turretSection then return playersInside end

	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if char then
			local humanoid = char:FindFirstChildOfClass("Humanoid")
			local rootPart = char:FindFirstChild("HumanoidRootPart")

			if humanoid and humanoid.Health > 0 and rootPart then
				local playerPos = rootPart.Position
				local isInside = false

				-- Проверяем расстояние до ЦЕНТРА корпуса/башни
				-- РАСШИРЕННАЯ ПРОВЕРКА: больше радиус для захвата всех внутри

				if hullSection then
					local hullBase = hullSection:FindFirstChild("Hull_Base") or hullSection:FindFirstChildOfClass("BasePart")
					if hullBase then
						local distance = (playerPos - hullBase.Position).Magnitude
						-- УВЕЛИЧЕН радиус: с 8 до 12 стадов
						if distance < 12 then
							isInside = true
						end
					end
				end

				-- Проверяем башню (если не нашли в корпусе)
				if not isInside and turretSection then
					local turretBase = turretSection:FindFirstChild("Turret_Base") or turretSection:FindFirstChildOfClass("BasePart")
					if turretBase then
						local distance = (playerPos - turretBase.Position).Magnitude
						-- УВЕЛИЧЕН радиус: с 6 до 10 стадов
						if distance < 10 then
							isInside = true
						end
					end
				end

				if isInside then
					table.insert(playersInside, player)
					print(string.format("✅ [CONTUSION] Игрок %s находится внутри танка %s", player.Name, tankModel.Name))
				end
			end
		end
	end

	return playersInside
end

-- Находит танк по части
local function findTankFromPart(hitPart)
	local current = hitPart
	while current do
		if current:IsA("Model") and current:FindFirstChild("Turret_Section") then
			return current
		end
		current = current.Parent
	end
	return nil
end

-- ГЛАВНАЯ ФУНКЦИЯ: применяет контузию к игроку
function ContusionEffects.applyToPlayer(player, explosionPosition, intensity, duration)
	if not player or not player.Character then return end

	-- Отправляем контузию на клиент игрока
	contusionEvent:FireClient(player, intensity, duration)

	print(string.format("💥 [CONTUSION] Игрок %s контужен! Интенсивность: %.1f | Длительность: %.1f сек", player.Name, intensity, duration))
end

-- Применяет контузию игрокам ВНУТРИ указанного танка
function ContusionEffects.applyToPlayersInTank(tankModel, hitPosition, maxDistance)
	if not tankModel then return end

	local playersInside = getPlayersInsideTank(tankModel)

	for _, player in ipairs(playersInside) do
		local char = player.Character
		if char then
			local head = char:FindFirstChild("Head")
			if head then
				-- Рассчитываем расстояние и интенсивность
				local distance = (head.Position - hitPosition).Magnitude
				if distance <= maxDistance then
					local intensity = 1 - (distance / maxDistance)
					intensity = math.clamp(intensity, 0.3, 1.0)

					local duration = 3 + (5 * intensity) -- 3-8 секунд

					task.spawn(function()
						ContusionEffects.applyToPlayer(player, hitPosition, intensity, duration)
					end)
				end
			end
		end
	end
end

-- Применяет контузию при попадании в танк (находит танк автоматически)
function ContusionEffects.applyFromArmorHit(hitPart, hitPosition)
	local tankModel = findTankFromPart(hitPart)
	if tankModel then
		-- Радиус 40 стадов от точки попадания
		ContusionEffects.applyToPlayersInTank(tankModel, hitPosition, 40)
	end
end

-- Применяет контузию ко всем игрокам в радиусе (для взрывов БК)
function ContusionEffects.applyToAllInRadius(explosionPosition, maxRadius)
	for _, player in ipairs(Players:GetPlayers()) do
		local char = player.Character
		if char then
			local head = char:FindFirstChild("Head")
			if head then
				local distance = (head.Position - explosionPosition).Magnitude
				if distance <= maxRadius then
					local intensity = 1 - (distance / maxRadius)
					intensity = math.clamp(intensity, 0.3, 1.0)
					local duration = 4 + (6 * intensity)

					task.spawn(function()
						ContusionEffects.applyToPlayer(player, explosionPosition, intensity, duration)
					end)
				end
			end
		end
	end
end

return ContusionEffects
