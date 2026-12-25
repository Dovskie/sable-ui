-- Sable · overlay/ContextMenu.lua
-- Element context menu (F-15): right-click or touch long-press on any element row
-- opens a small menu with Reset to default, Copy flag and Reveal in tab.
-- Keyboard: Up/Down move, Enter/Space activate, Esc closes. Rendered through the
-- shared popover layer so outside clicks close it.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator

local ContextMenu = {}

local MENU_W = 196
local ITEM_H = 28
local ITEM_HT = 36
local HEADER_H = 28
local HEADER_HT = 34
local LONG_PRESS = 0.5
local MOVE_TOLERANCE = 12

-- ── hit testing ──────────────────────────────────────────────────────────────

local function inside(pos, origin, size)
	return pos.X >= origin.X and pos.X <= origin.X + size.X and pos.Y >= origin.Y and pos.Y <= origin.Y + size.Y
end

-- Returns the live element row under a screen-space point, or nil.
function ContextMenu.HitTest(win, pos)
	if not win or not win._alive or not win.root or not win.root.Visible then
		return nil
	end
	local tab = win.activeTab
	if not tab then
		return nil
	end
	local s = win.scale or 1
	local rx, ry = win.root.Position.X.Offset, win.root.Position.Y.Offset
	if pos.X < rx or pos.X > rx + win.designW * s or pos.Y < ry or pos.Y > ry + win.designH * s then
		return nil
	end
	local scroll = tab.Scroll
	if scroll then
		local ok, sp, ss = pcall(function()
			return scroll.AbsolutePosition, scroll.AbsoluteSize
		end)
		if ok and sp and ss and (ss.X > 1 or ss.Y > 1) then
			if not inside(pos, sp, ss) then
				return nil
			end
		end
	end
	local elements = win.elements
	for i = #elements, 1, -1 do
		local el = elements[i]
		local section = el and el.section
		if el and el.alive and el.visible and el.Frame and el.Frame.Visible and section
			and section.tab == tab and not section.collapsed and section.Body.Visible ~= false then
			local ok, fp, fs = pcall(function()
				return el.Frame.AbsolutePosition, el.Frame.AbsoluteSize
			end)
			if ok and fp and fs and fs.X > 1 and fs.Y > 1 and inside(pos, fp, fs) then
				return el
			end
		end
	end
	return nil
end

-- ── menu state ───────────────────────────────────────────────────────────────

local Menu = {}
Menu.__index = Menu

function Menu:SetActive(index)
	local row = self.rows[index]
	if row and not row.item.enabled then
		index = 0
	end
	self.active = index
	for i, r in ipairs(self.rows) do
		local on = i == index
		local enabled = r.item.enabled
		if on then
			r.row.BackgroundColor3 = Theme.Token("accent")
			r.row.BackgroundTransparency = 0.88
			r.label.TextColor3 = Theme.Token("text")
			r.icon.ImageColor3 = Theme.Token("accent")
			if r.hint then
				r.hint.TextColor3 = Theme.Token("text2")
			end
		else
			r.row.BackgroundTransparency = 1
			r.label.TextColor3 = Theme.Token(enabled and "text2" or "text3")
			r.icon.ImageColor3 = Theme.Token("text3")
			if r.hint then
				r.hint.TextColor3 = Theme.Token("text3")
			end
		end
		local dim = enabled and 0 or 0.45
		r.label.TextTransparency = dim
		r.icon.ImageTransparency = dim
		if r.hint then
			r.hint.TextTransparency = dim
		end
	end
end

function Menu:FirstEnabled()
	for i, r in ipairs(self.rows) do
		if r.item.enabled then
			return i
		end
	end
	return 0
end

function Menu:Move(step)
	local n = #self.rows
	if n == 0 then
		return
	end
	local index = self.active
	for _ = 1, n do
		index = index + step
		if index < 1 then
			index = n
		elseif index > n then
			index = 1
		end
		if self.rows[index].item.enabled then
			self:SetActive(index)
			return
		end
	end
end

function Menu:Close()
	local win = self.win
	if win._contextMenu == self then
		win._contextMenu = nil
	end
	if win._popover and win._popover.onClose == self.onClose then
		win:ClosePopover()
	end
end

