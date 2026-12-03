-- CameraSystem.lua
-- LocalScript — StarterPlayerScripts

local Players           = game:GetService("Players")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Прицел через модуль вместо _G
local CrosshairController = require(ReplicatedStorage:WaitForChild("ClientModules"):WaitForChild("CrosshairController"))

local player = Players.LocalPlayer
local camera = workspace.CurrentCamera

player.CameraMinZoomDistance = 0.5

local CFG = {
	sensitivity      = 0.003,
	maxPitch         = math.rad(80),
	headYawLimit     = math.rad(45),
	headYawLimitAlt  = math.rad(80),
	bodyRotSpeed     = 12,
	headRotSpeed     = 20,
	bobIntensity     = 0.06,
	bobSpeed         = 9,
	maxTilt          = math.rad(3),
	tiltSpeed        = 8,
	baseFOV          = 110,
	bodyAlignThreshold = math.rad(10),
}

local state = {
	bodyYaw = 0, headYaw = 0, pitch = 0,
	tBodyYaw = 0, tHeadYaw = 0, tPitch = 0,
	firstPerson = true, headOnlyMode = false, enabled = false,
	bobTime = 0, tilt = 0, tTilt = 0,
	idleTime = 0,
	char = nil, torso = nil, root = nil, head = nil, humanoid = nil, neck = nil,
}

local function lerp(a, b, t) return a + (b - a) * t end
local function lerpAngle(a, b, t)
	local diff = ((b - a + math.pi) % (math.pi * 2)) - math.pi
	return a + diff * t
end

local function setupCharacter(char)
	local torso    = char:WaitForChild("Torso", 5)
	local root     = char:WaitForChild("HumanoidRootPart", 5)
	local head     = char:WaitForChild("Head", 5)
	local humanoid = char:WaitForChild("Humanoid", 5)
	if not torso or not root or not head or not humanoid then return false end

	state.char, state.torso, state.root, state.head, state.humanoid = char, torso, root, head, humanoid

	-- 🔥 СБРАСЫВАЕМ ВСЕ УГЛЫ ПРИ СПАВНЕ
	local _, yaw, _ = root.CFrame:ToEulerAnglesYXZ()
	state.bodyYaw, state.tBodyYaw = yaw, yaw
	state.headYaw, state.tHeadYaw, state.pitch, state.tPitch = 0, 0, 0, 0
	state.idleTime = 0

	local neck = torso:FindFirstChild("Neck")
	if neck and neck:IsA("Motor6D") then
		state.neck = neck
		state.neckC0 = neck.C0
	end
	root.LocalTransparencyModifier = 1
	return true
end

local function updateVisibility()
	if not state.char then return end
	for _, part in ipairs(state.char:GetChildren()) do
		if part:IsA("BasePart") then
			if part.Name == "HumanoidRootPart" then
				part.LocalTransparencyModifier = 1
			elseif part.Name == "Head" then
				part.LocalTransparencyModifier = state.firstPerson and 1 or 0
				for _, child in ipairs(part:GetChildren()) do
					if child:IsA("Decal") then child.LocalTransparencyModifier = state.firstPerson and 1 or 0 end
				end
			else
				part.LocalTransparencyModifier = 0
			end
		end
	end
end

local function applyCameraMode()
	if state.firstPerson then
		camera.CameraType = Enum.CameraType.Scriptable
		state.humanoid.AutoRotate = false
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		CrosshairController.setVisible(true)
	else
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = state.humanoid
		state.humanoid.AutoRotate = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		CrosshairController.setVisible(false)
	end
end

