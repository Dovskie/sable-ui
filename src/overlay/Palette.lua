-- Sable · overlay/Palette.lua
-- Command palette (Ctrl+K): fuzzy search over elements, tabs and actions.
-- Enter toggles/runs/jumps, Left/Right adjusts sliders, Tab/Shift+Tab moves, Esc closes.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Icons = Sable.Icons

local UIS = Util.svc("UserInputService")

local Palette = {}
Palette.__index = Palette

local PANEL_W = 480
-- The palette layer begins under the header so the header controls stay clickable.
local TOP = 52
local INPUT_H = 46
local ROW_H = 36
local MAX_ROWS = 7
local FOOTER_H = 28
local LIST_PAD = 4

local SKIP_TYPES = { Paragraph = true, Divider = true, Tag = true }

local HINTS = {
	{ "↑↓", "Navigate", 66 },
	{ "↵", "Toggle / Run", 92 },
	{ "←→", "Adjust", 62 },
	{ "Esc", "Close", 58 },
}

function Palette.new(win)
	return setmetatable({
		win = win,
		open = false,
		overlay = nil,
		panel = nil,
		list = nil,
		input = nil,
		query = "",
		entries = {},
		rows = {},
		index = 1,
		allEntries = nil,
	}, Palette)
end

function Palette:IsOpen()
	return self.open == true and self.overlay ~= nil and self.overlay.Parent ~= nil
end

-- ── data ─────────────────────────────────────────────────────────────────────