function Menu:Activate(index)
	local r = self.rows[index]
	if not r or not r.item.enabled then
		return
	end
	local win = self.win
	local el = self.el
	local id = r.item.id
	self:Close()
	if not win._alive or not el.alive then
		return
	end
	if id == "reset" then
		local ok = el:Reset(false, false)
		if ok then
			win:Notify({
				Kind = "success",
				Title = "Reset to default",
				Content = self.title,
				Duration = 1.6,
				Sticky = false,
			})
		end
	elseif id == "copy" then
		local flag = el.flag
		if type(flag) == "string" and flag ~= "" then
			Util.setClipboard(flag)
			win:Notify({
				Kind = "success",
				Title = "Flag copied",
				Content = flag,
				Duration = 1.8,
				Sticky = false,
			})
		end
	elseif id == "reveal" then
		local ok = win:JumpToElement(el, true)
		if not ok then
			win:Notify({
				Kind = "info",
				Title = "Can't reveal element",
				Content = self.title .. " is hidden right now",
				Duration = 2,
				Sticky = false,
			})
		end
	end
end

function Menu:HandleKey(input)
	if input.UserInputType ~= Enum.UserInputType.Keyboard then
		return false
	end
	local kc = input.KeyCode
	if kc == Enum.KeyCode.Down then
		self:Move(1)
		return true
	elseif kc == Enum.KeyCode.Up then
		self:Move(-1)
		return true
	elseif kc == Enum.KeyCode.Return or kc == Enum.KeyCode.KeypadEnter or kc == Enum.KeyCode.Space then
		local index = self.active > 0 and self.active or self:FirstEnabled()
		self:Activate(index)
		return true
	elseif kc == Enum.KeyCode.Escape then
		self:Close()
		return true
	end
	return false
end

-- ── open / close ─────────────────────────────────────────────────────────────

function ContextMenu.Show(win, el, x, y)
	if not win or not win._alive or win.closed or not el or not el.alive then
		return nil
	end
	if win.palette and win.palette:IsOpen() then
		return nil
	end
	local touch = win.touch == true
	local itemH = touch and ITEM_HT or ITEM_H
	local headerH = touch and HEADER_HT or HEADER_H

	local title = el.TitleLabel and el.TitleLabel.Text or (el.cfg and el.cfg.Title) or "Element"
	if type(title) ~= "string" or title == "" then
		title = tostring(el.type or "Element")
	end
	local flag = el.flag
	local hasFlag = type(flag) == "string" and flag ~= ""
	local items = {
		{ id = "reset", label = "Reset to default", icon = "rotate-ccw", enabled = el._hasDefault == true and el.locked ~= true },
		{ id = "copy", label = "Copy flag", icon = "copy", enabled = hasFlag, hint = hasFlag and flag or nil },
		{ id = "reveal", label = "Reveal in tab", icon = "crosshair", enabled = true },
	}

	local height = headerH + #items * itemH + 8
	local menu = setmetatable({
		win = win,
		el = el,
		title = title,
		items = items,
		rows = {},
		active = 0,
		itemH = itemH,
		alive = true,
	}, Menu)
	menu.onClose = function()
		menu.alive = false
		if win._contextMenu == menu then
			win._contextMenu = nil
		end
	end

	local panel = win:ShowPopoverAt(x, y, MENU_W, height, menu.onClose)
	if not panel then
		return nil
	end
	menu.panel = panel
	win._contextMenu = menu

	Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 10, 0, 0),
		Size = UDim2.new(1, -20, 0, headerH),
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Theme = { TextColor3 = "text3" },
		ZIndex = 3,
		Parent = panel,
	})
	Creator.hairline(panel, 0, headerH, "lineSoft", "lineSoftT")

	local baseY = headerH + 4
	for i, item in ipairs(items) do
		local row = Creator.New("TextButton", {
			Name = item.id,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.new(1, -8, 0, itemH),
			Position = UDim2.fromOffset(4, baseY + (i - 1) * itemH),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = panel,
		})
		Creator.corner(row, 6)
		local icon = Creator.icon(row, item.icon, 12, "text3", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 8, 0.5, 0),
			ZIndex = 4,
		})
		local label = Creator.New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 27, 0, 0),
			Size = UDim2.new(1, -27 - (item.hint and 62 or 8), 1, 0),
			Font = Enum.Font.Gotham,
			TextSize = 11,
			Text = item.label,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 4,
			Theme = { TextColor3 = item.enabled and "text2" or "text3" },
			Parent = row,
		})
		local hint = nil
		if item.hint then
			hint = Creator.New("TextLabel", {
				BackgroundTransparency = 1,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -8, 0.5, 0),
				Size = UDim2.new(0, 56, 1, 0),
				Font = Enum.Font.Code,
				TextSize = 9,
				Text = item.hint,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextTruncate = Enum.TextTruncate.AtEnd,
				ZIndex = 4,
				Theme = { TextColor3 = "text3" },
				Parent = row,
			})
		end
		menu.rows[i] = { row = row, icon = icon, label = label, hint = hint, item = item }
		if not item.enabled then
			label.TextTransparency = 0.45
			icon.ImageTransparency = 0.45
			if hint then
				hint.TextTransparency = 0.45
			end
		end
		row.MouseEnter:Connect(function()
			if menu.alive and item.enabled then
				menu:SetActive(i)
			end
		end)
		row.MouseLeave:Connect(function()
			if menu.alive and menu.active == i then
				menu:SetActive(0)
			end
		end)
		row.MouseButton1Click:Connect(function()
			if menu.alive then
				menu:Activate(i)
			end
		end)
	end
	return menu
