local casing = script.Parent -- Это сама гильза AP_Casing

-- ИДЕМ СТРОГО ПО ТВОЕМУ ПУТИ: ищем Union, а внутри него — Smoke
local union = casing:WaitForChild("Union", 2) -- Ждем появления Union в мире
if union then
	local smoke = union:WaitForChild("Smoke", 2) -- Находим твой Smoke

	if smoke then
		-- МГНОВЕННЫЙ СТАРТ: Включаем дым сразу в момент появления гильзы в мире!
		smoke.Enabled = true 

		-- Теперь гильза стоит 2 секунды в затворе, а потом вылетает. 
		-- Даем дыму красиво идти в общей сложности 3.5 секунды, чтобы он не кончился раньше времени.
		task.wait(2)

		if smoke then
			smoke.Enabled = false -- Тушим дым, когда гильза уже окончательно отлетела и упала
		end
	end
end
