--[[
	🎯 CREW ANIMATION SYSTEM v12.0 (БАШНЯ + РУКИ)
	+ Тело вращается вместе с башней (камера остаётся на месте)
	+ Руки тянутся к мышке: ПКМ — правая, ЛКМ — левая
--]]

local CONFIG = {
	CAM_SENS            = 0.003,
	TARGET_FOV          = 110,
	CAM_OFFSET          = Vector3.new(0, 0.15, -0.1),

	TORSO_MASS          = 6.0,
	TORSO_STIFFNESS     = 10.1,
	TORSO_DAMPING       = 4.5,
	HEAD_MASS           = 0.5,
	HEAD_STIFFNESS      = 15.0,
	HEAD_DAMPING        = 4.3,

	LEG_MODE            = 3,
	TORSO_HEIGHT_OFFSET = -0.55,
	LEG_CIRC_FORWARD    = -1.75,

	SEAT_RADIUS         = 0.7,
	SEAT_CIRC_ENABLED   = true,

	HEAD_YAW_LIMIT      = math.rad(100),
	HEAD_PITCH_UP       = math.rad(40),
	HEAD_PITCH_DOWN     = math.rad(45),
	IDLE_TIME_TRIGGER   = 1.0,
	IDLE_ALIGN_SPEED    = 0.03,
	SEND_RATE           = 0.05,

	-- 🔧 Руки
	ARM_STIFFNESS       = 12.0,
	ARM_DAMPING         = 3.5,
	ARM_MASS            = 1.2,
	ARM_REACH_DISTANCE  = 3.0  -- дистанция точки для наведения
}

--------------------------------------------------------------------------------

local Character         = script.Parent
local Humanoid          = Character:WaitForChild("Humanoid")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")
local Players           = game:GetService("Players")

local Player            = Players.LocalPlayer
local Camera            = workspace.CurrentCamera
local HumanoidRootPart = Character:WaitForChild("HumanoidRootPart")
local Torso            = Character:WaitForChild("Torso")
local Head             = Character:WaitForChild("Head")
local RootJoint        = HumanoidRootPart:WaitForChild("RootJoint")
local Neck              = Torso:WaitForChild("Neck")

local LeftArm           = Character:WaitForChild("Left Arm")
local RightArm          = Character:WaitForChild("Right Arm")
local LeftLeg           = Character:WaitForChild("Left Leg")
local RightLeg          = Character:WaitForChild("Right Leg")
local LeftHip           = Torso:WaitForChild("Left Hip")
local RightHip          = Torso:WaitForChild("Right Hip")
local LeftShoulder      = Torso:WaitForChild("Left Shoulder")
local RightShoulder     = Torso:WaitForChild("Right Shoulder")

local originalRootJointC0, originalNeckC0 = nil, nil
local originalLeftHipC0, originalRightHipC0 = nil, nil
local originalLeftShoulderC0, originalRightShoulderC0 = nil, nil

local isSeated, animConnection, lastSendTime, activeSeatPart = false, nil, 0, nil
local seatCenterOffset = Vector3.new(0, 0, 0)
local seatRadius = 0.6
local mouseYaw, mousePitch, lastMouseMoveTime = 0, 0, 0
local torsoYaw, torsoYawVelocity, torsoPitch, torsoPitchVelocity = 0, 0, 0, 0
local headYaw, headYawVelocity, headPitch, headPitchVelocity = 0, 0, 0, 0
local currentShiftX, currentShiftZ = 0, 0
local smoothedLegFlex = 0

-- 🔧 Башня: отслеживаем предыдущий YAW сидушки
local lastSeatYaw = nil  -- nil = не инициализирован

-- 🔧 Руки
local rightArmActive = false  -- ПКМ зажат
local leftArmActive  = false  -- ЛКМ зажат

-- Настройки для каждой руки независимо
local ARM_CFG = {
	R = {
		targetMode = 1,
		dist       = 4.0,
		fwdSrc  = 1,  fwdSign  = -1,
		upSrc   = 1,  upSign   =  1,
		sideSrc = 2,  sideSign = -1,
		offsetFwd  = 0.65,
		offsetUp   = 0.10,
		offsetSide = 0.30,
		-- Вытягивание (Q/E): базовая дистанция = 0, регулируется колёсиком
		reachDist  = 0.0,
	},
	L = {
		targetMode = 1,
		dist       = 4.0,
		fwdSrc  = 1,  fwdSign  =  1,
		upSrc   = 1,  upSign   =  1,
		sideSrc = 2,  sideSign =  1,
		offsetFwd  = 0.55,
		offsetUp   = 0.05,
		offsetSide = 0.35,
		reachDist  = 0.0,
	},
}

