--[[
	JointRestorer
	Восстановление суставов и связей после CSG операций
]]

local JointRestorer = {}

-- Снимаем полный снимок суставов плиты до её удаления
function JointRestorer.captureSnapshot(hitPart, oldParent)
	local snapshot = {
		Attachments = {},
		Constraints = {},
		SlaveParts = {},
		NoCollisions = {},
		BasePartName = hitPart:GetAttribute("MyPhysicalBaseName")
	}

	-- 1. Запоминаем Attachment'ы
	for _, child in ipairs(hitPart:GetChildren()) do
		if child:IsA("Attachment") then
			snapshot.Attachments[child.Name] = {
				CFrame = child.CFrame,
				Axis = child.Axis,
				SecondaryAxis = child.SecondaryAxis
			}
		end
	end

	-- 2. Находим Constraint'ы (шарниры башни и т.д.)
	for _, constraint in ipairs(oldParent:GetDescendants()) do
		if constraint:IsA("Constraint") and 
			(not constraint.Attachment0 or not constraint.Attachment1 or 
				constraint.Attachment0.Parent == hitPart or constraint.Attachment1.Parent == hitPart) then
			local isAttach0 = (constraint.Attachment0 and constraint.Attachment0.Parent == hitPart)
			table.insert(snapshot.Constraints, {
				Instance = constraint,
				AttachmentName = isAttach0 and constraint.Attachment0.Name or (constraint.Attachment1 and constraint.Attachment1.Name),
				IsAttachment0 = isAttach0
			})
		end
	end

	-- 3. Запоминаем приваренные детали (ствол пушки и т.д.)
	for _, weld in ipairs(workspace:GetDescendants()) do
		if (weld:IsA("WeldConstraint") or weld:IsA("Weld")) and 
			(weld.Part0 == hitPart or weld.Part1 == hitPart) then
			local slavePart = (weld.Part0 == hitPart) and weld.Part1 or weld.Part0
			if slavePart and slavePart ~= hitPart and slavePart.Parent then
				table.insert(snapshot.SlaveParts, slavePart)
			end
		end
	end

	-- 4. Запоминаем NoCollisionConstraint'ы
	for _, ncc in ipairs(workspace:GetDescendants()) do
		if ncc:IsA("NoCollisionConstraint") and 
			(ncc.Part0 == hitPart or ncc.Part1 == hitPart) then
			local otherPart = (ncc.Part0 == hitPart) and ncc.Part1 or ncc.Part0
			if otherPart and otherPart ~= hitPart and otherPart.Parent then
				table.insert(snapshot.NoCollisions, otherPart)
			end
		end
	end

	return snapshot
end

-- Восстанавливаем все связи в новом Union
function JointRestorer.restoreAllJoints(newUnion, snapshot, neighborParent)
	if not newUnion or not newUnion.Parent then return end

	-- 1. Воскрешаем Attachment'ы
	local createdAttachments = {}
	for attName, attData in pairs(snapshot.Attachments) do
		local newAtt = Instance.new("Attachment")
		newAtt.Name = attName
		newAtt.CFrame = attData.CFrame
		newAtt.Axis = attData.Axis
		newAtt.SecondaryAxis = attData.SecondaryAxis
		newAtt.Parent = newUnion
		createdAttachments[attName] = newAtt
	end

	-- 2. Переподключаем Constraint'ы
	for _, jointData in ipairs(snapshot.Constraints) do
		local targetAtt = createdAttachments[jointData.AttachmentName]
		if targetAtt and jointData.Instance and jointData.Instance.Parent then
			if jointData.IsAttachment0 then
				jointData.Instance.Attachment0 = targetAtt
			else
				jointData.Instance.Attachment1 = targetAtt
			end
		end
	end

	-- 3. Привариваем обратно slave части (ствол пушки)
	for _, slavePart in ipairs(snapshot.SlaveParts) do
		if slavePart and slavePart.Parent then
			local slaveWeld = Instance.new("WeldConstraint")
			slaveWeld.Name = "Weld_Restored_" .. slavePart.Name
			slaveWeld.Part0 = newUnion
			slaveWeld.Part1 = slavePart
			slaveWeld.Parent = newUnion
		end
	end

	-- 4. Воскрешаем NoCollisionConstraint'ы
	for _, otherPart in ipairs(snapshot.NoCollisions) do
		if otherPart and otherPart.Parent then
			local newNCC = Instance.new("NoCollisionConstraint")
			newNCC.Name = "NCC_Restored_" .. otherPart.Name
			newNCC.Part0 = newUnion
			newNCC.Part1 = otherPart
			newNCC.Parent = newUnion
		end
	end
end

return JointRestorer
