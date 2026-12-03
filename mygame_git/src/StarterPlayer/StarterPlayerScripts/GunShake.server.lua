-- GunShake (LocalScript)
-- Тряска камеры + FOV kick при выстреле.
-- Логика тряски вынесена в ShakeController.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService      = game:GetService("TweenService")

local ShakeController = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("ShakeController"))

local camera       = workspace.CurrentCamera
local gunShakeEvent = ReplicatedStorage:WaitForChild("GunShakeEvent", 10)
if not gunShakeEvent then error("[GunShake] GunShakeEvent не найден!") end

local function applyFOVKick(amount, returnDuration)
	local original = camera.FieldOfView
	camera.FieldOfView = original + amount
	TweenService:Create(camera,
		TweenInfo.new(returnDuration, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ FieldOfView = original }
	):Play()
end

gunShakeEvent.OnClientEvent:Connect(function(intensity, duration)
	ShakeController.shake(intensity, duration, "gun")
	applyFOVKick(5, 0.3)
end)
