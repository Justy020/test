--[[
	CrewDamage
	Обработка попаданий по экипажу
]]

local Debris = game:GetService("Debris")
local ServerStorage = game:GetService("ServerStorage")
local FXCore = require(ServerStorage:WaitForChild("FXCore"):WaitForChild("Manager"))

local CrewDamage = {}
local rng = Random.new()

-- Константы
local CREW_DAMAGE = 30
local CREW_STUN_DURATION = 5
local RAGDOLL_IMPULSE_MIN = 45
local RAGDOLL_IMPULSE_MAX = 80
local HEAD_NAME = "Head"
local TORSO_NAME = "Torso"
local HUMANOID_ROOT_NAME = "HumanoidRootPart"

local function triggerStun(character, duration)
	local stunBindable = character:FindFirstChild("TriggerStun")
	if stunBindable and stunBindable:IsA("BindableEvent") then
		stunBindable:Fire(duration)
	end
end

function CrewDamage.processHit(hitPart, hitPosition, normal, shellData, humanoid)
	local char = humanoid.Parent

	-- Проверка на смерть
	if char:GetAttribute("IsDead") or humanoid.Health <= 0 then
		return { Action = "THROUGH" }
	end

	-- Замена HumanoidRootPart на Torso
	if hitPart.Name == HUMANOID_ROOT_NAME then
		local realTorso = char:FindFirstChild(TORSO_NAME) or char:FindFirstChild("UpperTorso")
		if realTorso then
			hitPart = realTorso
		else
			return { Action = "THROUGH" }
		end
	end

	-- Удаляем все weld'ы (рагдолл)
	for _, weld in ipairs(char:GetDescendants()) do
		if weld:IsA("JointInstance") and (weld.Name:lower():find("weld") or weld:IsA("Weld") or weld:IsA("WeldConstraint")) then
			weld:Destroy()
		end
	end

	-- Попадание в голову/торс = мгновенная смерть
	if hitPart.Name == HEAD_NAME or hitPart.Name == TORSO_NAME then
		char:SetAttribute("IsDead", true)
		char:SetAttribute("NeedsRespawn", true)
		humanoid.Health = 0

		-- Физика отлёта
		task.defer(function()
			if hitPart and hitPart.Parent then
				local shellDir = shellData.CurrentVelocity.Unit
				local pushBack = shellDir * RAGDOLL_IMPULSE_MIN
				local pushUp = Vector3.new(0, rng:NextNumber(12, 16), 0)
				local pushSide = shellDir:Cross(Vector3.new(0, 1, 0)) * rng:NextNumber(-5, 5)
				hitPart.AssemblyLinearVelocity = pushBack + pushUp + pushSide
				hitPart.AssemblyAngularVelocity = Vector3.new(rng:NextNumber(-1, 1), rng:NextNumber(-0.5, 0.5), rng:NextNumber(-1, 1))
			end
		end)
	else
		-- Ампутация конечности
		humanoid.Health = math.max(humanoid.Health - CREW_DAMAGE, 0)

		-- Крики боли
		task.spawn(function()
			local painSounds = {"rbxassetid://5638881983", "rbxassetid://6951206463", "rbxassetid://9125713955"}
			local scream = Instance.new("Sound")
			scream.SoundId = painSounds[rng:NextInteger(1, #painSounds)]
			scream.Volume = 0.7
			scream.Parent = char.Head or char:FindFirstChild("UpperTorso")
			scream:Play()
			Debris:AddItem(scream, 3)
		end)

		-- Удаляем Motor6D и Attachment
		for _, joint in ipairs(char:GetDescendants()) do
			if joint:IsA("Motor6D") and (joint.Part1 == hitPart or joint.Part0 == hitPart) then
				joint:Destroy()
			end
		end

		for _, child in ipairs(hitPart:GetChildren()) do
			if child:IsA("Attachment") then child:Destroy() end
		end

		hitPart:SetAttribute("IsAmputated", true)
		hitPart.CanCollide = true

		-- Кровавый эффект
		task.spawn(function()
			local bloodEmitter = Instance.new("ParticleEmitter")
			bloodEmitter.Texture = "rbxassetid://5277611253"
			bloodEmitter.Rate = 100
			bloodEmitter.Lifetime = NumberRange.new(0.5, 1.5)
			bloodEmitter.Speed = NumberRange.new(10, 20)
			bloodEmitter.SpreadAngle = Vector2.new(45, 45)
			bloodEmitter.Color = ColorSequence.new(Color3.fromRGB(150, 0, 0))
			bloodEmitter.Size = NumberSequence.new(0.5, 0.1)
			bloodEmitter.Parent = hitPart
			bloodEmitter.Enabled = true
			task.wait(2)
			bloodEmitter.Enabled = false
		end)

		-- Отбрасываем конечность
		task.defer(function()
			hitPart.Parent = workspace
			local throwDirection = shellData.CurrentVelocity.Unit
			hitPart.AssemblyLinearVelocity = throwDirection * rng:NextNumber(RAGDOLL_IMPULSE_MIN, RAGDOLL_IMPULSE_MAX) + Vector3.new(0, 15, 0)
			hitPart.AssemblyAngularVelocity = Vector3.new(
				rng:NextNumber(-25, 25),
				rng:NextNumber(-25, 25),
				rng:NextNumber(-25, 25)
			)
			Debris:AddItem(hitPart, 7)
		end)

		-- Проверка на смерть после ампутации
		if humanoid.Health <= 0 then
			char:SetAttribute("IsDead", true)
			char:SetAttribute("NeedsRespawn", true)
		else
			triggerStun(char, CREW_STUN_DURATION)
		end
	end

	FXCore.playImpactFX("PENETRATION", hitPosition, normal, shellData.CurrentVelocity.Unit)
	return { Action = "THROUGH" }
end

return CrewDamage
