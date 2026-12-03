-- TurretController (Script — ServerScriptService)
-- Получает turretVel от клиента через CrewAnimationEvent
-- и крутит башню через HingeConstraint в hull_base

local Players           = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local CrewAnimationEvent = ReplicatedStorage:WaitForChild("CrewAnimationEvent", 10)
if not CrewAnimationEvent then
	warn("[TurretController] CrewAnimationEvent не найден")
	return
end

local MAX_TURRET_SPEED = math.rad(60)  -- максимум 60 градусов/сек

-- Кеш: player → HingeConstraint башни
local playerTurretHinge = {}

local function findTurretHinge(character)
	-- Игрок сидит в сидушке внутри танка
	-- Поднимаемся по иерархии от сидушки до модели танка
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if not humanoid then return nil end

	local seatPart = humanoid.SeatPart
	if not seatPart then return nil end

	-- Ищем модель танка (содержит Turret_Section)
	local current = seatPart
	for _ = 1, 6 do
		if not current then break end
		if current:IsA("Model") and current:FindFirstChild("Turret_Section") then
			-- Нашли танк — ищем hull_base → HingeConstraint
			local turretSection = current:FindFirstChild("Turret_Section")
			local hullBase = turretSection and turretSection:FindFirstChild("hull_base")
			if hullBase then
				return hullBase:FindFirstChildOfClass("HingeConstraint")
			end
			break
		end
		current = current.Parent
	end
	return nil
end

CrewAnimationEvent.OnServerEvent:Connect(function(player, data)
	if type(data) ~= "table" then return end
	if data.resetJoints then
		-- При выходе из сидушки — стопим башню
		local hinge = playerTurretHinge[player]
		if hinge and hinge.Parent then
			hinge.AngularVelocity = 0
		end
		playerTurretHinge[player] = nil
		return
	end

	-- Обрабатываем только если есть turretVel
	if data.turretVel == nil then return end

	-- Кешируем hinge чтобы не искать каждый раз
	local hinge = playerTurretHinge[player]
	if not hinge or not hinge.Parent then
		local char = player.Character
		if not char then return end
		hinge = findTurretHinge(char)
		playerTurretHinge[player] = hinge
	end

	if not hinge or not hinge.Parent then return end

	-- Ограничиваем скорость и применяем
	local vel = math.clamp(data.turretVel, -MAX_TURRET_SPEED, MAX_TURRET_SPEED)
	hinge.AngularVelocity = vel
end)

Players.PlayerRemoving:Connect(function(player)
	playerTurretHinge[player] = nil
end)
