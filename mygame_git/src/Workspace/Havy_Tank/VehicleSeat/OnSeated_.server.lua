-- made by Weeve. for all of you lamo scripters out there, can you at least leave my name here?
-- don't edit anything here
seat = script.Parent

function onChildAdded(part)
	if (part.className == "Weld") then
		while true do
			welde = seat:FindFirstChild("SeatWeld")

			if (welde ~= nil) then
				sitted = welde.Part1.Parent
			end

			if (sitted.Name ~= script.Parent.Owner.Value) then
				if (script.Parent.Owner.Value == "NoOne") then
					script.Parent.Owner.Value = sitted.Name
					print ("sitted steal")
				else
					print ("stolen!!")
					shipstealer = game.Workspace:FindFirstChild(sitted.Name)
					if (shipstealer ~= nil) then
						shipstealer.Humanoid.Jump=true
					end
				end
			end


			wait(0.2)

			if (welde == nil) then
				print("BreakLoop")
				script.Parent.Owner.Value = "NoOne"
			break end
		end
	end
end

--while true do
--	wait(0.5)
--	script.Parent.Parent.Name=script.Parent.Owner.Value .. "'s Ship"
--end
seat.ChildAdded:connect(onChildAdded)
--Weeve