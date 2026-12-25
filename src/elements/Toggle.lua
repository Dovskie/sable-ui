-- Sable · elements/Toggle.lua

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element
local Keybind = Sable.Keybind

local Toggle = {}

function Toggle.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Toggle"
	local el = Element.new(win, section, cfg, { icon = "toggle-right" })

	-- Bigger switch and thumb on touch devices for a comfortable tap target.
	local sw = win.touch and 44 or 34
	local sh = win.touch and 26 or 19
	local thumbSize = win.touch and 20 or 15
	local onX = sw - thumbSize - 2

	local track = Creator.New("TextButton", {
		Name = "Switch",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromOffset(sw, sh),
		BackgroundColor3 = Theme.Token("trackOff"),
		BorderSizePixel = 0,
		LayoutOrder = 20,
		Parent = el.Control,
	})
	Creator.pill(track)

	local gradient = Creator.New("UIGradient", {
		Color = ColorSequence.new(Theme.Token("accent"), Theme.Token("accentHi")),
		Rotation = 90,
		Enabled = false,
		Parent = track,
	})

	local thumb = Creator.New("Frame", {
		Name = "Thumb",
		Size = UDim2.fromOffset(thumbSize, thumbSize),
		Position = UDim2.new(0, 2, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BackgroundColor3 = Theme.Token("thumbOff"),
		BorderSizePixel = 0,
		Parent = track,
	})
	Creator.pill(thumb)

	local function apply(value)
		local on = value == true
		gradient.Color = ColorSequence.new(Theme.Token("accent"), Theme.Token("accentHi"))
		gradient.Enabled = on
		if not on then
			track.BackgroundColor3 = Theme.Token("trackOff")
			thumb.BackgroundColor3 = Theme.Token("thumbOff")
		else
			thumb.BackgroundColor3 = Theme.Token("knob")
		end
		Util.tween(thumb, 0.14, { Position = UDim2.new(0, on and onX or 2, 0.5, 0) })
	end

	el:Track(Theme.Changed:Connect(function()
		apply(el.value == true)
	end))

	function el:Set(value, silent)
		value = value == true
		apply(value)
		if self._handle then
			self._handle.state = value
		end
		self:_commit(value, silent)
	end

	function el:Toggle()
		self:Set(not (self.value == true))
	end

	if cfg.Keybind then
		el._handle = Keybind.attach(win, el, cfg.Keybind, {
			mode = "Toggle",
			layoutOrder = 10,
			onState = function(state)
				if el.locked or not el.alive then
					el._handle.state = el.value == true
					return
				end
				el:Set(state)
			end,
			onKeyChanged = function()
				win:OnFlagsChanged(el)
			end,
		})
	end

	track.MouseButton1Click:Connect(function()
		if el.locked or not el.alive or el:ClickBlocked() then
			return
		end
		el:Toggle()
	end)

	el:OnLockChanged(function(locked)
		el._dimmed = locked
		for _, child in ipairs(track:GetChildren()) do
			if child:IsA("Frame") then
				child.BackgroundTransparency = locked and 0.5 or 0
			end
		end
		if not locked then
			apply(el.value == true)
		end
	end)

	function el:Serialize()
		local data = { __type = "Toggle", value = self.value == true }
		if self._handle then
			data.key = self._handle.key
		end
		return data
	end

	function el:Deserialize(data)
		if type(data) ~= "table" then
			return
		end
		if data.key and self._handle then
			self._handle.key = data.key
			if win.RefreshKeybindConflicts then
				win:RefreshKeybindConflicts()
			end
			self._handle.render()
		end
		self:Set(data.value == true)
	end

	el:Set(cfg.Default == true, true)
	el:CaptureDefault()
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Toggle = Toggle
