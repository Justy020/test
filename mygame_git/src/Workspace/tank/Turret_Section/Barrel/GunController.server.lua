local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local shellTemplate = ServerStorage:WaitForChild("AP_Shell")
local casingTemplate = ServerStorage:WaitForChild("AP_Casing")

-- 🔗 Ссылка на BindableFunction-спавнер снарядов (его создаёт скрипт-ядро)
local spawnShellBF = ServerStorage:WaitForChild("SpawnTankShell", 10)
if not spawnShellBF then
	warn("❌ [GUN_ERROR] BindableFunction 'SpawnTankShell' не найден в ServerStorage за 10 секунд!")
end

local barrel = script.Parent
local clickDetector = barrel:WaitForChild("ClickDetector")
local muzzle = barrel:WaitForChild("Muzzle")
local breech = barrel:WaitForChild("Breech")
local shootSound = barrel:WaitForChild("shoot")

-- Путь к звуку перезарядки: barrel → Turret_Section → Gun_Pivot → TankReloading
local turretSection = barrel.Parent
local gunPivot = turretSection and turretSection:FindFirstChild("Gun_Pivot")
local reloadSound = gunPivot and gunPivot:FindFirstChild("TankReloading")
local shootInsideSound = gunPivot and gunPivot:FindFirstChild("shootInside")
local steamSound = gunPivot and gunPivot:FindFirstChild("steam")

if not reloadSound then
	warn("⚠️ [GUN_CONTROLLER] TankReloading звук не найден в Gun_Pivot")
end

if not shootInsideSound then
	warn("⚠️ [GUN_CONTROLLER] shootInside звук не найден в Gun_Pivot")
end

if not steamSound then
	warn("⚠️ [GUN_CONTROLLER] steam звук не найден в Gun_Pivot")
end

local shellTemplate = ServerStorage:WaitForChild("AP_Shell")
local casingTemplate = ServerStorage:WaitForChild("AP_Casing")

local rng = Random.new()

-- 🔥 СИСТЕМА ВЫБОРА ТИПА СНАРЯДА NASA:
-- AP (Armor Piercing) - обычный бронебойный (65мм)
-- GOD - снаряд бога (1000мм, игнор углов)
-- HE (High Explosive) - фугасный (взрывается снаружи, большой урон по радиусу)
-- HEAT (High Explosive Anti-Tank) - кумулятивный (фокусированный прожиг)

local CURRENT_SHELL_TYPE = "AP" -- по умолчанию AP

-- Характеристики снарядов
local SHELL_STATS = {
	AP = {Penetration = 65, Speed = 850, Description = "Бронебойный"},
	GOD = {Penetration = 1000, Speed = 850, Description = "Снаряд Бога"},
	HE = {Penetration = 20, Speed = 750, Description = "Фугасный"},
	HEAT = {Penetration = 150, Speed = 800, Description = "Кумулятивный"}
}

-- Команда для смены типа снаряда (можешь вызвать через чат или GUI)
game:GetService("Players").PlayerAdded:Connect(function(player)
	player.Chatted:Connect(function(message)
		local command = message:lower()
		if command:sub(1, 6) == "/shell" then
			local shellType = command:sub(8):upper()
			if SHELL_STATS[shellType] then
				CURRENT_SHELL_TYPE = shellType
				print("🔄 [GUN_CHANGE] Тип снаряда изменён на: " .. shellType .. " (" .. SHELL_STATS[shellType].Description .. ")")
			else
				print("❌ [GUN_ERROR] Неизвестный тип! Доступны: AP, GOD, HE, HEAT")
			end
		end
	end)
end) 

local isReloading = false
local RELOAD_TIME = 5 

