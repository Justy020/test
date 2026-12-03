--[[
	SpawnLocationFinder
	Приоритет: любая SpawnLocation в workspace (рекурсивно) → позиция смерти → дефолт.
]]

local SpawnLocationFinder = {}
local DEFAULT_SPAWN_POSITION = Vector3.new(0, 15, 0)

-- Ищет все SpawnLocation рекурсивно по workspace
function SpawnLocationFinder.findAllSpawns(): { SpawnLocation }
	local list = {}
	for _, descendant in ipairs(workspace:GetDescendants()) do
		if descendant:IsA("SpawnLocation") then
			table.insert(list, descendant)
		end
	end
	return list
end

function SpawnLocationFinder.getSpawnLocation(deathCFrame: CFrame?): CFrame
	local spawns = SpawnLocationFinder.findAllSpawns()
	if #spawns > 0 then
		local chosen = spawns[math.random(1, #spawns)]
		-- Приподнимаем на 5 studs, чтобы не спавниться внутри пола
		return chosen.CFrame + Vector3.new(0, 5, 0)
	end

	if deathCFrame then
		return deathCFrame + Vector3.new(0, 3, 0)
	end

	return CFrame.new(DEFAULT_SPAWN_POSITION)
end

return SpawnLocationFinder