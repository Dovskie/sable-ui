-- Sable · elements/Slider.lua

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Slider = {}

function Slider.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Slider"
	local el = Element.new(win, section, cfg, { icon = "sliders-horizontal" })

	local min = tonumber(cfg.Min) or 0
	local max = tonumber(cfg.Max) or 100
	if max <= min then
		max = min + 1
	end
	local step = tonumber(cfg.Step)
	if not step or step <= 0 then
		local decimals = tonumber(cfg.Rounding)
		if decimals == nil then
			decimals = (max - min) <= 2 and 2 or 0
		end
		step = 10 ^ (-decimals)
	end
	local suffix = cfg.Suffix or ""
	local width = tonumber(cfg.Width) or 132

	local trackH = win.touch and 30 or 20
	local knobSize = win.touch and 16 or 13

	local holder = Creator.New("Frame", {
		Name = "Track",
		Size = UDim2.fromOffset(width, trackH),
		BackgroundTransparency = 1,
		LayoutOrder = 10,
		Parent = el.Control,
	})

	local rail = Creator.New("Frame", {
		Size = UDim2.new(1, 0, 0, 4),
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BorderSizePixel = 0,
		Theme = { BackgroundColor3 = "trackOff" },
		Parent = holder,
	})
	Creator.pill(rail)

	local fill = Creator.New("Frame", {
		Size = UDim2.new(0.5, 0, 1, 0),
		BorderSizePixel = 0,
		Theme = { BackgroundColor3 = "accent" },
		Parent = rail,
	})
	Creator.pill(fill)

	local knob = Creator.New("Frame", {
		Name = "Knob",
		Size = UDim2.fromOffset(knobSize, knobSize),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		BorderSizePixel = 0,
		ZIndex = 3,
		Theme = { BackgroundColor3 = "knob" },
		Parent = holder,
	})
	Creator.pill(knob)
	Creator.stroke(knob, 3, "accent", "accentHaloT")

	local pill = Creator.New("TextLabel", {
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 34, 0, 20),
		Font = Enum.Font.Code,
		TextSize = 10,
		Text = "0",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 20,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text2" },
		Parent = el.Control,
	})
	Creator.corner(pill, 5)
	Creator.pad(pill, 0, 6, 0, 6)
	Creator.stroke(pill, 1, "line", "lineT")
	Creator.New("UISizeConstraint", {
		MinSize = Vector2.new(34, 20),
		Parent = pill,
	})

	local hit = Creator.New("TextButton", {
		Name = "Hit",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Parent = holder,
	})

	local function render()
		local frac = Util.clamp((el.value - min) / (max - min), 0, 1)
		fill.Size = UDim2.new(frac, 0, 1, 0)
		knob.Position = UDim2.new(frac, 0, 0.5, 0)
		pill.Text = Util.fmtNum(el.value) .. suffix
	end

	function el:Set(value, silent)
		value = tonumber(value) or min
		value = Util.clamp(value, min, max)
		value = Util.round(value, step)
		value = Util.clamp(value, min, max)
		value = math.floor(value * 1e6 + 0.5) / 1e6
		self.value = value
		render()
		self:_commit(value, silent)
	end

	function el:Step(delta)
		if self.locked or not self.alive then
			return
		end
		self:Set((self.value or min) + delta)
	end

	function el:Describe()
		return Util.fmtNum(self.value) .. suffix
	end

	hit.InputBegan:Connect(function(input)
		if el.locked or not el.alive then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		-- Freeze the track geometry at press time. A callback can resize the whole
		-- window (e.g. the UI scale slider), which moves and scales this track under
		-- the cursor; re-reading it on every move makes the value chase itself.
		local startX = holder.AbsolutePosition.X
		local startW = math.max(holder.AbsoluteSize.X, 1)
		local function applyInput(i)
			local frac = Util.clamp((i.Position.X - startX) / startW, 0, 1)
			el:Set(min + (max - min) * frac)
		end
		applyInput(input)
		Util.trackDrag(input, applyInput)
	end)

	holder.MouseEnter:Connect(function()
		win.hoveredSlider = el
	end)
	holder.MouseLeave:Connect(function()
		if win.hoveredSlider == el then
			win.hoveredSlider = nil
		end
	end)

	el:OnLockChanged(function(locked)
		fill.BackgroundTransparency = locked and 0.5 or 0
		knob.BackgroundTransparency = locked and 0.5 or 0
		pill.TextTransparency = locked and 0.5 or 0
	end)

	el.step = step
	el.min = min
	el.max = max

	function el:Serialize()
		return { __type = "Slider", value = self.value }
	end

	function el:Deserialize(data)
		if type(data) ~= "table" then
			return
		end
		self:Set(tonumber(data.value) or self.value)
	end

	local default = tonumber(cfg.Default)
	if default == nil then
		default = min
	end
	el:Set(default, true)
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Slider = Slider
