MaxSpeed=0 -- changing this does nothing

function constant(engine)
	engine.BodyVelocity.velocity=engine.CFrame.lookVector*MaxSpeed -- deffinitley leave alone

end

function check()
	if (script.Parent.Throttle==1) then

		MaxSpeed=40 -- change for speed
		script.Parent.BodyVelocity.maxForce=Vector3.new(5e+005,0, 5e+005)

	elseif(script.Parent.Throttle==-1) then

		MaxSpeed=-40 -- change for speed in reverse
		script.Parent.BodyVelocity.maxForce=Vector3.new(5e+005, 0, 5e+005)
	elseif(script.Parent.Throttle==0) then
		script.Parent.BodyVelocity.maxForce=Vector3.new(0,0,0)
	end

	if(script.Parent.Throttle== 0) then
		MaxSpeed= 0 -- leave alone
	end

	if (script.Parent.Steer==-1) then

		script.Parent.Turn.angularvelocity=Vector3.new(0,1,0) -- leave alone

	elseif (script.Parent.Steer==1) then

		script.Parent.Turn.angularvelocity=Vector3.new(0,-1,0) -- leave alone

	elseif (script.Parent.Steer==0) then

		script.Parent.Turn.angularvelocity=Vector3.new(0,0,0) -- leave alone

	end
end

while true do
	wait()
	check()
	constant(script.Parent)
end