local function valueText(entry)
	if entry.kind == "element" then
		local ok, res = pcall(function()
			return entry.ref:Describe()
		end)
		return ok and tostring(res or "") or ""
	elseif entry.kind == "tab" then
		return tostring(#entry.ref.elements) .. " items"
	end
	return ""
end

function Palette:Collect()
	local win = self.win
	local entries = {}

	for _, el in ipairs(win.elements) do
		if el.alive and not SKIP_TYPES[el.type] and el.section and el.section.tab and el.paletteHidden ~= true then
			local tab = el.section.tab
			entries[#entries + 1] = {
				kind = "element",
				ref = el,
				title = tostring(el.cfg.Title or el.type),
				category = tab.title .. " › " .. el.section.title,
				icon = el.elementIcon or Icons.types[el.type] or "square",
				keywords = { tab.title, el.section.title, tostring(el.flag or ""), el.type },
			}
		end
	end

	for _, tab in ipairs(win.tabs) do
		entries[#entries + 1] = {
			kind = "tab",
			ref = tab,
			title = tab.title,
			category = "Tab",
			icon = tab.iconName or "table-of-contents",
			keywords = { "tab", "go", "open", "jump" },
		}
	end

	for _, cmd in ipairs(win.commands) do
		entries[#entries + 1] = {
			kind = "command",
			ref = cmd,
			title = cmd.Title or "Action",
			category = cmd.Category or "Action",
			icon = cmd.Icon or "command",
			keywords = cmd.Keywords or {},
		}
	end

	return entries
end

function Palette:Compute(query)
	-- Collect once per open; on 200+ elements this avoids rebuilding the index on every keystroke.
	local all = self.allEntries or self:Collect()
	local q = string.lower(string.match(query or "", "^%s*(.-)%s*$") or "")
	if q == "" then
		return all
	end

	local scored = {}
	for i, entry in ipairs(all) do
		local best = Util.fuzzy(q, entry.title)
		for _, kw in ipairs(entry.keywords or {}) do
			if kw ~= "" then
				local score = Util.fuzzy(q, tostring(kw))
				if score and (not best or score > best) then
					best = score
				end
			end
		end
		local catScore = Util.fuzzy(q, entry.category)
		if catScore then
			catScore = catScore * 0.75
			if not best or catScore > best then
				best = catScore
			end
		end
		if best then
			scored[#scored + 1] = { entry = entry, score = best, order = i }
		end
	end

	table.sort(scored, function(a, b)
		if a.score ~= b.score then
			return a.score > b.score
		end
		return a.order < b.order
	end)

	local out = {}
	for i, item in ipairs(scored) do
		if i > 80 then
			break
		end
		out[i] = item.entry
	end
	return out
end

-- ── build ────────────────────────────────────────────────────────────────────

function Palette:Build()
	local win = self.win
	local root = win.root
	if not root then
		return
	end

	-- Starts below the header: the scrim must not cover the search, minimize or
	-- close buttons, so clicking close while the palette is open still hides the window.
	local layer = Creator.New("Frame", {
		Name = "PaletteLayer",
		Position = UDim2.new(0, 0, 0, TOP),
		Size = UDim2.new(1, 0, 1, -TOP),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 30,
		Parent = root,
	})
	self.overlay = layer

	local scrim = Creator.New("TextButton", {
		Name = "Scrim",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(1, 0, 1, 0),
		BorderSizePixel = 0,
		ZIndex = 1,
		Theme = { BackgroundColor3 = "scrim", BackgroundTransparency = "scrimT" },
		Parent = layer,
	})
	scrim.MouseButton1Click:Connect(function()
		self:Close()
	end)

	local designW = win.designW or 720
	local panel = Creator.New("Frame", {
		Name = "Palette",
		Size = UDim2.fromOffset(PANEL_W, INPUT_H + LIST_PAD * 2 + ROW_H + FOOTER_H),
		Position = UDim2.fromOffset(math.max(0, (designW - PANEL_W) / 2), 0),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		Active = true,
		ZIndex = 2,
		Theme = { BackgroundColor3 = "surface2" },
		Parent = layer,
	})
	Creator.corner(panel, 12)
	Creator.stroke(panel, 1, "line", "lineT")
	self.panel = panel

	-- search input
	Creator.icon(panel, "search", 14, "text3", {
		Position = UDim2.new(0, 14, 0, INPUT_H / 2),
		AnchorPoint = Vector2.new(0, 0.5),
		ZIndex = 3,
	})

	local input = Creator.New("TextBox", {
		Name = "Query",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(38, 0),
		Size = UDim2.new(1, -90, 0, INPUT_H),
		Text = "",
		PlaceholderText = "Search elements, tabs, actions…",
		ClearTextOnFocus = false,
		Font = Enum.Font.Gotham,
		TextSize = 13,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 3,
		Theme = { TextColor3 = "text", PlaceholderColor3 = "text3" },
		Parent = panel,
	})
	self.input = input

	local escChip = Creator.New("TextLabel", {
		Text = "ESC",
		BackgroundTransparency = 0,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -12, 0, INPUT_H / 2),
		Size = UDim2.fromOffset(34, 18),
		Font = Enum.Font.Code,
		TextSize = 9,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 3,
		Theme = { BackgroundColor3 = "raised", TextColor3 = "text3" },
		Parent = panel,
	})
	Creator.corner(escChip, 4)
	Creator.stroke(escChip, 1, "line", "lineT")

	Creator.New("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Position = UDim2.fromOffset(0, INPUT_H),
		ZIndex = 3,
		Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
		Parent = panel,
	})

	-- results
	local list = Creator.New("ScrollingFrame", {
		Name = "Results",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, INPUT_H),
		Size = UDim2.new(1, 0, 0, LIST_PAD * 2 + ROW_H),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = Theme.Token("scroll"),
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		ZIndex = 2,
		Parent = panel,
	})
	Creator.pad(list, LIST_PAD, 5, LIST_PAD, 5)
	Creator.list(list, false, 0, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	self.list = list

	-- footer hints
	local footer = Creator.New("Frame", {
		Name = "Footer",
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 1, -FOOTER_H),
		Size = UDim2.new(1, 0, 0, FOOTER_H),
		ZIndex = 4,
		Parent = panel,
	})
	Creator.New("Frame", {
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 1),
		Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
		Parent = footer,
	})
	Creator.pad(footer, 0, 12, 0, 12)
	local x = 0
	for _, hint in ipairs(HINTS) do
		local width = hint[3]
		local holder = Creator.New("Frame", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(x, 0),
			Size = UDim2.fromOffset(width, FOOTER_H),
			ZIndex = 5,
			Parent = footer,
		})
		Creator.New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(0, 0),
			Size = UDim2.fromOffset(22, FOOTER_H),
			Font = Enum.Font.Code,
			TextSize = 9,
			Text = hint[1],
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			Theme = { TextColor3 = "text2" },
			Parent = holder,
		})
		Creator.New("TextLabel", {
			BackgroundTransparency = 1,
			Position = UDim2.fromOffset(23, 0),
			Size = UDim2.fromOffset(width - 23, FOOTER_H),
			Font = Enum.Font.Gotham,
			TextSize = 10,
			Text = hint[2],
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			Theme = { TextColor3 = "text3" },
			Parent = holder,
		})
		x = x + width + 6
	end

	input:GetPropertyChangedSignal("Text"):Connect(function()
		if self.input ~= input then
			return
		end
		self.query = input.Text or ""
		self:Rebuild(self.query)
	end)
