--[[
	🤲 ARMS - Удержание рук на органах управления
	
	Механика:
	- Удерживает руки в дефолтной позе посадки
	- В будущем: IKControls для рычагов/штурвалов
--]]

local Arms = {}
Arms.__index = Arms

function Arms.new(bodyController)
	local self = setmetatable({}, Arms)

	self.body = bodyController
	self.character = bodyController.character
	self.leftShoulder = bodyController.leftShoulder
	self.rightShoulder = bodyController.rightShoulder

	-- Оригинальные C0
	self.originalLeftC0 = self.leftShoulder and self.leftShoulder.C0 or CFrame.new()
	self.originalRightC0 = self.rightShoulder and self.rightShoulder.C0 or CFrame.new()

	self.isActive = false

	return self
end

function Arms:start()
	if self.isActive then return end
	self.isActive = true

	print("🤲 [ARMS] Руки на органах управления (дефолтная поза)")

	-- Пока просто держим дефолтную позу посадки Roblox
	-- TODO: IKControls для рычагов
end

function Arms:stop()
	if not self.isActive then return end
	self.isActive = false

	-- Возврат к оригинальной позе
	if self.leftShoulder and self.leftShoulder.Parent then
		self.leftShoulder.C0 = self.originalLeftC0
	end
	if self.rightShoulder and self.rightShoulder.Parent then
		self.rightShoulder.C0 = self.originalRightC0
	end
end

function Arms:destroy()
	self:stop()
	self.body = nil
	self.character = nil
end

return Arms
