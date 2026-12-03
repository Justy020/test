--[[
	RespawnCore Manager
	Мониторит смерть персонажей и организует мгновенный респаун.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RespawnCoreFolder = script.Parent

local CorpseFactory = require(RespawnCoreFolder:WaitForChild("CorpseFactory"))
local SpawnLocationFinder = require(RespawnCoreFolder:WaitForChild("SpawnLocationFinder"))

local Manager = {}
local RESPAWN_DELAY = 0.1

-- 🔥 ЖЕЛЕЗОБЕТОННАЯ ИНИЦИАЛИЗАЦИЯ REMOTEEVENT
local RespawnEvent = ReplicatedStorage:FindFirstChild("RespawnEvent")
if not RespawnEvent then
	RespawnEvent = Instance.new("RemoteEvent")
	RespawnEvent.Name = "RespawnEvent"
	RespawnEvent.Parent = ReplicatedStorage
end

local processing: { [Model]: boolean } = {}
local initialized = false

local function tryHandleDeath(player: Player, character: Model)
	if processing[character] then return end
	if not character.Parent then return end
	if character:GetAttribute("IsDead") ~= true then return end
	if character:GetAttribute("NeedsRespawn") ~= true then return end

	processing[character] = true
	Manager.handleDeath(player, character)
end

function Manager.monitorCharacter(player: Player, character: Model)
	character:GetAttributeChangedSignal("NeedsRespawn"):Connect(function()
		tryHandleDeath(player, character)
	end)
	character:GetAttributeChangedSignal("IsDead"):Connect(function()
		tryHandleDeath(player, character)
	end)

	-- 🔥 Ловим любую смерть (осколки, падение и т.д.)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.Died:Connect(function()
			if not character:GetAttribute("IsDead") then
				character:SetAttribute("IsDead", true)
			end
			if not character:GetAttribute("NeedsRespawn") then
				character:SetAttribute("NeedsRespawn", true)
			end
			tryHandleDeath(player, character)
		end)
	end

	if character:GetAttribute("NeedsRespawn") == true and character:GetAttribute("IsDead") == true then
		task.defer(function() tryHandleDeath(player, character) end)
	end
end

function Manager.handleDeath(player: Player, character: Model)
	local startTime = tick()
	print(string.format("[RESPAWN] Death detected: %s at %.2f", player.Name, startTime))

	local deathCFrame: CFrame? = nil
	local root = character:FindFirstChild("HumanoidRootPart") or character.PrimaryPart
	if root and root:IsA("BasePart") then
		deathCFrame = root.CFrame
	end

	task.wait(RESPAWN_DELAY)

	if not character or not character.Parent then
		warn(string.format("[RESPAWN] Character gone before corpse creation for %s", player.Name))
	else
		local ok, corpse = pcall(function()
			return CorpseFactory.createCorpse(character)
		end)
		if not ok then
			warn(string.format("[RESPAWN] ERROR: CorpseFactory threw for %s: %s", player.Name, tostring(corpse)))
		elseif corpse then
			print("[RESPAWN] Corpse created")
		end
	end

	if not player.Parent then
		warn(string.format("[RESPAWN] Player %s left during respawn, aborting", player.Name))
		return
	end

	Manager.respawnPlayer(player, startTime, deathCFrame)
end

function Manager.respawnPlayer(player: Player, startTime: number, deathCFrame: CFrame?)
	local success = pcall(function()
		(player :: any):LoadCharacter()
	end)

	if not success then
		warn(string.format("[RESPAWN] LoadCharacter failed for %s, retrying...", player.Name))
		task.wait(0.5)
		success = pcall(function()
			(player :: any):LoadCharacter()
		end)
		if not success then
			warn(string.format("[RESPAWN] ERROR: LoadCharacter retry failed for %s", player.Name))
			return
		end
	end

	local newCharacter = player.Character or player.CharacterAdded:Wait()
	newCharacter:SetAttribute("IsDead", nil)
	newCharacter:SetAttribute("NeedsRespawn", nil)

	RunService.Heartbeat:Wait()

	local spawnCFrame = SpawnLocationFinder.getSpawnLocation(deathCFrame)
	local hrp = newCharacter:WaitForChild("HumanoidRootPart", 5)

	if hrp and hrp:IsA("BasePart") then
		newCharacter:PivotTo(spawnCFrame)
	end

	local totalTime = tick() - startTime
	print(string.format("[RESPAWN] Respawn complete for %s in %.3f seconds", player.Name, totalTime))

	-- 🔥 Отправляем сигнал клиенту для звука
	-- Добавлена проверка player.Parent на случай, если игрок вышел ровно в этот момент
	if player and player.Parent and RespawnEvent then
		RespawnEvent:FireClient(player)
	end
end

function Manager.initialize()
	if initialized then return end
	initialized = true

	local function onPlayer(player: Player)
		player.CharacterAdded:Connect(function(character)
			Manager.monitorCharacter(player, character)
		end)
		if player.Character then
			Manager.monitorCharacter(player, player.Character)
		end
	end

	Players.PlayerAdded:Connect(onPlayer)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayer(player)
	end

	print("[RESPAWN] Manager initialized, monitoring", #Players:GetPlayers(), "players")
end

return Manager