local character = script.Parent

-- МГНОВЕННЫЙ ЧИСТИЛЬЩИК ПЕРСОНАЖА ПРИ СПАВНЕ
character.ChildAdded:Connect(function(child)
	-- Если на персонажа пытается нацепиться шляпа, волосы или кастомная одежда-аксессуар
	if child:IsA("Accessory") or child:IsA("Hat") then
		task.defer(function()
			child:Destroy() -- Уничтожаем её на уровне сервера без следа
		end)
	end
end)

-- Пробегаемся по уже надетым вещам на всякий случай
for _, child in ipairs(character:GetChildren()) do
	if child:IsA("Accessory") or child:IsA("Hat") then
		child:Destroy()
	end
end

print("внешность [CREW_CLEANER] Все мешающие аксессуары и волосы аватара успешно удалены для лучшего обзора!")
