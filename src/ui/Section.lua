-- Sable · ui/Section.lua
-- Collapsible group of elements inside a tab.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator

local Section = {}
Section.__index = Section

local HEADER_H = 30

function Section.new(tab, title, opts)
	opts = opts or {}
	local win = tab.win
	local self = setmetatable({}, Section)
	self.tab = tab
	self.win = win
	self.title = tostring(title or "Section")
	self.elements = {}
	self.collapsed = opts.Collapsed == true
	local headerH = win.touch and 38 or HEADER_H

	local frame = Creator.New("Frame", {
		Name = "Section:" .. self.title,
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = tab:NextSectionOrder(),
		Parent = tab.Inner,
	})
	self.Frame = frame

	local header = Creator.New("TextButton", {
		Name = "Header",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(1, 0, 0, headerH),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = frame,
	})
	self.Header = header

	local label = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(4, math.floor((headerH - 16) / 2)),
		Size = UDim2.new(1, -32, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		Text = string.upper(self.title),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		RichText = false,
		Theme = { TextColor3 = "muted" },
		Parent = header,
	})
	self.Label = label

	local chevron = Creator.icon(header, "chevron-down", 12, "text3", {
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
	})
	self.Chevron = chevron

	local body = Creator.New("Frame", {
		Name = "Body",
		Size = UDim2.new(1, 0, 0, 0),
		Position = UDim2.fromOffset(0, headerH),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Parent = frame,
	})
	Creator.list(body, false, 0, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	self.Body = body

	header.MouseEnter:Connect(function()
		chevron.ImageTransparency = 0
		chevron.ImageColor3 = Theme.Token("text2")
	end)
	header.MouseLeave:Connect(function()
		Theme:Apply(chevron)
	end)
	header.MouseButton1Click:Connect(function()
		self:Toggle()
	end)

	self.Chevron.Rotation = self.collapsed and -90 or 0
	body.Visible = not self.collapsed
	return self
end

function Section:SetCollapsed(value)
	value = value == true
	if self.collapsed == value then
		return
	end
	self.collapsed = value
	self.Body.Visible = not value
	self.Chevron.Rotation = value and -90 or 0
end

function Section:Toggle()
	self:SetCollapsed(not self.collapsed)
end

function Section:Add(el)
	table.insert(self.elements, el)
	table.insert(self.tab.elements, el)
	self:UpdateVisibility()
end

function Section:Remove(el)
	for i = #self.elements, 1, -1 do
		if self.elements[i] == el then
			table.remove(self.elements, i)
		end
	end
	for i = #self.tab.elements, 1, -1 do
		if self.tab.elements[i] == el then
			table.remove(self.tab.elements, i)
		end
	end
	self:UpdateVisibility()
end

function Section:VisibleCount()
	local count = 0
	for _, el in ipairs(self.elements) do
		if el.alive and el.visible then
			count = count + 1
		end
	end
	return count
end

-- Hides the whole section (header included) when it has no visible elements.
function Section:UpdateVisibility()
	if not self.Frame or not self.Frame.Parent then
		return
	end
	local anyVisible = false
	for _, el in ipairs(self.elements) do
		if el.alive and el.visible then
			anyVisible = true
			break
		end
	end
	self.Frame.Visible = anyVisible
end

function Section:SetTitle(text)
	self.title = tostring(text or "")
	self.Label.Text = string.upper(self.title)
end

-- ── element constructors ─────────────────────────────────────────────────────

function Section:AddElement(typeName, cfg)
	local factory = Sable.Elements and Sable.Elements[typeName]
	if not factory then
		warn("[Sable] unknown element type: " .. tostring(typeName))
		return nil
	end
	return factory.new(self.win, self, cfg or {})
end

function Section:Toggle(cfg)
	if cfg == nil then
		-- Section:Toggle() with no cfg collapses or expands the section.
		self:SetCollapsed(not self.collapsed)
		return nil
	end
	return self:AddElement("Toggle", cfg)
end

function Section:Slider(cfg)
	return self:AddElement("Slider", cfg)
end

function Section:Dropdown(cfg)
	return self:AddElement("Dropdown", cfg)
end

function Section:Input(cfg)
	return self:AddElement("Input", cfg)
end

function Section:Keybind(cfg)
	return self:AddElement("Keybind", cfg)
end

function Section:Colorpicker(cfg)
	return self:AddElement("Colorpicker", cfg)
end

function Section:Button(cfg)
	return self:AddElement("Button", cfg)
end

function Section:Paragraph(cfg)
	return self:AddElement("Paragraph", cfg)
end

function Section:Divider(cfg)
	return self:AddElement("Divider", cfg)
end

function Section:Tag(cfg)
	return self:AddElement("Tag", cfg)
end

function Section:Destroy()
	if self._destroyed then
		return
	end
	self._destroyed = true
	local els = {}
	for i, el in ipairs(self.elements) do
		els[i] = el
	end
	self.elements = {}
	for i = #els, 1, -1 do
		local el = els[i]
		if el and el.Destroy then
			pcall(el.Destroy, el)
		end
	end
	if self.Frame then
		pcall(function()
			self.Frame:Destroy()
		end)
	end
end

Sable.Section = Section
