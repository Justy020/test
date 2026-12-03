-- TankDetector (ModuleScript)
-- Единая утилита для определения: находится ли игрок внутри танка.
-- Раньше этот код дублировался в 4 местах:
--   TankAudio.lua, Contusion.lua, Gun.lua, SoundFX.lua (сервер)
--
-- Использование:
--   local TankDetector = require(ReplicatedStorage.ClientModules.TankDetector)
--   local inside, tankModel = TankDetector.check(character)

local TankDetector = {}

-- Расстояния проверки (в студах)
local HULL_XZ_RADIUS  = 12
local HULL_Y_RADIUS   = 5
local TURRET_XZ_RADIUS = 10
local TURRET_Y_RADIUS  = 4

-- Проверить один конкретный character
function TankDetector.check(character)
	if not character then return false, nil end

	local rootPart = character:FindFirstChild("HumanoidRootPart")
	if not rootPart then return false, nil end

	for _, model in ipairs(workspace:GetChildren()) do
		if not (model:IsA("Model") and model:FindFirstChild("Turret_Section")) then
			continue
		end

		-- Hull
		local hull = model:FindFirstChild("Hull_Section")
		if hull then
			local base = hull:FindFirstChild("Hull_Base") or hull:FindFirstChildOfClass("BasePart")
			if base then
				local rel  = base.CFrame:PointToObjectSpace(rootPart.Position)
				local dist = Vector3.new(rel.X, 0, rel.Z).Magnitude
				if dist < HULL_XZ_RADIUS and math.abs(rel.Y) < HULL_Y_RADIUS then
					return true, model
				end
			end
		end

		-- Turret
		local turret = model:FindFirstChild("Turret_Section")
		if turret then
			local base = turret:FindFirstChild("Turret_Base") or turret:FindFirstChildOfClass("BasePart")
			if base then
				local rel  = base.CFrame:PointToObjectSpace(rootPart.Position)
				local dist = Vector3.new(rel.X, 0, rel.Z).Magnitude
				if dist < TURRET_XZ_RADIUS and math.abs(rel.Y) < TURRET_Y_RADIUS then
					return true, model
				end
			end
		end
	end

	return false, nil
end

-- Удобная обёртка для LocalPlayer
function TankDetector.checkLocalPlayer()
	local Players = game:GetService("Players")
	local player  = Players.LocalPlayer
	return TankDetector.check(player.Character)
end

return TankDetector
