local Character = script.Parent
local Humanoid = Character:WaitForChild("Humanoid")
local RunService = game:GetService("RunService")

Humanoid.BreakJointsOnDeath = false

local triggerStunEvent = Character:FindFirstChild("TriggerStun") or Instance.new("BindableEvent")
triggerStunEvent.Name = "TriggerStun"
triggerStunEvent.Parent = Character

local isStunned = false
local activeStunEndTime = 0
local processDeathOnce = false 
local stunLoopConnection = nil

Humanoid:SetStateEnabled(Enum.HumanoidStateType.Climbing, false)
Humanoid:SetStateEnabled(Enum.HumanoidStateType.GettingUp, false)
Humanoid:SetStateEnabled(Enum.HumanoidStateType.FallingDown, false)
Humanoid:SetStateEnabled(Enum.HumanoidStateType.Ragdoll, false)

local function buildRagdollJoints()
	for _, joint in ipairs(Character:GetDescendants()) do
		if joint:IsA("Motor6D") and joint.Name ~= "RootJoint" and joint.Parent then
			if not Character:FindFirstChild("RagdollJoint_" .. joint.Name, true) then
				local part0 = joint.Part0
				local part1 = joint.Part1

				-- 🔥 ЖЁСТКИЙ ФИКС ОТРЫВА РУК: Если на детали висит метка ампутации от снаряда, 
				-- рагдолл её ВООБЩЕ не трогает, и она со свистом отваливается!
				if part0 and part1 and part0:GetAttribute("IsAmputated") ~= true and part1:GetAttribute("IsAmputated") ~= true then
					local ballSocket = Instance.new("BallSocketConstraint")
					local attachment0 = Instance.new("Attachment")
					local attachment1 = Instance.new("Attachment")

					attachment0.CFrame = joint.C0
					attachment1.CFrame = joint.C1
					attachment0.Parent = part0
					attachment1.Parent = part1

					ballSocket.Attachment0 = attachment0
					ballSocket.Attachment1 = attachment1
					ballSocket.Name = "RagdollJoint_" .. joint.Name
					ballSocket.Parent = part0

					ballSocket.LimitsEnabled = true
					ballSocket.TwistLimitsEnabled = true
					ballSocket.UpperAngle = 55
					ballSocket.TwistLowerAngle = -45
					ballSocket.TwistUpperAngle = 45
				end
			end
		end
	end
end

local function setRagdollEnabled(enabled, isTrueDeath)
	if enabled then
		-- 1. Парализуем управление
		Humanoid.WalkSpeed = 0
		Humanoid.JumpPower = 0

		-- Ломаем балансир удержания вертикали
		Humanoid.PlatformStand = true
		Humanoid:ChangeState(Enum.HumanoidStateType.Physics)

		local animator = Humanoid:FindFirstChildOfClass("Animator")
		if animator then animator:Destroy() end

		buildRagdollJoints()

		for _, joint in ipairs(Character:GetDescendants()) do
			if joint:IsA("Motor6D") and joint.Name ~= "RootJoint" then
				joint.Enabled = false
			end
		end

		-- 🔥 ЖЁСТКИЙ ФИКС NASA ОТ ПРОВАЛИВАНИЯ ВНУТРЬ ПУЗА:
		for _, part in ipairs(Character:GetChildren()) do
			if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" then
				part.CanCollide = true

				-- Задаем деталям МАКСИМАЛЬНЫЙ вес и плотность, чтобы С++ движок обсчитывал их честно!
				part.CustomPhysicalProperties = PhysicalProperties.new(10, 0.1, 0, 10, 10)

				-- Если это рука или нога, принудительно создаем физический растолкатель, 
				-- чтобы они физически БИЛИСЬ о Торс и не могли залезть внутрь него!
				if part.Name:find("Arm") or part.Name:find("Leg") then
					local antiClip = part:FindFirstChild("AntiTorsoClip")
					if not antiClip then
						-- Мы используем Attachment и силу, чтобы руки ВСЕГДА выдавливало СНАРУЖИ торса!
						local force = Instance.new("BodyForce")
						force.Name = "AntiTorsoClip"
						-- Легкое выдавливание вбок от центра тела
						local dirSign = part.Name:find("Left") and -1 or 1
						force.Force = Vector3.new(dirSign * 80, 50, 0)
						force.Parent = part
					end
				end

				-- Тот самый сочный покадровый вибро-шок от осколков
				if not isTrueDeath then
					local shakeX = math.random(-12, 14)
					local shakeY = math.random(6, 12) 
					local shakeZ = math.random(-12, 14)
					part.AssemblyLinearVelocity = Vector3.new(shakeX, shakeY, shakeZ)

					part.AssemblyAngularVelocity = Vector3.new(
						math.random(-6, 6),
						math.random(-3, 3),
						math.random(-6, 6)
					)
				end
			end
		end

		local rootPart = Character:FindFirstChild("HumanoidRootPart")
		if rootPart then rootPart.CanCollide = false rootPart.CanQuery = false end
	else
		-- ВОССТАНОВЛЕНИЕ ИЗ ОБМОРОКА
		if stunLoopConnection then
			stunLoopConnection:Disconnect()
			stunLoopConnection = nil
		end

		-- Зачищаем выталкиватели рук, чтобы мехвод мог нормально ходить
		for _, part in ipairs(Character:GetChildren()) do
			if part:IsA("BasePart") then
				local antiClip = part:FindFirstChild("AntiTorsoClip")
				if antiClip then antiClip:Destroy() end

				if part.Name:find("Arm") or part.Name:find("Leg") then
					part.CanCollide = false 
				end
			end
		end

		Humanoid.PlatformStand = false
		Humanoid.WalkSpeed = 16
		Humanoid.JumpPower = 50

		for _, joint in ipairs(Character:GetDescendants()) do
			if joint:IsA("Motor6D") then joint.Enabled = true end
		end
		for _, part in ipairs(Character:GetChildren()) do
			if part:IsA("BasePart") and part.Name == "HumanoidRootPart" then part.CanCollide = true end
		end

		Humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		if not Humanoid:FindFirstChildOfClass("Animator") then
			Instance.new("Animator").Parent = Humanoid
		end
	end
