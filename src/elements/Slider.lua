-- Sable · elements/Slider.lua
-- Track + knob + value pill. Click the pill to type an exact value (F-12);
-- dragging shows a value bubble that follows the thumb (F-16).

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local UIS = Util.svc("UserInputService")

local Slider = {}

local function editText(value)
	local text = string.format("%.6f", tonumber(value) or 0)
	text = string.gsub(text, "0+$", "")
	if string.sub(text, -1) == "." then
		text = string.sub(text, 1, -2)
	end
	return text
end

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
	local pillH = win.touch and 30 or 20
	local pillMinW = win.touch and 40 or 34
	local textSize = win.touch and 11 or 10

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

	local pill = Creator.New("TextButton", {
		Name = "Value",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, pillMinW, 0, pillH),
		Font = Enum.Font.Code,
		TextSize = textSize,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 20,
		BorderSizePixel = 0,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text2" },
		Parent = el.Control,
	})
	Creator.corner(pill, 5)
	Creator.pad(pill, 0, 6, 0, 6)
	Creator.stroke(pill, 1, "line", "lineT")
	Creator.New("UISizeConstraint", {
		MinSize = Vector2.new(pillMinW, pillH),
		Parent = pill,
	})

	-- Inline exact-value editor shown in place of the pill.
	local edit = Creator.New("TextBox", {
		Name = "ValueEdit",
		Text = "",
		PlaceholderText = "value",
		ClearTextOnFocus = false,
		Visible = false,
		Font = Enum.Font.Code,
		TextSize = textSize,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Size = UDim2.new(0, win.touch and 72 or 64, 0, pillH),
		LayoutOrder = 20,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text", PlaceholderColor3 = "text3" },
		Parent = el.Control,
	})
	Creator.corner(edit, 5)
	Creator.pad(edit, 0, 4, 0, 4)
	local editStroke = Creator.New("UIStroke", {
		Thickness = 1,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		Transparency = 0.35,
		Parent = edit,
	})
	Theme:Bind(editStroke, { Color = "accent" })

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

	if win.tooltip then
		win.tooltip:Attach(pill, "Click to type an exact value")
	end

	local function render()
		local frac = Util.clamp((el.value - min) / (max - min), 0, 1)
		fill.Size = UDim2.new(frac, 0, 1, 0)
		knob.Position = UDim2.new(frac, 0, 0.5, 0)
		pill.Text = Util.fmtNum(el.value) .. suffix
	end

	-- ── drag value bubble (F-16) ─────────────────────────────────────────────
	local bubble = nil
	local bubbleLabel = nil

	local function hideBubble()
		if bubble then
			bubble.Visible = false
		end
	end

	local function createBubble()
		local layer = win.layers and win.layers.tooltip
		if not layer then
			return nil
		end
		local frame = Creator.New("Frame", {
			Name = "SliderBubble",
			Size = UDim2.fromOffset(44, 22),
			BorderSizePixel = 0,
			Visible = false,
			ZIndex = 3,
			Theme = { BackgroundColor3 = "raised" },
			Parent = layer,
		})
		Creator.corner(frame, 6)
		local stroke = Creator.New("UIStroke", {
			Thickness = 1,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			Transparency = 0.25,
			Parent = frame,
		})
		Theme:Bind(stroke, { Color = "accent" })
		Creator.New("UIScale", {
			Scale = win.scale or 1,
			Parent = frame,
		})
		local label = Creator.New("TextLabel", {
			Name = "Text",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 1, 0),
			Font = Enum.Font.Code,
			TextSize = 11,
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			ZIndex = 4,
			Theme = { TextColor3 = "text" },
			Parent = frame,
		})
		bubble = frame
		bubbleLabel = label
		return frame
	end

	local function updateBubble()
		if not bubble or not bubble.Parent or not bubbleLabel then
			return
		end
		local s = win.scale or 1
		local scaleObj = bubble:FindFirstChildOfClass("UIScale")
		if scaleObj then
			scaleObj.Scale = s
		end
		local text = Util.fmtNum(el.value) .. suffix
		bubbleLabel.Text = text
		local TextService = Util.svc("TextService")
		local ok, bounds = pcall(function()
			return TextService:GetTextSize(text, 11, Enum.Font.Code, 400)
		end)
		local w = ok and (math.ceil(bounds.X) + 16) or 44
		local h = 22
		bubble.Size = UDim2.fromOffset(w, h)
		local okPos, kpos, ksize = pcall(function()
			return knob.AbsolutePosition, knob.AbsoluteSize
		end)
		if not okPos then
			return
		end
		local cx = kpos.X + ksize.X / 2
		local camera = workspace.CurrentCamera
		local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
		local x = Util.clamp(cx - (w * s) / 2, 4, math.max(4, viewport.X - w * s - 4))
		local y = kpos.Y - h * s - 8
		if y < 4 then
			y = kpos.Y + ksize.Y + 8
		end
		bubble.Position = UDim2.fromOffset(math.floor(x), math.floor(y))
	end

	local function showBubble()
		if not el.alive or not win._alive then
			return
		end
		if not bubble or not bubble.Parent then
			createBubble()
		end
		if bubble then
			bubble.Visible = true
			updateBubble()
		end
	end

	-- ── exact input (F-12) ───────────────────────────────────────────────────
	local editing = false
	local cancelEdit = false

	local function finishEdit(commit)
		if not editing then
			return
		end
		editing = false
		cancelEdit = false
		local raw = edit.Text or ""
		edit.Visible = false
		pill.Visible = true
		editStroke.Transparency = 0.35
		if commit and el.alive and not el.locked then
			local trimmed = string.match(raw, "^%s*(.-)%s*$") or ""
			local num = tonumber(trimmed)
			if num == nil and suffix ~= "" and #trimmed > #suffix then
				local tail = string.sub(trimmed, -#suffix)
				if tail == suffix then
					local head = string.sub(trimmed, 1, #trimmed - #suffix)
					num = tonumber(string.match(head, "^%s*(.-)%s*$") or "")
				end
			end
			if num ~= nil then
				el:Set(num)
			end
		end
		render()
	end

	local function beginEdit()
		if editing or el.locked or not el.alive then
			return
		end
		editing = true
		cancelEdit = false
		edit.Text = editText(el.value)
		pill.Visible = false
		edit.Visible = true
		editStroke.Transparency = 0
		task.defer(function()
			if editing and el.alive and edit.Visible and edit.Parent then
				edit:CaptureFocus()
			end
		end)
	end

	function el:Set(value, silent)
		if editing then
			finishEdit(false)
		end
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

	pill.MouseButton1Click:Connect(function()
		if el.locked or not el.alive or el:ClickBlocked() then
			return
		end
		beginEdit()
	end)

	edit.FocusLost:Connect(function()
		if not editing then
			return
		end
		if cancelEdit or el.locked then
			finishEdit(false)
		else
			finishEdit(true)
		end
	end)

	edit.InputBegan:Connect(function(input)
		if editing and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			cancelEdit = true
			edit:ReleaseFocus()
		end
	end)

	el:Track(UIS.InputBegan:Connect(function(input)
		if editing and input.UserInputType == Enum.UserInputType.Keyboard and input.KeyCode == Enum.KeyCode.Escape then
			cancelEdit = true
			edit:ReleaseFocus()
		end
	end))

	hit.InputBegan:Connect(function(input)
		if el.locked or not el.alive then
			return
		end
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		if editing then
			finishEdit(false)
		end
		-- Freeze the track geometry at press time. A callback can resize the whole
		-- window (e.g. the UI scale slider), which moves and scales this track under
		-- the cursor; re-reading it on every move makes the value chase itself.
		local startX = holder.AbsolutePosition.X
		local startW = math.max(holder.AbsoluteSize.X, 1)
		local dragging = true
		local function applyInput(i)
			local frac = Util.clamp((i.Position.X - startX) / startW, 0, 1)
			el:Set(min + (max - min) * frac)
			if dragging then
				showBubble()
			end
		end
		applyInput(input)
		showBubble()
		Util.trackDrag(input, applyInput, function()
			dragging = false
			hideBubble()
		end)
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
		if locked then
			hideBubble()
			if editing then
				finishEdit(false)
			end
		end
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
	el:CaptureDefault()
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Slider = Slider
