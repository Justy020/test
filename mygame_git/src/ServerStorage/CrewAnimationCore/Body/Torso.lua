--[[
	🔄 TORSO - Поворот торса за камерой
	
	Механика:
	- Плавно поворачивает торс по горизонтали за Camera.CFrame.LookVector
	- Ограничивает угол поворота (math.clamp до ±50°)
	- Использует Motor6D.C0 (RootJoint) для вращения
	- Микро-качание (процедурное дыхание) в простое
--]]

local Torso = {}
Torso.__index = Torso

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

function Torso.new(bodyController)
	local self = setmetatable({}, Torso)

	self.body = bodyController
	self.character = bodyController.character
	self.rootJoint = bodyController.rootJoint

	-- Оригинальный C0 для сброса
	self.originalC0 = self.rootJoint and self.rootJoint.C0 or CFrame.new()

	-- Параметры
	self.maxRotationAngle = math.rad(50) -- Максимум 50° влево/вправо
	self.rotationSpeed = 0.15 -- Скорость lerp
	self.breathingAmplitude = 0.02 -- Амплитуда дыхания
	self.breathingSpeed = 1.5 -- Скорость дыхания

	-- Состояние
	self.isActive = false
	self.connection = nil

	return self
end

function Torso:start()
	if self.isActive or not self.rootJoint then return end
	self.isActive = true

	print("🔄 [TORSO] Запуск вращения торса")

	-- Получаем локального игрока (для камеры)
	local player = Players:GetPlayerFromCharacter(self.character)
	if not player then return end

	local camera = workspace.CurrentCamera

	-- Heartbeat цикл для вращения
	self.connection = RunService.Heartbeat:Connect(function(deltaTime)
		if not self.isActive or not self.rootJoint.Parent then return end

		-- Направление взгляда камеры
		local lookVector = camera.CFrame.LookVector

		-- Вычисляем угол поворота относительно оси Y (horizontal)
		local angleY = math.atan2(lookVector.X, lookVector.Z)

		-- Ограничиваем угол
		angleY = math.clamp(angleY, -self.maxRotationAngle, self.maxRotationAngle)

		-- Процедурное дыхание (синусоида)
		local breathingOffset = math.sin(tick() * self.breathingSpeed) * self.breathingAmplitude
		local breathingCFrame = CFrame.new(0, breathingOffset, 0)

		-- Целевой C0 с вращением и дыханием
		local targetC0 = self.originalC0 * CFrame.Angles(0, angleY, 0) * breathingCFrame

		-- Плавный lerp
		self.rootJoint.C0 = self.rootJoint.C0:Lerp(targetC0, self.rotationSpeed)
	end)
end

function Torso:stop()
	if not self.isActive then return end
	self.isActive = false

	print("⏸️ [TORSO] Остановка вращения торса")

	-- Отключаем Heartbeat
	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end

	-- Возвращаем в исходное положение
	if self.rootJoint and self.rootJoint.Parent then
		self.rootJoint.C0 = self.originalC0
	end
end

function Torso:destroy()
	self:stop()
	self.body = nil
	self.character = nil
	self.rootJoint = nil
end

return Torso
