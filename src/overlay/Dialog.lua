-- Sable · overlay/Dialog.lua
-- In-window modal. Supports confirm/info dialogs and prompt dialogs with a text input.
-- Enter confirms, Esc cancels, scrim click cancels (unless Dismissable = false).

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator

local Dialog = {}

local PANEL_W = 360
local PAD = 18

function Dialog.open(win, opts)
	opts = opts or {}
	local root = win.root
	if not root then
		return nil
	end
	if win._dialog then
		win._dialog:Close()
	end
	if win.palette and win.palette:IsOpen() then
		win.palette:Close()
	end
	win:ClosePopover()

	local title = tostring(opts.Title or "Confirm")
	local content = opts.Content ~= nil and tostring(opts.Content) or nil
	if content == "" then
		content = nil
	end
	local danger = opts.Danger == true
	local cancelText = opts.CancelText
	if cancelText == nil then
		cancelText = "Cancel"
	end
	local confirmText = opts.ConfirmText or (cancelText == false and "OK" or "Confirm")

	local hasInput = opts.Input == true or type(opts.Input) == "table"
	local inputCfg = type(opts.Input) == "table" and opts.Input or {}
	local innerW = PANEL_W - PAD * 2

	local TextService = Util.svc("TextService")
	local contentH = 0
	if content then
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(content, 12, Enum.Font.Gotham, innerW)
		end)
		contentH = ok and math.ceil(bounds.Y) or 16
	end

	local inputH = hasInput and 30 or 0
	local y = PAD
	local headerY = y
	y = y + 22
	local contentY
	if content then
		y = y + 8
		contentY = y
		y = y + contentH + 2
	end
	local inputY
	if hasInput then
		y = y + 10
		inputY = y
		y = y + inputH
	end
	local buttonsY = y + 14
	local panelH = buttonsY + 28 + PAD

	local overlay = Creator.New("Frame", {
		Name = "DialogLayer",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 40,
		Parent = root,
	})

	local scrim = Creator.New("TextButton", {
		Name = "Scrim",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(1, 0, 1, 0),
		BorderSizePixel = 0,
		ZIndex = 1,
		Theme = { BackgroundColor3 = "scrim", BackgroundTransparency = "scrimT" },
		Parent = overlay,
	})

	local panel = Creator.New("Frame", {
		Name = "Dialog",
		Size = UDim2.fromOffset(PANEL_W, panelH),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
		Theme = { BackgroundColor3 = "surface2" },
		Parent = overlay,
	})
	Creator.corner(panel, 12)
	Creator.stroke(panel, 1, "line", "lineT")

	-- header
	Creator.icon(panel, danger and "triangle-alert" or (opts.Icon or "circle-alert"), 15, danger and "bad" or "accent", {
		Position = UDim2.fromOffset(PAD, headerY),
		Size = UDim2.fromOffset(15, 22),
		ZIndex = 3,
	})
	Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PAD + 23, headerY),
		Size = UDim2.new(1, -(PAD + 23) - PAD, 0, 22),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		Text = title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Theme = { TextColor3 = "text" },
		Parent = panel,
	})

	if content then
		Creator.New("TextLabel", {
			Name = "Content",
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(PAD, contentY),
			Size = UDim2.new(1, -PAD * 2, 0, contentH + 2),
			Font = Enum.Font.Gotham,
			TextSize = 12,
			LineHeight = 1.2,
			Text = content,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			ZIndex = 3,
			Theme = { TextColor3 = "text2" },
			Parent = panel,
		})
	end

	local box = nil
	local handle
	if hasInput then
		box = Creator.New("TextBox", {
			Name = "Input",
			Text = tostring(inputCfg.Default ~= nil and inputCfg.Default or ""),
			PlaceholderText = inputCfg.Placeholder or "",
			ClearTextOnFocus = false,
			Font = Enum.Font.Gotham,
			TextSize = 12,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			TextTruncate = Enum.TextTruncate.None,
			Position = UDim2.fromOffset(PAD, inputY),
			Size = UDim2.new(1, -PAD * 2, 0, inputH),
			BorderSizePixel = 0,
			ZIndex = 3,
			Theme = {
				BackgroundColor3 = "inset",
				TextColor3 = "text",
				PlaceholderColor3 = "text3",
			},
			Parent = panel,
		})
		Creator.corner(box, 6)
		Creator.pad(box, 0, 8, 0, 8)
		local boxStroke = Creator.stroke(box, 1, "line", "lineT")
		box.Focused:Connect(function()
			boxStroke.Color = Theme.Token("accent")
			boxStroke.Transparency = 0
		end)
		box.FocusLost:Connect(function(enterPressed)
			if enterPressed and handle and handle.alive then
				handle:Confirm()
			else
				Theme:Apply(boxStroke)
			end
		end)
	end

	-- buttons
	local buttons = Creator.New("Frame", {
		Name = "Buttons",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(PAD, buttonsY),
		Size = UDim2.new(1, -PAD * 2, 0, 28),
		ZIndex = 3,
		Parent = panel,
	})
	Creator.list(buttons, true, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

	local function makeButton(text, primary, order)
		local btn = Creator.New("TextButton", {
			Name = text,
			Text = text,
			AutoButtonColor = false,
			Selectable = true,
			Size = UDim2.new(0, 0, 0, 28),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = order,
			Font = Enum.Font.GothamMedium,
			TextSize = 11,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			BorderSizePixel = 0,
			ZIndex = 4,
			Parent = buttons,
		})
		Creator.corner(btn, 6)
		Creator.pad(btn, 0, 14, 0, 14)
		Creator.New("UISizeConstraint", {
			MinSize = Vector2.new(64, 28),
			Parent = btn,
		})
		if primary then
			Theme:Bind(btn, {
				BackgroundColor3 = danger and "bad" or "accent",
				TextColor3 = danger and "badSoft" or "onAccent",
			})
			if not danger then
				Creator.New("UIGradient", {
					Color = ColorSequence.new(Theme.Token("accent"), Theme.Token("accentHi")),
					Rotation = 90,
					Parent = btn,
				})
			end
		else
			Theme:Bind(btn, { BackgroundColor3 = "raised", TextColor3 = "text2" })
			local stroke = Creator.stroke(btn, 1, "line", "lineT")
			btn.MouseEnter:Connect(function()
				btn.BackgroundColor3 = Theme.Token("surface2")
				btn.TextColor3 = Theme.Token("text")
				Theme:Apply(stroke)
			end)
			btn.MouseLeave:Connect(function()
				btn.BackgroundColor3 = Theme.Token("raised")
				btn.TextColor3 = Theme.Token("text2")
				Theme:Apply(stroke)
			end)
		end
		return btn
	end

	handle = { alive = true, overlay = overlay, panel = panel }

	local confirmBtn, cancelBtn
	if cancelText ~= false then
		cancelBtn = makeButton(tostring(cancelText), false, 1)
	end
	confirmBtn = makeButton(tostring(confirmText), true, 2)

	function handle:GetValue()
		return box and box.Text or nil
	end

	function handle:SetValue(value)
		if box then
			box.Text = tostring(value == nil and "" or value)
		end
	end

	function handle:Confirm()
		if not self.alive then
			return
		end
		local value = box and box.Text or nil
		if box and inputCfg.Pattern and value and not string.match(value, inputCfg.Pattern) then
			return
		end
		self:Close()
		if opts.OnConfirm then
			win:RunCallback(opts.OnConfirm, value)
		end
	end

	function handle:Cancel()
		if not self.alive then
			return
		end
		self:Close()
		if opts.OnCancel then
			win:RunCallback(opts.OnCancel)
		end
	end

	function handle:Close()
		if not self.alive then
			return
		end
		self.alive = false
		if win._dialog == self then
			win._dialog = nil
		end
		pcall(function()
			overlay:Destroy()
		end)
	end

	-- Consumes keyboard input while the modal is open.
	function handle:HandleInput(input)
		local key = input.KeyCode
		if key == Enum.KeyCode.Escape then
			self:Cancel()
			return true
		elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
			if not box or win:IsFocused(box) then
				self:Confirm()
				return true
			end
		end
		return true
	end

	confirmBtn.MouseButton1Click:Connect(function()
		handle:Confirm()
	end)
	if cancelBtn then
		cancelBtn.MouseButton1Click:Connect(function()
			handle:Cancel()
		end)
	end
	if opts.Dismissable ~= false then
		scrim.MouseButton1Click:Connect(function()
			handle:Cancel()
		end)
	end

	win._dialog = handle

	if box then
		task.defer(function()
			if handle.alive and box and box.Parent then
				box:CaptureFocus()
			end
		end)
	end

	return handle
end

function Dialog.Toast(win, opts)
	-- informational one-button dialog
	opts = opts or {}
	opts.CancelText = false
	opts.ConfirmText = opts.ConfirmText or "OK"
	return Dialog.open(win, opts)
end

Sable.Dialog = Dialog