local function onRenderStepped(dt)
	if not state.enabled then return end
	if not state.torso or not state.torso.Parent then return end
	if state.humanoid.Sit then return end

	local torso, root, humanoid = state.torso, state.root, state.humanoid
	local t = math.min(1, dt * 60)

	-- ═══════════════════════════════════════════════════════
	-- ЛОГИКА 3-ГО ЛИЦА (Камера Роблокса)
	-- ═══════════════════════════════════════════════════════
	if not state.firstPerson then
		local camDist = (camera.CFrame.Position - state.head.Position).Magnitude

		if state.mustZoomOutFirst then
			if camDist > 2.5 then state.mustZoomOutFirst = false end
		else
			if camDist < 1.2 then
				state.firstPerson = true
				applyCameraMode()
				updateVisibility()
				return
			end
		end

		if humanoid.MoveDirection.Magnitude > 0.1 then
			state.idleTime = 0
		else
			state.idleTime = state.idleTime + dt
		end

		if state.idleTime > 1.0 then
			local camLook = camera.CFrame.LookVector
			local rootLook = root.CFrame.LookVector
			local camYaw = math.atan2(-camLook.X, -camLook.Z)
			local rootYaw = math.atan2(-rootLook.X, -rootLook.Z)
			local diff = math.atan2(math.sin(camYaw - rootYaw), math.cos(camYaw - rootYaw))

			if math.abs(diff) > math.rad(45) then
				local newYaw = rootYaw + diff * dt * 3
				root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, newYaw, 0)
			end
		end

		local lookDir = camera.CFrame.LookVector
		local torsoCF = torso.CFrame
		local localLook = torsoCF:VectorToObjectSpace(lookDir)

		local targetYaw = math.atan2(-localLook.X, -localLook.Z)
		local targetPitch = math.asin(math.clamp(localLook.Y, -1, 1))

		targetYaw = math.clamp(targetYaw, -math.rad(45), math.rad(45))
		targetPitch = math.clamp(targetPitch, -math.rad(60), math.rad(60))

		state.headYaw = lerp(state.headYaw, targetYaw, 0.2)
		state.pitch = lerp(state.pitch, targetPitch, 0.2)

		if state.neck then
			state.neck.C0 = CFrame.new(0, 1, 0) * CFrame.Angles(-math.pi/2, 0, math.pi)
				* CFrame.Angles(-state.pitch, 0, 0) * CFrame.Angles(0, 0, state.headYaw)
		end

		return
	end

	-- ═══════════════════════════════════════════════════════
	-- ЛОГИКА 1-ГО ЛИЦА (Наш скрипт)
	-- ═══════════════════════════════════════════════════════

	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = false
	camera.CameraType = Enum.CameraType.Scriptable

	if humanoid.MoveDirection.Magnitude > 0.1 and math.abs(state.tHeadYaw) > CFG.bodyAlignThreshold and not state.headOnlyMode then
		local transfer = state.tHeadYaw * 0.25
		state.tBodyYaw = state.tBodyYaw + transfer
		state.tHeadYaw = state.tHeadYaw - transfer
	end

	state.bodyYaw = lerpAngle(state.bodyYaw, state.tBodyYaw, t * CFG.bodyRotSpeed / 60)
	state.headYaw = lerp(state.headYaw, state.tHeadYaw, t * CFG.headRotSpeed / 60)
	state.pitch   = lerp(state.pitch,   state.tPitch,   t * CFG.headRotSpeed / 60)
	state.tilt    = lerp(state.tilt,    state.tTilt,    t * CFG.tiltSpeed / 60)

	local rootPos = root.Position
	root.CFrame = CFrame.new(rootPos) * CFrame.Angles(0, state.bodyYaw, 0)

	if state.neck then
		state.neck.C0 = CFrame.new(0, 1, 0) * CFrame.Angles(-math.pi/2, 0, math.pi)
			* CFrame.Angles(-state.pitch, 0, 0) * CFrame.Angles(0, 0, state.headYaw)
	end

	local bobOffset = Vector3.zero
	if humanoid.MoveDirection.Magnitude > 0.1 then
		state.bobTime = state.bobTime + dt * CFG.bobSpeed
		bobOffset = Vector3.new(math.sin(state.bobTime) * CFG.bobIntensity * 0.4, math.abs(math.sin(state.bobTime)) * CFG.bobIntensity, 0)
	else
		state.bobTime = state.bobTime * 0.9
	end

	local moveDir = humanoid.MoveDirection
	if moveDir.Magnitude > 0.1 then
		local relX = moveDir:Dot(torso.CFrame.RightVector)
		state.tTilt = -relX * CFG.maxTilt
	else
		state.tTilt = 0
	end

	local totalYaw = state.bodyYaw + state.headYaw
	local headPos = state.head.Position
	local fwdX = -math.sin(totalYaw)
	local fwdZ = -math.cos(totalYaw)
	local pitchFactor = math.max(0, state.pitch)
	local fwdShift = 0.2 + pitchFactor * 0.4

	local eyeWorld = Vector3.new(headPos.X + fwdX * fwdShift, headPos.Y + 0.15, headPos.Z + fwdZ * fwdShift) + bobOffset
	local lookDir = Vector3.new(-math.sin(totalYaw) * math.cos(state.pitch), math.sin(state.pitch), -math.cos(totalYaw) * math.cos(state.pitch))

	camera.CFrame = CFrame.lookAt(eyeWorld, eyeWorld + lookDir) * CFrame.Angles(0, 0, state.tilt)