local function ejectCasing()
	local casingClone = casingTemplate:Clone()
	for _, child in ipairs(casingClone:GetChildren()) do
		if child:IsA("Constraint") or child:IsA("JointInstance") then child:Destroy() end
	end
	casingClone.Massless = true 
	casingClone.CanCollide = false 

	-- Находим танк
	local tankModel = barrel.Parent and barrel.Parent.Parent
	if tankModel and tankModel:IsA("Model") and tankModel:FindFirstChild("Turret_Section") then
		-- Создаём чистый HitSound с правильной SoundGroup
		local oldHitSound = casingClone:FindFirstChild("HitSound")
		local soundId = oldHitSound and oldHitSound.SoundId or ""
		local volume = oldHitSound and oldHitSound.Volume or 0.5
		local rollOff = oldHitSound and oldHitSound.RollOffMaxDistance or 100

		if oldHitSound then oldHitSound:Destroy() end

		local newHitSound = Instance.new("Sound")
		newHitSound.Name = "HitSound"
		newHitSound.SoundId = soundId
		newHitSound.Volume = volume
		newHitSound.RollOffMaxDistance = rollOff
		newHitSound.Parent = casingClone

		-- Назначаем SoundGroup
		local uniqueID = tankModel:GetAttribute("TankSoundID")
		if uniqueID then
			local interiorGroupName = "TankInterior_" .. uniqueID
			local interiorGroup = game:GetService("SoundService"):FindFirstChild(interiorGroupName)
			if interiorGroup then
				newHitSound.SoundGroup = interiorGroup
			end
		end

		casingClone.Parent = tankModel

		-- Обработчик звука при касании
		local hasHitFloor = false
		casingClone.Touched:Connect(function(otherPart)
			if not hasHitFloor and otherPart.CanCollide == true then
				if otherPart.Name == "Breech" or (otherPart.Parent and otherPart.Parent.Name:match("Gun")) then 
					return 
				end

				hasHitFloor = true

				if newHitSound then
					newHitSound.PlaybackSpeed = rng:NextNumber(0.75, 1.25)
					newHitSound:Play()
				end
			end
		end)
	else
		casingClone.Parent = workspace
	end

	casingClone.Anchored = true 
	casingClone.CFrame = breech.WorldCFrame + (breech.WorldCFrame.RightVector * 0.1)
	task.wait(0.5)
	local totalSteps = 25
	local animationDuration = 0.8 
	local stepTime = animationDuration / totalSteps
	local totalDistance = 3 
	local distancePerStep = totalDistance / totalSteps
	local backDirection = -breech.WorldCFrame.RightVector

	for i = 1, totalSteps do
		if not casingClone or not casingClone.Parent then break end
		casingClone.CFrame = casingClone.CFrame + (backDirection * distancePerStep)
		task.wait(stepTime)
	end

	if casingClone and casingClone.Parent then
		local gunForward = breech.WorldCFrame.RightVector 
		local gunForwardHorizontal = Vector3.new(gunForward.X, 0, gunForward.Z).Unit
		local worldUp = Vector3.new(0, 1, 0)
		local realSideVector = gunForwardHorizontal:Cross(worldUp).Unit 
		local backForce = rng:NextInteger(15, 25)
		local sideForce = rng:NextInteger(12, 22) 
		local upForce   = rng:NextInteger(8, 15)
		local finalVelocity = (-gunForwardHorizontal * backForce) + (worldUp * upForce)
		if rng:NextInteger(1, 2) == 1 then finalVelocity = finalVelocity + (realSideVector * sideForce) else finalVelocity = finalVelocity - (realSideVector * sideForce) end
		casingClone.AssemblyAngularVelocity = Vector3.new(0, 0, 0) casingClone.Anchored = false casingClone.CanCollide = true
		casingClone.AssemblyLinearVelocity = finalVelocity
		casingClone.AssemblyAngularVelocity = Vector3.new(rng:NextInteger(5, 12), rng:NextInteger(-5, 5), rng:NextInteger(5, 12))
		Debris:AddItem(casingClone, 5)
	end
end

