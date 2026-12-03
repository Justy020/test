local ServerStorage = game:GetService("ServerStorage")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")

local DamageCoreManager = require(ServerStorage:WaitForChild("DamageCore"):WaitForChild("Manager"))

-- BindableFunction для вызова из Gun.lua (и других скриптов)
-- _G не шарится между разными Script'ами в Roblox
local spawnShellBF = Instance.new("BindableFunction")
spawnShellBF.Name   = "SpawnTankShell"
spawnShellBF.Parent = ServerStorage

local INITIAL_SPEED = 850 
local GRAVITY_DROP = 35
local MAX_DISTANCE = 4000
local MIN_Y = -300
local MIN_DISPLACEMENT = 0.001

-- Кешируем константы для оптимизации
local GRAVITY_VECTOR = Vector3.new(0, -GRAVITY_DROP, 0)
local MAX_DELTA = 0.1

spawnShellBF.OnInvoke = function(startPosition, direction, startingPenetration, shellType)
	-- По умолчанию стреляем обычным типом
	shellType = shellType or "AP"
	startingPenetration = (shellType == "GOD") and 1000 or (startingPenetration or 65)

	local bulletDir = direction.Unit

	local shellData = {
		Instance = nil,
		CurrentPosition = startPosition,
		CurrentVelocity = bulletDir * INITIAL_SPEED,
		CurrentPenetration = startingPenetration,
		ShellType = shellType, -- 🪐 Запоминаем ДНК снаряда Бога для других модулей
		ActiveCuttingParts = {} 
	}

	-- Подгружаем нужный визуал со склада
	local templateName = (shellType == "GOD") and "God_Shell" or "AP_Shell"
	local storageShell = ServerStorage:FindFirstChild(templateName)

	if storageShell then
		local shellClone = storageShell:Clone()
		shellClone.Anchored = true shellClone.CanCollide = false shellClone.CanQuery = false shellClone.CanTouch = false
		shellClone.CFrame = CFrame.lookAt(startPosition, startPosition + bulletDir) * CFrame.Angles(0, math.rad(90), 0)
		shellClone.Parent = workspace
		shellData.Instance = shellClone

		-- 🔥 ТЕПЛОВОЙ СЛЕД (Trail)
		local trailAttachment0 = Instance.new("Attachment")
		trailAttachment0.Name = "TrailAttachment0"
		trailAttachment0.Position = Vector3.new(-0.3, 0, 0)
		trailAttachment0.Parent = shellClone

		local trailAttachment1 = Instance.new("Attachment")
		trailAttachment1.Name = "TrailAttachment1"
		trailAttachment1.Position = Vector3.new(0.3, 0, 0)
		trailAttachment1.Parent = shellClone

		local trail = Instance.new("Trail")
		trail.Attachment0 = trailAttachment0
		trail.Attachment1 = trailAttachment1
		trail.Lifetime = 0.5
		trail.MinLength = 0.1
		trail.Color = ColorSequence.new{
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 200)), -- жёлто-белый
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(255, 150, 50)), -- оранжевый
			ColorSequenceKeypoint.new(1, Color3.fromRGB(100, 30, 10))  -- тёмно-красный
		}
		trail.Transparency = NumberSequence.new{
			NumberSequenceKeypoint.new(0, 0.3),
			NumberSequenceKeypoint.new(1, 1)
		}
		trail.WidthScale = NumberSequence.new{
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(1, 0.3)
		}
		trail.Parent = shellClone

		-- 🎵 СВИСТ СНАРЯДА с эффектом Доплера
		local whistleSound = shellClone:FindFirstChild("Whistle")
		if whistleSound and whistleSound:IsA("Sound") then
			whistleSound.Looped = true -- ВАЖНО: зацикливаем звук!
			whistleSound:Play() -- ЗАПУСКАЕМ СРАЗУ!

			-- Pitch зависит от скорости (эффект Доплера)
			task.spawn(function()
				while shellClone.Parent do
					local speed = shellData.CurrentVelocity.Magnitude
					whistleSound.PlaybackSpeed = 0.8 + (speed / INITIAL_SPEED) * 0.4 -- 0.8-1.2
					task.wait(0.05) -- чаще обновляем для плавности
				end
				if whistleSound then whistleSound:Stop() end
			end)
		end
	else
		print("⚠️ [PROJECTILE_WARNING] Шаблон " .. templateName .. " не найден на складе! Летим невидимым лучом.")
	end

	local heartbeatConnection = nil

	heartbeatConnection = RunService.Heartbeat:Connect(function(deltaTime)
		local stepDelta = math.min(deltaTime, MAX_DELTA)

		-- Используем закешированный вектор гравитации
		shellData.CurrentVelocity = shellData.CurrentVelocity + (GRAVITY_VECTOR * stepDelta)

		local displacement = shellData.CurrentVelocity * stepDelta
		local distance = displacement.Magnitude

		if distance <= MIN_DISPLACEMENT then return end

		local currentDir = displacement.Unit

		local raycastParams = RaycastParams.new()
		raycastParams.FilterType = Enum.RaycastFilterType.Exclude
		if shellData.Instance then raycastParams.FilterDescendantsInstances = {shellData.Instance} end

		local raycastResult = workspace:Raycast(shellData.CurrentPosition, displacement, raycastParams)

		if raycastResult then
			local hitPart = raycastResult.Instance
			local hitPos = raycastResult.Position
			local normal = raycastResult.Normal

			local result = DamageCoreManager.processImpact(hitPart, hitPos, normal, shellData)

			if result.Action == "DESTROY" then
				if heartbeatConnection then heartbeatConnection:Disconnect() end
				if shellData.Instance then shellData.Instance:Destroy() end
				print("💥 [PROJECTILE_DESPAWN] Снаряд Бога/AP аннигилирован.")

			elseif result.Action == "PENETRATED" then
				shellData.CurrentPosition = result.ExitPosition
				shellData.CurrentVelocity = result.Direction * result.NewVelocity.Magnitude
				if shellData.Instance then
					shellData.Instance.Position = shellData.CurrentPosition
					shellData.Instance.CFrame = CFrame.lookAt(shellData.CurrentPosition, shellData.CurrentPosition + result.Direction) * CFrame.Angles(0, math.rad(90), 0)
				end

			elseif result.Action == "RICOCHETED" then
				shellData.CurrentPosition = result.SafeExitPos
				shellData.CurrentVelocity = result.ReflectVelocity
				if shellData.Instance then
					shellData.Instance.Position = shellData.CurrentPosition
					shellData.Instance.CFrame = CFrame.lookAt(shellData.CurrentPosition, shellData.CurrentPosition + result.ReflectDirection) * CFrame.Angles(0, math.rad(90), 0)
				end

			elseif result.Action == "PASS_CUTTING" then
				shellData.CurrentPosition = shellData.CurrentPosition + displacement
				if shellData.Instance then
					shellData.Instance.Position = shellData.CurrentPosition
					shellData.Instance.CFrame = CFrame.lookAt(shellData.CurrentPosition, shellData.CurrentPosition + currentDir) * CFrame.Angles(0, math.rad(90), 0)
				end
			else
				shellData.CurrentPosition = shellData.CurrentPosition + displacement
				if shellData.Instance then
					shellData.Instance.Position = shellData.CurrentPosition
					shellData.Instance.CFrame = CFrame.lookAt(shellData.CurrentPosition, shellData.CurrentPosition + currentDir) * CFrame.Angles(0, math.rad(90), 0)
				end
			end
		else
			shellData.CurrentPosition = shellData.CurrentPosition + displacement
			if shellData.Instance then
				shellData.Instance.Position = shellData.CurrentPosition
				shellData.Instance.CFrame = CFrame.lookAt(shellData.CurrentPosition, shellData.CurrentPosition + currentDir) * CFrame.Angles(0, math.rad(90), 0)
			end
		end

		-- Оптимизированная проверка границ (избегаем вычисление Magnitude когда возможно)
		if shellData.CurrentPosition.Y < MIN_Y then
			heartbeatConnection:Disconnect()
			if shellData.Instance then shellData.Instance:Destroy() end
		elseif (shellData.CurrentPosition - startPosition).Magnitude > MAX_DISTANCE then
			heartbeatConnection:Disconnect()
			if shellData.Instance then shellData.Instance:Destroy() end
		end
	end)
end
