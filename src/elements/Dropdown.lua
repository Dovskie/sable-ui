-- Sable · elements/Dropdown.lua
-- Single and multi select, filterable, anchored popover.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Element = Sable.Element

local Dropdown = {}

local ROW_H = 28

function Dropdown.new(win, section, cfg)
	cfg = cfg or {}
	cfg.__type = "Dropdown"
	local el = Element.new(win, section, cfg, { icon = "chevrons-up-down" })

	local rowH = win.touch and 34 or ROW_H
	local ctrlH = win.touch and 32 or 26
	local multi = cfg.Multi == true
	local options = {}
	local selected
	local list
	local currentQuery = ""

	local function normalize(source)
		local out = {}
		for _, item in ipairs(source or {}) do
			if type(item) == "table" then
				local raw = item.value
				if raw == nil then
					raw = item.label or item[1]
				end
				out[#out + 1] = {
					label = tostring(item.label or item[1] or raw or ""),
					value = tostring(raw or ""),
					disabled = item.disabled == true or item.Disabled == true,
				}
			else
				out[#out + 1] = { label = tostring(item), value = tostring(item), disabled = false }
			end
		end
		return out
	end

	options = normalize(cfg.Options)

	local function findOption(value)
		for _, opt in ipairs(options) do
			if opt.value == value then
				return opt
			end
		end
		return nil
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

	local rebuild
	local choose

	choose = function(opt)
		if not opt or opt.disabled then
			return
		end
		if multi then
			if selected[opt.value] then
				selected[opt.value] = nil
			else
				selected[opt.value] = true
			end
			label.Text = summary()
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
		local index = 0
		local shown = 0
		for _, opt in ipairs(options) do
			if query == "" or Util.fuzzy(query, opt.label) ~= nil then
				shown = shown + 1
				index = index + 1
				local active = isSelected(opt)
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
				elseif opt.disabled then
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
				if not opt.disabled and not active then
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
				LayoutOrder = 1,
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
			searchable = #options > 6
		end
		local panelW = 180
		local rows = math.min(math.max(#options, 1), 7)
		local listH = rows * rowH + 6
		local searchH = searchable and 36 or 0
		local footerH = multi and 30 or 0
		local panelH = searchH + listH + footerH

		local panel = win:ShowPopover(anchor, panelW, panelH, function()
			caret.Rotation = 0
			list = nil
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
			local clearBtn = Creator.New("TextButton", {
				Text = "Clear",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Size = UDim2.new(0.5, 0, 1, 0),
				Font = Enum.Font.GothamMedium,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Left,
				Theme = { TextColor3 = "text3" },
				Parent = footer,
			})
			Creator.pad(clearBtn, 0, 0, 0, 10)
			local allBtn = Creator.New("TextButton", {
				Text = "Select all",
				AutoButtonColor = false,
				BackgroundTransparency = 1,
				Position = UDim2.new(0.5, 0, 0, 0),
				Size = UDim2.new(0.5, 0, 1, 0),
				Font = Enum.Font.GothamMedium,
				TextSize = 10,
				TextXAlignment = Enum.TextXAlignment.Right,
				Theme = { TextColor3 = "accent" },
				Parent = footer,
			})
			Creator.pad(allBtn, 0, 10, 0, 0)
			clearBtn.MouseButton1Click:Connect(function()
				selected = {}
				label.Text = summary()
				rebuild(currentQuery)
				el:_commit(selected)
			end)
			allBtn.MouseButton1Click:Connect(function()
				for _, opt in ipairs(options) do
					if not opt.disabled then
						selected[opt.value] = true
					end
				end
				label.Text = summary()
				rebuild(currentQuery)
				el:_commit(selected)
			end)
		end
	end

	anchor.MouseButton1Click:Connect(function()
		if el.locked or not el.alive then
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
			local map = {}
			if type(value) == "table" then
				for k, v in pairs(value) do
					if type(k) == "number" then
						if v ~= nil and v ~= false then
							map[tostring(v)] = true
						end
					elseif v then
						map[k] = true
					end
				end
			end
			selected = map
			self.value = selected
		else
			selected = value
			if selected == nil then
				selected = options[1] and options[1].value or nil
			end
			self.value = selected
		end
		label.Text = summary()
		if list then
			rebuild(currentQuery)
		end
		self:_commit(self.value, silent)
	end

	function el:SetOptions(source)
		options = normalize(source)
		if multi then
			local valid = {}
			for _, opt in ipairs(options) do
				if selected[opt.value] then
					valid[opt.value] = true
				end
			end
			selected = valid
			self.value = valid
		else
			if not findOption(selected) then
				selected = options[1] and options[1].value or nil
				self.value = selected
			end
		end
		label.Text = summary()
		if list then
			rebuild(currentQuery)
		end
	end

	function el:GetOptions()
		local copy = {}
		for i, opt in ipairs(options) do
			copy[i] = { label = opt.label, value = opt.value }
		end
		return copy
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
			local list = {}
			for _, opt in ipairs(options) do
				if selected[opt.value] then
					list[#list + 1] = opt.value
				end
			end
			return { __type = "Dropdown", multi = true, value = list }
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
		selected = {}
		if type(cfg.Default) == "table" then
			for k, v in pairs(cfg.Default) do
				if type(k) == "number" then
					if v ~= nil and v ~= false then
						selected[tostring(v)] = true
					end
				elseif v then
					selected[k] = true
				end
			end
		end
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