end

UserInputService.InputChanged:Connect(function(input)
	if not state.enabled or state.humanoid.Sit or not state.firstPerson then return end

	if input.UserInputType == Enum.UserInputType.MouseMovement then
		local dx, dy = input.Delta.X * CFG.sensitivity, input.Delta.Y * CFG.sensitivity
		local limit = state.headOnlyMode and CFG.headYawLimitAlt or CFG.headYawLimit

		if state.headOnlyMode then
			state.tHeadYaw = math.clamp(state.tHeadYaw - dx, -limit, limit)
		else
			local newHead = state.tHeadYaw - dx
			if math.abs(newHead) > limit then
				local excess = newHead - math.sign(newHead) * limit
				state.tBodyYaw = state.tBodyYaw + excess
				state.tHeadYaw = math.sign(newHead) * limit
			else
				state.tHeadYaw = newHead
			end
		end
		state.tPitch = math.clamp(state.tPitch - dy, -CFG.maxPitch, CFG.maxPitch)
	end
end)

UserInputService.InputBegan:Connect(function(input, gp)
	if gp or not state.enabled or state.humanoid.Sit then return end

	if input.KeyCode == Enum.KeyCode.M then
		state.firstPerson = not state.firstPerson

		if not state.firstPerson then
			player.CameraMinZoomDistance = 5
			task.delay(0.1, function()
				if state.enabled and not state.firstPerson then
					player.CameraMinZoomDistance = 0.5
				end
			end)
			state.mustZoomOutFirst = true
		end

		applyCameraMode()
		updateVisibility()
	end

	if input.KeyCode == Enum.KeyCode.LeftAlt then state.headOnlyMode = true end
end)

UserInputService.InputEnded:Connect(function(input)
	if not state.enabled or state.humanoid.Sit then return end
	if input.KeyCode == Enum.KeyCode.LeftAlt then
		state.headOnlyMode = false
		if math.abs(state.tHeadYaw) > CFG.headYawLimit then
			local excess = state.tHeadYaw - math.sign(state.tHeadYaw) * CFG.headYawLimit
			state.tBodyYaw = state.tBodyYaw + excess
			state.tHeadYaw = math.sign(state.tHeadYaw) * CFG.headYawLimit
		end
	end
end)

local renderConn = nil

