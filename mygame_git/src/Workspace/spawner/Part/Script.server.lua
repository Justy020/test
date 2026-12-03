local button = script.Parent
local clickDetector = button:WaitForChild("ClickDetector")
local serverStorage = game:GetService("ServerStorage")

-- Ищем шаблон танка в ServerStorage
local tankTemplate = serverStorage:WaitForChild("tank") 

-- Получаем координаты из атрибута кнопки
local spawnPosition = button:GetAttribute("SpawnPos") or Vector3.new(167.483, 107.293, -134.037)

-- Переменная, которая будет хранить ссылку на текущий заспавненный танк
local currentTank = nil

local function spawnTank(player)
	-- Проверяем: если старый танк существует, удаляем его
	if currentTank and currentTank.Parent then
		currentTank:Destroy()
	end

	-- Создаем копию нового танка
	local newTank = tankTemplate:Clone()

	-- Берём оригинальный поворот танка из ServerStorage
	local templateRotation = tankTemplate:GetPivot().Rotation

	-- Соединяем нужную позицию и оригинальный поворот
	local finalCFrame = CFrame.new(spawnPosition) * templateRotation

	-- Перемещаем танк на место с правильным поворотом
	newTank:PivotTo(finalCFrame)

	-- Спавним в мире
	newTank.Parent = workspace

	-- Запоминаем этот танк, чтобы удалить его при следующем нажатии
	currentTank = newTank
end

clickDetector.MouseClick:Connect(spawnTank)