-- Q/E — вытягивание рук вперёд + хват
local rightReachActive = false  -- E зажато
local leftReachActive  = false  -- Q зажато
local rightGrabPart    = nil    -- схваченный объект правой
local leftGrabPart     = nil    -- схваченный объект левой
local rightReachT      = 0      -- 0..1 интерполяция вытягивания
local leftReachT       = 0
-- Дистанция вытягивания настраивается колёсиком пока зажата клавиша
-- Диапазон: -1.0 (рука назад) до +0.5 (рука вперёд), шаг 0.1 за щелчок
local rightReachOffset = 0.0
local leftReachOffset  = 0.0

-- ═══════════════════════════════════════════════════════
-- 🤜 СИСТЕМА ЗАХВАТА / ВЗАИМОДЕЙСТВИЯ
-- ЛКМ — левая рука, ПКМ — правая рука
-- Шар на конце руки ищет объекты:
--   Атрибут "Interaction" → вызывает взаимодействие (перископ и т.п.)
--   Атрибут "Grabbable"   → захватывает объект (Massless, следует за рукой)
--   Нет атрибута          → просто крепится к поверхности (якорь)
-- ═══════════════════════════════════════════════════════
local GRAB_RADIUS   = 0.3   -- радиус шара на конце руки (студы)
local GRAB_REACH    = 0.25  -- расстояние касания от конца руки
local INTERACT_DIST = 0.4   -- дистанция срабатывания взаимодействия

-- Состояния захвата рук (IK)
local rightGrabbed   = nil
local leftGrabbed    = nil
local rightGrabTarget = nil
local leftGrabTarget  = nil

local function getHandWorldPos(isRight)
	-- Конец руки = позиция плечевого сустава + длина руки по направлению
	local shoulder = isRight and RightShoulder or LeftShoulder
	local arm      = isRight and RightArm or LeftArm
	if not shoulder or not arm then return nil end
	-- В R6 рука длиной ~2 студа. Берём позицию руки (Part) — это центр.
	-- Конец руки = arm.Position + arm.CFrame.UpVector * (arm.Size.Y/2)
	-- Но RightArm/LeftArm это Part, не joint — берём нижний конец
	return arm.CFrame:PointToWorldSpace(Vector3.new(0, -arm.Size.Y/2, 0))
end

local function findNearbyPart(worldPos)
	-- Ищем объект в радиусе INTERACT_DIST от конца руки
	local overlapParams = OverlapParams.new()
	overlapParams.FilterType = Enum.RaycastFilterType.Exclude
	overlapParams.FilterDescendantsInstances = {Character}
	local parts = workspace:GetPartBoundsInRadius(worldPos, INTERACT_DIST, overlapParams)
	-- Берём ближайший
	local closest, closestDist = nil, math.huge
	for _, p in ipairs(parts) do
		if p ~= workspace.Terrain then
			local d = (p.Position - worldPos).Magnitude
			if d < closestDist then
				closest, closestDist = p, d
			end
		end
	end
	return closest
end

local function tryGrab(isRight)
	local pos = getHandWorldPos(isRight)
	if not pos then return end
	local part = findNearbyPart(pos)
	if not part then return end

	if part:GetAttribute("Interaction") then
		local interactType = part:GetAttribute("Interaction")
		print("[GRAB] Interaction:", interactType, "на", part.Name)

	elseif part:GetAttribute("Grabbable") then
		part.Massless = true
		local grabOffset = part.CFrame:Inverse() * CFrame.new(pos)
		if isRight then
			rightGrabbed = { part = part, offset = grabOffset }
			rightGrabTarget = pos  -- фиксируем цель руки
		else
			leftGrabbed  = { part = part, offset = grabOffset }
			leftGrabTarget = pos
		end
		print("[GRAB] Захват предмета:", part.Name)

	else
		-- Якорь — фиксируем руку на точке касания
		if isRight then
			rightGrabbed = { part = part, offset = part.CFrame:Inverse() * CFrame.new(pos) }
			rightGrabTarget = pos  -- рука больше не следует за камерой
		else
			leftGrabbed  = { part = part, offset = part.CFrame:Inverse() * CFrame.new(pos) }
			leftGrabTarget = pos
		end
		print("[GRAB] Якорь на:", part.Name)
	end
end

local function releaseGrab(isRight)
	local grabbed = isRight and rightGrabbed or leftGrabbed
	if grabbed and grabbed.part then
		if grabbed.part:GetAttribute("Grabbable") then
			grabbed.part.Massless = false
		end
	end
	if isRight then
		rightGrabbed = nil
		rightGrabTarget = nil  -- снимаем фиксацию цели
	else
		leftGrabbed = nil
		leftGrabTarget = nil
	end
end

local function getLocComp(loc, src)
	if src == 0 then return  loc.X
	elseif src == 1 then return  loc.Y
	elseif src == 2 then return  loc.Z
	elseif src == 3 then return -loc.X
	elseif src == 4 then return -loc.Y
	else                  return -loc.Z end
end




