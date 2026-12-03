ball = script.Parent
damage = 100
shipdamage = 2
function onTouched(hit)
	print("Hit!")
	a = hit.Parent:GetChildren()
	for i = 1, #a do
		if (a[i].className == "Model") then
			life = a[i]:FindFirstChild("Ship")
			if (life ~= nil)then
				life.WalkSpeed = life.WalkSpeed - 2
				print("damaged!")
				connection:disconnect()
				ball.Parent = nil
			end
		end
	end

	local humanoid = hit.Parent:findFirstChild("Humanoid")
	if humanoid~=nil then
		tagHumanoid(humanoid)
		humanoid.Health = humanoid.Health - damage
		wait(2)
		untagHumanoid(humanoid)
		connection:disconnect()
	end


		explosion = Instance.new("Explosion")
		explosion.BlastRadius = 5
		explosion.BlastPressure = 100000
		explosion.Position = script.Parent.Position
		explosion.Parent = game.Workspace
		wait(2)
		connection:disconnect()
		ball.Parent = nil

end

function tagHumanoid(humanoid)
	-- todo: make tag expire
	local tag = ball:findFirstChild("creator")
	if tag ~= nil then
		local new_tag = tag:clone()
		new_tag.Parent = humanoid
	end
end


function untagHumanoid(humanoid)
	if humanoid ~= nil then
		local tag = humanoid:findFirstChild("creator")
		if tag ~= nil then
			tag.Parent = nil
		end
	end
end

connection = ball.Touched:connect(onTouched)

r = game:service("RunService")
t, s = r.Stepped:wait()
d = t + 5.0 - s
while t < d do
	t = r.Stepped:wait()
end

ball.Parent = nil