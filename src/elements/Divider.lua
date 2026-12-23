-- Sable · elements/Divider.lua
-- Thin horizontal rule, optionally with a centered caption.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Divider = {}

function Divider.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Divider"
	local el = Element.new(win, section, cfg, { icon = "minus" })
	el.isBlock = true

	el.TitleLabel.Visible = false
	el.DescLabel.Visible = false
	el.Control.Visible = false
	el.LockIcon.Visible = false
	for _, child in ipairs(el.Frame:GetChildren()) do
		if child:IsA("Frame") and child ~= el.Control then
			child:Destroy()
		end
	end

	local frame = el.Frame
	frame.Size = UDim2.new(1, 0, 0, 26)
	frame.BackgroundTransparency = 1

	local title = cfg.Title and tostring(cfg.Title) or nil
	if title and title ~= "" then
		local labelW = math.min(260, math.max(40, #title * 6.2 + 18))
		local sideW = UDim2.new(0.5, -(labelW / 2) - 10, 0, 1)

		local left = Creator.New("Frame", {
			Size = sideW,
			Position = UDim2.new(0, 4, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BorderSizePixel = 0,
			Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
			Parent = frame,
		})
		local right = Creator.New("Frame", {
			Size = sideW,
			Position = UDim2.new(1, -4, 0.5, 0),
			AnchorPoint = Vector2.new(1, 0.5),
			BorderSizePixel = 0,
			Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
			Parent = frame,
		})
		local caption = Creator.New("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(labelW, 20),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			AnchorPoint = Vector2.new(0.5, 0.5),
			Font = Enum.Font.GothamMedium,
			TextSize = 10,
			Text = string.upper(title),
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			Theme = { TextColor3 = "muted" },
			Parent = frame,
		})
		el.Caption = caption
		el.LeftLine = left
		el.RightLine = right
	else
		Creator.New("Frame", {
			Size = UDim2.new(1, -8, 0, 1),
			Position = UDim2.new(0, 4, 0.5, 0),
			AnchorPoint = Vector2.new(0, 0.5),
			BorderSizePixel = 0,
			Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
			Parent = frame,
		})
	end

	function el:Describe()
		return ""
	end

	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Divider = Divider
