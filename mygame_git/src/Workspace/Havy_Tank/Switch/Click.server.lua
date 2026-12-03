function OnClick()
	reload = script.Parent.Parent.Reload.Value
	if  (reload == 0) then

		script.Parent.Parent.Reload.Value = 1

	end
end

script.Parent.ClickDetector.MouseClick:connect(OnClick)