end

function Palette:BuildRow(entry, index)
	local list = self.list
	local btn = Creator.New("TextButton", {
		Name = "Row",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		-- the list has LIST_PAD left/right UIPadding; rows subtract both pads themselves
		Size = UDim2.new(1, -LIST_PAD * 2, 0, ROW_H),
		BackgroundColor3 = Theme.Token("accent"),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = index,
		ZIndex = 2,
		Parent = list,
	})
	Creator.corner(btn, 7)

	local chip = Creator.New("Frame", {
		Name = "Chip",
		Size = UDim2.fromOffset(22, 22),
		Position = UDim2.new(0, 8, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = btn,
	})
	Creator.corner(chip, 6)
	local chipStroke = Creator.New("UIStroke", {
		Thickness = 1,
		Color = Theme.Token("lineSoft"),
		Transparency = Theme.Token("lineSoftT"),
		Parent = chip,
	})

	local icon = Creator.icon(chip, entry.icon or "square", 12, "text3", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		ZIndex = 4,
	})
	Theme:Unbind(icon)

	local title = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 38, 0, 0),
		Size = UDim2.new(1, -306, 0, ROW_H),
		Font = Enum.Font.Gotham,
		TextSize = 12,
		Text = entry.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = btn,
	})

	local value = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -158, 0.5, 0),
		Size = UDim2.fromOffset(108, 16),
		Font = Enum.Font.Code,
		TextSize = 10,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Parent = btn,
	})

	local cat = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(140, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 9,
		Text = string.upper(entry.category),
		TextXAlignment = Enum.TextXAlignment.Right,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 3,
		Theme = { TextColor3 = "muted" },
		Parent = btn,
	})

	local row = { entry = entry, index = index, button = btn }

	function row.setActive(active)
		local t = Theme.tokens
		btn.BackgroundTransparency = active and 0.88 or 1
		btn.BackgroundColor3 = t.accent
		title.TextColor3 = active and t.text or t.text2
		chip.BackgroundColor3 = active and t.accentSoft or t.raised
		chipStroke.Color = active and t.accent or t.lineSoft
		chipStroke.Transparency = active and 0.75 or t.lineSoftT
		icon.ImageColor3 = active and t.accent or t.text3
	end

	function row.refreshValue()
		local t = Theme.tokens
		local text = valueText(entry)
		value.Text = text
		if entry.kind == "element" and entry.ref.type == "Toggle" then
			value.TextColor3 = entry.ref.value == true and t.accent or t.text3
		elseif entry.kind == "element" and entry.ref.type == "Slider" then
			value.TextColor3 = t.text2
		else
			value.TextColor3 = t.text2
		end
	end

	row.refreshValue()

	btn.MouseEnter:Connect(function()
		if self.index ~= index then
			self.index = index
			self:UpdateSelection()
		end
	end)
	btn.MouseButton1Click:Connect(function()
		if not self:IsOpen() then
			return
		end
		self.index = index
		self:UpdateSelection()
		self:Activate()
	end)

	return row
end

function Palette:Resize(count)
	local visibleRows = math.max(1, math.min(MAX_ROWS, count))
	local listH = visibleRows * ROW_H + LIST_PAD * 2
	if self.list then
		self.list.Size = UDim2.new(1, 0, 0, listH)
	end
	if self.panel then
		self.panel.Size = UDim2.fromOffset(PANEL_W, INPUT_H + listH + FOOTER_H)
	end
end

function Palette:Rebuild(query)
	if not self:IsOpen() then
		return
	end
	self.entries = self:Compute(query)
	self.index = 1
	for _, child in ipairs(self.list:GetChildren()) do
		if child:IsA("TextButton") or child:IsA("TextLabel") then
			child:Destroy()
		end
	end
	self.rows = {}
	local n = #self.entries
	self:Resize(n)
	if n == 0 then
		Creator.New("TextLabel", {
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, ROW_H),
			Font = Enum.Font.Gotham,
			TextSize = 11,
			Text = "No matches",
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			LayoutOrder = 1,
			Theme = { TextColor3 = "text3" },
			Parent = self.list,
		})
		return
	end
	for i, entry in ipairs(self.entries) do
		self.rows[i] = self:BuildRow(entry, i)
	end
	self:UpdateSelection()
