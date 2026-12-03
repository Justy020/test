local cannonBall = Instance.new("Part")
cannonBall.Size = Vector3.new(2,2,2)
cannonBall.BrickColor = BrickColor.new(20) 
cannonBall.BottomSurface = 0
cannonBall.TopSurface = 0
cannonBall.Name = "Cannon Shot"
cannonBall.CanCollide = false


function fire()
	
	local missile = Instance.new("Part")	

	local spawnPos = script.Parent.Parent.Turret.CFrame * Vector3.new(6, 0, 0)

	local sped = 300

	local v = script.Parent.Parent.Turret.CFrame:vectorToWorldSpace(Vector3.new(sped + 0,0,0))
	
	local missile = cannonBall:clone()

	missile.Position = spawnPos
	missile.Velocity = v


	
	local new_script = script.Parent.CannonBall:clone()
	new_script.Disabled = false
	new_script.Parent = missile


	local creator_tag = Instance.new("ObjectValue")
	creator_tag.Value = player
	creator_tag.Name = "creator"
	creator_tag.Parent = missile
	


	missile.Parent = game.Workspace

end

while true do 
	wait(0.5)
	if (script.Parent.Parent.Reload.Value == 1) then
		fire()
		script.Parent.BrickColor = BrickColor.new("Really red")
		wait(3)
                script.Parent.Parent.Reload.Value = 0
		script.Parent.BrickColor = BrickColor.new("Earth green")
	end
end
