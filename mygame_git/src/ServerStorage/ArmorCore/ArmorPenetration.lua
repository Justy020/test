--[[
	ArmorPenetration
	Расчёт пробития брони, углов и рикошетов
]]

local ArmorPenetration = {}

-- Кешируем math функции
local acos = math.acos
local max = math.max
local clamp = math.clamp
local DEG_CONVERSION = 180 / math.pi
local MIN_DOT = 0.08
local RICOCHET_ANGLE = 45 -- ВРЕМЕННО для теста! (было 70)
local GOD_SHELL_THRESHOLD = 999

function ArmorPenetration.calculateImpact(nominalThickness, velocity, normal, currentPenetration)
	local bulletDirection = velocity.Unit

	-- Расчёт угла попадания
	local dotProduct = bulletDirection:Dot(-normal)
	local clampedDot = clamp(dotProduct, -1, 1)
	local angleRad = acos(clampedDot)
	local angleDeg = angleRad * DEG_CONVERSION

	-- Расчёт эффективной брони
	local effectiveArmor = nominalThickness / max(clampedDot, MIN_DOT)
	local verdict = "NON_PENETRATION"

	-- DEBUG: показываем угол попадания
	print(string.format("🎯 [RICOCHET_CHECK] Угол: %.1f° | Пробитие: %d | Броня: %d", angleDeg, currentPenetration, nominalThickness))

	-- ВАЖНО: проверяем рикошет ПЕРЕД пробитием!
	if angleDeg > RICOCHET_ANGLE then
		-- Угол слишком крутой = рикошет
		verdict = "RICOCHET"
		print("   🎾 РИКОШЕТ! (крутой угол)")
	elseif currentPenetration >= effectiveArmor then
		verdict = "PENETRATION"
		print("   ✅ ПРОБИЛ!")
	else
		print("   ❌ НЕ ПРОБИЛ (вмятина)")
	end

	-- Снаряд Бога всегда пробивает
	if currentPenetration >= GOD_SHELL_THRESHOLD then
		verdict = "PENETRATION"
		effectiveArmor = nominalThickness
	end

	return {
		Verdict = verdict,
		EffectiveArmor = effectiveArmor,
		AngleDeg = angleDeg,
		BulletDirection = bulletDirection
	}
end

return ArmorPenetration
