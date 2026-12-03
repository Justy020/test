--[[
	🦵 LEGS - Удержание ног на педалях
	
	Механика:
	- Удерживает ноги в дефолтной позе посадки R6
--]]

local Legs = {}
Legs.__index = Legs

function Legs.new(bodyController)
	local self = setmetatable({}, Legs)

	self.body = bodyController
	self.character = bodyController.character
	self.leftHip = bodyController.leftHip
	self.rightHip = bodyController.rightHip

	-- Оригинальные C0
	self.originalLeftC0 = self.leftHip and self.leftHip.C0 or CFrame.new()
	self.originalRightC0 = self.rightHip and self.rightHip.C0 or CFrame.new()

	self.isActive = false

	return self
end

function Legs:start()
	if self.isActive then return end
	self.isActive = true

	print("🦵 [LEGS] Ноги на педалях (дефолтная поза)")

	-- Дефолтная поза посадки Roblox (90° в коленях)
end

function Legs:stop()
	if not self.isActive then return end
	self.isActive = false

	-- Возврат к оригинальной позе
	if self.leftHip and self.leftHip.Parent then
		self.leftHip.C0 = self.originalLeftC0
	end
	if self.rightHip and self.rightHip.Parent then
		self.rightHip.C0 = self.originalRightC0
	end
end

function Legs:destroy()
	self:stop()
	self.body = nil
	self.character = nil
end

return Legs