local function onGunClicked(player)
	if isReloading then
		print("⏳ [GUN_RELOAD] Орудие в процессе перезарядки!")
		return
	end
	isReloading = true

	print("💥 [GUN_FIRE] Залп! Режим снаряда: " .. CURRENT_SHELL_TYPE)

	local spawnPosition = muzzle.WorldPosition
	local fireDirection = breech.WorldCFrame.RightVector

	if shootSound then
		shootSound.PlaybackSpeed = rng:NextNumber(0.9, 1.1)
		shootSound:Play()

		-- Проигрываем shootInside для тех кто внутри танка
		if shootInsideSound then
			shootInsideSound.PlaybackSpeed = rng:NextNumber(0.95, 1.05)
			shootInsideSound:Play()
		end

		-- 🔊 ЭХО ВЫСТРЕЛА
		task.spawn(function()
			-- Raycast к ближайшим стенам для расчёта задержки
			local raycastParams = RaycastParams.new()
			raycastParams.FilterType = Enum.RaycastFilterType.Exclude
			raycastParams.FilterDescendantsInstances = {barrel}

			-- Пускаем лучи в разные стороны
			local directions = {
				fireDirection, -- вперёд
				-fireDirection, -- назад
				fireDirection:Cross(Vector3.new(0, 1, 0)), -- вбок
			}

			local closestDistance = 1000
			for _, dir in ipairs(directions) do
				local result = workspace:Raycast(spawnPosition, dir * 200, raycastParams)
				if result then
					local distance = (result.Position - spawnPosition).Magnitude
					if distance < closestDistance and distance > 15 then -- минимум 15 studs
						closestDistance = distance
					end
				end
			end

			-- Если стены близко - создаём эхо
			if closestDistance < 150 then
				-- Задержка эха = расстояние туда-обратно / скорость звука
				local echoDelay = (closestDistance * 2) / 343 -- реальная скорость звука
				task.wait(echoDelay)

				-- Сильно приглушённое эхо с низким тоном
				local echoSound = shootSound:Clone()
				echoSound.Volume = shootSound.Volume * 0.15 -- ОЧЕНЬ тихо!
				echoSound.PlaybackSpeed = shootSound.PlaybackSpeed * 0.85 -- ниже тон
				echoSound.RollOffMaxDistance = 100 -- короткая дистанция
				echoSound.Parent = barrel
				echoSound:Play()
				Debris:AddItem(echoSound, 3)
			end
		end)
	end

	-- Вынесли переменные сюда, чтобы они были доступны ниже 

	-- Получаем характеристики текущего снаряда
	local shellStats = SHELL_STATS[CURRENT_SHELL_TYPE]
	local penetration = shellStats.Penetration

	-- СТУЧИМСЯ В ЦЕНТР УПРАВЛЕНИЯ ПОЛЁТАМИ!
	-- СТУЧИМСЯ В ЦЕНТР УПРАВЛЕНИЯ ПОЛЁТАМИ!
	if spawnShellBF then
		-- BindableFunction:Invoke может пробросить ошибку из OnInvoke — оборачиваем в pcall
		local ok, err = pcall(function()
			spawnShellBF:Invoke(spawnPosition, fireDirection, penetration, CURRENT_SHELL_TYPE)
		end)
		if ok then
			print("📡 [GUN_LINK] Выстрел [" .. CURRENT_SHELL_TYPE .. "] (" .. penetration .. "мм) отправлен!")
		else
			warn("❌ [GUN_ERROR] Ошибка при вызове SpawnTankShell: " .. tostring(err))
		end
	else
		print("❌ [GUN_ERROR] BindableFunction SpawnTankShell не инициализирован!")
	end

	task.spawn(ejectCasing)

	-- Проигрываем звук перезарядки со случайной тональностью
	if reloadSound then
		reloadSound.PlaybackSpeed = rng:NextNumber(0.95, 1.05)
		reloadSound:Play()
	end

	-- Проигрываем steam через 2 секунды
	if steamSound then
		task.delay(2, function()
			steamSound.PlaybackSpeed = rng:NextNumber(0.98, 1.02)
			steamSound:Play()
		end)
	end

	-- Тряска экипажа внутри танка при выстреле
	local tankModel = barrel.Parent and barrel.Parent.Parent
	if tankModel and tankModel:IsA("Model") and tankModel:FindFirstChild("Turret_Section") then
		local gunShakeEvent = ReplicatedStorage:FindFirstChild("GunShakeEvent")
		if gunShakeEvent then
			local playersShaken = 0

			-- Отправляем тряску всем игрокам внутри танка
			for _, player in ipairs(Players:GetPlayers()) do
				local char = player.Character
				if char then
					local rootPart = char:FindFirstChild("HumanoidRootPart")
					if rootPart then
						local isInside = false

						-- Проверка Hull_Section
						local hullSection = tankModel:FindFirstChild("Hull_Section")
						if hullSection then
							local hullBase = hullSection:FindFirstChild("Hull_Base") or hullSection:FindFirstChildOfClass("BasePart")
							if hullBase then
								local relativePos = hullBase.CFrame:PointToObjectSpace(rootPart.Position)
								local distance = Vector3.new(relativePos.X, 0, relativePos.Z).Magnitude

								if distance < 12 and math.abs(relativePos.Y) < 5 then
									isInside = true
								end
							end
						end

						-- Проверка Turret_Section если не в Hull
						if not isInside then
							local turretSection = tankModel:FindFirstChild("Turret_Section")
							if turretSection then
								local turretBase = turretSection:FindFirstChild("Turret_Base") or turretSection:FindFirstChildOfClass("BasePart")
								if turretBase then
									local relativePos = turretBase.CFrame:PointToObjectSpace(rootPart.Position)
									local distance = Vector3.new(relativePos.X, 0, relativePos.Z).Magnitude

									if distance < 10 and math.abs(relativePos.Y) < 4 then
										isInside = true
									end
								end
							end
						end

						if isInside then
							-- Игрок внутри! Отправляем тряску
							gunShakeEvent:FireClient(player, 0.8, 0.25) -- Усилили: intensity 0.8, duration 0.25s
							playersShaken = playersShaken + 1
							print(string.format("📳 [GUN_SHAKE] Тряска отправлена игроку %s", player.Name))
						end
					end
				end
			end

			if playersShaken == 0 then
				print("⚠️ [GUN_SHAKE] Нет игроков внутри танка для тряски")
			end
		else
			warn("⚠️ [GUN_SHAKE] GunShakeEvent не найден!")
		end
	end

	task.delay(RELOAD_TIME, function()
		isReloading = false
		print("🟢 [GUN_READY] Орудие перезаряжено!")
	end)
end

clickDetector.MouseClick:Connect(onGunClicked)
