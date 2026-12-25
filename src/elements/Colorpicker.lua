-- Sable · elements/Colorpicker.lua
-- Swatch button + popover with saturation/value square, hue slider, alpha slider and hex input.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Colorpicker = {}

local PANEL_W = 228
local PANEL_H = 192
local SV_H = 92
local SV_Y = 10
local HUE_Y = 112
local ALPHA_Y = 132
local HEX_Y = 156

function Colorpicker.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Colorpicker"
	local el = Element.new(win, section, cfg, { icon = "palette" })

	local color = Color3.fromHex("#FF8A3D")
	local transparency = 0
	local hue, sat, val = color:ToHSV()
	local ui = nil

	-- ── anchor ───────────────────────────────────────────────────────────────
	local ctrlH = win.touch and 32 or 26
	local anchor = Creator.New("TextButton", {
		Name = "Swatch",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(0, 60, 0, ctrlH),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 20,
		BorderSizePixel = 0,
		Theme = { BackgroundColor3 = "inset" },
		Parent = el.Control,
	})
	Creator.corner(anchor, 6)
	Creator.pad(anchor, 0, 8, 0, 5)
	Creator.stroke(anchor, 1, "line", "lineT")
	Creator.list(anchor, true, 7, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local swatch = Creator.New("Frame", {
		Name = "Chip",
		Size = UDim2.fromOffset(16, 16),
		BackgroundColor3 = color,
		BorderSizePixel = 0,
		LayoutOrder = 1,
		Parent = anchor,
	})
	Creator.corner(swatch, 4)
	Creator.New("UIStroke", {
		Thickness = 1,
		Color = Color3.new(0, 0, 0),
		Transparency = 0.75,
		Parent = swatch,
	})

	local hexLabel = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 20),
		Font = Enum.Font.Code,
		TextSize = 10,
		Text = "FF8A3D",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 2,
		Theme = { TextColor3 = "text2" },
		Parent = anchor,
	})

	local function hexOf(c)
		return string.upper(string.sub(Util.colorHex(c), 2))
	end

	local function refresh()
		swatch.BackgroundColor3 = color
		hexLabel.Text = hexOf(color)
		if ui then
			ui.sq.BackgroundColor3 = Color3.fromHSV(hue, 1, 1)
			ui.pointer.Position = UDim2.fromOffset(SV_Y + (1 - sat) * (PANEL_W - 20), SV_Y + (1 - val) * SV_H)
			ui.hueKnob.Position = UDim2.new(hue / 360, 0, 0.5, 0)
			ui.alphaKnob.Position = UDim2.new(transparency, 0, 0.5, 0)
			ui.alphaFill.BackgroundColor3 = color
			ui.alphaLabel.Text = tostring(math.floor((1 - transparency) * 100 + 0.5)) .. "%"
			ui.syncing = true
			ui.hexBox.Text = "#" .. hexOf(color)
			ui.syncing = false
		end
	end

	local function commit()
		el:_commit(color)
	end

	-- ── popover ──────────────────────────────────────────────────────────────
	local function openPopover()
		if el.locked or not el.alive then
			return
		end
		local panel = win:ShowPopover(anchor, PANEL_W, PANEL_H, function()
			ui = nil
		end)
		if not panel then
			return
		end

		local sq = Creator.New("Frame", {
			Name = "SV",
			Size = UDim2.new(1, -20, 0, SV_H),
			Position = UDim2.fromOffset(10, SV_Y),
			BackgroundColor3 = Color3.fromHSV(hue, 1, 1),
			BorderSizePixel = 0,
			ClipsDescendants = true,
			ZIndex = 2,
			Parent = panel,
		})
		Creator.corner(sq, 7)
		local white = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Parent = sq,
		})
		Creator.New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Rotation = 0,
			Parent = white,
		})
		local black = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = Color3.new(0, 0, 0),
			BorderSizePixel = 0,
			Parent = sq,
		})
		Creator.New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(1, 0),
			}),
			Rotation = 90,
			Parent = black,
		})

		local pointer = Creator.New("Frame", {
			Name = "Pointer",
			Size = UDim2.fromOffset(10, 10),
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 5,
			Parent = panel,
		})
		Creator.pill(pointer)
		Creator.New("UIStroke", {
			Thickness = 1.5,
			Color = Color3.new(0, 0, 0),
			Transparency = 0.45,
			Parent = pointer,
		})

		local svHit = Creator.New("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.new(1, -20, 0, SV_H),
			Position = UDim2.fromOffset(10, SV_Y),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = panel,
		})

		-- hue
		local hueHolder = Creator.New("Frame", {
			Size = UDim2.new(1, -20, 0, 14),
			Position = UDim2.fromOffset(10, HUE_Y),
			BackgroundTransparency = 1,
			Parent = panel,
		})
		local hueTrack = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 0, 8),
			Position = UDim2.new(0, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			Parent = hueHolder,
		})
		Creator.pill(hueTrack)
		Creator.New("UIGradient", {
			Color = ColorSequence.new({
				ColorSequenceKeypoint.new(0, Color3.fromHSV(0, 1, 1)),
				ColorSequenceKeypoint.new(0.17, Color3.fromHSV(60 / 360, 1, 1)),
				ColorSequenceKeypoint.new(0.33, Color3.fromHSV(120 / 360, 1, 1)),
				ColorSequenceKeypoint.new(0.5, Color3.fromHSV(180 / 360, 1, 1)),
				ColorSequenceKeypoint.new(0.67, Color3.fromHSV(240 / 360, 1, 1)),
				ColorSequenceKeypoint.new(0.83, Color3.fromHSV(300 / 360, 1, 1)),
				ColorSequenceKeypoint.new(1, Color3.fromHSV(1, 1, 1)),
			}),
			Parent = hueTrack,
		})
		local hueKnob = Creator.New("Frame", {
			Size = UDim2.fromOffset(12, 12),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(hue / 360, 0, 0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = hueHolder,
		})
		Creator.pill(hueKnob)
		Creator.New("UIStroke", {
			Thickness = 2,
			Color = Color3.new(0, 0, 0),
			Transparency = 0.55,
			Parent = hueKnob,
		})
		local hueHit = Creator.New("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = hueHolder,
		})

		-- alpha
		local alphaHolder = Creator.New("Frame", {
			Size = UDim2.new(1, -20, 0, 14),
			Position = UDim2.fromOffset(10, ALPHA_Y),
			BackgroundTransparency = 1,
			Parent = panel,
		})
		local alphaTrack = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 0, 8),
			Position = UDim2.new(0, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BackgroundColor3 = Theme.Token("inset"),
			BorderSizePixel = 0,
			Parent = alphaHolder,
		})
		Creator.pill(alphaTrack)
		Creator.stroke(alphaTrack, 1, "line", "lineT")
		local alphaFill = Creator.New("Frame", {
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundColor3 = color,
			BorderSizePixel = 0,
			Parent = alphaTrack,
		})
		Creator.pill(alphaFill)
		Creator.New("UIGradient", {
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Parent = alphaFill,
		})
		local alphaKnob = Creator.New("Frame", {
			Size = UDim2.fromOffset(12, 12),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(transparency, 0, 0.5, 0),
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 3,
			Parent = alphaHolder,
		})
		Creator.pill(alphaKnob)
		Creator.New("UIStroke", {
			Thickness = 2,
			Color = Color3.new(0, 0, 0),
			Transparency = 0.55,
			Parent = alphaKnob,
		})
		local alphaHit = Creator.New("TextButton", {
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.new(1, 0, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 6,
			Parent = alphaHolder,
		})

		-- hex row
		local hexBox = Creator.New("TextBox", {
			Text = "#" .. hexOf(color),
			ClearTextOnFocus = false,
			Font = Enum.Font.Code,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Left,
			Size = UDim2.fromOffset(96, ctrlH),
			Position = UDim2.fromOffset(10, HEX_Y),
			BorderSizePixel = 0,
			Theme = { BackgroundColor3 = "inset", TextColor3 = "text" },
			Parent = panel,
		})
		Creator.corner(hexBox, 6)
		Creator.pad(hexBox, 0, 7, 0, 7)
		Creator.stroke(hexBox, 1, "line", "lineT")

		local alphaLabel = Creator.New("TextLabel", {
			BackgroundTransparency = 1,
			Font = Enum.Font.Code,
			TextSize = 10,
			Text = "100%",
			TextXAlignment = Enum.TextXAlignment.Right,
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.new(1, -10, 0, HEX_Y),
			Size = UDim2.fromOffset(70, ctrlH),
			Theme = { TextColor3 = "text3" },
			Parent = panel,
		})

		ui = {
			sq = sq,
			pointer = pointer,
			hueKnob = hueKnob,
			alphaKnob = alphaKnob,
			alphaFill = alphaFill,
			alphaLabel = alphaLabel,
			hexBox = hexBox,
			syncing = false,
		}

		-- ── interactions ─────────────────────────────────────────────────────
		local function setSV(input)
			local abs = sq.AbsolutePosition
			local size = sq.AbsoluteSize
			local fx = Util.clamp((input.Position.X - abs.X) / math.max(size.X, 1), 0, 1)
			local fy = Util.clamp((input.Position.Y - abs.Y) / math.max(size.Y, 1), 0, 1)
			sat = 1 - fx
			val = 1 - fy
			color = Color3.fromHSV(hue, sat, val)
			refresh()
			commit()
		end

		svHit.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
				return
			end
			setSV(input)
			Util.trackDrag(input, setSV)
		end)

		hueHit.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
				return
			end
			local function setHue(i)
				local abs = hueHolder.AbsolutePosition
				local w = hueHolder.AbsoluteSize.X
				local frac = Util.clamp((i.Position.X - abs.X) / math.max(w, 1), 0, 1)
				hue = math.min(frac * 360, 359.99)
				color = Color3.fromHSV(hue, sat, val)
				refresh()
				commit()
			end
			setHue(input)
			Util.trackDrag(input, setHue)
		end)

		alphaHit.InputBegan:Connect(function(input)
			local t = input.UserInputType
			if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
				return
			end
			local function setAlpha(i)
				local abs = alphaHolder.AbsolutePosition
				local w = alphaHolder.AbsoluteSize.X
				transparency = Util.clamp((i.Position.X - abs.X) / math.max(w, 1), 0, 1)
				refresh()
				commit()
			end
			setAlpha(input)
			Util.trackDrag(input, setAlpha)
		end)

		hexBox:GetPropertyChangedSignal("Text"):Connect(function()
			if not ui or ui.syncing then
				return
			end
			local digits = string.gsub(hexBox.Text or "", "[^%x]", "")
			if #digits == 6 then
				local ok, parsed = pcall(Color3.fromHex, "#" .. digits)
				if ok and typeof(parsed) == "Color3" then
					color = parsed
					hue, sat, val = color:ToHSV()
					refresh()
					commit()
				end
			end
		end)

		refresh()
	end

	anchor.MouseButton1Click:Connect(function()
		if el.locked or not el.alive or el:ClickBlocked() then
			return
		end
		if win._popover and win._popover.anchor == anchor then
			win:ClosePopover()
		else
			openPopover()
		end
	end)

	-- ── public methods ───────────────────────────────────────────────────────
	function el:Open()
		if self.locked or not self.alive then
			return
		end
		if win._popover and win._popover.anchor == anchor then
			return
		end
		openPopover()
	end

	function el:Set(value, silent, trans)
		if type(value) == "table" then
			local data = value
			if trans == nil then
				trans = data.transparency
			end
			value = data.color or data.value
		end
		local c = value
		if type(c) == "string" then
			local ok, parsed = pcall(Color3.fromHex, c)
			c = ok and parsed or nil
		end
		if typeof(c) == "Color3" then
			hue, sat, val = c:ToHSV()
			color = c
		end
		if trans ~= nil then
			transparency = Util.clamp(tonumber(trans) or 0, 0, 1)
		end
		refresh()
		self:_commit(color, silent)
	end

	function el:SetTransparency(value, silent)
		transparency = Util.clamp(tonumber(value) or 0, 0, 1)
		refresh()
		self:_commit(color, silent)
	end

	function el:GetTransparency()
		return transparency
	end

	function el:Describe()
		return Util.colorHex(color)
	end

	function el:Serialize()
		return { __type = "Colorpicker", color = Util.colorHex(color), transparency = transparency }
	end

	function el:Deserialize(data)
		if type(data) ~= "table" then
			return
		end
		self:Set(data.color or data.value, nil, data.transparency or 0)
	end

	el:OnLockChanged(function(locked)
		swatch.BackgroundTransparency = locked and 0.5 or 0
		hexLabel.TextTransparency = locked and 0.5 or 0
		if locked and win._popover and win._popover.anchor == anchor then
			win:ClosePopover()
		end
	end)

	local baseDestroy = el.Destroy
	function el:Destroy()
		if win._popover and win._popover.anchor == anchor then
			win:ClosePopover()
		end
		baseDestroy(self)
	end

	el:Set(cfg.Default or Color3.fromHex("#FF8A3D"), true, cfg.Transparency or 0)
	el:CaptureDefault()
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Colorpicker = Colorpicker