local CrewAnimationEvent = ReplicatedStorage:FindFirstChild("CrewAnimationEvent") or Instance.new("RemoteEvent")
CrewAnimationEvent.Name, CrewAnimationEvent.Parent = "CrewAnimationEvent", ReplicatedStorage
-- 🔧 Рычаг башни
local leverHinge       = nil
local turretVelocity   = 0
local TURRET_SPEED     = math.rad(45)  -- 45 градусов/сек, подбери под себя

-- A/D управление башней пока держишь рычаг
local turretLeft  = false
local turretRight = false

local function findLeverHinge(part)
	local rig = part.Parent
	if not rig then return nil end
	local base = rig:FindFirstChild("SteeringBase")
	if base then
		return base:FindFirstChildOfClass("HingeConstraint")
	end
	return nil
end

local function isHoldingLever()
	return (rightGrabbed and rightGrabbed.part and rightGrabbed.part:GetAttribute("TurretLever"))
		or (leftGrabbed  and leftGrabbed.part  and leftGrabbed.part:GetAttribute("TurretLever"))
end

local raycastParams = RaycastParams.new()
raycastParams.FilterType = Enum.RaycastFilterType.Exclude

local function normalizeAngle(angle)
	return math.atan2(math.sin(angle), math.cos(angle))
end

function solveSpringAngle(current, velocity, target, mass, stiffness, damping, dt)
	local displacement = normalizeAngle(current - target)
	local springForce = -stiffness * displacement
	local dampingForce = -damping * velocity
	local acceleration = (springForce + dampingForce) / mass
	velocity = velocity + acceleration * dt
	current = current + velocity * dt -- 🔥 УБРАЛИ normalizeAngle
	return current, velocity
end


-- 🔧 Q/E — активация рук. Колёсико — дистанция вытягивания пока зажато.
-- ЛКМ/ПКМ убраны — клики свободны для будущего использования.
-- Дополнительный слушатель колёсика (на случай если InputChanged не ловит при LockCenter)
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if not isSeated then return end
	if gameProcessed and input.UserInputType ~= Enum.UserInputType.MouseWheel then return end

	-- Колёсико через InputBegan (работает при LockCenter)
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		-- InputBegan дублирует InputChanged — пропускаем чтобы не двоить
		return
	end

	-- ЛКМ — левая рука захват/взаимодействие, ПКМ — правая
	if not gameProcessed then
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			tryGrab(false)  -- левая рука
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
			tryGrab(true)   -- правая рука
		end
	end

	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.E then
		rightReachActive = true
		rightArmActive   = true
	elseif input.KeyCode == Enum.KeyCode.Q then
		leftReachActive = true
		leftArmActive   = true
	elseif input.KeyCode == Enum.KeyCode.A then
		if isHoldingLever() then turretLeft  = true end
	elseif input.KeyCode == Enum.KeyCode.D then
		if isHoldingLever() then turretRight = true end
	end
end)

UserInputService.InputChanged:Connect(function(input)
	if not isSeated then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		mouseYaw = mouseYaw - input.Delta.X * CONFIG.CAM_SENS -- 🔥 УБРАЛИ normalizeAngle
		local pitchLimit = CONFIG.SEAT_CIRC_ENABLED and math.rad(60) or math.rad(80)
		mousePitch = math.clamp(mousePitch - input.Delta.Y * CONFIG.CAM_SENS, -pitchLimit, pitchLimit)
		lastMouseMoveTime = tick()
		return
	end
	-- ... твой код с колесиком
	-- Колёсико: регулируем дистанцию активной руки
	if input.UserInputType == Enum.UserInputType.MouseWheel then
		local delta = input.Position.Z
		if delta == 0 then delta = input.Delta.Z end
		if delta ~= 0 then
			if rightReachActive then
				rightReachOffset = math.clamp(rightReachOffset + delta * 0.1, -1.0, 0.5)
			elseif leftReachActive then
				leftReachOffset = math.clamp(leftReachOffset + delta * 0.1, -1.0, 0.5)
			end
		end
	end
end)

UserInputService.InputEnded:Connect(function(input)
	if input.KeyCode == Enum.KeyCode.E then
		rightReachActive = false
		rightArmActive   = false
		rightReachOffset = 0.0
	elseif input.KeyCode == Enum.KeyCode.Q then
		leftReachActive = false
		leftArmActive   = false
		leftReachOffset = 0.0
	elseif input.KeyCode == Enum.KeyCode.A then
		turretLeft  = false
	elseif input.KeyCode == Enum.KeyCode.D then
		turretRight = false
	end
	-- ЛКМ/ПКМ — отпустить захват
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		releaseGrab(false)
	elseif input.UserInputType == Enum.UserInputType.MouseButton2 then
		releaseGrab(true)
	end
end)


