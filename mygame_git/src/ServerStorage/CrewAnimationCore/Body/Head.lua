--[[
	👁️ HEAD - Поворот головы за камерой
	
	Механика:
	- Поворачивается чуть быстрее и с большим лимитом чем торс (до ±80°)
	- Использует Neck Motor6D.C0
--]]

local Head = {}
Head.__index = Head

local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

function Head.new(bodyController)
	local self = setmetatable({}, Head)

	self.body = bodyController
	self.character = bodyController.character
	self.neck = bodyController.neck

	-- Оригинальный C0
	self.originalC0 = self.neck and self.neck.C0 or CFrame.new()

	-- Параметры
	self.maxRotationAngle = math.rad(80) -- ±80° (больше чем торс)
	self.rotationSpeed = 0.2 -- Чуть быстрее торса

	self.isActive = false
	self.connection = nil

	return self
end

function Head:start()
	if self.isActive or not self.neck then return end
	self.isActive = true

	print("👁️ [HEAD] Запуск вращения головы")

	local player = Players:GetPlayerFromCharacter(self.character)
	if not player then return end

	local camera = workspace.CurrentCamera

	self.connection = RunService.Heartbeat:Connect(function()
		if not self.isActive or not self.neck.Parent then return end

		local lookVector = camera.CFrame.LookVector

		-- Углы для головы (pitch и yaw)
		local angleY = math.atan2(lookVector.X, lookVector.Z)
		local angleX = math.asin(-lookVector.Y) -- Pitch (вверх/вниз)

		-- Ограничения
		angleY = math.clamp(angleY, -self.maxRotationAngle, self.maxRotationAngle)
		angleX = math.clamp(angleX, math.rad(-60), math.rad(60))

		-- Целевой C0
		local targetC0 = self.originalC0 * CFrame.Angles(angleX, angleY, 0)

		-- Lerp
		self.neck.C0 = self.neck.C0:Lerp(targetC0, self.rotationSpeed)
	end)
end

function Head:stop()
	if not self.isActive then return end
	self.isActive = false

	if self.connection then
		self.connection:Disconnect()
		self.connection = nil
	end

	if self.neck and self.neck.Parent then
		self.neck.C0 = self.originalC0
	end
end

function Head:destroy()
	self:stop()
	self.body = nil
	self.character = nil
	self.neck = nil
end

return Head
