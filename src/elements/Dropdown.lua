-- Sable · elements/Dropdown.lua
-- Single and multi select, filterable, grouped option headers, max-selected cap,
-- anchored popover.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element
local OptionList = Sable.OptionList

local Dropdown = {}

local ROW_H = 28
local HEADER_H = 22

local function sanitizeLimit(value)
	local n = tonumber(value)
	if not n then
		return nil
	end
	n = math.floor(n)
	if n < 1 then
		return nil
	end
	return n
end

function Dropdown.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Dropdown"
	local el = Element.new(win, section, cfg, { icon = "chevrons-up-down" })

	local rowH = win.touch and 34 or ROW_H
	local headerH = win.touch and 26 or HEADER_H
	local ctrlH = win.touch and 32 or 26
	local multi = cfg.Multi == true
	local maxSelected = sanitizeLimit(cfg.MaxSelected)
	if maxSelected == nil then
		maxSelected = sanitizeLimit(cfg.Max)
	end
	local items, options = OptionList.normalize(cfg.Options)
	local selected
	local list
	local currentQuery = ""
	local limitLabel = nil

	local function findOption(value)
		return OptionList.find(options, value)
	end

	local function selectedCount()
		if multi then
			return OptionList.count(selected, options)
		end
		return selected ~= nil and 1 or 0
	end

	local function atLimit(opt)
		if not multi or not maxSelected then
			return false
		end
		if selected[opt.value] then
			return false
		end
		return selectedCount() >= maxSelected
	end

	-- ── anchor control ───────────────────────────────────────────────────────
	local anchor = Creator.New("TextButton", {
		Name = "Select",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.new(0, 100, 0, ctrlH),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 20,
		BorderSizePixel = 0,
		Theme = { BackgroundColor3 = "inset" },
		Parent = el.Control,
	})
	Creator.corner(anchor, 6)
	Creator.pad(anchor, 0, 7, 0, 8)
	Creator.stroke(anchor, 1, "line", "lineT")
	Creator.New("UISizeConstraint", { MinSize = Vector2.new(100, ctrlH), MaxSize = Vector2.new(220, ctrlH), Parent = anchor })
	Creator.list(anchor, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	Creator.icon(anchor, "chevrons-up-down", 11, "text3", { LayoutOrder = 1 })
	local label = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 20),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 2,
		Theme = { TextColor3 = "text" },
		Parent = anchor,
	})
	Creator.New("UISizeConstraint", { MaxSize = Vector2.new(150, 20), Parent = label })
	local caret = Creator.icon(anchor, "chevron-down", 10, "text3", { LayoutOrder = 3 })

	-- ── state helpers ────────────────────────────────────────────────────────
	local function summary()
		if multi then
			local parts = {}
			for _, opt in ipairs(options) do
				if selected[opt.value] then
					parts[#parts + 1] = opt.label
				end
			end
			local count = #parts
			if count == 0 then
				return "None"
			elseif count == 1 then
				return parts[1]
			elseif count == 2 then
				return parts[1] .. ", " .. parts[2]
			end
			if maxSelected then
				return tostring(count) .. "/" .. tostring(maxSelected) .. " selected"
			end
			return tostring(count) .. " selected"
		end
		local opt = findOption(selected)
		return opt and opt.label or "Select…"
	end

	local function isSelected(opt)
		if multi then
			return selected[opt.value] == true
		end
		return selected == opt.value
	end

	local function updateLimitLabel()
		if limitLabel then
			limitLabel.Text = tostring(selectedCount()) .. "/" .. tostring(maxSelected)
		end
	end

	local rebuild
	local choose

	choose = function(opt)
		if not opt or opt.disabled then
			return
		end
		if multi then
			local nextSelected, changed = OptionList.toggle(selected, opt.value, options, maxSelected)
			if not changed then
				return
			end
			selected = nextSelected
			label.Text = summary()
			updateLimitLabel()
			rebuild(currentQuery)
			el:_commit(selected)
		else
			selected = opt.value
			label.Text = summary()
			win:ClosePopover()
			el:_commit(selected)
		end
	end

	rebuild = function(query)
		if not list or not list.Parent then
			return
		end
		for _, child in ipairs(list:GetChildren()) do
			if child:IsA("TextButton") or child:IsA("TextLabel") then
				child:Destroy()
			end
		end
		local shownItems = OptionList.visible(items, query)
		local index = 0
		local shown = 0
		for _, entry in ipairs(shownItems) do
			index = index + 1
			if entry.kind == "header" then
				local header = Creator.New("TextLabel", {
					Name = "Group",
					BackgroundTransparency = 1,
					Text = string.upper(entry.label),
					Font = Enum.Font.GothamMedium,
					TextSize = 9,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					TextYAlignment = Enum.TextYAlignment.Center,
					Size = UDim2.new(1, -6, 0, headerH),
					LayoutOrder = index,
					Theme = { TextColor3 = "text3" },
					Parent = list,
				})
				Creator.pad(header, 0, 0, 0, 8)
			else
				local opt = entry
				shown = shown + 1
				local active = isSelected(opt)
				local blocked = opt.disabled or atLimit(opt)
				local item = Creator.New("TextButton", {
					Name = opt.label,
					Text = "",
					AutoButtonColor = false,
					Selectable = false,
					-- list has 3px left/right UIPadding; UIPadding does not shrink scale-sized children
					Size = UDim2.new(1, -6, 0, rowH),
					BackgroundTransparency = active and 0.88 or 1,
					BackgroundColor3 = Theme.Token("accent"),
					BorderSizePixel = 0,
					LayoutOrder = index,
					Parent = list,
				})
				Creator.corner(item, 6)

				local textColor = "text2"
				if active then
					textColor = "text"
				elseif blocked then
					textColor = "text3"
				end
				Creator.New("TextLabel", {
					BackgroundTransparency = 1,
					Font = Enum.Font.Gotham,
					TextSize = 11,
					Text = opt.label,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextTruncate = Enum.TextTruncate.AtEnd,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 8, 0.5, 0),
					Size = UDim2.new(1, -30, 0, 20),
					Theme = { TextColor3 = textColor },
					Parent = item,
				})
				if active then
					Creator.icon(item, "check", 11, "accent", {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(1, -8, 0.5, 0),
					})
				end
				if not blocked and not active then
					item.MouseEnter:Connect(function()
						if item.Parent then
							item.BackgroundTransparency = 0.95
						end
					end)
					item.MouseLeave:Connect(function()
						if item.Parent then
							item.BackgroundTransparency = 1
						end
					end)
				end
				item.MouseButton1Click:Connect(function()
					if el.locked or not el.alive then
						return
					end
					choose(opt)
				end)
			end
		end
		if shown == 0 then
			Creator.New("TextLabel", {
				BackgroundTransparency = 1,
				Font = Enum.Font.Gotham,
				TextSize = 11,
				Text = "No results",
				Size = UDim2.new(1, -6, 0, rowH),
				TextXAlignment = Enum.TextXAlignment.Center,
				Theme = { TextColor3 = "text3" },
				LayoutOrder = index + 1,
				Parent = list,
			})
		end
	end

	local function openPopover()
		if el.locked or not el.alive then
			return
		end
		local searchable = cfg.Searchable
		if searchable == nil then
			searchable = #items > 6
		end
		local panelW = maxSelected and 196 or 180
		local contentH = 0
		for _, entry in ipairs(items) do
			if entry.kind == "header" then
				contentH = contentH + headerH
			else
				contentH = contentH + rowH
			end
		end
		if contentH < rowH then
			contentH = rowH
		end
		local listH = math.min(contentH, 7 * rowH) + 6
		local searchH = searchable and 36 or 0
		local footerH = multi and 30 or 0
		local panelH = searchH + listH + footerH

		local panel = win:ShowPopover(anchor, panelW, panelH, function()
			caret.Rotation = 0
			list = nil
			limitLabel = nil
		end)
		if not panel then
			return
		end
		caret.Rotation = 180
		currentQuery = ""

		if searchable then
			local box = Creator.New("TextBox", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, searchH),
				Position = UDim2.new(0, 0, 0, 0),
				Text = "",
				PlaceholderText = "Filter…",
				PlaceholderColor3 = Theme.Token("text3"),
				ClearTextOnFocus = false,
				Font = Enum.Font.Gotham,
				TextSize = 11,
				TextXAlignment = Enum.TextXAlignment.Left,
				Theme = { TextColor3 = "text" },
				Parent = panel,
			})
			Creator.pad(box, 0, 10, 0, 10)
			Creator.New("Frame", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 1),
				Position = UDim2.new(0, 0, 0, searchH),
				Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
				ZIndex = 3,
				Parent = panel,
			})
			box:GetPropertyChangedSignal("Text"):Connect(function()
				currentQuery = box.Text or ""
				rebuild(currentQuery)
			end)
		end

		list = Creator.New("ScrollingFrame", {
			Name = "List",
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			Size = UDim2.new(1, 0, 0, listH),
			Position = UDim2.new(0, 0, 0, searchH),
			CanvasSize = UDim2.new(0, 0, 0, 0),
			AutomaticCanvasSize = Enum.AutomaticSize.Y,
			ScrollingDirection = Enum.ScrollingDirection.Y,
			ScrollBarThickness = 2,
			ScrollBarImageColor3 = Theme.Token("scroll"),
			ElasticBehavior = Enum.ElasticBehavior.Never,
			ZIndex = 2,
			Parent = panel,
		})
		Creator.pad(list, 3, 3, 4, 3)
		Creator.list(list, false, 0)
		rebuild("")

		if multi then
			local footer = Creator.New("Frame", {
				BackgroundTransparency = 1,
				Size = UDim2.new(1, 0, 0, 30),
				Position = UDim2.new(0, 0, 1, -30),
				ZIndex = 3,
				Parent = panel,
			})
			Creator.New("Frame", {
				BackgroundTransparency = 1,
				BorderSizePixel = 0,
				Size = UDim2.new(1, 0, 0, 1),
				Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
				Parent = footer,
			})
			local clearW = maxSelected and 0.34 or 0.5
			local allW = maxSelected and 0.36 or 0.5
			local allX = 1 - allW
			local clearBtn = Creator.New("TextButton", {
				Text = "Clear",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Size = UDim2.new(clearW, 0, 1, 0),
				Font = Enum.Font.GothamMedium,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Left,
				Theme = { TextColor3 = "text3" },
				Parent = footer,
			})
			Creator.pad(clearBtn, 0, 0, 0, 10)
			if maxSelected then
				limitLabel = Creator.New("TextLabel", {
					Name = "Limit",
					BackgroundTransparency = 1,
					Position = UDim2.new(0.34, 0, 0, 0),
					Size = UDim2.new(allX - 0.34, 0, 1, 0),
					Font = Enum.Font.Code,
					TextSize = 10,
					Text = tostring(selectedCount()) .. "/" .. tostring(maxSelected),
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					Theme = { TextColor3 = "text3" },
					Parent = footer,
				})
			end
			local allBtn = Creator.New("TextButton", {
				Text = "Select all",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Position = UDim2.new(allX, 0, 0, 0),
				Size = UDim2.new(allW, 0, 1, 0),
				Font = Enum.Font.GothamMedium,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Right,
				Theme = { TextColor3 = "accent" },
				Parent = footer,
			})
			Creator.pad(allBtn, 0, 10, 0, 0)
			clearBtn.MouseButton1Click:Connect(function()
				if el.locked or not el.alive then
					return
				end
				selected = {}
				label.Text = summary()
				updateLimitLabel()
				rebuild(currentQuery)
				el:_commit(selected)
			end)
			allBtn.MouseButton1Click:Connect(function()
				if el.locked or not el.alive then
					return
				end
				selected = OptionList.selectAll(selected, options, maxSelected)
				label.Text = summary()
				updateLimitLabel()
				rebuild(currentQuery)
				el:_commit(selected)
			end)
		end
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

	function el:Set(value, silent)
		if multi then
			selected = OptionList.selectedMap(value, options, maxSelected)
			self.value = selected
		else
			selected = value
			if selected == nil then
				selected = options[1] and options[1].value or nil
			end
			self.value = selected
		end
		label.Text = summary()
		updateLimitLabel()
		if list then
			rebuild(currentQuery)
		end
		self:_commit(self.value, silent)
	end

	function el:SetOptions(source)
		items, options = OptionList.normalize(source)
		if multi then
			selected = OptionList.applyLimit(selected, options, maxSelected)
			self.value = selected
		else
			if not findOption(selected) then
				selected = options[1] and options[1].value or nil
				self.value = selected
			end
		end
		label.Text = summary()
		updateLimitLabel()
		if list then
			rebuild(currentQuery)
		end
	end

	function el:GetOptions()
		local copy = {}
		for i, opt in ipairs(options) do
			copy[i] = { label = opt.label, value = opt.value, disabled = opt.disabled, group = opt.group }
		end
		return copy
	end

	-- Group headers in source order, for callers that want to list them separately.
	function el:GetGroups()
		local groups = {}
		local seen = {}
		for _, entry in ipairs(items) do
			if entry.kind == "header" and not seen[entry.label] then
				seen[entry.label] = true
				groups[#groups + 1] = entry.label
			end
		end
		return groups
	end

	function el:GetMaxSelected()
		return maxSelected
	end

	function el:SetMaxSelected(value)
		maxSelected = sanitizeLimit(value)
		if multi then
			selected = OptionList.applyLimit(selected, options, maxSelected)
			self.value = selected
			label.Text = summary()
			updateLimitLabel()
			if list then
				rebuild(currentQuery)
			end
			self:_commit(self.value, true)
		end
		return maxSelected
	end

	function el:Describe()
		return summary()
	end

	el:OnLockChanged(function(locked)
		if locked and win._popover and win._popover.anchor == anchor then
			win:ClosePopover()
		end
		label.TextTransparency = locked and 0.5 or 0
		caret.ImageTransparency = locked and 0.5 or 0
	end)

	local baseDestroy = el.Destroy
	function el:Destroy()
		if win._popover and win._popover.anchor == anchor then
			win:ClosePopover()
		end
		baseDestroy(self)
	end

	function el:Serialize()
		if multi then
			local listValues = {}
			for _, opt in ipairs(options) do
				if selected[opt.value] then
					listValues[#listValues + 1] = opt.value
				end
			end
			return { __type = "Dropdown", multi = true, value = listValues }
		end
		return { __type = "Dropdown", value = self.value }
	end

	function el:Deserialize(data)
		if type(data) ~= "table" then
			return
		end
		if multi then
			self:Set(type(data.value) == "table" and data.value or {})
		elseif data.value ~= nil then
			self:Set(tostring(data.value))
		end
	end

	-- ── initial value ────────────────────────────────────────────────────────
	if multi then
		selected = OptionList.selectedMap(cfg.Default, options, maxSelected)
		el.value = selected
	else
		selected = cfg.Default
		if selected == nil then
			selected = options[1] and options[1].value or nil
		end
		el.value = selected
	end
	label.Text = summary()
	if cfg.Flag then
		win.Flags[cfg.Flag] = el.value
	end

	-- fires callbacks only when a default was explicitly set
	if cfg.Default ~= nil then
		el:Set(cfg.Default, true)
	end
	el:CaptureDefault()

	return el
end

Sable.Elements = Sable.Elements or {}
Sable.Elements.Dropdown = Dropdown