local function update(dt)
	if not isSeated or not RootJoint.Parent or not Neck.Parent or not LeftHip.Parent or not RightHip.Parent then return end
	if not originalRootJointC0 or not originalNeckC0 or not originalLeftHipC0 or not originalRightHipC0 then return end

	dt = math.min(dt, 0.05)
	local timeFactor = math.clamp(dt * 60, 0, 10)


	if tick() - lastMouseMoveTime > CONFIG.IDLE_TIME_TRIGGER then
		local idleDiff = normalizeAngle(mouseYaw - torsoYaw)
		mouseYaw = mouseYaw - idleDiff * CONFIG.IDLE_ALIGN_SPEED -- 🔥 УБРАЛИ normalizeAngle
	end

	-- 🔥 Берем сырую разницу (без normalizeAngle)
	local rawDiff = mouseYaw - torsoYaw
	local targetHeadYaw   = normalizeAngle(rawDiff)
	local targetHeadPitch = mousePitch - torsoPitch
	local targetTorsoYaw   = torsoYaw
	local targetTorsoPitch = torsoPitch

	if math.abs(rawDiff) > CONFIG.HEAD_YAW_LIMIT then
		local overflow = rawDiff - (math.sign(rawDiff) * CONFIG.HEAD_YAW_LIMIT)
		-- Ограничиваем рывок торса в одном кадре (45 градусов)
		overflow = math.clamp(overflow, -math.rad(45), math.rad(45))
		targetTorsoYaw = torsoYaw + overflow -- 🔥 Прибавляем к текущему, без normalizeAngle
		targetHeadYaw = math.sign(rawDiff) * CONFIG.HEAD_YAW_LIMIT
	end

	if targetHeadPitch > CONFIG.HEAD_PITCH_UP then 
		targetTorsoPitch = targetTorsoPitch + (targetHeadPitch - CONFIG.HEAD_PITCH_UP)
	elseif targetHeadPitch < -CONFIG.HEAD_PITCH_DOWN then 
		targetTorsoPitch = targetTorsoPitch + (targetHeadPitch + CONFIG.HEAD_PITCH_DOWN) 
	end

	if CONFIG.SEAT_CIRC_ENABLED then
		targetTorsoPitch = math.clamp(targetTorsoPitch, -math.rad(60), math.rad(45))
	end

	torsoYaw, torsoYawVelocity = solveSpringAngle(torsoYaw, torsoYawVelocity, targetTorsoYaw, CONFIG.TORSO_MASS, CONFIG.TORSO_STIFFNESS, CONFIG.TORSO_DAMPING, dt)
	torsoPitch, torsoPitchVelocity = solveSpringAngle(torsoPitch, torsoPitchVelocity, targetTorsoPitch, CONFIG.TORSO_MASS, CONFIG.TORSO_STIFFNESS, CONFIG.TORSO_DAMPING, dt)

	local rawHeadYaw   = normalizeAngle(mouseYaw - torsoYaw)
	local rawHeadPitch = mousePitch - torsoPitch

	local finalHeadYaw   = math.clamp(rawHeadYaw, -CONFIG.HEAD_YAW_LIMIT, CONFIG.HEAD_YAW_LIMIT)
	local finalHeadPitch = math.clamp(rawHeadPitch, -CONFIG.HEAD_PITCH_DOWN, CONFIG.HEAD_PITCH_UP)

	headYaw, headYawVelocity = solveSpringAngle(headYaw, headYawVelocity, finalHeadYaw, CONFIG.HEAD_MASS, CONFIG.HEAD_STIFFNESS, CONFIG.HEAD_DAMPING, dt)
	headPitch, headPitchVelocity = solveSpringAngle(headPitch, headPitchVelocity, finalHeadPitch, CONFIG.HEAD_MASS, CONFIG.HEAD_STIFFNESS, CONFIG.HEAD_DAMPING, dt)

	-- 🔥 ФИКС: Если пружина вылетела за лимит, обнуляем скорость (чтобы ее не откинуло назад)
	if math.abs(headYaw) > CONFIG.HEAD_YAW_LIMIT then
		headYaw = math.sign(headYaw) * CONFIG.HEAD_YAW_LIMIT
		headYawVelocity = 0
	end
	if headPitch > CONFIG.HEAD_PITCH_UP then
		headPitch = CONFIG.HEAD_PITCH_UP
		headPitchVelocity = 0
	elseif headPitch < -CONFIG.HEAD_PITCH_DOWN then
		headPitch = -CONFIG.HEAD_PITCH_DOWN
		headPitchVelocity = 0
	end

	-- 🔥 ФИКС: Не даем пружине головы вылететь за лимит и сломать камеру
	headYaw = math.clamp(headYaw, -CONFIG.HEAD_YAW_LIMIT, CONFIG.HEAD_YAW_LIMIT)
	headPitch = math.clamp(headPitch, -CONFIG.HEAD_PITCH_DOWN, CONFIG.HEAD_PITCH_UP)

	local finalShiftX, finalShiftZ

	if CONFIG.SEAT_CIRC_ENABLED and activeSeatPart then
		local angle = -torsoYaw
		local radius = CONFIG.SEAT_RADIUS
		finalShiftX = math.sin(angle) * radius
		finalShiftZ = -math.cos(angle) * radius

		if torsoPitch < 0 then
			local absPitch = math.abs(torsoPitch)
			if absPitch <= math.rad(45) then
				local pitchFactor = absPitch / math.rad(45)
				finalShiftZ = finalShiftZ - (pitchFactor * 1.2)
			elseif absPitch <= math.rad(60) then
				local excessPitch = absPitch - math.rad(45)
				local excessFactor = excessPitch / math.rad(15)
				finalShiftZ = finalShiftZ - 1.2 + (excessFactor * 1.2)
			end
		end
	else
		finalShiftX = 0
		finalShiftZ = 0
	end

	currentShiftX = currentShiftX + (finalShiftX - currentShiftX) * (0.15 * timeFactor)
	currentShiftZ = currentShiftZ + (finalShiftZ - currentShiftZ) * (0.15 * timeFactor)

	local currentShiftY = CONFIG.TORSO_HEIGHT_OFFSET
	if CONFIG.SEAT_CIRC_ENABLED and torsoPitch < 0 then
		local absPitch = math.abs(torsoPitch)
		if absPitch <= math.rad(45) then
			local pitchFactor = absPitch / math.rad(45)
			currentShiftY = currentShiftY - (pitchFactor * 0.3)
		elseif absPitch <= math.rad(60) then
			currentShiftY = currentShiftY - 0.3
		end
	end

	local translationCFrame = CFrame.new(currentShiftX, currentShiftY, currentShiftZ)
	local yawCF = CFrame.Angles(0, torsoYaw, 0)
	local pitchCF = CFrame.Angles(torsoPitch, 0, 0)

	RootJoint.C0 = translationCFrame * yawCF * pitchCF * originalRootJointC0
	Neck.C0 = originalNeckC0 * CFrame.Angles(-headPitch, 0, headYaw)

	local totalLegShiftY, totalLegShiftZ

	if CONFIG.SEAT_CIRC_ENABLED then
		local crewRole = activeSeatPart and activeSeatPart:GetAttribute("CrewRole") or "Default"

		if crewRole == "Driver" then
			totalLegShiftY = 0.3
			totalLegShiftZ = CONFIG.LEG_CIRC_FORWARD - 0.2
			smoothedLegFlex = math.rad(85)
		elseif crewRole == "Gunner" then
			totalLegShiftY = 0.5
			totalLegShiftZ = CONFIG.LEG_CIRC_FORWARD
			smoothedLegFlex = math.rad(90)
		elseif crewRole == "Loader" then
			totalLegShiftY = 0.4
			totalLegShiftZ = CONFIG.LEG_CIRC_FORWARD + 0.1
			smoothedLegFlex = math.rad(88)
		elseif crewRole == "Commander" then
			totalLegShiftY = 0.6
			totalLegShiftZ = CONFIG.LEG_CIRC_FORWARD
			smoothedLegFlex = math.rad(92)
		else
			totalLegShiftY = 0.6
			totalLegShiftZ = CONFIG.LEG_CIRC_FORWARD
			smoothedLegFlex = math.rad(90)
		end
	else
		totalLegShiftY = 0
		totalLegShiftZ = 0
		smoothedLegFlex = math.rad(90)
	end 

	local legTranslation = CFrame.new(0, -totalLegShiftY, totalLegShiftZ)
	local legRotation    = CFrame.Angles(-smoothedLegFlex, 0, 0)

	LeftHip.C0  = legTranslation * legRotation * originalLeftHipC0
	RightHip.C0 = legTranslation * legRotation * originalRightHipC0

	-- ═══════════════════════════════════════════════════════
	-- 🦾 РУКИ R6 (DEBUG MODE)
	-- ═══════════════════════════════════════════════════════
	do
		local torsoCF = Torso.CFrame

		local function getTarget(cfg)
			if cfg.targetMode == 0 then
				-- Камера LookVector
				return Camera.CFrame.Position + Camera.CFrame.LookVector * cfg.dist
			elseif cfg.targetMode == 1 then
				-- mouse.Hit через raycast из центра камеры
				-- (mouse.Hit не работает при LockCenter — делаем raycast сами)
				local camCF  = Camera.CFrame
				local origin = camCF.Position
				local dir    = camCF.LookVector * 500
				local rayParams = RaycastParams.new()
				rayParams.FilterType = Enum.RaycastFilterType.Exclude
				rayParams.FilterDescendantsInstances = {Character}
				local result = workspace:Raycast(origin, dir, rayParams)
				if result then
					return result.Position
				else
					return origin + camCF.LookVector * cfg.dist
				end
			else
				-- Фиксировано вперёд от торса
				return torsoCF.Position + torsoCF.LookVector * cfg.dist
			end
		end

		local rJointWorld = torsoCF:PointToWorldSpace(Vector3.new(1, 0.5, 0))
		local lJointWorld = torsoCF:PointToWorldSpace(Vector3.new(-1, 0.5, 0))

		-- Из debug: рука вниз = -Y сустава, вперёд = +X сустава, наружу = +Z сустава (для правой)
		-- Поворот вперёд = вокруг оси Z: originalC0 * CFrame.Angles(0, 0, -fwdAngle)
		-- Поворот бок    = вокруг оси X: originalC0 * CFrame.Angles(-sideAngle, 0, 0)
		local function aimShoulder(jointWorldPos, targetWorldPos, originalC0, isRight, cfg, reachExtra)
			local toTarget = targetWorldPos - jointWorldPos
			if toTarget.Magnitude < 0.01 then return originalC0 end

			local jointWorldCF = torsoCF * originalC0
			local loc = jointWorldCF:VectorToObjectSpace((targetWorldPos - jointWorldPos).Unit)

			local fwdAngle  = math.asin(math.clamp(getLocComp(loc, cfg.fwdSrc)  * cfg.fwdSign,  -1, 1))
			local upAngle   = math.asin(math.clamp(getLocComp(loc, cfg.upSrc)   * cfg.upSign,   -1, 1))
			local sideAngle = math.asin(math.clamp(getLocComp(loc, cfg.sideSrc) * cfg.sideSign, -1, 1))

			local offFwd  = cfg.offsetFwd  or 0
			local offUp   = cfg.offsetUp   or 0
			local offSide = cfg.offsetSide or 0
			local extra   = reachExtra or 0
			local origPos = originalC0.Position
			local sign    = isRight and 1 or -1

			-- Базовое смещение + extra по направлению руки (в локальных осях торса)
			-- Направление руки в локальных осях = вектор к цели переведённый в торс
			local baseOffset = Vector3.new(offSide * sign, offUp, -offFwd)
			local extraOffset = Vector3.new(0, 0, 0)
			if extra ~= 0 then
				local toTargetWorld = (targetWorldPos - jointWorldPos)
				if toTargetWorld.Magnitude > 0.01 then
					-- Направление руки в локальном пространстве торса
					extraOffset = torsoCF:VectorToObjectSpace(toTargetWorld.Unit) * extra
				end
			end
			local newPos = origPos + baseOffset + extraOffset

			-- CFrame.fromMatrix(pos, xVec, yVec) — правильный способ задать позицию + ориентацию
			local baseCF = CFrame.fromMatrix(newPos, originalC0.XVector, originalC0.YVector)
				* CFrame.Angles(0, 0, -fwdAngle)
				* CFrame.Angles(-upAngle, 0, 0)
				* CFrame.Angles(0, sideAngle, 0)

			return baseCF
		end

		if originalRightShoulderC0 then
			local cfg = ARM_CFG.R
			-- Если захват активен — рука зафиксирована на точке захвата
			-- Если часть движется (башня) — пересчитываем мировую позицию из локальной
			local target
			if rightGrabbed and rightGrabbed.part and rightGrabbed.part.Parent then
				-- Пересчитываем мировую позицию относительно захваченной детали
				target = rightGrabbed.part.CFrame:PointToWorldSpace(
					rightGrabbed.offset.Position
				)
				rightGrabTarget = target  -- обновляем
			else
				target = rightGrabTarget or getTarget(cfg)
			end

			-- Вытягивание E + колёсико
			-- Двигаем позицию крепления плеча в C0 напрямую по направлению к цели
			if rightReachActive then
				rightReachT = math.min(1, rightReachT + dt * 6)
			else
				rightReachT = math.max(0, rightReachT - dt * 6)
			end

			local rCfgExtra = 0.0
			if rightReachT > 0 then
				rCfgExtra = (cfg.reachDist + rightReachOffset) * rightReachT
			end

			local targetC0 = rightArmActive
				and aimShoulder(rJointWorld, target, originalRightShoulderC0, true, cfg, rCfgExtra)
				or  originalRightShoulderC0
			RightShoulder.C0 = RightShoulder.C0:Lerp(targetC0, math.min(1, dt * 14))
		end

		if originalLeftShoulderC0 then
			local cfg = ARM_CFG.L
			local target
			if leftGrabbed and leftGrabbed.part and leftGrabbed.part.Parent then
				target = leftGrabbed.part.CFrame:PointToWorldSpace(
					leftGrabbed.offset.Position
				)
				leftGrabTarget = target
			else
				target = leftGrabTarget or getTarget(cfg)
			end

			if leftReachActive then
				leftReachT = math.min(1, leftReachT + dt * 6)
			else
				leftReachT = math.max(0, leftReachT - dt * 6)
			end

			local lCfgExtra = 0.0
			if leftReachT > 0 then
				lCfgExtra = (cfg.reachDist + leftReachOffset) * leftReachT
			end

			local targetC0 = leftArmActive
				and aimShoulder(lJointWorld, target, originalLeftShoulderC0, false, cfg, lCfgExtra)
				or  originalLeftShoulderC0
			LeftShoulder.C0 = LeftShoulder.C0:Lerp(targetC0, math.min(1, dt * 14))
		end
	end

	-- ═══════════════════════════════════════════════════════
	-- 🔧 РЫЧАГ БАШНИ (A/D пока держишь рычаг)
	-- ═══════════════════════════════════════════════════════
	do
		if isHoldingLever() then
			if turretLeft  then turretVelocity =  TURRET_SPEED
			elseif turretRight then turretVelocity = -TURRET_SPEED
			else turretVelocity = 0
			end
			-- Анимируем рычаг визуально (крутим HingeConstraint)
			local leverPart = (rightGrabbed and rightGrabbed.part and rightGrabbed.part:GetAttribute("TurretLever") and rightGrabbed.part)
				or (leftGrabbed and leftGrabbed.part and leftGrabbed.part:GetAttribute("TurretLever") and leftGrabbed.part)
			if leverPart and not leverHinge then
				leverHinge = findLeverHinge(leverPart)
			end
			if leverHinge then
				-- Визуальный наклон рычага (работает если ActuatorType = Servo)
				pcall(function()
					leverHinge.TargetAngle = turretLeft and -30 or (turretRight and 30 or 0)
				end)
			end
		else
			turretVelocity = 0
			leverHinge     = nil
			turretLeft     = false
			turretRight    = false
		end
	end

	-- ═══════════════════════════════════════════════════════
	-- КАМЕРА ОТ ПЕРВОГО ЛИЦА (В СИДУШКЕ)
	-- ═══════════════════════════════════════════════════════
	local dynamicCamOffset = CONFIG.CAM_OFFSET
	if mousePitch < 0 then
		local downFactor = math.abs(mousePitch) / CONFIG.HEAD_PITCH_DOWN
		dynamicCamOffset = CONFIG.CAM_OFFSET + Vector3.new(0, downFactor * 0.12, downFactor * -0.15)
	end

	-- Берем позицию головы, чтобы камера двигалась вместе с башней
	local camPos = Head.CFrame:PointToWorldSpace(dynamicCamOffset)

	local seatYawOffset = 0
	if activeSeatPart then
		local _, sYaw, _ = activeSeatPart.CFrame:ToEulerAnglesYXZ()
		seatYawOffset = sYaw
	end

	local finalCamYaw = normalizeAngle(seatYawOffset + torsoYaw + headYaw)
	local finalCamPitch = torsoPitch + headPitch

	local targetCamCF = CFrame.new(camPos) * CFrame.Angles(0, finalCamYaw, 0) * CFrame.Angles(finalCamPitch, 0, 0)

	-- 🔥 ЖЕСТКО ДЕРЖИМ ТИП КАМЕРЫ
	Camera.CameraType = Enum.CameraType.Scriptable
	Camera.CFrame = Camera.CFrame:Lerp(targetCamCF, math.min(1, dt * 15))

	-- Двигаем захваченные объекты (Grabbable) вместе с рукой
	-- TurretLever НЕ двигаем — он на HingeConstraint, физика сама держит
	local rHandPos = getHandWorldPos(true)
	local lHandPos = getHandWorldPos(false)

	if rightGrabbed and rightGrabbed.part and rightGrabbed.part.Parent and rHandPos then
		if rightGrabbed.part:GetAttribute("Grabbable") and not rightGrabbed.part:GetAttribute("TurretLever") then
			rightGrabbed.part.CFrame = CFrame.new(rHandPos)
		end
	end
	if leftGrabbed and leftGrabbed.part and leftGrabbed.part.Parent and lHandPos then
		if leftGrabbed.part:GetAttribute("Grabbable") and not leftGrabbed.part:GetAttribute("TurretLever") then
			leftGrabbed.part.CFrame = CFrame.new(lHandPos)
		end
	end

	-- Гарантируем блокировку мыши каждый кадр пока сидим
	if UserInputService.MouseBehavior ~= Enum.MouseBehavior.LockCenter then
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	end
end