local function enable()
	if not state.char or not state.humanoid then return end
	state.enabled = true
	state.firstPerson = true

	-- 🔥 ЖЕСТКО ВЫПРЯМЛЯЕМ ПЕРСОНАЖА ПРИ ВЫХОДЕ ИЗ СИДУШКИ
	local torso = state.char:FindFirstChild("Torso")
	local hrp = state.char:FindFirstChild("HumanoidRootPart")
	if torso and hrp then
		local rj = hrp:FindFirstChild("RootJoint")
		local neck = torso:FindFirstChild("Neck")
		local lh = torso:FindFirstChild("Left Hip")
		local rh = torso:FindFirstChild("Right Hip")

		if rj then rj.C0 = CFrame.new(0, 0, 0) * CFrame.Angles(-math.pi/2, 0, math.pi) end
		if neck then neck.C0 = CFrame.new(0, 1, 0) * CFrame.Angles(-math.pi/2, 0, math.pi) end
		if lh then lh.C0 = CFrame.new(-1, -1, 0) * CFrame.Angles(0, -math.pi/2, 0) end
		if rh then rh.C0 = CFrame.new(1, -1, 0) * CFrame.Angles(0, math.pi/2, 0) end
	end

	-- Синхронизируем углы камеры с ровным положением
	if state.root then
		local _, currentYaw, _ = state.root.CFrame:ToEulerAnglesYXZ()
		state.bodyYaw = currentYaw
		state.tBodyYaw = currentYaw
		state.headYaw = 0
		state.tHeadYaw = 0
		state.pitch = 0
		state.tPitch = 0
	end

	updateVisibility()
	applyCameraMode()
	if renderConn then renderConn:Disconnect() end
	renderConn = RunService.RenderStepped:Connect(onRenderStepped)
	RunService:UnbindFromRenderStep("PlayerCameraSystem")
	RunService:BindToRenderStep("PlayerCameraSystem", Enum.RenderPriority.Camera.Value, onRenderStepped)
end

-- Найди функцию disable в CameraSystem и замени её целиком:
-- Найди эту функцию (я добавил туда параметр isSeated)
local function disable(isSeated)
	state.enabled = false
	if renderConn then renderConn:Disconnect() renderConn = nil end
	RunService:UnbindFromRenderStep("PlayerCameraSystem")

	if state.neck then state.neck.C0 = state.neckC0 or CFrame.new(0,1,0) * CFrame.Angles(-math.pi/2,0,math.pi) end

	if not isSeated then
		-- Если мы НЕ сидим, возвращаем управление Роблоксу
		camera.CameraType = Enum.CameraType.Custom
		if state.humanoid then 
			camera.CameraSubject = state.humanoid 
			state.humanoid.AutoRotate = true
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = true
		CrosshairController.setVisible(false)
	else
		-- 🔥 Если СИДИМ, мы не трогаем CameraType (crew_animation сделает Scriptable)
		-- И оставляем мышь залоченной, а прицел видимым (для танка)
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
		UserInputService.MouseIconEnabled = false
		CrosshairController.setVisible(true)
	end

	-- Сбрасываем прозрачность
	if state.char then
		for _, part in ipairs(state.char:GetChildren()) do
			if part:IsA("BasePart") then
				part.LocalTransparencyModifier = 0
			end
		end
	end
end

-- 🔥 ВОТ ЗДЕСЬ ОБЪЯВЛЯЕТСЯ ПЕРЕМЕННАЯ char
local function onCharacterAdded(char)
	disable()
	task.wait(0.2)

	if setupCharacter(char) then 
		enable() 

		-- Подключаем событие сидения внутри функции, где char существует
		local humanoid = char:WaitForChild("Humanoid")
		humanoid.Seated:Connect(function(active, seatPart)
			if active then
				disable(true) -- Передаем true
			else
				enable()
			end
		end)

		humanoid.Died:Connect(function()
			disable()
		end)
	end
end

-- Запуск при заходе в игру
if player.Character then 
	onCharacterAdded(player.Character) 
end
player.CharacterAdded:Connect(onCharacterAdded)

_G.CameraEnable, _G.CameraDisable, _G.CameraState = enable, disable, state