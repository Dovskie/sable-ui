-- Sable · elements/Tag.lua
-- Row with a small accent pill on the right, e.g. "BETA", "NEW", "v2".

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Tag = {}

function Tag.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Tag"
	local el = Element.new(win, section, cfg, { icon = "bookmark" })

	local pill = Creator.New("TextLabel", {
		Name = "Tag",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 20),
		Font = Enum.Font.GothamMedium,
		TextSize = 9,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 20,
		Theme = {
			BackgroundColor3 = "accent",
			BackgroundTransparency = "accentBgT",
			TextColor3 = "accentHi",
		},
		Parent = el.Control,
	})
	Creator.corner(pill, 5)
	Creator.pad(pill, 0, 7, 0, 7)
	Creator.stroke(pill, 1, "accent", "accentStrokeT")
	Creator.New("UISizeConstraint", {
		MinSize = Vector2.new(30, 20),
		Parent = pill,
	})

	function el:Set(value, silent)
		local text = string.upper(tostring(value or ""))
		pill.Text = text
		self:_commit(text, silent)
	end

	function el:Describe()
		return tostring(self.value or "")
	end

	el:Set(cfg.Text or cfg.Default or "TAG", true)
	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Tag = Tag