local function sendToServer()
	if not isSeated then return end
	local now = tick()
	if now - lastSendTime < CONFIG.SEND_RATE then return end
	lastSendTime = now
	CrewAnimationEvent:FireServer({
		tYaw   = torsoYaw,
		tPitch = torsoPitch,
		hYaw   = headYaw,
		hPitch = headPitch,
		sX     = currentShiftX,
		sZ     = currentShiftZ,
		sY     = CONFIG.TORSO_HEIGHT_OFFSET,
		lFlex  = smoothedLegFlex,
		lMode  = CONFIG.LEG_MODE,
		lForward = CONFIG.LEG_FORWARD_OFFSET,
		lHeight  = CONFIG.LEG_HEIGHT_OFFSET,
		lCircForward = CONFIG.LEG_CIRC_FORWARD,
		seatRadius = CONFIG.SEAT_RADIUS,
		seatCircEnabled = CONFIG.SEAT_CIRC_ENABLED,
		turretVel = turretVelocity,  -- угловая скорость башни от рычага
	})
end

local function startAnimation(seatPart)
	if isSeated then return end
	isSeated = true
	activeSeatPart = seatPart

	if activeSeatPart then
		seatRadius = activeSeatPart:GetAttribute("Rad") or 1.0
	end

	if not originalRootJointC0 then
		originalRootJointC0 = RootJoint.C0
		originalNeckC0      = Neck.C0
		originalLeftHipC0   = LeftHip.C0
		originalRightHipC0  = RightHip.C0
		originalLeftShoulderC0  = LeftShoulder.C0
		originalRightShoulderC0 = RightShoulder.C0

	end

	-- Инициализируем mouseYaw из текущего угла сидушки чтобы камера не прыгала при пересадке
	-- Инициализируем mouseYaw ОТНОСИТЕЛЬНО сидушки (всегда 0)
	if seatPart then
		mouseYaw = 0
		torsoYaw = 0
		lastSeatYaw = nil -- Больше не нужно отслеживать дельту
	else
		mouseYaw = 0; torsoYaw = 0
		lastSeatYaw = nil
	end
	torsoYawVelocity = 0; headYaw = 0; headYawVelocity = 0
	mousePitch = 0; torsoPitch = 0; torsoPitchVelocity = 0; headPitch = 0; headPitchVelocity = 0
	currentShiftX = 0; currentShiftZ = 0
	smoothedLegFlex = 0
	-- Башня
	lastSeatYaw = nil
	-- Руки
	rightArmActive = false; leftArmActive = false
	rightReachActive = false; leftReachActive = false
	rightReachT = 0; leftReachT = 0
	rightReachOffset = 0.0; leftReachOffset = 0.0
	rightGrabPart = nil; leftGrabPart = nil
	rightGrabbed = nil; leftGrabbed = nil
	-- Дебаг шары рук: отключено в продакшене
	rightHandSphere = nil
	leftHandSphere  = nil
	-- Коллизия рук — включаем чтобы не проходили сквозь стены
	RightArm.CanCollide = true
	LeftArm.CanCollide  = true
	lastMouseMoveTime = tick()
	Camera.CameraType = Enum.CameraType.Scriptable
	Camera.FieldOfView = CONFIG.TARGET_FOV
	UserInputService.MouseBehavior = Enum.MouseBehavior.LockCenter
	animConnection = RunService.RenderStepped:Connect(function(dt) 
		update(dt) 
		sendToServer()
	end)
