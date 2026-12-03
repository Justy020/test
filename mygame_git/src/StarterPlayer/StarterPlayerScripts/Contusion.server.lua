-- Contusion (LocalScript)
-- Клиентская система контузии.
-- Тряска и sway вынесены в ShakeController (ModuleScript).

local ReplicatedStorage    = game:GetService("ReplicatedStorage")
local TweenService         = game:GetService("TweenService")
local SoundService         = game:GetService("SoundService")
local Players              = game:GetService("Players")
local ContextActionService = game:GetService("ContextActionService")
local Lighting             = game:GetService("Lighting")

local ShakeController = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("ShakeController"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

local BLUR_MAX          = 56
local VIGNETTE_OPACITY  = 0.85
local SHAKE_INTENSITY   = 2.5
local SHAKE_DURATION    = 1.2
local FLASH_DURATION    = 1.0
local SWAY_INTENSITY    = 2.5
local DEFAULT_FOV       = 110

local isContused        = false
local activeShakes      = {}   -- хэндлы для принудительной остановки

local contusionEvent = ReplicatedStorage:WaitForChild("ContusionEvent", 10)
if not contusionEvent then error("[Contusion] ContusionEvent не найден!") end

local tinnitusTemplate  = ReplicatedStorage:FindFirstChild("tinnitus2")
local heartbeatTemplate = ReplicatedStorage:FindFirstChild("Heartbeat")

-- ════════════════════════════════════════════════════════
-- СБРОС ВСЕХ ЭФФЕКТОВ (смерть / новый спавн)
-- ════════════════════════════════════════════════════════

local function cleanupContusion()
	isContused = false

	for _, h in ipairs(activeShakes) do
		if h and h.stop then h:stop() end
	end
	table.clear(activeShakes)

	local gui = player:FindFirstChild("PlayerGui")
	if gui then
		for _, child in ipairs(gui:GetChildren()) do
			if child.Name == "ContusionFlash" or child.Name == "ContusionEffects" then
				child:Destroy()
			elseif child:IsA("Sound") then
				child:Destroy()
			end
		end
	end

	camera.FieldOfView = DEFAULT_FOV

	for _, child in ipairs(Lighting:GetChildren()) do
		if child:IsA("BlurEffect") or child:IsA("ColorCorrectionEffect") then
			child:Destroy()
		end
	end

	pcall(function() ContextActionService:UnbindAction("ContusionBlock") end)

	local worldGroup = SoundService:FindFirstChild("WorldSounds")
	if worldGroup then
		worldGroup.Volume = 1
		local eq = worldGroup:FindFirstChild("WallEffect")
		if eq then eq.HighGain, eq.MidGain, eq.LowGain = 0, 0, 0 end
	end
end

player.CharacterRemoving:Connect(cleanupContusion)
player.CharacterAdded:Connect(cleanupContusion)

-- ════════════════════════════════════════════════════════
-- ВИЗУАЛЬНЫЕ ЭФФЕКТЫ
-- ════════════════════════════════════════════════════════

local function createFlash()
	local gui = player:WaitForChild("PlayerGui")
	local sg  = Instance.new("ScreenGui")
	sg.Name           = "ContusionFlash"
	sg.DisplayOrder   = 999
	sg.IgnoreGuiInset = true
	sg.Parent         = gui

	local f = Instance.new("Frame")
	f.Size             = UDim2.new(1, 0, 1, 0)
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BorderSizePixel  = 0
	f.Parent           = sg

	local tween = TweenService:Create(f,
		TweenInfo.new(FLASH_DURATION, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{ BackgroundTransparency = 1 }
	)
	tween:Play()
	tween.Completed:Connect(function() if sg.Parent then sg:Destroy() end end)
end

local function applyVisualEffects(intensity, duration)
	local gui = player:WaitForChild("PlayerGui")

	local sg = Instance.new("ScreenGui")
	sg.Name           = "ContusionEffects"
	sg.ResetOnSpawn   = false
	sg.DisplayOrder   = 998
	sg.IgnoreGuiInset = true
	sg.Parent         = gui

	createFlash()

	-- Blur
	local blur = Instance.new("BlurEffect")
	blur.Size   = BLUR_MAX * intensity
	blur.Parent = Lighting

	-- Виньетка
	local vign = Instance.new("Frame")
	vign.Size                   = UDim2.new(1, 0, 1, 0)
	vign.BackgroundColor3       = Color3.new(0, 0, 0)
	vign.BackgroundTransparency = 1 - VIGNETTE_OPACITY * intensity
	vign.BorderSizePixel        = 0
	vign.Parent                 = sg
	local vg = Instance.new("UIGradient")
	vg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,    1),
		NumberSequenceKeypoint.new(0.6,  1),
		NumberSequenceKeypoint.new(0.85, 0.5),
		NumberSequenceKeypoint.new(1,    0.1),
	})
	vg.Parent = vign

	-- Кровавая виньетка
	local blood = Instance.new("Frame")
	blood.Size                   = UDim2.new(1, 0, 1, 0)
	blood.BackgroundColor3       = Color3.new(0.4, 0, 0)
	blood.BackgroundTransparency = 0.3
	blood.BorderSizePixel        = 0
	blood.Parent                 = sg
	local bg = Instance.new("UIGradient")
	bg.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0,    1),
		NumberSequenceKeypoint.new(0.5,  1),
		NumberSequenceKeypoint.new(0.85, 0.7),
		NumberSequenceKeypoint.new(1,    0.3),
	})
	bg.Parent = blood

	-- Цветокоррекция
	local cc = Instance.new("ColorCorrectionEffect")
	cc.Saturation = -0.8 * intensity
	cc.Contrast   = 0.2  * intensity
	cc.Parent     = Lighting

	-- FOV
	camera.FieldOfView = math.max(35, 70 - intensity * 35)

	-- Плавное снятие эффектов
	task.delay(duration - 6, function()
		if not isContused then return end
		local info = TweenInfo.new(6, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		TweenService:Create(blur,   info, { Size = 0 }):Play()
		TweenService:Create(vign,   info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(blood,  info, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(cc,     info, { Saturation = 0, Contrast = 0 }):Play()
		TweenService:Create(camera, info, { FieldOfView = DEFAULT_FOV }):Play()
		task.delay(6, function()
			if blur.Parent  then blur:Destroy()  end
			if cc.Parent    then cc:Destroy()    end
			if sg.Parent    then sg:Destroy()    end
		end)
	end)
end

-- ════════════════════════════════════════════════════════
-- ЗВУКОВЫЕ ЭФФЕКТЫ
-- ════════════════════════════════════════════════════════

local function applySoundMuffle(duration)
	local worldGroup = SoundService:FindFirstChild("WorldSounds")
	if not worldGroup then return end

	local origVol = worldGroup.Volume
	local eq      = worldGroup:FindFirstChild("WallEffect")
	local origH   = eq and eq.HighGain or 0
	local origM   = eq and eq.MidGain  or 0
	local origL   = eq and eq.LowGain  or 0

	worldGroup.Volume = 0.5
	if eq then eq.HighGain, eq.MidGain, eq.LowGain = -80, -20, -10 end

	task.delay(duration - 2, function()
		if not isContused then return end
		local info = TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut)
		TweenService:Create(worldGroup, info, { Volume = origVol }):Play()
		if eq then
			TweenService:Create(eq, info, { HighGain = origH, MidGain = origM, LowGain = origL }):Play()
		end
	end)
end

local function playSound(template, volume, looped)
	if not template then return nil end
	local s = template:Clone()
	s.Volume = volume
	s.Looped = looped or false
	s.Parent = player:WaitForChild("PlayerGui")
	s:Play()
	return s
end

-- ════════════════════════════════════════════════════════
-- УПРАВЛЕНИЕ ИГРОКОМ
-- ════════════════════════════════════════════════════════

local function disablePlayerControls(duration)
	local char = player.Character
	local hum  = char and char:FindFirstChildOfClass("Humanoid")
	if not hum then return end

	hum.WalkSpeed = 0
	hum.JumpPower = 0
	hum.JumpHeight = 0

	ContextActionService:BindAction(
		"ContusionBlock",
		function() return Enum.ContextActionResult.Sink end,
		false,
		Enum.UserInputType.MouseButton1, Enum.UserInputType.MouseButton2,
		Enum.KeyCode.E, Enum.KeyCode.F, Enum.KeyCode.R,
		Enum.KeyCode.Q, Enum.KeyCode.Space
	)

	task.delay(duration, function()
		if not isContused then return end
		if hum and hum.Parent then
			hum.WalkSpeed  = 16
			hum.JumpPower  = 50
			hum.JumpHeight = 7.2
		end
		ContextActionService:UnbindAction("ContusionBlock")
	end)
end

-- ════════════════════════════════════════════════════════
-- ОБРАБОТЧИК СОБЫТИЯ
-- ════════════════════════════════════════════════════════

contusionEvent.OnClientEvent:Connect(function(intensity, duration)
	if isContused then return end
	isContused = true

	disablePlayerControls(duration)

	-- Тряска + покачивание через ShakeController
	local h1 = ShakeController.shake(SHAKE_INTENSITY * intensity, SHAKE_DURATION, "contusion")
	local h2 = ShakeController.sway(SWAY_INTENSITY * intensity, duration)
	table.insert(activeShakes, h1)
	table.insert(activeShakes, h2)

	-- Звон
	local tinnitus = playSound(tinnitusTemplate, 0.7, false)
	-- Сердцебиение
	local heartbeat = playSound(heartbeatTemplate, 0.6 * intensity, true)

	-- Плавное затухание звуков
	local function fadeSound(s, delay)
		if not s then return end
		task.delay(delay, function()
			if not isContused or not s.Parent then return end
			local tw = TweenService:Create(s, TweenInfo.new(3, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Volume = 0 })
			tw:Play()
			tw.Completed:Connect(function() if s.Parent then s:Destroy() end end)
		end)
	end
	fadeSound(tinnitus,  duration - 3)
	fadeSound(heartbeat, duration - 3)

	task.spawn(function() applyVisualEffects(intensity, duration) end)
	task.spawn(function() applySoundMuffle(duration) end)

	task.delay(duration, function()
		isContused = false
	end)
end)
