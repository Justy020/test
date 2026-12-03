--[[
	🔭 ПРОДВИНУТАЯ СИСТЕМА ПЕРИСКОПА С ПРОЦЕДУРНОЙ АНИМАЦИЕЙ
	Полный пакет реализма:
	- Vignette + Blur эффекты
	- Crosshair (прицельная сетка)
	- FOV zoom (туннельное зрение)
	- Breathing sway (легкое покачивание от дыхания)
	- Звуки входа/выхода
	- Плавные transitions
	- Царапины на линзах
	- Процедурная IK анимация (тянется к перископу)
--]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local TogglePeriscopeEvent = ReplicatedStorage:WaitForChild("TogglePeriscope")
local Camera = workspace.CurrentCamera
local Player = Players.LocalPlayer
local PlayerGui = Player:WaitForChild("PlayerGui")

local isInPeriscope = false
local currentCameraPart = nil
local cameraConnection = nil
local breathingConnection = nil

-- UI элементы для эффектов
local periscopeGui = nil
local vignetteFrame = nil
local blurEffect = nil
local crosshairFrame = nil
local scratchesImage = nil
local blackFadeFrame = nil

local originalFOV = 70
local periscopeFOV = 55
local zoomedFOV = 40
local isZoomed = false

print("🔭 [PERISCOPE_CLIENT] Продвинутая система перископа инициализирована!")

--═══════════════════════════════════════════════════════════
-- 🎨 СОЗДАНИЕ UI ЭЛЕМЕНТОВ
--═══════════════════════════════════════════════════════════

local function createPeriscopeUI()
	-- Основной ScreenGui
	periscopeGui = Instance.new("ScreenGui")
	periscopeGui.Name = "PeriscopeEffects"
	periscopeGui.DisplayOrder = 100
	periscopeGui.ResetOnSpawn = false
	periscopeGui.IgnoreGuiInset = true
	periscopeGui.Parent = PlayerGui

	-- 🌑 VIGNETTE (темные края)
	vignetteFrame = Instance.new("ImageLabel")
	vignetteFrame.Name = "Vignette"
	vignetteFrame.Size = UDim2.new(1, 0, 1, 0)
	vignetteFrame.Position = UDim2.new(0, 0, 0, 0)
	vignetteFrame.BackgroundTransparency = 1
	vignetteFrame.Image = "rbxasset://textures/ui/VignetteOverlay.png"
	vignetteFrame.ImageColor3 = Color3.new(0, 0, 0)
	vignetteFrame.ImageTransparency = 1
	vignetteFrame.ScaleType = Enum.ScaleType.Slice
	vignetteFrame.SliceCenter = Rect.new(0, 0, 0, 0)
	vignetteFrame.Parent = periscopeGui

	-- 🎯 CROSSHAIR (прицельная сетка)
	crosshairFrame = Instance.new("Frame")
	crosshairFrame.Name = "Crosshair"
	crosshairFrame.Size = UDim2.new(0, 200, 0, 200)
	crosshairFrame.AnchorPoint = Vector2.new(0.5, 0.5)
	crosshairFrame.Position = UDim2.new(0.5, 0, 0.5, 0)
	crosshairFrame.BackgroundTransparency = 1
	crosshairFrame.Visible = false
	crosshairFrame.Parent = periscopeGui

	-- Вертикальная линия
	local vertLine = Instance.new("Frame")
	vertLine.Size = UDim2.new(0, 2, 1, 0)
	vertLine.Position = UDim2.new(0.5, -1, 0, 0)
	vertLine.BackgroundColor3 = Color3.new(1, 1, 1)
	vertLine.BorderSizePixel = 0
	vertLine.BackgroundTransparency = 0.3
	vertLine.Parent = crosshairFrame

	-- Горизонтальная линия
	local horzLine = Instance.new("Frame")
	horzLine.Size = UDim2.new(1, 0, 0, 2)
	horzLine.Position = UDim2.new(0, 0, 0.5, -1)
	horzLine.BackgroundColor3 = Color3.new(1, 1, 1)
	horzLine.BorderSizePixel = 0
	horzLine.BackgroundTransparency = 0.3
	horzLine.Parent = crosshairFrame

	-- Центральная точка
	local centerDot = Instance.new("Frame")
	centerDot.Size = UDim2.new(0, 6, 0, 6)
	centerDot.AnchorPoint = Vector2.new(0.5, 0.5)
	centerDot.Position = UDim2.new(0.5, 0, 0.5, 0)
	centerDot.BackgroundColor3 = Color3.new(1, 1, 1)
	centerDot.BorderSizePixel = 0
	centerDot.BackgroundTransparency = 0.3
	centerDot.Parent = crosshairFrame

	-- Скругление центральной точки
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = centerDot

	-- 🌫️ ЦАРАПИНЫ НА ЛИНЗАХ
	scratchesImage = Instance.new("ImageLabel")
	scratchesImage.Name = "Scratches"
	scratchesImage.Size = UDim2.new(1, 0, 1, 0)
	scratchesImage.BackgroundTransparency = 1
	scratchesImage.Image = "rbxassetid://2974687495" -- Текстура царапин (можно заменить)
	scratchesImage.ImageColor3 = Color3.new(0.3, 0.3, 0.3)
	scratchesImage.ImageTransparency = 0.85
	scratchesImage.Visible = false
	scratchesImage.Parent = periscopeGui

	-- ⚫ BLACK FADE (плавное затемнение при входе/выходе)
	blackFadeFrame = Instance.new("Frame")
	blackFadeFrame.Name = "BlackFade"
	blackFadeFrame.Size = UDim2.new(1, 0, 1, 0)
	blackFadeFrame.BackgroundColor3 = Color3.new(0, 0, 0)
	blackFadeFrame.BackgroundTransparency = 1
	blackFadeFrame.BorderSizePixel = 0
	blackFadeFrame.Visible = false
	blackFadeFrame.Parent = periscopeGui

	-- 🌀 BLUR EFFECT
	blurEffect = Instance.new("BlurEffect")
	blurEffect.Size = 0
	blurEffect.Enabled = false
	blurEffect.Parent = Camera
end

createPeriscopeUI()

--═══════════════════════════════════════════════════════════
-- 🎵 ЗВУКОВЫЕ ЭФФЕКТЫ
--═══════════════════════════════════════════════════════════

local function playPeriscopeSound(soundName)
	local sound = Instance.new("Sound")
	sound.SoundId = soundName == "enter" and "rbxasset://sounds/metal_hit.mp3" or "rbxasset://sounds/clickfast.mp3"
	sound.Volume = 0.3
	sound.Parent = Camera
	sound:Play()
	game:GetService("Debris"):AddItem(sound, 2)
end

--═══════════════════════════════════════════════════════════
-- 💨 BREATHING SWAY (покачивание от дыхания)
--═══════════════════════════════════════════════════════════

local breathingTime = 0
local function updateBreathingSway()
	if not isInPeriscope or not currentCameraPart then return end

	breathingTime = breathingTime + 0.02

	-- Синусоидальное покачивание (медленное, естественное)
	local swayX = math.sin(breathingTime * 1.2) * 0.015
	local swayY = math.cos(breathingTime * 0.8) * 0.01
	local swayZ = math.sin(breathingTime * 0.5) * 0.008

	-- Базовая позиция + дыхание
	local baseCFrame = currentCameraPart.CFrame
	local breathingOffset = CFrame.Angles(swayX, swayY, swayZ)

	Camera.CFrame = baseCFrame * breathingOffset
end

--═══════════════════════════════════════════════════════════
-- 🔭 ВХОД В ПЕРИСКОП
--═══════════════════════════════════════════════════════════

local function enterPeriscope(cameraPart)
	isInPeriscope = true
	currentCameraPart = cameraPart
	breathingTime = 0

	-- Запускаем процедурную IK анимацию
	if _G.ProceduralIK then
		_G.ProceduralIK.startPeriscopeReach(cameraPart)
	end

	-- Звук входа
	playPeriscopeSound("enter")

	-- Fade in
	blackFadeFrame.Visible = true
	blackFadeFrame.BackgroundTransparency = 0
	TweenService:Create(blackFadeFrame, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
	task.delay(0.3, function() blackFadeFrame.Visible = false end)

	-- Включаем визуальные эффекты
	Camera.CameraType = Enum.CameraType.Scriptable

	-- Vignette fade in
	TweenService:Create(vignetteFrame, TweenInfo.new(0.4), {ImageTransparency = 0.3}):Play()

	-- Blur fade in
	blurEffect.Enabled = true
	TweenService:Create(blurEffect, TweenInfo.new(0.4), {Size = 5}):Play()

	-- Crosshair появляется
	crosshairFrame.Visible = true
	crosshairFrame.Size = UDim2.new(0, 0, 0, 0)
	TweenService:Create(crosshairFrame, TweenInfo.new(0.3, Enum.EasingStyle.Back), {
		Size = UDim2.new(0, 200, 0, 200)
	}):Play()

	-- Царапины
	scratchesImage.Visible = true

	-- FOV переход
	local fovTween = TweenService:Create(Camera, TweenInfo.new(0.5, Enum.EasingStyle.Quad), {
		FieldOfView = periscopeFOV
	})
	fovTween:Play()

	-- Breathing sway
	cameraConnection = RunService.Heartbeat:Connect(updateBreathingSway)

	print("🎯 [PERISCOPE] Вход в оптику! FOV:", periscopeFOV)
end

--═══════════════════════════════════════════════════════════
-- 🚪 ВЫХОД ИЗ ПЕРИСКОПА
--═══════════════════════════════════════════════════════════

local function exitPeriscope()
	isInPeriscope = false
	isZoomed = false

	-- Останавливаем процедурную IK
	if _G.ProceduralIK then
		_G.ProceduralIK.stopPeriscopeReach()
	end

	-- Звук выхода
	playPeriscopeSound("exit")

	-- Fade out
	blackFadeFrame.Visible = true
	blackFadeFrame.BackgroundTransparency = 1
	TweenService:Create(blackFadeFrame, TweenInfo.new(0.2), {BackgroundTransparency = 0}):Play()
	task.delay(0.2, function()
		TweenService:Create(blackFadeFrame, TweenInfo.new(0.3), {BackgroundTransparency = 1}):Play()
		task.delay(0.3, function() blackFadeFrame.Visible = false end)
	end)

	-- Отключаем breathing
	if cameraConnection then
		cameraConnection:Disconnect()
		cameraConnection = nil
	end

	-- Скрываем эффекты
	TweenService:Create(vignetteFrame, TweenInfo.new(0.3), {ImageTransparency = 1}):Play()
	TweenService:Create(blurEffect, TweenInfo.new(0.3), {Size = 0}):Play()
	TweenService:Create(crosshairFrame, TweenInfo.new(0.2), {
		Size = UDim2.new(0, 0, 0, 0)
	}):Play()

	task.delay(0.3, function()
		blurEffect.Enabled = false
		crosshairFrame.Visible = false
		scratchesImage.Visible = false
	end)

	-- Возврат FOV
	TweenService:Create(Camera, TweenInfo.new(0.4), {FieldOfView = originalFOV}):Play()

	-- Возврат камеры
	Camera.CameraType = Enum.CameraType.Custom
	currentCameraPart = nil

	print("☕ [PERISCOPE] Выход из перископа")
end

--═══════════════════════════════════════════════════════════
-- 🔍 ZOOM (дополнительное приближение)
--═══════════════════════════════════════════════════════════

local function toggleZoom()
	if not isInPeriscope then return end

	isZoomed = not isZoomed
	local targetFOV = isZoomed and zoomedFOV or periscopeFOV

	TweenService:Create(Camera, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
		FieldOfView = targetFOV
	}):Play()

	-- Увеличиваем blur при зуме
	local targetBlur = isZoomed and 8 or 5
	TweenService:Create(blurEffect, TweenInfo.new(0.3), {Size = targetBlur}):Play()

	print("🔍 [PERISCOPE] Zoom:", isZoomed and "ON" or "OFF", "FOV:", targetFOV)
end

--═══════════════════════════════════════════════════════════
-- 📡 СОБЫТИЯ
--═══════════════════════════════════════════════════════════

-- Сигнал с сервера
TogglePeriscopeEvent.OnClientEvent:Connect(function(cameraPart)
	if isInPeriscope then
		exitPeriscope()
	else
		enterPeriscope(cameraPart)
	end
end)

-- Клавиатурное управление
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end

	-- Q - выход из перископа
	if input.KeyCode == Enum.KeyCode.Q and isInPeriscope then
		exitPeriscope()
	end

	-- Z - zoom
	if input.KeyCode == Enum.KeyCode.Z and isInPeriscope then
		toggleZoom()
	end

	-- RMB - zoom (альтернативная кнопка)
	if input.UserInputType == Enum.UserInputType.MouseButton2 and isInPeriscope then
		toggleZoom()
	end
end)

-- Очистка при уничтожении персонажа
Player.CharacterRemoving:Connect(function()
	if cameraConnection then cameraConnection:Disconnect() end
	if periscopeGui then periscopeGui:Destroy() end
end)
