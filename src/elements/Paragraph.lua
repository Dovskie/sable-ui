-- Sable · elements/Paragraph.lua
-- Auto-height block of wrapped text. Title = optional heading, Content = body text.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Paragraph = {}

local function flatten(text)
	if type(text) == "table" then
		local parts = {}
		for _, line in ipairs(text) do
			parts[#parts + 1] = tostring(line)
		end
		text = table.concat(parts, "\n")
	end
	return tostring(text or "")
end

function Paragraph.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Paragraph"
	local el = Element.new(win, section, cfg, { icon = "type" })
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

	local headingText = cfg.Title and cfg.Content and cfg.Title or nil
	local bodyText = flatten(cfg.Content ~= nil and cfg.Content or cfg.Title or cfg.Text)

	local frame = el.Frame
	frame.Size = UDim2.new(1, 0, 0, 0)
	frame.AutomaticSize = Enum.AutomaticSize.Y
	frame.ClipsDescendants = false
	frame.BackgroundTransparency = 1

	Creator.list(frame, false, 4, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	Creator.pad(frame, 8, 10, 8, 4)

	local heading = nil
	if headingText then
		heading = Creator.New("TextLabel", {
			Name = "Heading",
			BackgroundTransparency = 1,
			-- the frame pads 10 right + 8 left; UIPadding does not shrink scale-sized children
			Size = UDim2.new(1, -18, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Font = Enum.Font.GothamMedium,
			TextSize = 12,
			Text = tostring(headingText),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			RichText = false,
			LayoutOrder = 1,
			Theme = { TextColor3 = "text" },
			Parent = frame,
		})
	end

	local body = Creator.New("TextLabel", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -18, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		Font = Enum.Font.Gotham,
		TextSize = 12,
		LineHeight = 1.25,
		Text = bodyText,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		RichText = false,
		Visible = bodyText ~= "",
		LayoutOrder = 2,
		Theme = { TextColor3 = "text2" },
		Parent = frame,
	})

	el.HeadingLabel = heading
	el.BodyLabel = body

	function el:SetContent(text)
		bodyText = flatten(text)
		body.Text = bodyText
		body.Visible = bodyText ~= ""
	end

	el.SetText = el.SetContent

	function el:Describe()
		local flat = string.gsub(bodyText, "%s+", " ")
		if #flat > 42 then
			flat = string.sub(flat, 1, 40) .. "…"
		end
		return flat
	end

	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Paragraph = Paragraph
