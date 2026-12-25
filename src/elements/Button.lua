-- Sable · elements/Button.lua
-- Action row. Styles: primary / ghost / danger. Optional icon, loading state and confirm dialog.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Button = {}

local function styleSpec(name)
	if name == "primary" then
		return { fill = "accent", text = "onAccent", stroke = false, gradient = true }
	elseif name == "danger" then
		return { fill = "bad", text = "badSoft", stroke = true, danger = true }
	end
	return { fill = "raised", text = "text2", stroke = true }
end

function Button.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Button"
	local el = Element.new(win, section, cfg, { icon = cfg.Icon or "square-mouse-pointer" })

	local styleName = cfg.Style or "ghost"
	if styleName ~= "primary" and styleName ~= "ghost" and styleName ~= "danger" then
		styleName = "ghost"
	end
	local spec = styleSpec(styleName)
	local buttonText = cfg.ButtonText or cfg.Title or "Run"
	if cfg.Desc == nil and cfg.ButtonText == nil then
		el.TitleLabel.Visible = false
	end

	el.clicks = 0
	el.loading = false
	local hovered = false

	local btnH = win.touch and 34 or 26
	local btn = Creator.New("TextButton", {
		Name = "Button",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(0, 0, 0, btnH),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 20,
		BorderSizePixel = 0,
		Parent = el.Control,
	})
	Creator.corner(btn, 6)
	Creator.pad(btn, 0, 11, 0, 11)
	Creator.New("UISizeConstraint", {
		MinSize = Vector2.new(44, btnH),
		Parent = btn,
	})
	Creator.list(btn, true, 6, Enum.HorizontalAlignment.Center, Enum.VerticalAlignment.Center)

	local icon = nil
	if cfg.Icon then
		icon = Creator.icon(btn, cfg.Icon, 12, spec.text, { LayoutOrder = 1 })
	end

	local label = Creator.New("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 20),
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		Text = buttonText,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 2,
		Parent = btn,
	})

	local gradient = nil
	if spec.gradient then
		gradient = Creator.New("UIGradient", {
			Color = ColorSequence.new(Theme.Token("accent"), Theme.Token("accentHi")),
			Rotation = 90,
			Parent = btn,
		})
	end

	local stroke = nil
	if spec.stroke then
		stroke = Creator.stroke(btn, 1, spec.danger and "bad" or "line", spec.danger and "badStrokeT" or "lineT")
	end

	local function paint()
		local t = Theme.tokens
		if spec.gradient then
			btn.BackgroundColor3 = t.accent
			btn.BackgroundTransparency = (not el.locked and hovered) and 0.08 or 0
			gradient.Color = ColorSequence.new(hovered and t.accentHi or t.accent, t.accentHi)
			label.TextColor3 = t.onAccent
		elseif spec.danger then
			btn.BackgroundColor3 = t.bad
			btn.BackgroundTransparency = hovered and 0.82 or t.badBgT
			label.TextColor3 = t.badSoft
			if stroke then
				stroke.Color = t.bad
				stroke.Transparency = hovered and 0.6 or t.badStrokeT
			end
		else
			btn.BackgroundColor3 = hovered and t.surface2 or t.raised
			btn.BackgroundTransparency = 0
			label.TextColor3 = hovered and t.text or t.text2
			if stroke then
				stroke.Color = hovered and t.text3 or t.line
				stroke.Transparency = t.lineT
			end
		end
		if icon then
			if spec.gradient then
				icon.ImageColor3 = t.onAccent
			elseif spec.danger then
				icon.ImageColor3 = t.badSoft
			else
				icon.ImageColor3 = hovered and t.text or t.text2
			end
		end
		local dim = el.locked and 0.45 or 0
		label.TextTransparency = dim
		if icon then
			icon.ImageTransparency = dim
		end
		btn.Active = not el.locked and not el.loading
	end

	el:Track(Theme.Changed:Connect(paint))

	local function fire()
		if not el.alive then
			return
		end
		el.clicks = el.clicks + 1
		el.changed:Fire(el.clicks)
		win:RunCallback(cfg.Callback, el.clicks)
	end

	function el:Invoke()
		if self.locked or self.loading or not self.alive then
			return
		end
		if cfg.Confirm then
			local opts = type(cfg.Confirm) == "table" and Util.deepCopy(cfg.Confirm) or {}
			opts.Title = opts.Title or cfg.ConfirmTitle or cfg.Title or "Confirm"
			opts.Content = opts.Content or cfg.ConfirmContent
			opts.Danger = opts.Danger
			if opts.Danger == nil then
				opts.Danger = spec.danger == true
			end
			opts.ConfirmText = opts.ConfirmText or "Confirm"
			opts.OnConfirm = fire
			win:Confirm(opts)
		else
			fire()
		end
	end
	el.Click = el.Invoke

	function el:SetLoading(value)
		self.loading = value == true
		if icon then
			icon.Visible = not self.loading
		end
		if self.loading then
			label.Text = cfg.LoadingText or "Working…"
		else
			label.Text = buttonText
		end
		paint()
	end

	function el:SetText(text)
		buttonText = tostring(text or "")
		if not self.loading then
			label.Text = buttonText
		end
		self.cfg.ButtonText = buttonText
	end

	function el:Describe()
		return self.loading and "…" or "Run"
	end

	btn.MouseEnter:Connect(function()
		hovered = true
		paint()
	end)
	btn.MouseLeave:Connect(function()
		hovered = false
		paint()
	end)
	btn.MouseButton1Click:Connect(function()
		if el:ClickBlocked() then
			return
		end
		el:Invoke()
	end)

	el:OnLockChanged(function()
		if el.locked and win._popover then
			win:ClosePopover()
		end
		paint()
	end)

	el._paint = paint
	paint()
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Button = Button
