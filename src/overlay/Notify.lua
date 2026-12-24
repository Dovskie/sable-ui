-- Sable · overlay/Notify.lua
-- Toast stack (top-right): kinds info/success/warn/error, progress line, hover-to-pause,
-- sticky (Duration = nil), action buttons, max 4 visible with the rest queued ("+N more").

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator

local Notify = {}
Notify.__index = Notify

local MAX_VISIBLE = 4

local KINDS = {
	info = { icon = "info", label = "Notice", color = "accent" },
	success = { icon = "circle-check", label = "Success", color = "good" },
	warn = { icon = "triangle-alert", label = "Warning", color = "warn" },
	error = { icon = "circle-x", label = "Error", color = "bad" },
}

local ALIASES = {
	good = "success",
	warning = "warn",
	bad = "error",
	danger = "error",
}

local function normalizeKind(kind)
	kind = ALIASES[kind] or kind or "info"
	if not KINDS[kind] then
		kind = "info"
	end
	return kind
end

function Notify.new(win)
	local self = setmetatable({
		win = win,
		visible = {},
		queue = {},
		seq = 0,
		conn = nil,
		footer = nil,
	}, Notify)

	local layer = win.layers and win.layers.notify
	if layer then
		Creator.list(layer, false, 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Top)
		self.footer = Creator.New("TextLabel", {
			Name = "More",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 14),
			Font = Enum.Font.Code,
			TextSize = 10,
			Text = "",
			TextXAlignment = Enum.TextXAlignment.Right,
			Visible = false,
			LayoutOrder = 1000000,
			Theme = { TextColor3 = "text3" },
			Parent = layer,
		})
	end
	return self
end

function Notify:RefreshFooter()
	if not self.footer then
		return
	end
	local n = #self.queue
	self.footer.Visible = n > 0
	self.footer.Text = n > 0 and ("+" .. tostring(n) .. " more") or ""
	local win = self.win
	if win and win._UpdateNotifyPlacement then
		win:_UpdateNotifyPlacement()
	end
end

function Notify:_schedule(record)
	record.token = record.token + 1
	local token = record.token
	record.startedAt = os.clock()
	task.delay(record.remaining, function()
		if record.alive and record.token == token then
			self:Dismiss(record)
		end
	end)
end

function Notify:_build(item)
	local opts = item.opts
	local kind = item.kind
	local spec = KINDS[kind]
	local win = self.win
	local layer = win.layers.notify
	self.seq = self.seq + 1
	local seq = self.seq

	local actions = {}
	if type(opts.Actions) == "table" then
		for _, action in ipairs(opts.Actions) do
			actions[#actions + 1] = action
		end
	elseif type(opts.Action) == "table" then
		actions[1] = opts.Action
	end

	local toast = Creator.New("Frame", {
		Name = "Toast",
		Size = UDim2.new(1, 0, 0, 0),
		AutomaticSize = Enum.AutomaticSize.Y,
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		LayoutOrder = -seq,
		Theme = { BackgroundColor3 = "surface2" },
		Parent = layer,
	})
	Creator.corner(toast, 9)
	Creator.stroke(toast, 1, "line", "lineT")

	-- left kind bar
	local bar = Creator.New("Frame", {
		Name = "Bar",
		Size = UDim2.new(0, 2, 1, 0),
		BorderSizePixel = 0,
		ZIndex = 3,
		Theme = { BackgroundColor3 = spec.color },
		Parent = toast,
	})

	local body = Creator.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, -44, 0, 0),
		Position = UDim2.fromOffset(13, 10),
		AutomaticSize = Enum.AutomaticSize.Y,
		Parent = toast,
	})
	Creator.list(body, false, 5, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)

	local header = Creator.New("Frame", {
		Name = "Header",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 18),
		LayoutOrder = 1,
		Parent = body,
	})
	Creator.icon(header, opts.Icon or spec.icon, 13, spec.color, {
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
	})

	local title = Creator.New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 20, 0, 0),
		Size = UDim2.new(1, -20, 1, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 12,
		Text = tostring(opts.Title or spec.label),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		Theme = { TextColor3 = "text" },
		Parent = header,
	})

	local contentText = opts.Content or opts.Body or opts.Text
	local content = nil
	if contentText ~= nil and tostring(contentText) ~= "" then
		content = Creator.New("TextLabel", {
			Name = "Content",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 0),
			AutomaticSize = Enum.AutomaticSize.Y,
			Font = Enum.Font.Gotham,
			TextSize = 11,
			LineHeight = 1.2,
			Text = tostring(contentText),
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top,
			LayoutOrder = 2,
			Theme = { TextColor3 = "text3" },
			Parent = body,
		})
	end

	-- close button
	local closeBtn = Creator.New("TextButton", {
		Name = "Close",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromOffset(22, 22),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -7, 0, 7),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parent = toast,
	})
	Creator.corner(closeBtn, 5)
	Creator.icon(closeBtn, "x", 11, "text3", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
	})

	local record = {
		opts = opts,
		kind = kind,
		toast = toast,
		alive = true,
		remaining = 0,
		token = 0,
		startedAt = 0,
		tween = nil,
		paused = false,
		sticky = false,
	}

	if #actions > 0 then
		local row = Creator.New("Frame", {
			Name = "Actions",
			BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 22),
			LayoutOrder = 3,
			Parent = body,
		})
		Creator.list(row, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		for i, action in ipairs(actions) do
			if type(action) == "table" and action.Title then
				local accent = action.Style == "primary" or action.Style == nil
				local btn = Creator.New("TextButton", {
					Text = "",
					AutoButtonColor = false,
					Selectable = false,
					Size = UDim2.new(0, 0, 0, 22),
					AutomaticSize = Enum.AutomaticSize.X,
					LayoutOrder = i,
					BorderSizePixel = 0,
					Theme = {
						BackgroundColor3 = accent and "accent" or "raised",
						BackgroundTransparency = accent and "accentBgT" or 0,
					},
					Parent = row,
				})
				Creator.corner(btn, 5)
				Creator.pad(btn, 0, 9, 0, 9)
				Creator.New("UISizeConstraint", { MinSize = Vector2.new(34, 22), Parent = btn })
				Creator.New("TextLabel", {
					BackgroundTransparency = 1,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.new(0, 0, 1, 0),
					Font = Enum.Font.GothamMedium,
					TextSize = 10,
					Text = tostring(action.Title),
					TextXAlignment = Enum.TextXAlignment.Center,
					TextYAlignment = Enum.TextYAlignment.Center,
					Theme = { TextColor3 = accent and "accentHi" or "text2" },
					Parent = btn,
				})
				btn.Activated = nil
				btn.MouseButton1Click:Connect(function()
					if not record.alive then
						return
					end
					if type(action.Callback) == "function" then
						win:RunCallback(action.Callback, record)
					elseif action.Copy then
						Util.setClipboard(tostring(action.Copy))
					end
					if action.Close then
						self:Dismiss(record)
					end
				end)
			end
		end
	end

	-- trailing spacer so the auto-sized body has bottom breathing room
	Creator.New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 0, 6),
		LayoutOrder = 99,
		Parent = body,
	})

	-- duration / progress line
	local duration = opts.Duration
	if duration == nil then
		if opts.Sticky == false then
			duration = 4
		else
			duration = nil
		end
	end
	local sticky = duration == nil or duration == math.huge or duration <= 0

	if not sticky then
		local progress = Creator.New("Frame", {
			Name = "Progress",
			Size = UDim2.new(1, 0, 0, 2),
			Position = UDim2.new(0, 0, 1, -2),
			AnchorPoint = Vector2.new(0, 1),
			BorderSizePixel = 0,
			ZIndex = 3,
			Theme = { BackgroundColor3 = spec.color, BackgroundTransparency = 0.35 },
			Parent = toast,
		})
		record.remaining = duration
		record.sticky = false
		local TweenService = Util.svc("TweenService")
		local tween = TweenService:Create(progress, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
			Size = UDim2.new(0, 0, 0, 2),
		})
		tween:Play()
		record.tween = tween
	else
		record.sticky = true
	end

	toast.MouseEnter:Connect(function()
		if record.alive and not record.sticky and not record.paused then
			record.paused = true
			record.remaining = math.max(0, record.remaining - (os.clock() - record.startedAt))
			record.token = record.token + 1
			if record.tween then
				record.tween:Pause()
			end
			if closeBtn then
				Theme:Apply(closeBtn)
			end
		end
	end)
	toast.MouseLeave:Connect(function()
		if record.alive and not record.sticky and record.paused then
			record.paused = false
			if record.tween then
				record.tween:Play()
			end
			self:_schedule(record)
		end
	end)

	closeBtn.MouseButton1Click:Connect(function()
		self:Dismiss(record)
	end)

	if not sticky then
		self:_schedule(record)
	end

	record.handle = {
		Dismiss = function()
			self:Dismiss(record)
		end,
		record = record,
	}
	return record