end

local function stopAnimation()
	if not isSeated then return end
	isSeated = false
	activeSeatPart = nil
	lastSeatYaw = nil
	rightArmActive = false; leftArmActive = false
	rightReachActive = false; leftReachActive = false
	rightReachT = 0; leftReachT = 0
	rightReachOffset = 0.0; leftReachOffset = 0.0
	releaseGrab(true); releaseGrab(false)
	rightGrabPart = nil; leftGrabPart = nil
	rightGrabbed = nil; leftGrabbed = nil
	rightGrabTarget = nil; leftGrabTarget = nil
	if rightHandSphere then rightHandSphere:Destroy() rightHandSphere = nil end
	if leftHandSphere  then leftHandSphere:Destroy()  leftHandSphere  = nil end

	if animConnection then animConnection:Disconnect() animConnection = nil end
	if RootJoint then RootJoint.C0 = CFrame.new(0, 0, 0) * CFrame.Angles(-math.pi/2, 0, math.pi) end
	if Neck then Neck.C0 = CFrame.new(0, 1, 0) * CFrame.Angles(-math.pi/2, 0, math.pi) end
	if LeftHip then LeftHip.C0 = CFrame.new(-1, -1, 0) * CFrame.Angles(0, -math.pi/2, 0) end
	if RightHip then RightHip.C0 = CFrame.new(1, -1, 0) * CFrame.Angles(0, math.pi/2, 0) end

	-- Принудительно заставляем персонажа "встать"
	local humanoid = Character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	end

	Camera.CameraType = Enum.CameraType.Custom
	Camera.FieldOfView = CONFIG.TARGET_FOV
	UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	Camera.CFrame = Head.CFrame * CFrame.new(0, 0, -1)

	RightArm.CanCollide = false
	LeftArm.CanCollide  = false

	-- Сообщаем серверу
	CrewAnimationEvent:FireServer({ resetJoints = true })
end
Humanoid.Seated:Connect(function(active, seatPart) if active and seatPart then startAnimation(seatPart) else stopAnimation() end end)