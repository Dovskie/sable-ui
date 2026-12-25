-- Sable · overlay/Popover.lua
-- One popover at a time, anchored under a control or placed at a screen point,
-- rendered in the top-level popover layer.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator

local Popover = {}

local function present(win, width, height, anchor, placeX, placeY, onClose)
	Popover.close(win)

	local layer = win.layers and win.layers.popover
	if not layer then
		return nil
	end
	layer.Visible = true

	local s = win.scale or 1
	local rw, rh = width * s, height * s

	local panel = Creator.New("Frame", {
		Name = "Popover",
		Size = UDim2.fromOffset(width, height),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
		Theme = { BackgroundColor3 = "surface2" },
		Parent = layer,
	})
	Creator.corner(panel, 9)
	Creator.stroke(panel, 1, "line", "lineT")
	Creator.New("UIScale", {
		Scale = s,
		Parent = panel,
	})

	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)

	if anchor then
		local ok, pos, size = pcall(function()
			return anchor.AbsolutePosition, anchor.AbsoluteSize
		end)
		if not ok then
			panel:Destroy()
			layer.Visible = false
			return nil
		end
		local gap = 6 * s
		local x = pos.X + size.X - rw
		local y = pos.Y + size.Y + gap
		if y + rh > viewport.Y - 8 then
			y = pos.Y - rh - gap
		end
		if y < 8 then
			y = 8
		end
		x = Util.clamp(x, 8, math.max(8, viewport.X - rw - 8))
		panel.Position = UDim2.fromOffset(x, y)
	else
		local x = placeX or 0
		local y = placeY or 0
		-- Context menus open at the pointer and flip when near the viewport edge.
		if x + rw > viewport.X - 8 then
			x = x - rw
		end
		if y + rh > viewport.Y - 8 then
			y = y - rh
		end
		x = Util.clamp(x, 8, math.max(8, viewport.X - rw - 8))
		y = Util.clamp(y, 8, math.max(8, viewport.Y - rh - 8))
		panel.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
	end

	local state = { panel = panel, anchor = anchor, onClose = onClose }
	win._popover = state

	-- Keep anchored/context popovers from floating detached over other rows when the
	-- active tab scrolls.
	local tab = win.activeTab
	if tab and tab.Scroll and tab.Scroll.GetPropertyChangedSignal then
		local ok, conn = pcall(function()
			return tab.Scroll:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
				if win._popover == state then
					Popover.close(win)
				end
			end)
		end)
		if ok and conn then
			state.scrollConn = conn
		end
	end
	return panel
end

function Popover.show(win, anchor, width, height, onClose)
	return present(win, width, height, anchor, nil, nil, onClose)
end

-- Free-positioned popover at screen coordinates (used by the element context menu).
function Popover.showAt(win, x, y, width, height, onClose)
	return present(win, width, height, nil, x, y, onClose)
end

function Popover.close(win)
	local current = win._popover
	if not current then
		return
	end
	win._popover = nil
	if current.scrollConn then
		pcall(function()
			current.scrollConn:Disconnect()
		end)
		current.scrollConn = nil
	end
	if current.panel then
		pcall(function()
			current.panel:Destroy()
		end)
	end
	if win.layers and win.layers.popover then
		win.layers.popover.Visible = false
	end
	if current.onClose then
		pcall(current.onClose)
	end
end

function Popover.isOpen(win)
	return win._popover ~= nil
end

Sable.Popover = Popover