end

function Notify:Show(item)
	local record = self:_build(item)
	table.insert(self.visible, record)
	self:RefreshFooter()
	return record.handle
end

function Notify:Push(opts)
	opts = opts or {}
	local kind = normalizeKind(opts.Kind or opts.Type)
	local item = { opts = opts, kind = kind }

	if #self.visible >= MAX_VISIBLE then
		local queued = { item = item, dismissed = false }
		table.insert(self.queue, queued)
		self:RefreshFooter()
		return {
			queued = true,
			Dismiss = function()
				if queued.dismissed then
					return
				end
				queued.dismissed = true
				for i, q in ipairs(self.queue) do
					if q == queued then
						table.remove(self.queue, i)
						break
					end
				end
				self:RefreshFooter()
			end,
		}
	end

	return self:Show(item)
end

function Notify:Dismiss(record)
	if not record or not record.alive then
		return
	end
	record.alive = false
	record.token = record.token + 1
	if record.tween then
		pcall(function()
			record.tween:Cancel()
		end)
		record.tween = nil
	end
	if record.toast then
		pcall(function()
			record.toast:Destroy()
		end)
	end
	for i, rec in ipairs(self.visible) do
		if rec == record then
			table.remove(self.visible, i)
			break
		end
	end
	-- promote queued notifications
	while #self.visible < MAX_VISIBLE and #self.queue > 0 do
		local queued = table.remove(self.queue, 1)
		if not queued.dismissed then
			queued.handle = self:Show(queued.item)
		end
	end
	self:RefreshFooter()
end

function Notify:Clear()
	local recs = {}
	for _, rec in ipairs(self.visible) do
		recs[#recs + 1] = rec
	end
	for _, rec in ipairs(self.visible) do
		rec.alive = false
		rec.token = rec.token + 1
		if rec.tween then
			pcall(function()
				rec.tween:Cancel()
			end)
		end
		if rec.toast then
			pcall(function()
				rec.toast:Destroy()
			end)
		end
	end
	self.visible = {}
	for _, queued in ipairs(self.queue) do
		queued.dismissed = true
	end
	self.queue = {}
	self:RefreshFooter()
end

function Notify:Destroy()
	self:Clear()
	if self.footer then
		pcall(function()
			self.footer:Destroy()
		end)
		self.footer = nil
	end
end

Sable.Notify = Notify
