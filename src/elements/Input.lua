-- Sable · elements/Input.lua

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Input = {}

local function sanitizeNumeric(text)
	local out = ""
	local dot = false
	local start = 1
	if string.sub(text, 1, 1) == "-" then
		out = "-"
		start = 2
	end
	for i = start, #text do
		local ch = string.sub(text, i, i)
		if string.match(ch, "%d") then
			out = out .. ch
		elseif ch == "." and not dot then
			dot = true
			out = out .. ch
		end
	end
	return out
end

function Input.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Input"
	local el = Element.new(win, section, cfg, { icon = "text-cursor-input" })

	local finished = cfg.Finished == true
	local numeric = cfg.Numeric == true
	local pattern = cfg.Pattern
	local width = tonumber(cfg.Width) or 130
	local boxH = win.touch and 32 or 26
	local updating = false

	local box = Creator.New("TextBox", {
		Name = "Input",
		Text = "",
		PlaceholderText = cfg.Placeholder or "",
		ClearTextOnFocus = false,
		Font = Enum.Font.Gotham,
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.None,
		Size = UDim2.new(0, width, 0, boxH),
		LayoutOrder = 20,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text", PlaceholderColor3 = "text3" },
		Parent = el.Control,
	})
	Creator.corner(box, 6)
	Creator.pad(box, 0, 8, 0, 8)
	local stroke = Creator.stroke(box, 1, "line", "lineT")

	local function isValid(text)
		if text == "" then
			return true
		end
		if numeric then
			-- optional minus + digits with at most one dot; must contain a digit and parse as a number
			local shapeOk = string.match(text, "^[%d%.]+$") ~= nil or string.match(text, "^%-[%d%.]+$") ~= nil
			if not shapeOk or not string.find(text, "%d") or tonumber(text) == nil then
				return false
			end
		end
		if pattern and not string.match(text, pattern) then
			return false
		end
		return true
	end

	local function markValidity(valid)
		if valid then
			Theme:Apply(stroke)
		else
			stroke.Color = Theme.Token("bad")
			stroke.Transparency = 0.25
		end
	end

	box.Focused:Connect(function()
		stroke.Color = Theme.Token("accent")
		stroke.Transparency = 0
	end)

	box.FocusLost:Connect(function()
		Theme:Apply(stroke)
		if finished and el.alive then
			local text = box.Text or ""
			if isValid(text) then
				el:_commit(text)
			end
		end
	end)

	box:GetPropertyChangedSignal("Text"):Connect(function()
		if updating or not el.alive then
			return
		end
		local text = box.Text or ""
		if numeric then
			local clean = sanitizeNumeric(text)
			if clean ~= text then
				updating = true
				box.Text = clean
				updating = false
				text = clean
			end
		end
		local valid = isValid(text)
		if finished then
			markValidity(valid)
			return
		end
		if valid then
			el:_commit(text)
		end
	end)

	function el:Set(value, silent)
		value = tostring(value == nil and "" or value)
		updating = true
		box.Text = value
		updating = false
		self:_commit(value, silent)
	end

	function el:Focus()
		if self.locked or not self.alive then
			return
		end
		box:CaptureFocus()
	end

	function el:Describe()
		local text = tostring(self.value or "")
		if #text > 18 then
			text = string.sub(text, 1, 16) .. "…"
		end
		return text
	end

	el:OnLockChanged(function(locked)
		box.TextTransparency = locked and 0.5 or 0
	end)

	function el:Serialize()
		return { __type = "Input", value = self.value }
	end

	function el:Deserialize(data)
		if type(data) ~= "table" then
			return
		end
		self:Set(data.value == nil and "" or tostring(data.value))
	end

	local default = cfg.Default
	if default == nil then
		default = ""
	end
	el:Set(tostring(default), true)
	el:CaptureDefault()
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Input = Input