end

function Palette:UpdateSelection()
	for i, row in ipairs(self.rows) do
		row.setActive(i == self.index)
	end
	local list = self.list
	if not list or not self.rows[self.index] then
		return
	end
	local rowTop = LIST_PAD + (self.index - 1) * ROW_H
	local viewH = list.Size.Y.Offset
	local viewTop = list.CanvasPosition.Y
	if rowTop < viewTop then
		viewTop = rowTop
	elseif rowTop + ROW_H > viewTop + viewH - LIST_PAD then
		viewTop = rowTop + ROW_H - viewH + LIST_PAD
	end
	list.CanvasPosition = Vector2.new(0, math.max(0, viewTop))
end

-- ── actions ──────────────────────────────────────────────────────────────────

function Palette:Move(delta)
	local n = #self.entries
	if n == 0 then
		return
	end
	self.index = ((self.index - 1 + delta) % n) + 1
	self:UpdateSelection()
end

function Palette:Activate()
	local entry = self.entries[self.index]
	if not entry then
		return
	end
	local win = self.win

	if entry.kind == "tab" then
		self:Close()
		win:SelectTab(entry.ref)
		return
	end
	if entry.kind == "command" then
		self:Close()
		win:RunCallback(entry.ref.Run, win)
		return
	end

	local el = entry.ref
	if not el.alive then
		self:Rebuild(self.query)
		return
	end
	if el.locked then
		win:Notify({
			Title = el.cfg.Title or el.type,
			Content = el.cfg.LockedTitle or "This option is locked",
			Kind = "warn",
			Duration = 2.5,
			Sticky = false,
		})
		return
	end

	if el.type == "Toggle" then
		el:Toggle()
		local row = self.rows[self.index]
		if row then
			row.refreshValue()
		end
		return
	end

	self:Close()
	if el.type == "Button" then
		win:SelectTab(el.section.tab)
		task.defer(function()
			if el.alive then
				el:Highlight()
				el:Invoke()
			end
		end)
	else
		win:JumpToElement(el, true)
	end
end

function Palette:HandleInput(input)
	if not self:IsOpen() then
		return false
	end
	local key = input.KeyCode
	if key == Enum.KeyCode.K then
		local ctrl = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
		if ctrl then
			self:Close()
			return true
		end
	end
	if key == Enum.KeyCode.Escape then
		self:Close()
		return true
	elseif key == Enum.KeyCode.Down then
		self:Move(1)
		return true
	elseif key == Enum.KeyCode.Up then
		self:Move(-1)
		return true
	elseif key == Enum.KeyCode.Return or key == Enum.KeyCode.KeypadEnter then
		self:Activate()
		return true
	elseif key == Enum.KeyCode.Tab then
		local shift = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
		self:Move(shift and -1 or 1)
		return true
	elseif key == Enum.KeyCode.Left or key == Enum.KeyCode.Right then
		local entry = self.entries[self.index]
		if entry and entry.kind == "element" and entry.ref.type == "Slider" then
			local shift = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
			local pom = (entry.ref.step or 1) * (shift and 10 or 1)
			entry.ref:Step(key == Enum.KeyCode.Left and -pom or pom)
			local row = self.rows[self.index]
			if row then
				row.refreshValue()
			end
			return true
		end
	end
	return false
end

function Palette:Open()
	if not self.win._alive or self:IsOpen() then
		return
	end
	if self.win._dialog then
		return
	end
	self.win:ClosePopover()
	self:Build()
	if not self.overlay then
		return
	end
	self.open = true
	self.query = ""
	self.allEntries = self:Collect()
	if self.input then
		self.input.Text = ""
	end
	self:Rebuild("")
	task.defer(function()
		if self:IsOpen() and self.input and self.input.Parent then
			self.input:CaptureFocus()
		end
	end)
end

function Palette:Close()
	self.open = false
	local overlay = self.overlay
	self.overlay = nil
	self.panel = nil
	self.list = nil
	self.input = nil
	self.rows = {}
	self.entries = {}
	self.index = 1
	self.allEntries = nil
	if overlay then
		pcall(function()
			overlay:Destroy()
		end)
	end
end

function Palette:Toggle()
	if self:IsOpen() then
		self:Close()
	else
		self:Open()
	end
end

Sable.Palette = Palette
