local RunService = game:GetService("RunService")

local seat = script.Parent 
local tankModel = seat:FindFirstAncestorOfClass("Model")
local chassisRoot = tankModel:WaitForChild("Chassis_Root", 10) or tankModel:FindFirstChild("Chassis_Root", true)

local linearVelocity = chassisRoot:WaitForChild("LinearVelocity")
local angularVelocity = chassisRoot:WaitForChild("AngularVelocity")

local MAX_SPEED = 28        
local ACCELERATION = 12     
local TURN_SPEED = 1.8      

local currentForwardSpeed = 0

RunService.Heartbeat:Connect(function(deltaTime)
	if not seat or not chassisRoot then return end

	local throttleInput = seat.ThrottleFloat 
	local steerInput = -seat.SteerFloat     

	local targetSpeed = throttleInput * MAX_SPEED
	if currentForwardSpeed < targetSpeed then
		currentForwardSpeed = math.min(currentForwardSpeed + (ACCELERATION * deltaTime), targetSpeed)
	elseif currentForwardSpeed > targetSpeed then
		currentForwardSpeed = math.max(currentForwardSpeed - (ACCELERATION * deltaTime), targetSpeed)
	end

	linearVelocity.LineVelocity = -currentForwardSpeed
	angularVelocity.AngularVelocity = Vector3.new(0, steerInput * TURN_SPEED, 0)
end)

print("🚜 [SERVER_CHASSIS] Простой и чистый серверный двигатель «Тигра» на WASD успешно запущен!")
