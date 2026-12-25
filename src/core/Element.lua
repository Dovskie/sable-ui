-- Sable · core/Element.lua
-- Base row used by every element: layout, flags, callbacks, visibility/lock deps, highlight, serialization.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Icons = Sable.Icons

local Element = {}
Element.__index = Element

local TITLE_SIZE = 13
local DESC_SIZE = 11

function Element.new(win, section, cfg, opts)
	cfg = cfg or {}
	opts = opts or {}
	local self = setmetatable({}, Element)

	self.win = win
	self.section = section
	self.cfg = cfg
	self.type = cfg.__type or "Element"
	self.flag = cfg.Flag
	self.value = nil
	self.alive = true
	self.visible = true
	self.locked = false
	self.manualVisible = nil
	self.manualLocked = nil
	-- Only rows with predicates/dependencies need re-evaluation on unrelated flag changes.
	self._dynamic = cfg.DependsOn ~= nil or type(cfg.Visible) == "function" or type(cfg.Locked) == "function"
	self.changed = Util.Signal.new()
	self._conns = {}
	self.elementIcon = opts.icon or Icons.types[self.type] or "square"

	local rowH = Theme.rowH
	local order = win:NextOrder()

	local frame = Creator.New("Frame", {
		Name = cfg.Title or self.type,
		Size = UDim2.new(1, 0, 0, rowH),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = order,
		ClipsDescendants = false,
	})
	self.Frame = frame

	local title = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.GothamMedium,
		TextSize = TITLE_SIZE,
		Text = cfg.Title or "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		RichText = false,
		Theme = { TextColor3 = "text" },
		Parent = frame,
	})
	self.TitleLabel = title

	local desc = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		Font = Enum.Font.Gotham,
		TextSize = DESC_SIZE,
		Text = cfg.Desc or "",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Visible = cfg.Desc ~= nil,
		Theme = { TextColor3 = "text3" },
		Parent = frame,
	})
	self.DescLabel = desc

	local control = Creator.New("Frame", {
		Name = "Control",
		BackgroundTransparency = 1,
		Size = UDim2.new(0, 0, 1, 0),
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -4, 0.5, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		ClipsDescendants = false,
		Parent = frame,
	})
	Creator.list(control, true, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	self.Control = control

	Creator.hairline(frame, 1, -1)

	self.LockIcon = Creator.icon(control, "lock", 12, "text3", {
		LayoutOrder = 0,
		Visible = false,
		Name = "LockIcon",
	})
	self.LockOrder = 0

	self:ApplyLayout()

	frame.Parent = section.Body
	section:Add(self)
	win.elements[#win.elements + 1] = self

	if self.flag then
		if win.flags[self.flag] then
			warn("[Sable] duplicate flag: " .. tostring(self.flag))
		end
		win.flags[self.flag] = self
		if cfg.Default ~= nil then
			win.Flags[self.flag] = cfg.Default
			self.value = cfg.Default
		else
			win.Flags[self.flag] = self.value
		end
	end

	if win.tooltip then
		win.tooltip:Attach(self.LockIcon, function()
			return cfg.LockedTitle or "Locked"
		end)
		if cfg.Tooltip then
			win.tooltip:Attach(title, cfg.Tooltip)
		end
	end

	self:Evaluate()
	return self
end

function Element:ApplyLayout()
	local compact = Theme.density == "Compact"
	local hasDesc = self.DescLabel.Visible
	local frame = self.Frame
	local title = self.TitleLabel
	local desc = self.DescLabel

	frame.Size = UDim2.new(1, 0, 0, Theme.rowH)
	if hasDesc then
		local top = compact and 3 or 6
		local titleH = compact and 15 or 16
		local descY = top + (compact and 15 or 17)
		title.AnchorPoint = Vector2.new(0, 0)
		title.Position = UDim2.new(0, 4, 0, top)
		title.Size = UDim2.new(1, -190, 0, titleH)
		title.TextYAlignment = Enum.TextYAlignment.Center
		desc.AnchorPoint = Vector2.new(0, 0)
		desc.Position = UDim2.new(0, 4, 0, descY)
		desc.Size = UDim2.new(1, -190, 0, compact and 12 or 14)
	else
		title.AnchorPoint = Vector2.new(0, 0.5)
		title.Position = UDim2.new(0, 4, 0.5, 0)
		title.Size = UDim2.new(1, -190, 0, 18)
		title.TextYAlignment = Enum.TextYAlignment.Center
	end
end

-- ── state ────────────────────────────────────────────────────────────────────

function Element:_commit(value, silent)
	self.value = value
	if self.flag then
		self.win.Flags[self.flag] = value
	end
	if silent then
		return
	end
	self.changed:Fire(value)
	if self.cfg.Callback then
		self.win:RunCallback(self.cfg.Callback, value)
	end
	self.win:OnFlagsChanged(self)
end

function Element:OnChanged(fn)
	return self.changed:Connect(fn)
end

-- Keeps a connection alive until the element is destroyed.
function Element:Track(conn)
	table.insert(self._conns, conn)
	return conn
end

-- Registers a callback fired whenever the locked state changes: fn(locked)
function Element:OnLockChanged(fn)
	self._onLockChanged = fn
end

-- True right after a touch long-press opened the context menu, so the release
-- does not also trigger the control underneath.
function Element:ClickBlocked()
	local win = self.win
	return win ~= nil and win.ClickBlocked ~= nil and win:ClickBlocked() == true
end

-- Opens the element context menu at screen coordinates (defaults to the row center).
function Element:ShowContextMenu(x, y)
	local win = self.win
	if win and win.ShowContextMenu then
		return win:ShowContextMenu(self, x, y)
	end
	return nil
end

-- ── defaults & reset (F-20) ──────────────────────────────────────────────────

-- Remembers the value the element was constructed with so Reset() can return to it.
-- Called once at the end of each value element's constructor.
function Element:CaptureDefault()
	if type(self.Serialize) ~= "function" then
		return
	end
	local ok, data = pcall(self.Serialize, self)
	if ok and type(data) == "table" then
		self._default = Util.deepCopy(data)
		self._hasDefault = true
	end
end

-- Returns the element to its construction-time default, firing callbacks like a normal edit.
-- Locked elements are skipped unless force is true (batch resets pass force so order cannot
-- leave dependent rows behind).
function Element:Reset(silent, force)
	if not self.alive then
		return false
	end
	if self.locked and not force then
		return false
	end
	if not self._hasDefault or type(self._default) ~= "table" or type(self.Deserialize) ~= "function" then
		return false
	end
	local data = Util.deepCopy(self._default)
	if silent then
		local win = self.win
		local previous = win._loadingConfig
		win._loadingConfig = true
		local ok, err = pcall(self.Deserialize, self, data)
		win._loadingConfig = previous
		if not ok then
			if Sable.ErrorLog then
				Sable.ErrorLog:Push("reset:" .. tostring(self.flag or self.type), err)
			end
			return false
		end
		if self._handle and self.win and self.win.RefreshKeybindConflicts then
			self.win:RefreshKeybindConflicts()
		end
		return true
	end
	local ok, err = pcall(self.Deserialize, self, data)
	if not ok then
		if Sable.ErrorLog then
			Sable.ErrorLog:Push("reset:" .. tostring(self.flag or self.type), err)
		end
		return false
	end
	if self._handle and self.win and self.win.RefreshKeybindConflicts then
		self.win:RefreshKeybindConflicts()
	end
	return true
end

function Element:Get()
	return self.value
end

function Element:SetTitle(text)
	self.cfg.Title = text
	self.TitleLabel.Text = text or ""
	if self._handle and self.win and self.win.RefreshKeybindConflicts then
		self.win:RefreshKeybindConflicts()
	end
end

function Element:SetDesc(text)
	self.cfg.Desc = text
	self.DescLabel.Text = text or ""
	self.DescLabel.Visible = text ~= nil
	self:ApplyLayout()
end

function Element:SetTooltip(text)
	self.cfg.Tooltip = text
	if text and self.win.tooltip then
		self.win.tooltip:Attach(self.TitleLabel, text)
	end
end

-- ── visibility & lock ────────────────────────────────────────────────────────

local function callPredicate(fn, flags)
	local ok, result = pcall(fn, flags)
	if not ok then
		warn("[Sable] condition error: " .. tostring(result))
		return nil
	end
	return result
end

function Element:Evaluate()
	if not self.alive then
		return false
	end
	local cfg = self.cfg
	local flags = self.win.Flags
	local visible = true

	if type(cfg.Visible) == "function" then
		visible = callPredicate(cfg.Visible, flags) == true
	elseif type(cfg.Visible) == "boolean" then
		visible = cfg.Visible
	end
	if visible and cfg.DependsOn then
		for flag, want in pairs(cfg.DependsOn) do
			if flags[flag] ~= want then
				visible = false
				break
			end
		end
	end
	if self.manualVisible ~= nil then
		visible = self.manualVisible
	end

	local locked = false
	if type(cfg.Locked) == "function" then
		locked = callPredicate(cfg.Locked, flags) == true
	elseif type(cfg.Locked) == "boolean" then
		locked = cfg.Locked
	end
	if self.manualLocked ~= nil then
		locked = self.manualLocked
	end

	local visibilityChanged = visible ~= self.visible
	local lockChanged = locked ~= self.locked
	self.visible = visible
	self.locked = locked

	if visibilityChanged then
		self.Frame.Visible = visible
	end
	if lockChanged then
		self:ApplyInteractive()
		if self._handle and self.win and self.win.RefreshKeybindConflicts then
			self.win:RefreshKeybindConflicts()
		end
	end
	return visibilityChanged
end

function Element:ApplyInteractive()
	local interactive = not self.locked
	for _, descendant in ipairs(self.Control:GetDescendants()) do
		local ok = pcall(function()
			if descendant:IsA("TextButton") or descendant:IsA("ImageButton") then
				descendant.Active = interactive
				descendant.AutoButtonColor = false
			elseif descendant:IsA("TextBox") then
				descendant.TextEditable = interactive
			end
		end)
		if not ok then
			-- instance destroyed mid-iteration; ignore
		end
	end
	local dim = self.locked and 0.5 or 0
	self.TitleLabel.TextTransparency = dim
	if self.DescLabel.Visible then
		self.DescLabel.TextTransparency = dim
	end
	self.LockIcon.Visible = self.locked
	if self._onLockChanged then
		self._onLockChanged(self.locked)
	end
end

function Element:SetVisible(value)
	self.manualVisible = value and true or false
	if self:Evaluate() then
		self.win:RefreshSections()
	end
end

function Element:SetLocked(value, reason)
	self.manualLocked = value and true or false
	if reason ~= nil then
		self.cfg.LockedTitle = reason
	end
	self:Evaluate()
end

-- ── highlight (search jump) ──────────────────────────────────────────────────

function Element:Highlight()
	local frame = self.Frame
	if not frame or not frame.Parent then
		return
	end
	local flash = Creator.New("Frame", {
		Name = "Highlight",
		Size = UDim2.new(1, 4, 1, -2),
		Position = UDim2.new(0, -2, 0, 1),
		BackgroundTransparency = 0.9,
		BorderSizePixel = 0,
		Theme = { BackgroundColor3 = "accent" },
		ZIndex = 2,
		Parent = frame,
	})
	Creator.corner(flash, 6)
	Util.tween(flash, 0.9, { BackgroundTransparency = 1 })
	task.delay(0.95, function()
		if flash then
			flash:Destroy()
		end
	end)
end

-- ── serialization ────────────────────────────────────────────────────────────

function Element:Serialize()
	return { __type = self.type, value = Util.deepCopy(self.value) }
end

function Element:Deserialize(data)
	if type(data) ~= "table" then
		return
	end
	self:Set(data.value)
end

function Element:Describe()
	local value = self.value
	if self.type == "Toggle" then
		return value and "ON" or "OFF"
	elseif self.type == "Button" then
		return "run"
	elseif self.type == "Paragraph" or self.type == "Divider" then
		return ""
	end
	return value ~= nil and tostring(value) or ""
end

-- ── lifecycle ────────────────────────────────────────────────────────────────

function Element:Destroy()
	if not self.alive then
		return
	end
	self.alive = false
	if self._handle and self.win and self.win.UnregisterKeyHandle then
		self.win:UnregisterKeyHandle(self._handle)
	end
	self.changed:DisconnectAll()
	for _, conn in ipairs(self._conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	self._conns = {}
	if self.Frame then
		self.Frame:Destroy()
	end
	for i = #self.win.elements, 1, -1 do
		if self.win.elements[i] == self then
			table.remove(self.win.elements, i)
		end
	end
	if self.flag and self.win.flags[self.flag] == self then
		self.win.flags[self.flag] = nil
	end
	if self.section then
		self.section:Remove(self)
	end
end

Sable.Element = Element
