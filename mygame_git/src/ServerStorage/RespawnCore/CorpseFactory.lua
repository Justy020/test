local Debris = game:GetService("Debris")
local RunService = game:GetService("RunService")

local CorpseFactory = {}
local CORPSE_LIFETIME = 30

function CorpseFactory.createCorpse(character)
	if not character or not character.Parent then return nil end
	if not character.Archivable then character.Archivable = true end

	local corpse = character:Clone()
	if not corpse then return nil end

	corpse.Name = "Corpse"

	-- Удаляем скрипты
	for _, descendant in ipairs(corpse:GetDescendants()) do
		if descendant:IsA("Script") or descendant:IsA("LocalScript") or descendant:IsA("ModuleScript") then
			descendant:Destroy()
		end
	end

	-- Настраиваем Humanoid (скрываем UI и отключаем его логику)
	local humanoid = corpse:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.PlatformStand = true
		humanoid.AutoRotate = false
		humanoid.EvaluateStateMachine = false -- Отключаем сброс коллизии
		humanoid:ChangeState(Enum.HumanoidStateType.Physics)
	end

	-- Ставим в мир
	corpse.Parent = workspace

	-- 🔥 ЖЕЛЕЗОБЕТОННЫЙ ФИКС: принудительно держим коллизию каждый кадр
	local conn
	conn = RunService.Stepped:Connect(function()
		if not corpse.Parent then
			conn:Disconnect()
			return
		end

		for _, part in ipairs(corpse:GetDescendants()) do
			if part:IsA("BasePart") then
				-- HRP отключаем, чтобы труп не парил и не застревал
				if part.Name == "HumanoidRootPart" then
					part.CanCollide = false
				else
					part.CanCollide = true
				end
			end
		end
	end)

	corpse.Destroying:Connect(function()
		if conn then conn:Disconnect() end
	end)

	Debris:AddItem(corpse, CORPSE_LIFETIME)
	return corpse
end

return CorpseFactory