end


-- КОНТУЗИЯ ОТ ОСКОЛКОВ
triggerStunEvent.Event:Connect(function(duration)
	if Humanoid.Health <= 0 or processDeathOnce then return end
	local currentTime = os.clock()

	if not isStunned then
		isStunned = true
		activeStunEndTime = currentTime + duration
		setRagdollEnabled(true, false) 
		print("🤕 [STUN_START] Болевой шок! Покадровая тряска контузии активирована.")

		-- 🔥 УЛЬТИМАТИВНЫЙ ЦИКЛ ПОКАДРОВОЙ ТРЯСКИ NASA:
		-- Трясём и заставляем падать тело КАЖДЫЙ КАДР Heartbeat, полностью ломая С++ балансир Роблокса!
		if stunLoopConnection == nil then
			stunLoopConnection = RunService.Heartbeat:Connect(function()
				if Humanoid.Health <= 0 or processDeathOnce then 
					if stunLoopConnection then stunLoopConnection:Disconnect() stunLoopConnection = nil end
					return 
				end

				Humanoid.PlatformStand = true
				Humanoid:ChangeState(Enum.HumanoidStateType.Physics)

				-- Бомбардируем CanCollide коллизией конечностей и хаотичным импульсом шока КАЖДЫЙ КАДР
				for _, part in ipairs(Character:GetChildren()) do
					if part:IsA("BasePart") and part.Name ~= "HumanoidRootPart" and part:GetAttribute("IsAmputated") ~= true then
						part.CanCollide = true

						-- Покадровый болевой вибро-шок (трясёт и раскидывает руки-ноги, выбивая из вертикали!)
						local shakeX = math.random(-8, 8)
						local shakeY = math.random(-2, 4) -- Микро-подбросы коленей
						local shakeZ = math.random(-8, 8)
						part.AssemblyLinearVelocity = part.AssemblyLinearVelocity + Vector3.new(shakeX, shakeY, shakeZ)
					end
				end
			end)
		end

		task.spawn(function()
			while os.clock() < activeStunEndTime do
				task.wait(0.1)
				if Humanoid.Health <= 0 or processDeathOnce then return end
			end
			isStunned = false
			if stunLoopConnection then stunLoopConnection:Disconnect() stunLoopConnection = nil end
			setRagdollEnabled(false, false)
		end)
	else
		activeStunEndTime = activeStunEndTime + duration
	end
end)

-- НАСТОЯЩАЯ СМЕРТЬ
Humanoid.Died:Connect(function()
	if processDeathOnce then return end
	processDeathOnce = true

	if stunLoopConnection then
		stunLoopConnection:Disconnect()
		stunLoopConnection = nil
	end

	setRagdollEnabled(true, true) -- Смертельный рагдолл с чистой сочной инерцией по дуге назад
end)
