-- Sable · elements/Keybind.lua
-- Keycap helper + standalone Keybind element (modes: Toggle / Hold / Always).

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Keybind = {}

local handles = setmetatable({}, { __mode = "k" })

function Keybind.makeKeycap(parent, layoutOrder, win)
	local touch = win ~= nil and win.touch == true
	local h = touch and 30 or 24
	local minW = touch and 36 or 30
	local btn = Creator.New("TextButton", {
		Name = "Keycap",
		Text = "—",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(0, minW, 0, h),
		AutomaticSize = Enum.AutomaticSize.X,
		Font = Enum.Font.Code,
		TextSize = touch and 11 or 10,
		BorderSizePixel = 0,
		LayoutOrder = layoutOrder or 10,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text2" },
		Parent = parent,
	})
	Creator.corner(btn, 5)
	Creator.pad(btn, 0, 6, 0, 6)
	Creator.stroke(btn, 1, "line", "lineT")
	Creator.New("UISizeConstraint", {
		MinSize = Vector2.new(minW, h),
		MaxSize = Vector2.new(160, h),
		Parent = btn,
	})
	return btn
end

local function renderKeycap(handle)
	local btn = handle.button
	local capturing = handle.win.capturing == handle
	local stroke = btn:FindFirstChildOfClass("UIStroke")
	if capturing then
		btn.Text = "…"
		btn.TextColor3 = Theme.Token("accent")
		if stroke then
			stroke.Color = Theme.Token("accent")
			stroke.Transparency = 0
		end
	else
		btn.Text = Util.keyLabel(handle.key)
		Theme:Apply(btn)
		if stroke then
			Theme:Apply(stroke)
		end
	end
end

-- Attaches a keycap to any element (used by Toggle and the Keybind element).
-- opts = { mode = "Toggle"|"Hold"|"Always", onState = function(state), onKeyChanged = function(key), layoutOrder = number }
function Keybind.attach(win, el, initialKey, opts)
	opts = opts or {}
	local btn = opts.button or Keybind.makeKeycap(el.Control, opts.layoutOrder or 10, win)
	local handle = {
		win = win,
		el = el,
		button = btn,
		key = initialKey or "None",
		mode = opts.mode or "Toggle",
		state = false,
		onState = opts.onState,
		onKeyChanged = opts.onKeyChanged,
	}
	handle.render = function()
		renderKeycap(handle)
	end
	handle.setKey = function(name)
		handle.key = name or "None"
		handle.render()
		if handle.onKeyChanged then
			handle.onKeyChanged(handle.key)
		end
	end
	handle.activate = function(state)
		handle.state = state and true or false
		if handle.onState then
			handle.onState(handle.state)
		end
	end
	handles[el] = handle

	btn.MouseButton1Click:Connect(function()
		if el.locked or not el.alive then
			return
		end
		if win.capturing == handle then
			win:EndCapture()
		else
			win:BeginCapture(handle)
		end
	end)

	if win.tooltip then
		win.tooltip:Attach(btn, "Click to rebind · ESC cancels · Backspace clears")
	end

	win:RegisterKeyHandle(handle)
	handle.render()
	return handle
end

-- ── Standalone element ───────────────────────────────────────────────────────

function Keybind.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Keybind"
	local el = Element.new(win, section, cfg, { icon = "keyboard" })
	local mode = cfg.Mode or "Toggle"
	if mode ~= "Toggle" and mode ~= "Hold" and mode ~= "Always" then
		mode = "Toggle"
	end

	el.state = false
	local handle
	handle = Keybind.attach(win, el, cfg.Default or "None", {
		mode = mode,
		layoutOrder = 20,
		onKeyChanged = function(name)
			if el.value ~= name then
				el:_commit(name)
			end
		end,
		onState = function(state)
			el.state = state
			el.changed:Fire(state)
			if cfg.OnState then
				win:RunCallback(cfg.OnState, state)
			end
		end,
	})
	el._handle = handle

	function el:Set(key, silent)
		if type(key) == "table" then
			if key.mode then
				handle.mode = key.mode
				self.cfg.Mode = key.mode
			end
			key = key.key or key.value or "None"
		end
		key = tostring(key or "None")
		handle.key = key
		handle.state = false
		handle.render()
		self:_commit(key, silent)
	end

	function el:GetState()
		return self.state == true
	end

	function el:StartCapture()
		if not self.locked and self.alive then
			win:BeginCapture(handle)
		end
	end
	el.Focus = el.StartCapture

	function el:SetMode(newMode)
		if newMode ~= "Toggle" and newMode ~= "Hold" and newMode ~= "Always" then
			return
		end
		handle.mode = newMode
		self.cfg.Mode = newMode
		if not self.state then
			self.state = false
		end
	end

	function el:Serialize()
		return { __type = "Keybind", key = self.value, mode = handle.mode }
	end

	function el:Deserialize(data)
		if type(data) ~= "table" then
			return
		end
		if data.mode then
			handle.mode = data.mode
			self.cfg.Mode = data.mode
		end
		self:Set(data.key or data.value or "None")
	end

	function el:Describe()
		return Util.keyLabel(self.value)
	end

	el:Set(cfg.Default or "None", true)
	return el
end

Sable.Keybind = Keybind
Sable.Elements = Sable.Elements or {}
Sable.Elements.Keybind = Keybind
