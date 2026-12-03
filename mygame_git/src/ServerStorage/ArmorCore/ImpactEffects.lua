local Debris = game:GetService("Debris")
local ImpactEffects = {}

-- Кешируем генератор случайных чисел
local rng = Random.new()

-- Создаёт дым из пробоины
function ImpactEffects.createSmoke(union, position)
	task.spawn(function()
		local smokeAttachment = Instance.new("Attachment")
		local localHitPos = union.CFrame:PointToObjectSpace(position)
		smokeAttachment.Position = localHitPos
		smokeAttachment.Parent = union

		local smoke = Instance.new("ParticleEmitter")
		smoke.Texture = "rbxasset://textures/particles/smoke_main.dds"
		smoke.Rate = 15
		smoke.Lifetime = NumberRange.new(2, 3)
		smoke.Speed = NumberRange.new(3, 7)
		smoke.SpreadAngle = Vector2.new(30, 30)
		smoke.Color = ColorSequence.new(Color3.fromRGB(100, 100, 100))
		smoke.Size = NumberSequence.new(0.5, 2)
		smoke.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.5),
			NumberSequenceKeypoint.new(1, 1)
		})
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-50, 50)
		smoke.Parent = smokeAttachment

		task.wait(5) -- дымит 5 секунд
		smoke.Enabled = false
		Debris:AddItem(smokeAttachment, 3)
	end)
end

-- Создаёт осколки брони
function ImpactEffects.createDebris(position, armorColor, armorMaterial)
	task.spawn(function()
		for i = 5, 20 do
			local fragment = Instance.new("Part")
			fragment.Size = Vector3.new(0.15, 0.15, 0.15)
			fragment.Color = armorColor
			fragment.Material = armorMaterial
			fragment.Position = position + Vector3.new(
				rng:NextNumber(-0.3, 0.3),
				rng:NextNumber(-0.3, 0.3),
				rng:NextNumber(-0.3, 0.3)
			)
			fragment.Anchored = false
			fragment.CanCollide = true
			fragment.Parent = workspace

			-- Разбрасываем во все стороны
			local spreadDirection = Vector3.new(
				rng:NextNumber(-1, 1),
				rng:NextNumber(-0.5, 1),
				rng:NextNumber(-1, 1)
			).Unit

			fragment.AssemblyLinearVelocity = spreadDirection * rng:NextNumber(20, 40)
			fragment.AssemblyAngularVelocity = Vector3.new(
				rng:NextNumber(-10, 10),
				rng:NextNumber(-10, 10),
				rng:NextNumber(-10, 10)
			)

			Debris:AddItem(fragment, 30) -- осколки живут 10 секунд
		end
	end)
end

return ImpactEffects