end

function ContextMenu.Close(win)
	if not win then
		return
	end
	local menu = win._contextMenu
	if menu then
		menu:Close()
		return
	end
	if win._popover and win._popover.anchor == nil then
		-- Free-positioned popovers are context menus.
		win:ClosePopover()
	end
end

-- ── input hooks (called by Window:_OnInputBegan / _OnInputEnded) ─────────────

local function panelContains(panel, pos)
	if not panel then
		return false
	end
	local ok, p, s = pcall(function()
		return panel.AbsolutePosition, panel.AbsoluteSize
	end)
	return ok and p and s and inside(pos, p, s)
end

function ContextMenu.press(win, input)
	if not win or not win._alive then
		return false
	end
	local t = input.UserInputType
	if t == Enum.UserInputType.MouseButton2 then
		if win.closed or win.capturing then
			return false
		end
		if win.palette and win.palette:IsOpen() then
			return false
		end
		if Util.isTyping and Util.isTyping() then
			return false
		end
		-- Right-clicking inside an open menu or popover panel (e.g. a dropdown list)
		-- should not pick the element hidden underneath it.
		if win._contextMenu and panelContains(win._contextMenu.panel, input.Position) then
			return true
		end
		if not win._contextMenu and win._popover and panelContains(win._popover.panel, input.Position) then
			return true
		end
		local el = ContextMenu.HitTest(win, input.Position)
		if el then
			ContextMenu.Show(win, el, input.Position.X, input.Position.Y)
			return true
		end
		if win._contextMenu then
			ContextMenu.Close(win)
			return true
		end
		return false
	elseif t == Enum.UserInputType.Touch then
		if win._contextMenu or win._popover or win._ctxPress then
			return false
		end
		local el = ContextMenu.HitTest(win, input.Position)
		if not el then
			return false
		end
		local rec = {
			token = (win._ctxToken or 0) + 1,
			el = el,
			start = input.Position,
			pos = input.Position,
			fired = false,
			done = false,
		}
		win._ctxToken = rec.token
		win._ctxPress = rec
		local function cancel()
			if rec.done then
				return
			end
			rec.done = true
			if win._ctxPress == rec then
				win._ctxPress = nil
			end
		end
		Util.trackDrag(input, function(moveInput)
			rec.pos = moveInput.Position
			local d = rec.pos - rec.start
			if math.abs(d.X) + math.abs(d.Y) > MOVE_TOLERANCE then
				cancel()
			end
		end, function()
			if rec.fired and win._alive then
				win._clickHeld = false
				win._clickBlockUntil = os.clock() + 0.35
			end
			cancel()
		end)
		task.delay(LONG_PRESS, function()
			if rec.done or rec.fired or not win._alive then
				return
			end
			if win.closed or not win.root or not win.root.Visible then
				cancel()
				return
			end
			if win._contextMenu or win._popover or (win.palette and win.palette:IsOpen()) or win._dialog or win.capturing then
				cancel()
				return
			end
			if UIS:GetFocusedTextBox() ~= nil then
				cancel()
				return
			end
			if not rec.el or not rec.el.alive or not rec.el.visible then
				cancel()
				return
			end
			rec.fired = true
			win._clickHeld = true
			ContextMenu.Show(win, rec.el, rec.pos.X, rec.pos.Y)
		end)
		return false
	end
	return false
end

function ContextMenu.release(win, input)
	if not win or not win._alive then
		return
	end
	local rec = win._ctxPress
	if not rec then
		return
	end
	if input.UserInputType == Enum.UserInputType.Touch then
		if rec.fired then
			win._clickHeld = false
			win._clickBlockUntil = os.clock() + 0.35
		end
		rec.done = true
		if win._ctxPress == rec then
			win._ctxPress = nil
		end
	end
end

Sable.ContextMenu = ContextMenu
