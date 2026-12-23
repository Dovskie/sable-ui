-- Sable · ui/Tab.lua
-- Tab page: scrolling content with sections + sidebar entry.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Icons = Sable.Icons
local Section = Sable.Section

local Tab = {}
Tab.__index = Tab

function Tab.new(win, cfg)
	cfg = cfg or {}
	local self = setmetatable({}, Tab)
	self.win = win
	self.title = tostring(cfg.Title or "Tab")
	self.iconName = cfg.Icon or "square"
	self.badge = cfg.Badge
	self.sections = {}
	self.elements = {}
	self._sectionOrder = 0

	local scroll = Creator.New("ScrollingFrame", {
		Name = "Tab:" .. self.title,
		Size = UDim2.new(1, 0, 1, 0),
		Position = UDim2.fromOffset(0, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = Theme.Token("scroll"),
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		Visible = false,
		Parent = win.contentHolder,
	})
	Creator.pad(scroll, 8, 14, 4, 18)
	self.Scroll = scroll

	-- UIPadding offsets children but does not shrink scale-based sizes, so subtract both pads:
	-- 18 left + 14 right = 32.
	local inner = Creator.New("Frame", {
		Name = "Inner",
		Size = UDim2.new(1, -32, 0, 0),
		Position = UDim2.fromOffset(0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = scroll,
	})
	Creator.list(inner, false, 0, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	self.Inner = inner

	-- trailing spacer guarantees room below the last row inside the scroll canvas
	Creator.New("Frame", {
		Name = "Spacer",
		Size = UDim2.new(1, 0, 0, 24),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = 1000000,
		Parent = inner,
	})

	win:_AttachTab(self)
	return self
end

function Tab:NextSectionOrder()
	self._sectionOrder = self._sectionOrder + 1
	return self._sectionOrder
end

function Tab:Section(title, opts)
	local section = Section.new(self, title, opts)
	self.sections[#self.sections + 1] = section
	return section
end

function Tab:Select()
	self.win:SelectTab(self)
	return self
end

function Tab:SetBadge(value)
	self.badge = value
	self.win:UpdateNavBadge(self)
end

function Tab:Destroy()
	self.win:ClosePopover()
	for i = #self.sections, 1, -1 do
		local section = self.sections[i]
		if section then
			pcall(section.Destroy, section)
		end
	end
	self.sections = {}
	self.elements = {}
	if self._nav and self._nav.item then
		pcall(function()
			self._nav.item:Destroy()
		end)
		self._nav = nil
	end
	if self.Scroll then
		pcall(function()
			self.Scroll:Destroy()
		end)
	end
	for i = #self.win.tabs, 1, -1 do
		if self.win.tabs[i] == self then
			table.remove(self.win.tabs, i)
		end
	end
	if self.win.activeTab == self then
		self.win.activeTab = nil
		self.win:SelectTab(1)
	end
end

Sable.Tab = Tab
