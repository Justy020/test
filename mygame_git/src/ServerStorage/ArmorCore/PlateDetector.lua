--[[
	PlateDetector
	Обнаруживает соседние плиты брони для одновременной резки
]]

local PlateDetector = {}

-- Константы
local CYLINDER_KNIFE_LENGTH = 3.5
local BALL_KNIFE_SIZE = 0.9
local RADIUS_SEARCH = (CYLINDER_KNIFE_LENGTH / 2) + 0.5

-- Кеш для OverlapParams
local overlapParamsCache = {}

-- Находит все плиты рядом с точкой попадания
function PlateDetector.findNearbyPlates(hitPart, position)
	local parent = hitPart.Parent
	if not parent then return {hitPart} end

	-- Переиспользуем OverlapParams
	local overlapParams = overlapParamsCache[parent]
	if not overlapParams then
		overlapParams = OverlapParams.new()
		overlapParams.FilterType = Enum.RaycastFilterType.Include
		overlapParams.FilterDescendantsInstances = {parent}
		overlapParamsCache[parent] = overlapParams
	end

	-- Ищем плиты в радиусе
	local nearbyParts = workspace:GetPartBoundsInRadius(position, RADIUS_SEARCH, overlapParams)
	local armorPlates = {}

	local baseLook = hitPart.CFrame.LookVector
	local abs = math.abs

	for _, part in ipairs(nearbyParts) do
		if part:GetAttribute("Thickness") then
			local distanceToHit = (part.Position - position).Magnitude

			-- Проверяем близость и параллельность
			if distanceToHit < RADIUS_SEARCH then
				local partLook = part.CFrame.LookVector
				local dot = baseLook:Dot(partLook)

				-- Плиты параллельны или очень близко
				if abs(abs(dot) - 1) < 0.01 or distanceToHit < (BALL_KNIFE_SIZE + 0.3) then
					table.insert(armorPlates, part)
				end
			end
		end
	end

	-- Гарантируем что hitPart в списке
	if #armorPlates == 0 then
		table.insert(armorPlates, hitPart)
	elseif not table.find(armorPlates, hitPart) then
		table.insert(armorPlates, hitPart)
	end

	return armorPlates
end

return PlateDetector
