-- CrosshairController (ModuleScript)
-- Единый прицел. Заменяет crosshair.lua (LocalScript).
-- Подключается через require из CameraSystem и CarrySystem.
--
-- API:
--   CrosshairController.setVisible(bool)
--   CrosshairController.setActive(bool)   -- подсветка при наведении

local Players = game:GetService("Players")

local CrosshairController = {}

local sg   = nil
local dot  = nil
local inited = false

local function init()
	if inited then return end
	inited = true

	local player = Players.LocalPlayer
	sg = Instance.new("ScreenGui")
	sg.Name           = "CustomCrosshair"
	sg.ResetOnSpawn   = false
	sg.IgnoreGuiInset = true
	sg.Parent         = player:WaitForChild("PlayerGui")

	dot = Instance.new("Frame")
	dot.Size                    = UDim2.new(0, 6, 0, 6)
	dot.AnchorPoint             = Vector2.new(0.5, 0.5)
	dot.Position                = UDim2.new(0.5, 0, 0.5, 0)
	dot.BackgroundColor3        = Color3.fromRGB(180, 180, 180)
	dot.BackgroundTransparency  = 0.5
	dot.BorderSizePixel         = 0
	dot.Parent                  = sg

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent       = dot
end

function CrosshairController.setVisible(visible)
	init()
	sg.Enabled = visible
end

function CrosshairController.setActive(active)
	init()
	if not sg.Enabled then return end
	if active then
		dot.BackgroundColor3       = Color3.fromRGB(255, 255, 255)
		dot.BackgroundTransparency = 0.1
		dot.Size                   = UDim2.new(0, 8, 0, 8)
	else
		dot.BackgroundColor3       = Color3.fromRGB(180, 180, 180)
		dot.BackgroundTransparency = 0.5
		dot.Size                   = UDim2.new(0, 6, 0, 6)
	end
end

-- Обратная совместимость с _G (на случай если старый код ещё где-то использует)
_G.SetCrosshairVisible = CrosshairController.setVisible
_G.SetCrosshairActive  = CrosshairController.setActive

return CrosshairController
