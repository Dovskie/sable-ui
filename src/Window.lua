-- Sable · Window.lua
-- The window shell: header, sidebar, tab content, status bar, layers, drag/resize,
-- keybinds, global shortcuts, theme/settings plumbing.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator
local Icons = Sable.Icons
local Keybind = Sable.Keybind

local UIS = Util.svc("UserInputService")
local RunService = Util.svc("RunService")
local Lighting = Util.svc("Lighting")
local Stats = Util.svc("Stats")
local Players = Util.Players
local TweenService = Util.svc("TweenService")

local HEADER_H = 52
local SIDEBAR_W = 176
local RAIL_W = 56
local RAIL_BREAK = 560
local HEADER_BREAK = 600
local STATUS_H = 28
local DEFAULT_W, DEFAULT_H = 720, 480
local MIN_W, MIN_H = 480, 320
local MAX_W, MAX_H = 1100, 720
local NOTIFY_W = 296
local MIN_FIT_SCALE = 0.45
local FIT_MARGIN = 24

local MODIFIER_KEYS = {
	LeftControl = true,
	RightControl = true,
	LeftShift = true,
	RightShift = true,
	LeftAlt = true,
	RightAlt = true,
	LeftMeta = true,
	RightMeta = true,
	CapsLock = true,
}

local Window = {}
Window.__index = Window

local function viewportSize()
	local camera = workspace.CurrentCamera
	return camera and camera.ViewportSize or Vector2.new(1280, 720)
end

local function rectsOverlap(ax, ay, aw, ah, bx, by, bw, bh, pad)
	local p = pad or 0
	return ax < bx + bw + p and ax + aw > bx - p and ay < by + bh + p and ay + ah > by - p
end

local function normalizeKey(value)
	if value == nil then
		return nil
	end
	if typeof and typeof(value) == "EnumItem" then
		return value.Name
	end
	if type(value) == "string" then
		return value
	end
	return nil
end

local function mountGui(gui)
	local parent
	local ok, hui = pcall(function()
		if type(gethui) == "function" then
			return gethui()
		end
		return nil
	end)
	if ok and hui then
		parent = hui
	end
	if not parent then
		local coreOk, core = pcall(function()
			return game:GetService("CoreGui")
		end)
		if coreOk and core then
			parent = core
		end
	end
	if not parent then
		local player = Players.LocalPlayer
		parent = player and player:FindFirstChildOfClass("PlayerGui") or nil
	end
	if not parent then
		return false
	end
	local done = pcall(function()
		gui.Parent = parent
	end)
	if not done then
		local player = Players.LocalPlayer
		local pg = player and player:FindFirstChildOfClass("PlayerGui")
		if pg then
			done = pcall(function()
				gui.Parent = pg
			end)
		end
	end
	if done then
		pcall(function()
			if type(protectgui) == "function" then
				protectgui(gui)
			end
		end)
	end
	return done
end

local function gameDisplayName()
	local ok, name = pcall(function()
		return game.Name
	end)
	local text = "Game"
	if ok and type(name) == "string" and name ~= "" then
		text = name
	end
	if #text > 22 then
		text = string.sub(text, 1, 21) .. "…"
	end
	return text
end

-- ── constructor ──────────────────────────────────────────────────────────────

function Window.new(cfg)
	cfg = cfg or {}
	local self = setmetatable({}, Window)

	self.cfg = cfg
	self._alive = true
	self._ready = false
	self._loadingConfig = false
	self.designW = DEFAULT_W
	self.designH = DEFAULT_H
	self.scale = 1
	self.userScale = 1
	self._kbShift = nil
	do
		local ok, mobile = pcall(Util.isMobile)
		self.touch = (ok and mobile == true) or false
	end
	self.acrylic = false
	self.acrylicSupported = false
	self.toggleKey = "RightControl"
	self.elements = {}
	self.flags = {}
	self.Flags = {}
	self.tabs = {}
	self.commands = {}
	self.binds = {}
	self.keyHandles = {}
	self.flagListeners = {}
	self.quickProfiles = {}
	self._order = 0
	self._conns = {}
	self.minimized = false
	self.closed = false
	self.capturing = nil
	self.activeTab = nil
	self._lastUserTab = nil
	self._batching = false
	self._teleportHooked = false
	self._popover = nil
	self._dialog = nil
	self._contextMenu = nil
	self._ctxPress = nil
	self._ctxToken = 0
	self._clickHeld = false
	self._clickBlockUntil = nil
	self.hoveredSlider = nil
	self.railCompact = false
	self.lastError = nil

	-- ── per-game store + theme ───────────────────────────────────────────────
	local cfgTable = type(cfg.Config) == "table" and cfg.Config or {}
	local folder = cfgTable.Folder or "Sable"
	local dir = Sable.Config.dirFor(folder)
	Util.fs.mkdir(dir)

	self.settings = Sable.Settings.new(self, dir)
	local loaded = self.settings.loaded == true

	if loaded then
		Theme:SetAccent(self.settings:Get("accent"))
		Theme:SetSkin(self.settings:Get("skin"))
		Theme:SetDensity(self.settings:Get("density"))
	else
		if cfg.Accent then
			Theme:SetAccent(cfg.Accent)
		end
		if cfg.Skin then
			Theme:SetSkin(cfg.Skin)
		end
		if cfg.Density then
			Theme:SetDensity(cfg.Density)
		end
		self.settings.data.accent = Theme.accents[Theme.accentIndex].name
		self.settings.data.skin = Theme.skin
		self.settings.data.density = Theme.density
	end

	local scaleValue = tonumber(cfg.Scale) or 1
	if loaded then
		scaleValue = tonumber(self.settings:Get("scale")) or scaleValue
	end
	self.userScale = Util.clamp(scaleValue, 0.75, 1.25)
	self.scale = self.userScale
	self.settings.data.scale = self.userScale

	local tk = normalizeKey(cfg.ToggleKey)
	if loaded then
		tk = self.settings:Get("toggleKey") or tk
	end
	self.toggleKey = tk or "RightControl"
	self.settings.data.toggleKey = self.toggleKey

	if type(cfgTable.QuickProfiles) == "table" then
		for _, n in ipairs(cfgTable.QuickProfiles) do
			if type(n) == "string" and n ~= "" then
				self.quickProfiles[#self.quickProfiles + 1] = n
			end
		end
	else
		self.quickProfiles = { "main", "alt" }
	end

	-- blur effect is created once (disabled) so acrylic can be toggled live
	do
		local ok, blur = pcall(function()
			local b = Instance.new("BlurEffect")
			b.Name = "SableAcrylic"
			b.Size = 16
			b.Enabled = false
			b.Parent = Lighting
			return b
		end)
		if ok and blur then
			self.blur = blur
			self.acrylicSupported = true
		end
	end

	-- ── ScreenGui + window root ──────────────────────────────────────────────
	local liveCount = 0
	for _, w in ipairs(Sable.Windows or {}) do
		if w and w._alive ~= false then
			liveCount = liveCount + 1
		end
	end
	local gui = Creator.New("ScreenGui", {
		Name = "Sable",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 999 + liveCount,
	})
	self.gui = gui
	mountGui(gui)

	local root = Creator.New("Frame", {
		Name = "Window",
		Size = UDim2.fromOffset(self.designW, self.designH),
		Position = UDim2.fromOffset(0, 0),
		BorderSizePixel = 0,
		ClipsDescendants = true,
		ZIndex = 1,
		Theme = { BackgroundColor3 = "surface" },
		Parent = gui,
	})
	Creator.corner(root, 14)
	Creator.stroke(root, 1, "line", "lineT")
	self.root = root

	self.scaleObj = Creator.New("UIScale", {
		Name = "Scale",
		Scale = self.scale,
		Parent = root,
	})

	-- restore or center the window
	local vp = viewportSize()
	local savedW, savedH = tonumber(self.settings:Get("w")), tonumber(self.settings:Get("h"))
	if savedW and savedH then
		self.designW = Util.clamp(math.floor(savedW + 0.5), MIN_W, MAX_W)
		self.designH = Util.clamp(math.floor(savedH + 0.5), MIN_H, MAX_H)
		root.Size = UDim2.fromOffset(self.designW, self.designH)
	else
		-- optional initial size from cfg.Size (UDim2) or cfg.Width / cfg.Height
		local cw, ch = tonumber(cfg.Width), tonumber(cfg.Height)
		if typeof ~= nil and typeof(cfg.Size) == "UDim2" then
			cw = tonumber(cfg.Size.X.Offset)
			ch = tonumber(cfg.Size.Y.Offset)
		end
		if cw and ch and cw > 0 and ch > 0 then
			self.designW = Util.clamp(math.floor(cw + 0.5), MIN_W, MAX_W)
			self.designH = Util.clamp(math.floor(ch + 0.5), MIN_H, MAX_H)
			root.Size = UDim2.fromOffset(self.designW, self.designH)
		end
	end
	-- Effective scale shrinks to fit small viewports/touch screens; userScale keeps the
	-- user's chosen zoom so the same setting is restored on a larger screen.
	self.scale = self:_ComputeEffectiveScale()
	self.settings.data.scale = self.userScale
	if self.scaleObj then
		self.scaleObj.Scale = self.scale
	end
	if self.notifyScale then
		self.notifyScale.Scale = self.scale
	end

	local savedX, savedY = tonumber(self.settings:Get("x")), tonumber(self.settings:Get("y"))
	local x = savedX or math.floor((vp.X - self.designW * self.scale) / 2)
	local y = savedY or math.floor((vp.Y - self.designH * self.scale) / 2)

	-- Cascade away from other visible windows so multiple windows never stack in place.
	local rw, rh = self.designW * self.scale, self.designH * self.scale
	local baseX, baseY = x, y
	for attempt = 0, 7 do
		local cx = Util.clamp(baseX + attempt * 28, 0, math.max(0, vp.X - rw))
		local cy = Util.clamp(baseY + attempt * 28, 0, math.max(0, vp.Y - rh))
		local hit = false
		for _, other in ipairs(Sable.Windows or {}) do
			if other ~= self and other._alive and other.root and other.root.Visible then
				local opos = other.root.Position
				local oS = other.scale or 1
				if rectsOverlap(cx, cy, rw, rh, opos.X.Offset, opos.Y.Offset, other.designW * oS, other.designH * oS, 0) then
					hit = true
					break
				end
			end
		end
		x, y = cx, cy
		if not hit then
			break
		end
	end
	root.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
	self:_ClampPosition()

	-- ── layers (siblings of root on the ScreenGui) ───────────────────────────
	local popoverLayer = Creator.New("TextButton", {
		Name = "PopoverLayer",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Modal = false,
		Active = true,
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 10,
		Parent = gui,
	})
	popoverLayer.MouseButton1Click:Connect(function()
		if self._popover and not self:ClickBlocked() then
			self:ClosePopover()
		end
	end)

	-- UIScale grows a GuiObject from its top-left, so the layer is top-left anchored
	-- and _UpdateNotifyPlacement() picks a corner that leaves the window usable.
	local notifyLayer = Creator.New("Frame", {
		Name = "NotifyLayer",
		Position = UDim2.fromOffset(0, 14),
		Size = UDim2.new(0, NOTIFY_W, 1, -28),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ClipsDescendants = false,
		ZIndex = 15,
		Parent = gui,
	})
	local notifyScale = Creator.New("UIScale", {
		Name = "Scale",
		Scale = self.scale,
		Parent = notifyLayer,
	})

	local tooltipLayer = Creator.New("Frame", {
		Name = "TooltipLayer",
		Size = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Active = false,
		ClipsDescendants = false,
		ZIndex = 20,
		Parent = gui,
	})

	self.layers = {
		popover = popoverLayer,
		notify = notifyLayer,
		tooltip = tooltipLayer,
	}
	self.notifyScale = notifyScale
	self.notifyLayer = notifyLayer

	-- ── overlay managers ─────────────────────────────────────────────────────
	self.tooltip = Sable.Tooltip.new(self)
	self.notify = Sable.Notify.new(self)
	self.palette = Sable.Palette.new(self)
	self:_UpdateNotifyPlacement()

	-- ── header ───────────────────────────────────────────────────────────────
	local titleText = tostring(cfg.Title or "Sable")
	local subtitleText = cfg.Subtitle ~= nil and tostring(cfg.Subtitle) or ""
	local versionText = tostring(cfg.Version or ("v" .. tostring(Sable.Version or "1.2.0")))
	self.subtitleText = subtitleText

	local header = Creator.New("Frame", {
		Name = "Header",
		Size = UDim2.new(1, 0, 0, HEADER_H),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 3,
		Parent = root,
	})
	self.header = header

	local logo = Creator.New("Frame", {
		Name = "Logo",
		Size = UDim2.fromOffset(17, 17),
		Position = UDim2.fromOffset(22, 18),
		Rotation = 45,
		BorderSizePixel = 0,
		ZIndex = 4,
		Theme = { BackgroundColor3 = "accent" },
		Parent = header,
	})
	Creator.corner(logo, 5)
	self.logoGradient = Creator.New("UIGradient", {
		Color = ColorSequence.new(Theme.Token("accent"), Theme.Token("accentHi")),
		Rotation = 90,
		Parent = logo,
	})
	local core = Creator.New("Frame", {
		Name = "Core",
		Size = UDim2.fromOffset(5, 5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0.5, 0.5),
		BorderSizePixel = 0,
		ZIndex = 5,
		Theme = { BackgroundColor3 = "onAccent" },
		Parent = logo,
	})
	Creator.pill(core)

	local titleRow = Creator.New("Frame", {
		Name = "TitleRow",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(44, 0),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 4,
		Parent = header,
	})
	Creator.list(titleRow, true, 8, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	Creator.New("TextLabel", {
		Name = "Title",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 20),
		Font = Enum.Font.GothamMedium,
		TextSize = 13,
		Text = titleText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 1,
		ZIndex = 4,
		Theme = { TextColor3 = "text" },
		Parent = titleRow,
	})

	local subtitleLabel = Creator.New("TextLabel", {
		Name = "Subtitle",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 20),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		Text = subtitleText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = subtitleText ~= "",
		LayoutOrder = 2,
		ZIndex = 4,
		Theme = { TextColor3 = "text3" },
		Parent = titleRow,
	})
	self.subtitleLabel = subtitleLabel

	local versionChip = Creator.New("TextLabel", {
		Name = "Version",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 18),
		Font = Enum.Font.Code,
		TextSize = 9,
		Text = versionText,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		LayoutOrder = 3,
		ZIndex = 4,
		Theme = { BackgroundColor3 = "raised", TextColor3 = "text3" },
		Parent = titleRow,
	})
	Creator.corner(versionChip, 4)
	Creator.pad(versionChip, 0, 6, 0, 6)
	Creator.stroke(versionChip, 1, "line", "lineT")
	Creator.New("UISizeConstraint", { MinSize = Vector2.new(34, 18), Parent = versionChip })
	self.versionChip = versionChip

	local controlH = self.touch and 36 or 28
	local rightBox = Creator.New("Frame", {
		Name = "Actions",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0, HEADER_H / 2),
		Size = UDim2.new(0, 0, 0, controlH),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 4,
		Parent = header,
	})
	Creator.list(rightBox, true, self.touch and 6 or 8, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)
	self.rightBox = rightBox

	-- search button
	local searchBtn = Creator.New("TextButton", {
		Name = "Search",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromOffset(178, controlH),
		LayoutOrder = 10,
		BorderSizePixel = 0,
		ZIndex = 5,
		Theme = { BackgroundColor3 = "raised" },
		Parent = rightBox,
	})
	Creator.corner(searchBtn, 6)
	local searchStroke = Creator.stroke(searchBtn, 1, "line", "lineT")
	local searchIcon = Creator.icon(searchBtn, "search", 12, "text3", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 9, 0.5, 0),
		ZIndex = 6,
	})
	local searchLabel = Creator.New("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 27, 0.5, 0),
		Size = UDim2.fromOffset(92, 16),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		Text = "Search",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
		Theme = { TextColor3 = "text3" },
		Parent = searchBtn,
	})
	local searchChip = Creator.New("TextLabel", {
		Name = "Shortcut",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -7, 0.5, 0),
		Size = UDim2.fromOffset(44, 18),
		Font = Enum.Font.Code,
		TextSize = 9,
		Text = "Ctrl K",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text3" },
		Parent = searchBtn,
	})
	Creator.corner(searchChip, 4)
	Creator.stroke(searchChip, 1, "line", "lineT")
	searchBtn.MouseEnter:Connect(function()
		searchBtn.BackgroundColor3 = Theme.Token("surface2")
		searchStroke.Color = Theme.Token("text3")
		searchStroke.Transparency = 0.6
		searchLabel.TextColor3 = Theme.Token("text2")
	end)
	searchBtn.MouseLeave:Connect(function()
		Theme:Apply(searchBtn)
		Theme:Apply(searchStroke)
		Theme:Apply(searchLabel)
	end)
	searchBtn.MouseButton1Click:Connect(function()
		self:TogglePalette()
	end)
	if self.tooltip then
		self.tooltip:Attach(searchBtn, "Command palette · Ctrl+K")
	end
	self.searchBtn = searchBtn
	self.searchIcon = searchIcon
	self.searchLabel = searchLabel
	self.searchChip = searchChip
	self.searchStroke = searchStroke

	-- quick profile segmented control
	local seg = Creator.New("Frame", {
		Name = "Profiles",
		BackgroundTransparency = 0,
		Size = UDim2.new(0, 0, 0, controlH - 4),
		AutomaticSize = Enum.AutomaticSize.X,
		LayoutOrder = 20,
		ZIndex = 5,
		Theme = { BackgroundColor3 = "inset" },
		Parent = rightBox,
	})
	Creator.corner(seg, 6)
	Creator.stroke(seg, 1, "line", "lineT")
	Creator.pad(seg, 2, 2, 2, 2)
	Creator.list(seg, true, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
	self.seg = seg

	local function makeIconButton(iconName, tooltipText, order)
		local btn = Creator.New("TextButton", {
			Name = iconName,
			Text = "",
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.fromOffset(controlH, controlH),
			LayoutOrder = order,
			BorderSizePixel = 0,
			BackgroundTransparency = 1,
			ZIndex = 5,
			Parent = rightBox,
		})
		Creator.corner(btn, 6)
		local icon = Creator.icon(btn, iconName, 14, "text3", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, 0),
			ZIndex = 6,
		})
		btn.MouseEnter:Connect(function()
			btn.BackgroundTransparency = 0
			btn.BackgroundColor3 = Theme.Token("raised")
			icon.ImageColor3 = Theme.Token("text")
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundTransparency = 1
			Theme:Apply(icon)
		end)
		if self.tooltip then
			self.tooltip:Attach(btn, tooltipText)
		end
		return btn, icon
	end

	local minimizeBtn = makeIconButton("minus", "Minimize", 30)
	minimizeBtn.MouseButton1Click:Connect(function()
		self:Minimize()
	end)
	local closeBtn = makeIconButton("x", "Hide window", 40)
	closeBtn.MouseButton1Click:Connect(function()
		self:Close()
	end)

	Creator.hairline(header, 1, 0, "lineSoft", "lineSoftT")

	-- drag area (invisible, sits above the title, below the action buttons)
	local dragArea = Creator.New("Frame", {
		Name = "DragArea",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(1, -380, 1, 0),
		ZIndex = 6,
		Parent = header,
	})
	dragArea.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			self:_BeginDrag(input)
		end
	end)
	self.dragArea = dragArea

	-- ── body: sidebar + main ─────────────────────────────────────────────────
	local body = Creator.New("Frame", {
		Name = "Body",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, HEADER_H),
		Size = UDim2.new(1, 0, 1, -HEADER_H - STATUS_H),
		ZIndex = 2,
		Parent = root,
	})

	local sidebar = Creator.New("Frame", {
		Name = "Sidebar",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Size = UDim2.new(0, SIDEBAR_W, 1, 0),
		ZIndex = 3,
		Parent = body,
	})
	Creator.New("Frame", {
		Name = "Divider",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 0, 0, 0),
		Size = UDim2.new(0, 1, 1, 0),
		BorderSizePixel = 0,
		ZIndex = 3,
		Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
		Parent = sidebar,
	})
	self.sidebar = sidebar

	local nav = Creator.New("ScrollingFrame", {
		Name = "Nav",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, 8),
		Size = UDim2.new(1, 0, 1, -8 - 58),
		CanvasSize = UDim2.new(0, 0, 0, 0),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 2,
		ScrollBarImageColor3 = Theme.Token("scroll"),
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ClipsDescendants = true,
		ZIndex = 4,
		Parent = sidebar,
	})
	Creator.pad(nav, 6, 8, 6, 8)
	Creator.list(nav, false, 2, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Top)
	self.nav = nav

	local footerCard = Creator.New("Frame", {
		Name = "ExecutorCard",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 10, 1, -10),
		Size = UDim2.new(1, -20, 0, 44),
		BorderSizePixel = 0,
		ZIndex = 5,
		Theme = { BackgroundColor3 = "raised" },
		Parent = sidebar,
	})
	Creator.corner(footerCard, 7)
	Creator.stroke(footerCard, 1, "line", "lineT")

	local execName = Util.executorName()
	local footerIcon = Creator.icon(footerCard, "terminal", 13, "text3", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 10, 0, 22),
		ZIndex = 6,
	})
	local footerName = Creator.New("TextLabel", {
		Name = "Executor",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(30, 7),
		Size = UDim2.new(1, -38, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		Text = execName,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 6,
		Theme = { TextColor3 = "text2" },
		Parent = footerCard,
	})
	local footerSub = Creator.New("TextLabel", {
		Name = "State",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(30, 23),
		Size = UDim2.new(1, -38, 0, 14),
		Font = Enum.Font.Code,
		TextSize = 9,
		Text = "injected",
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
		Theme = { TextColor3 = "text3" },
		Parent = footerCard,
	})
	if self.tooltip then
		self.tooltip:Attach(footerCard, "Executor: " .. execName)
	end
	self.footerCard = footerCard
	self.footerIcon = footerIcon
	self.footerName = footerName
	self.footerSub = footerSub

	local main = Creator.New("Frame", {
		Name = "Main",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(SIDEBAR_W, 0),
		Size = UDim2.new(1, -SIDEBAR_W, 1, 0),
		ZIndex = 2,
		Parent = body,
	})
	self.main = main

	local contentHolder = Creator.New("Frame", {
		Name = "Content",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		-- body already stops above the status bar, so the content fills the whole main area
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 2,
		Parent = main,
	})
	self.contentHolder = contentHolder

	-- ── status bar ───────────────────────────────────────────────────────────
	local status = Creator.New("Frame", {
		Name = "StatusBar",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 1, -STATUS_H),
		Size = UDim2.new(1, 0, 0, STATUS_H),
		ZIndex = 5,
		Parent = root,
	})
	Creator.New("Frame", {
		Name = "TopLine",
		Size = UDim2.new(1, 0, 0, 1),
		BorderSizePixel = 0,
		ZIndex = 5,
		Theme = { BackgroundColor3 = "lineSoft", BackgroundTransparency = "lineSoftT" },
		Parent = status,
	})

	local statusLeft = Creator.New("Frame", {
		Name = "Left",
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(12, 0),
		Size = UDim2.new(1, self.touch and -250 or -236, 1, 0),
		ClipsDescendants = true,
		ZIndex = 6,
		Parent = status,
	})
	Creator.list(statusLeft, true, 14, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)

	local function statChip(order, text, token, withDot, font)
		local holder = Creator.New("Frame", {
			Name = "Stat",
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 0, 1, 0),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = order,
			ZIndex = 6,
			Parent = statusLeft,
		})
		Creator.list(holder, true, 6, Enum.HorizontalAlignment.Left, Enum.VerticalAlignment.Center)
		if withDot then
			local dot = Creator.New("Frame", {
				Size = UDim2.fromOffset(6, 6),
				BorderSizePixel = 0,
				LayoutOrder = 1,
				ZIndex = 6,
				Theme = { BackgroundColor3 = token },
				Parent = holder,
			})
			Creator.pill(dot)
		end
		return Creator.New("TextLabel", {
			Name = "Text",
			BackgroundTransparency = 1,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.new(0, 0, 0, 16),
			Font = font or Enum.Font.Gotham,
			TextSize = 10,
			Text = text,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Center,
			LayoutOrder = 2,
			ZIndex = 6,
			Theme = { TextColor3 = token },
			Parent = holder,
		})
	end

	statChip(1, "Injected", "good", true, Enum.Font.Gotham)
	statChip(2, gameDisplayName(), "text3", false, Enum.Font.Gotham)
	local fpsLabel = statChip(3, "-- fps", "text3", false, Enum.Font.Code)
	local pingLabel = statChip(4, "-- ms", "text3", true, Enum.Font.Code)
	self.fpsLabel = fpsLabel
	self.pingLabel = pingLabel

	local statusRight = Creator.New("Frame", {
		Name = "Right",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -12, 0, 0),
		Size = UDim2.new(0, 0, 1, 0),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = 6,
		Parent = status,
	})
	Creator.list(statusRight, true, 12, Enum.HorizontalAlignment.Right, Enum.VerticalAlignment.Center)

	local profileLabel = Creator.New("TextLabel", {
		Name = "Profile",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 16),
		Font = Enum.Font.Code,
		TextSize = 10,
		Text = "config: main",
		LayoutOrder = 1,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
		Theme = { TextColor3 = "text3" },
		Parent = statusRight,
	})
	local saveLabel = Creator.New("TextLabel", {
		Name = "SaveState",
		BackgroundTransparency = 1,
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.new(0, 0, 0, 16),
		Font = Enum.Font.GothamMedium,
		TextSize = 10,
		Text = "● Saved",
		LayoutOrder = 2,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
		Parent = statusRight,
	})
	-- notification center bell (F-14): unread badge + popover history
	local bellSize = self.touch and 28 or 22
	local bellBtn = Creator.New("TextButton", {
		Name = "Notifications",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromOffset(bellSize, bellSize),
		LayoutOrder = 3,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 7,
		Parent = statusRight,
	})
	Creator.corner(bellBtn, 5)
	local bellIcon = Creator.icon(bellBtn, "bell", 13, "text3", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		ZIndex = 8,
	})
	local bellBadge = Creator.New("Frame", {
		Name = "Badge",
		Visible = false,
		Size = UDim2.fromOffset(16, 13),
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 5, 0, -5),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 9,
		Theme = { BackgroundColor3 = "accent" },
		Parent = bellBtn,
	})
	Creator.pill(bellBadge)
	local bellBadgeText = Creator.New("TextLabel", {
		Name = "Count",
		BackgroundTransparency = 1,
		Size = UDim2.new(1, 0, 1, 0),
		Font = Enum.Font.Code,
		TextSize = 8,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 10,
		Theme = { TextColor3 = "onAccent" },
		Parent = bellBadge,
	})
	bellBtn.MouseEnter:Connect(function()
		bellBtn.BackgroundTransparency = 0
		bellBtn.BackgroundColor3 = Theme.Token("raised")
		bellIcon.ImageColor3 = Theme.Token("text")
	end)
	bellBtn.MouseLeave:Connect(function()
		bellBtn.BackgroundTransparency = 1
		Theme:Apply(bellIcon)
	end)
	bellBtn.MouseButton1Click:Connect(function()
		if self.notify and self._alive then
			self.notify:ToggleCenter(bellBtn)
		end
	end)
	if self.tooltip then
		self.tooltip:Attach(bellBtn, "Notifications · click history to reopen")
	end
	self.bellBtn = bellBtn
	self.bellIcon = bellIcon
	self.bellBadge = bellBadge
	self.bellBadgeText = bellBadgeText

	self.profileLabel = profileLabel
	self.saveLabel = saveLabel
	self.statusBar = status

	-- ── resize handle ────────────────────────────────────────────────────────
	local resizeSize = self.touch and 32 or 18
	local resize = Creator.New("TextButton", {
		Name = "Resize",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromOffset(resizeSize, resizeSize),
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, 0, 1, 0),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 8,
		Parent = root,
	})
	local grip = Creator.icon(resize, "grip-vertical", 12, "text3", {
		Rotation = -45,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(1, -math.floor(resizeSize / 2), 1, -math.floor(resizeSize / 2)),
		ZIndex = 9,
	})
	resize.MouseEnter:Connect(function()
		grip.ImageColor3 = Theme.Token("text2")
	end)
	resize.MouseLeave:Connect(function()
		Theme:Apply(grip)
	end)
	resize.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			self:_BeginResize(input)
		end
	end)
	if self.tooltip then
		self.tooltip:Attach(resize, "Drag to resize · double-click to reset")
	end
	self.resizeHandle = resize

	-- ── floating pill (shown while minimized) ────────────────────────────────
	local pillH = self.touch and 46 or 36
	local pill = Creator.New("TextButton", {
		Name = "Pill",
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		Size = UDim2.fromOffset(self.touch and 196 or 176, pillH),
		Position = UDim2.fromOffset(24, 24),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Visible = false,
		ZIndex = 12,
		Theme = { BackgroundColor3 = "surface2" },
		Parent = gui,
	})
	Creator.corner(pill, 10)
	Creator.stroke(pill, 1, "line", "lineT")
	Creator.New("Frame", {
		Name = "Dot",
		Size = UDim2.fromOffset(7, 7),
		Position = UDim2.fromOffset(13, math.floor((pillH - 7) / 2)),
		Rotation = 45,
		BorderSizePixel = 0,
		ZIndex = 13,
		Theme = { BackgroundColor3 = "accent" },
		Parent = pill,
	})
	Creator.New("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Position = UDim2.fromOffset(28, 0),
		Size = UDim2.new(1, -66, 1, 0),
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		Text = titleText,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 13,
		Theme = { TextColor3 = "text" },
		Parent = pill,
	})
	local pillKey = Creator.New("TextLabel", {
		Name = "Key",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -10, 0.5, 0),
		Size = UDim2.fromOffset(self.touch and 42 or 36, self.touch and 24 or 18),
		Font = Enum.Font.Code,
		TextSize = 9,
		Text = Util.keyLabel(self.toggleKey),
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 13,
		Theme = { BackgroundColor3 = "inset", TextColor3 = "text3" },
		Parent = pill,
	})
	Creator.corner(pillKey, 4)
	Creator.stroke(pillKey, 1, "line", "lineT")
	Creator.New("UISizeConstraint", { MinSize = Vector2.new(26, self.touch and 24 or 18), Parent = pillKey })
	local pillMoved = false
	pill.InputBegan:Connect(function(input)
		local t = input.UserInputType
		if t ~= Enum.UserInputType.MouseButton1 and t ~= Enum.UserInputType.Touch then
			return
		end
		local startPos = input.Position
		local start = pill.Position
		pillMoved = false
		Util.trackDrag(input, function(moveInput)
			local delta = moveInput.Position - startPos
			if math.abs(delta.X) + math.abs(delta.Y) > 4 then
				pillMoved = true
			end
			if pillMoved then
				local v = viewportSize()
				local px = Util.clamp(start.X.Offset + delta.X, 0, math.max(0, v.X - pill.AbsoluteSize.X))
				local py = Util.clamp(start.Y.Offset + delta.Y, 0, math.max(0, v.Y - pill.AbsoluteSize.Y))
				pill.Position = UDim2.fromOffset(px, py)
			end
		end, function()
			if not pillMoved then
				self:Restore()
			end
		end)
	end)
	pill.MouseEnter:Connect(function()
		pill.BackgroundColor3 = Theme.Token("raised")
	end)
	pill.MouseLeave:Connect(function()
		Theme:Apply(pill)
	end)
	self.pill = pill
	self.pillKey = pillKey

	-- ── config store ─────────────────────────────────────────────────────────
	self.config = Sable.Config.new(self, dir)

	-- ── initial paint ────────────────────────────────────────────────────────
	self:RefreshQuickProfiles()
	self:UpdateProfileLabel()
	self.saveLabel.Text = "● Saved"
	self.saveLabel.TextColor3 = Theme.Token("good")

	self:_UpdateResponsive()

	-- ── acrylic ──────────────────────────────────────────────────────────────
	local wantAcrylic = false
	if loaded then
		wantAcrylic = self.settings:Get("acrylic") == true
	elseif cfg.Acrylic == true then
		wantAcrylic = true
	end
	if wantAcrylic then
		self:SetAcrylic(true)
	end

	-- ── wiring ───────────────────────────────────────────────────────────────
	self:Track(UIS.InputBegan:Connect(function(input, gameProcessed)
		self:_OnInputBegan(input, gameProcessed)
	end))
	self:Track(UIS.InputEnded:Connect(function(input)
		self:_OnInputEnded(input)
	end))
	self:Track(Theme.Changed:Connect(function()
		self:_OnThemeChanged()
	end))
	self:Track(self.config.Changed:Connect(function(action, name)
		self:OnConfigChanged(action, name)
	end))
	self:Track(rightBox:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		if self._alive then
			self:_UpdateDragArea()
		end
	end))

	-- Keep the window on-screen when the viewport changes (rotation, mobile resize).
	do
		local camera = workspace.CurrentCamera
		if camera then
			pcall(function()
				self:Track(camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
					if self._alive then
						self:_OnViewportChanged()
					end
				end))
			end)
		end
		pcall(function()
			self:Track(workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(function()
				if not self._alive then
					return
				end
				local cam = workspace.CurrentCamera
				if cam then
					pcall(function()
						self:Track(cam:GetPropertyChangedSignal("ViewportSize"):Connect(function()
							if self._alive then
								self:_OnViewportChanged()
							end
						end))
					end)
				end
			end))
		end)
	end

	-- Mobile soft keyboard: shift the window so the focused input stays visible.
	if self.touch and UIS.TextBoxFocused and UIS.TextBoxFocusReleased then
		pcall(function()
			self:Track(UIS.TextBoxFocused:Connect(function(box)
				self:_OnTextBoxFocused(box)
			end))
			self:Track(UIS.TextBoxFocusReleased:Connect(function(box)
				self:_OnTextBoxFocusReleased(box)
			end))
		end)
	end

	self:_RegisterBuiltins()
	self:_StartSampler()
	self:_HookTeleport()

	-- scale pop on open
	pcall(function()
		local target = self.scale
		self.scaleObj.Scale = target * 0.96
		local tw = TweenService:Create(self.scaleObj, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = target })
		self._scaleTween = tw
		tw:Play()
	end)

	self:_DeferredInit(cfg)

	Sable.Windows = Sable.Windows or {}
	Sable.Windows[#Sable.Windows + 1] = self
	return self
end

-- ── helpers ──────────────────────────────────────────────────────────────────

function Window:Track(conn)
	if conn then
		self._conns[#self._conns + 1] = conn
	end
	return conn
end

function Window:NextOrder()
	self._order = self._order + 1
	return self._order
end

function Window:IsFocused(inst)
	return UIS:GetFocusedTextBox() == inst
end

function Window:MarkSetting(key, value)
	if self.settings then
		self.settings:Set(key, value)
	end
end

function Window:SaveSettingsKey(key, value)
	self:MarkSetting(key, value)
end

-- Effective scale: shrinks the window to fit the viewport without changing userScale,
-- so phones/landscape screens stay usable while the saved preference is preserved.
function Window:_ComputeEffectiveScale()
	local user = tonumber(self.userScale) or tonumber(self.scale) or 1
	local vp = viewportSize()
	local maxW = math.max(1, vp.X - FIT_MARGIN)
	local maxH = math.max(1, vp.Y - FIT_MARGIN)
	local fit = math.min(1, maxW / math.max(1, self.designW), maxH / math.max(1, self.designH))
	local value = Util.clamp(user * fit, math.min(MIN_FIT_SCALE, user), user)
	return math.floor(value * 100 + 0.5) / 100
end

function Window:_OnViewportChanged()
	if not self._alive or not self.root then
		return
	end
	self:_RestoreKeyboardShift()
	local newScale = self:_ComputeEffectiveScale()
	if math.abs(newScale - (self.scale or 1)) > 0.001 then
		self.scale = newScale
		if self.scaleObj then
			self.scaleObj.Scale = newScale
		end
		if self.notifyScale then
			self.notifyScale.Scale = newScale
		end
		if self._popover then
			self:ClosePopover()
		end
		if self.tooltip then
			self.tooltip:Hide()
		end
	end
	self:_ClampPosition()
	self:_UpdateDragArea()
end

function Window:_Raise()
	if not self._alive or not self.gui then
		return
	end
	local top = 999
	for _, w in ipairs(Sable.Windows or {}) do
		if w ~= self and w._alive and w.gui then
			local ok, order = pcall(function()
				return w.gui.DisplayOrder
			end)
			if ok and type(order) == "number" and order > top then
				top = order
			end
		end
	end
	local ok, mine = pcall(function()
		return self.gui.DisplayOrder
	end)
	if ok and type(mine) == "number" and mine > top then
		return
	end
	pcall(function()
		self.gui.DisplayOrder = top + 1
	end)
end

function Window:_IsInsideRoot(inst)
	local node = inst
	for _ = 1, 16 do
		if node == nil or node == self.root then
			return node == self.root
		end
		local ok, parent = pcall(function()
			return node.Parent
		end)
		if not ok then
			return false
		end
		node = parent
	end
	return false
end

function Window:_RestoreKeyboardShift()
	local rec = self._kbShift
	if not rec then
		return
	end
	self._kbShift = nil
	if self._alive and self.root then
		self.root.Position = UDim2.fromOffset(rec.x, rec.y)
		self:_UpdateNotifyPlacement()
	end
end

function Window:_OnTextBoxFocused(box)
	if not self._alive or not self.root or not self.root.Visible then
		return
	end
	if self._kbShift or not self:_IsInsideRoot(box) then
		return
	end
	local okPos, absPos = pcall(function()
		return box.AbsolutePosition
	end)
	local okSize, absSize = pcall(function()
		return box.AbsoluteSize
	end)
	if not okPos or not absPos then
		return
	end
	local vp = viewportSize()
	local s = self.scale or 1
	local boxBottom = absPos.Y + ((okSize and absSize and absSize.Y) or (26 * s))
	-- Assume the soft keyboard covers the bottom half of the screen; keep the input above it.
	local safeBottom = math.floor(vp.Y * 0.45)
	if boxBottom <= safeBottom then
		return
	end
	local pos = self.root.Position
	local startX, startY = pos.X.Offset, pos.Y.Offset
	local targetY = Util.clamp(startY - math.ceil(boxBottom - safeBottom), 8, math.max(0, vp.Y - self.designH * s))
	if targetY >= startY then
		return
	end
	self._kbShift = { x = startX, y = startY }
	self.root.Position = UDim2.fromOffset(startX, targetY)
	self:_UpdateNotifyPlacement()
end

function Window:_OnTextBoxFocusReleased(box)
	if not self._kbShift then
		return
	end
	if box ~= nil and not self:_IsInsideRoot(box) then
		return
	end
	self:_RestoreKeyboardShift()
end

function Window:_ClampPosition()
	if not self.root then
		return
	end
	local vp = viewportSize()
	local s = self.scale or 1
	local rw, rh = self.designW * s, self.designH * s
	local pos = self.root.Position
	local x = Util.clamp(pos.X.Offset, 0, math.max(0, vp.X - rw))
	local y = Util.clamp(pos.Y.Offset, 0, math.max(0, vp.Y - rh))
	self.root.Position = UDim2.fromOffset(math.floor(x + 0.5), math.floor(y + 0.5))
	self:_UpdateNotifyPlacement()
end

local NOTIFY_MARGIN = 14

-- Positions the toast stack so it does not sit on top of the window. It prefers the
-- screen's top-right corner, falls back to the other corners, and when the window
-- covers every corner it tucks the stack inside the window just below the header,
-- leaving the header controls (search, minimize, close, drag) reachable.
function Window:_UpdateNotifyPlacement()
	local layer = self.notifyLayer
	if not layer then
		return
	end
	local vp = viewportSize()
	local s = self.scale or 1
	local tw = NOTIFY_W * s
	local margin = NOTIFY_MARGIN

	local count = (self.notify and #self.notify.visible) or 0
	if count < 1 then
		count = 1
	end
	local th = (count * 84 + (count - 1) * 8) * s
	if self.notify and self.notify.footer and self.notify.footer.Visible then
		th = th + 20 * s
	end
	th = math.min(th, math.max(0, vp.Y - margin * 2))

	local hasWindow = self.root ~= nil and self.root.Visible == true
	local wx, wy = 0, 0
	local ww, wh = self.designW * s, self.designH * s
	if hasWindow then
		wx = self.root.Position.X.Offset
		wy = self.root.Position.Y.Offset
	end

	local candidates = {
		{ vp.X - margin - tw, margin },
		{ vp.X - margin - tw, vp.Y - margin - th },
		{ margin, margin },
		{ margin, vp.Y - margin - th },
	}
	local chosen = nil
	if not hasWindow then
		chosen = candidates[1]
	else
		local pad = 2
		for _, c in ipairs(candidates) do
			local hit = c[1] < wx + ww + pad and c[1] + tw > wx - pad and c[2] < wy + wh + pad and c[2] + th > wy - pad
			if not hit then
				chosen = c
				break
			end
		end
		if not chosen then
			local x = wx + ww - 10 * s - tw
			local y = wy + HEADER_H * s + 8 * s
			chosen = {
				Util.clamp(x, margin, math.max(margin, vp.X - margin - tw)),
				Util.clamp(y, margin, math.max(margin, vp.Y - margin - th)),
			}
		end
	end
	layer.Position = UDim2.fromOffset(math.floor(chosen[1] + 0.5), math.floor(chosen[2] + 0.5))
end

function Window:SaveBounds()
	if not self.settings or not self.root then
		return
	end
	local d = self.settings.data
	d.x = self.root.Position.X.Offset
	d.y = self.root.Position.Y.Offset
	d.w = self.designW
	d.h = self.designH
	self.settings:MarkDirty()
end

function Window:_BeginDrag(input)
	if self.capturing then
		return
	end
	-- Keep the dragged position authoritative if the soft keyboard was open.
	self._kbShift = nil
	local startInput = input.Position
	local start = self.root.Position
	local startX, startY = start.X.Offset, start.Y.Offset
	Util.trackDrag(input, function(moveInput)
		local vp = viewportSize()
		local s = self.scale or 1
		local rw, rh = self.designW * s, self.designH * s
		local delta = moveInput.Position - startInput
		local nx = Util.clamp(startX + delta.X, 0, math.max(0, vp.X - rw))
		local ny = Util.clamp(startY + delta.Y, 0, math.max(0, vp.Y - rh))
		self.root.Position = UDim2.fromOffset(math.floor(nx + 0.5), math.floor(ny + 0.5))
		self:_UpdateNotifyPlacement()
	end, function()
		self:SaveBounds()
	end)
end

function Window:_ApplySize(w, h)
	local vp = viewportSize()
	local s = self.scale or 1
	local pos = self.root.Position
	local maxW = math.max(MIN_W, math.min(MAX_W, (vp.X - pos.X.Offset) / s))
	local maxH = math.max(MIN_H, math.min(MAX_H, (vp.Y - pos.Y.Offset) / s))
	w = math.floor(Util.clamp(w, MIN_W, maxW) + 0.5)
	h = math.floor(Util.clamp(h, MIN_H, maxH) + 0.5)
	if w == self.designW and h == self.designH then
		return
	end
	self.designW, self.designH = w, h
	self.root.Size = UDim2.fromOffset(w, h)
	self:_UpdateResponsive()
end

function Window:_BeginResize(input)
	local now = os.clock()
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if now - (self._lastResizeClick or 0) < 0.35 then
			self._lastResizeClick = 0
			self:_ApplySize(DEFAULT_W, DEFAULT_H)
			self:_ClampPosition()
			self:SaveBounds()
			return
		end
		self._lastResizeClick = now
	end
	local startInput = input.Position
	local startW, startH = self.designW, self.designH
	local s = self.scale or 1
	Util.trackDrag(input, function(moveInput)
		local delta = (moveInput.Position - startInput) / s
		self:_ApplySize(startW + delta.X, startH + delta.Y)
	end, function()
		self:SaveBounds()
	end)
end

function Window:ResetSize()
	self:_ApplySize(DEFAULT_W, DEFAULT_H)
	self:_ClampPosition()
	self:SaveBounds()
end

function Window:_UpdateDragArea()
	if not self.dragArea or not self.rightBox then
		return
	end
	local ok, absSize = pcall(function()
		return self.rightBox.AbsoluteSize
	end)
	local boxW = ok and absSize.X / (self.scale or 1) or 360
	local right = math.ceil(boxW) + 24
	local width = math.max(48, self.designW - right)
	self.dragArea.Size = UDim2.fromOffset(width, HEADER_H)
end

function Window:_UpdateResponsive()
	if not self.root then
		return
	end

	-- sidebar → icon rail on narrow windows
	local compactRail = self.designW < RAIL_BREAK
	self.railCompact = compactRail
	local railW = compactRail and RAIL_W or SIDEBAR_W
	self.sidebar.Size = UDim2.new(0, railW, 1, 0)
	self.main.Position = UDim2.fromOffset(railW, 0)
	self.main.Size = UDim2.new(1, -railW, 1, 0)

	self.footerName.Visible = not compactRail
	self.footerSub.Visible = not compactRail
	if compactRail then
		self.footerCard.Size = UDim2.new(1, -20, 0, 36)
		self.footerIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
		self.footerIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	else
		self.footerCard.Size = UDim2.new(1, -20, 0, 44)
		self.footerIcon.Position = UDim2.new(0, 10, 0, 22)
		self.footerIcon.AnchorPoint = Vector2.new(0, 0.5)
	end

	-- header search collapses to an icon
	local compactHeader = self.designW < HEADER_BREAK
	local controlH = self.touch and 36 or 28
	if compactHeader then
		self.searchBtn.Size = UDim2.fromOffset(controlH, controlH)
		self.searchLabel.Visible = false
		self.searchChip.Visible = false
		self.searchIcon.Position = UDim2.new(0.5, 0, 0.5, 0)
		self.searchIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	else
		self.searchBtn.Size = UDim2.fromOffset(178, controlH)
		self.searchLabel.Visible = true
		self.searchChip.Visible = true
		self.searchIcon.Position = UDim2.new(0, 9, 0.5, 0)
		self.searchIcon.AnchorPoint = Vector2.new(0, 0.5)
	end
	self.subtitleLabel.Visible = self.subtitleText ~= "" and self.designW >= 560
	self.versionChip.Visible = self.designW >= 500

	self:RepaintNav()
	self:_UpdateDragArea()
	self:_UpdateNotifyPlacement()
end

function Window:_OnThemeChanged()
	self:RepaintNav()
	if self.logoGradient then
		self.logoGradient.Color = ColorSequence.new(Theme.Token("accent"), Theme.Token("accentHi"))
	end
	if self.config and self.config.dirty then
		self.saveLabel.Text = "○ Unsaved"
		self.saveLabel.TextColor3 = Theme.Token("warn")
	else
		self.saveLabel.Text = "● Saved"
		self.saveLabel.TextColor3 = Theme.Token("good")
	end
	self:RefreshQuickProfiles()
end

-- ── navigation ───────────────────────────────────────────────────────────────

function Window:_BuildNavItem(tab)
	local item = Creator.New("TextButton", {
		Name = "Nav:" .. tab.title,
		Text = "",
		AutoButtonColor = false,
		Selectable = false,
		-- nav has 8px left/right UIPadding, which does not shrink scale-sized children
		Size = UDim2.new(1, -16, 0, self.touch and 42 or 34),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		LayoutOrder = #self.tabs,
		ZIndex = 4,
		Parent = self.nav,
	})
	Creator.corner(item, 6)

	local bar = Creator.New("Frame", {
		Name = "Bar",
		Size = UDim2.fromOffset(2, 16),
		Position = UDim2.new(0, 0, 0.5, 0),
		AnchorPoint = Vector2.new(0, 0.5),
		BorderSizePixel = 0,
		BackgroundTransparency = 1,
		ZIndex = 5,
		Theme = { BackgroundColor3 = "accent" },
		Parent = item,
	})
	Creator.pill(bar)

	local icon = Creator.icon(item, tab.iconName, 14, "text3", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 12, 0.5, 0),
		ZIndex = 5,
	})
	Theme:Unbind(icon)

	local label = Creator.New("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 34, 0.5, 0),
		Size = UDim2.new(1, -70, 0, 18),
		Font = Enum.Font.GothamMedium,
		TextSize = 11,
		Text = tab.title,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 5,
		Parent = item,
	})

	local badge = Creator.New("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -6, 0.5, 0),
		Size = UDim2.fromOffset(20, 16),
		AutomaticSize = Enum.AutomaticSize.X,
		Font = Enum.Font.Code,
		TextSize = 9,
		Text = "",
		TextXAlignment = Enum.TextXAlignment.Center,
		TextYAlignment = Enum.TextYAlignment.Center,
		Visible = false,
		ZIndex = 5,
		Parent = item,
	})
	Creator.corner(badge, 4)
	Creator.pad(badge, 0, 5, 0, 5)
	Creator.New("UISizeConstraint", { MinSize = Vector2.new(20, 16), Parent = badge })

	local nav = {
		item = item,
		bar = bar,
		icon = icon,
		label = label,
		badge = badge,
		hovered = false,
	}

	function nav.paint()
		local t = Theme.tokens
		local selected = self.activeTab == tab
		local compact = self.railCompact == true
		label.Visible = not compact

		local hasBadge = tab.badge ~= nil and tab.badge ~= false and tostring(tab.badge) ~= ""
		badge.Visible = (not compact) and hasBadge
		if badge.Visible then
			badge.Text = tostring(tab.badge)
			badge.BackgroundColor3 = selected and t.accentSoft or t.raised
			badge.TextColor3 = selected and t.accentHi or t.text3
		end

		if compact then
			icon.Position = UDim2.new(0.5, 0, 0.5, 0)
			icon.AnchorPoint = Vector2.new(0.5, 0.5)
			icon.ImageColor3 = selected and t.accent or (nav.hovered and t.text or t.text2)
			item.BackgroundColor3 = selected and t.accent or t.raised
			item.BackgroundTransparency = selected and 0.88 or (nav.hovered and 0.35 or 1)
			bar.Visible = selected
			bar.BackgroundTransparency = 0
			label.TextColor3 = t.text
		else
			icon.Position = UDim2.new(0, 12, 0.5, 0)
			icon.AnchorPoint = Vector2.new(0, 0.5)
			bar.Visible = true
			if selected then
				item.BackgroundColor3 = t.accent
				item.BackgroundTransparency = 0.88
				label.TextColor3 = t.text
				icon.ImageColor3 = t.accent
				bar.BackgroundTransparency = 0
			else
				item.BackgroundColor3 = nav.hovered and t.raised or t.accent
				item.BackgroundTransparency = nav.hovered and 0.35 or 1
				label.TextColor3 = nav.hovered and t.text or t.text3
				icon.ImageColor3 = nav.hovered and t.text2 or t.text3
				bar.BackgroundTransparency = 1
			end
		end
	end

	item.MouseEnter:Connect(function()
		nav.hovered = true
		nav.paint()
	end)
	item.MouseLeave:Connect(function()
		nav.hovered = false
		nav.paint()
	end)
	item.MouseButton1Click:Connect(function()
		self:SelectTab(tab)
	end)
	if self.tooltip then
		self.tooltip:Attach(item, function()
			return tab.title
		end)
	end

	tab._nav = nav
	nav.paint()
end

function Window:_AttachTab(tab)
	self.tabs[#self.tabs + 1] = tab
	self:_BuildNavItem(tab)
	if not self.activeTab then
		self:SelectTab(tab, true)
	elseif tab.Scroll then
		tab.Scroll.Visible = false
	end
end

function Window:RepaintNav()
	for _, tab in ipairs(self.tabs) do
		if tab._nav and tab._nav.paint then
			tab._nav.paint()
		end
	end
end

function Window:UpdateNavBadge(tab)
	if tab and tab._nav and tab._nav.paint then
		tab._nav.paint()
	end
end

function Window:SelectTab(target, silent)
	local tab
	if type(target) == "number" then
		tab = self.tabs[target]
	elseif type(target) == "table" and target.Scroll ~= nil then
		tab = target
	end
	if not tab or not tab.Scroll or not tab.Scroll.Parent then
		if #self.tabs == 0 then
			return false
		end
		tab = self.tabs[1]
	end
	if self.activeTab == tab then
		if tab.Scroll then
			tab.Scroll.Visible = true
		end
		return true
	end
	if self._popover then
		self:ClosePopover()
	end
	if self.capturing then
		self:EndCapture()
	end
	local previous = self.activeTab
	self.activeTab = tab
	if tab ~= self.builtinTab then
		self._lastUserTab = tab
	end
	if previous and previous.Scroll then
		previous.Scroll.Visible = false
	end
	tab.Scroll.Visible = true
	self:RepaintNav()
	if not silent then
		self:MarkSetting("lastTab", tab.title)
	end
	return true
end

function Window:_RestoreLastTab()
	local last = self.settings and self.settings:Get("lastTab")
	if type(last) == "string" and last ~= "" then
		for _, tab in ipairs(self.tabs) do
			if tab.title == last then
				self:SelectTab(tab, true)
				return
			end
		end
	end
	if self.tabs[1] then
		self:SelectTab(self.tabs[1], true)
	end
end

-- Creates a tab. cfg = { Title, Icon, Badge }
function Window:Tab(cfg)
	cfg = cfg or {}
	return Sable.Tab.new(self, cfg)
end

-- ── quick profiles ───────────────────────────────────────────────────────────

function Window:RefreshQuickProfiles()
	local seg = self.seg
	if not seg then
		return
	end
	for _, child in ipairs(seg:GetChildren()) do
		if child:IsA("TextButton") then
			child:Destroy()
		end
	end

	local names = {}
	local seen = {}
	for _, n in ipairs(self.quickProfiles or {}) do
		if type(n) == "string" and n ~= "" and not seen[n] then
			seen[n] = true
			names[#names + 1] = n
		end
	end
	local active = self.config and self.config.active or nil
	if active and not seen[active] then
		names[#names + 1] = active
	end
	if #names == 0 then
		names = { "main", "alt" }
	end

	local t = Theme.tokens
	for i, name in ipairs(names) do
		local selected = name == active
		local btn = Creator.New("TextButton", {
			Name = name,
			Text = name,
			AutoButtonColor = false,
			Selectable = false,
			Size = UDim2.new(0, 0, 0, 22),
			AutomaticSize = Enum.AutomaticSize.X,
			LayoutOrder = i,
			Font = Enum.Font.GothamMedium,
			TextSize = 10,
			TextXAlignment = Enum.TextXAlignment.Center,
			TextYAlignment = Enum.TextYAlignment.Center,
			BorderSizePixel = 0,
			ZIndex = 6,
			Parent = seg,
		})
		Creator.corner(btn, 5)
		Creator.pad(btn, 0, 8, 0, 8)
		Creator.New("UISizeConstraint", { MinSize = Vector2.new(32, 22), Parent = btn })

		if selected then
			btn.BackgroundColor3 = t.accent
			btn.BackgroundTransparency = 0.84
			btn.TextColor3 = t.accentHi
		else
			btn.BackgroundColor3 = t.raised
			btn.BackgroundTransparency = 1
			btn.TextColor3 = t.text3
			btn.MouseEnter:Connect(function()
				btn.BackgroundColor3 = t.raised
				btn.BackgroundTransparency = 0.3
				btn.TextColor3 = t.text2
			end)
			btn.MouseLeave:Connect(function()
				btn.BackgroundColor3 = t.raised
				btn.BackgroundTransparency = 1
				btn.TextColor3 = t.text3
			end)
		end
		btn.MouseButton1Click:Connect(function()
			self:SwitchProfile(name)
		end)
	end
	task.defer(function()
		if self._alive then
			self:_UpdateDragArea()
		end
	end)
end

-- ── status bar ───────────────────────────────────────────────────────────────

function Window:UpdateSaveState(state)
	if not self.saveLabel then
		return
	end
	if state == "saved" then
		self.saveLabel.Text = "● Saved"
		self.saveLabel.TextColor3 = Theme.Token("good")
	elseif state == "unsaved" then
		self.saveLabel.Text = "○ Unsaved"
		self.saveLabel.TextColor3 = Theme.Token("warn")
	end
	self:UpdateProfileLabel()
	self:RefreshQuickProfiles()
end

function Window:UpdateProfileLabel()
	if not self.profileLabel then
		return
	end
	local active = self.config and self.config.active or "main"
	self.profileLabel.Text = "config: " .. tostring(active)
end

function Window:OnConfigChanged(action, name)
	self:UpdateProfileLabel()
	self:RefreshQuickProfiles()
	if type(self.RefreshBuiltinConfigs) == "function" then
		pcall(self.RefreshBuiltinConfigs)
	end
end

function Window:_StartSampler()
	local frames, acc = 0, 0
	local lastFps, lastPing = -1, -1
	self:Track(RunService.RenderStepped:Connect(function(dt)
		if not self._alive then
			return
		end
		frames = frames + 1
		acc = acc + (dt or 0)
		if acc < 0.5 then
			return
		end
		local fps = math.floor(frames / acc + 0.5)
		frames, acc = 0, 0
		if fps ~= lastFps then
			lastFps = fps
			if self.fpsLabel and self.fpsLabel.Parent then
				self.fpsLabel.Text = tostring(fps) .. " fps"
			end
		end
		local ping = nil
		local ok, res = pcall(function()
			local item = Stats.Network.ServerStatsItem["Data Ping"]
			return item:GetValue()
		end)
		if ok and type(res) == "number" then
			ping = res
		else
			local pOk, pRes = pcall(function()
				local player = Players.LocalPlayer
				return player and player:GetNetworkPing() * 1000 or nil
			end)
			if pOk and type(pRes) == "number" then
				ping = pRes
			end
		end
		if ping then
			local rounded = math.floor(ping + 0.5)
			if rounded ~= lastPing then
				lastPing = rounded
				if self.pingLabel and self.pingLabel.Parent then
					self.pingLabel.Text = tostring(rounded) .. " ms"
				end
			end
		end
	end))
end

-- ── dependency / flag plumbing ───────────────────────────────────────────────

function Window:OnFlagsChanged(el)
	if not self._alive then
		return
	end
	if el and el.flag then
		self:FireFlag(el.flag, el.value)
	end
	if self._ready and not self._loadingConfig and not self._batching and self.config then
		self.config:MarkDirty()
	end
	if not self._batching then
		self:RefreshDeps()
	end
end

function Window:RefreshDeps()
	local visibleChanged = false
	for _, el in ipairs(self.elements) do
		-- Static rows cannot change on a flag update; skipping them keeps 200+ element hubs cheap.
		if el.alive and el._dynamic then
			local changed = el:Evaluate()
			if changed then
				visibleChanged = true
				if el.visible and not el.isBlock and el.Frame then
					local target = UDim2.new(1, 0, 0, Theme.rowH)
					el.Frame.Size = UDim2.new(1, 0, 0, 0)
					pcall(function()
						Util.tween(el.Frame, 0.12, { Size = target })
					end)
				end
			end
		end
	end
	if visibleChanged then
		self:RefreshSections()
	end
end

function Window:RefreshSections()
	for _, tab in ipairs(self.tabs) do
		for _, section in ipairs(tab.sections) do
			if section.UpdateVisibility then
				section:UpdateVisibility()
			end
		end
	end
end

function Window:OnFlagChanged(flag, fn)
	if type(flag) ~= "string" or type(fn) ~= "function" then
		return function() end
	end
	local list = self.flagListeners[flag]
	if not list then
		list = {}
		self.flagListeners[flag] = list
	end
	local rec = { fn = fn, active = true }
	list[#list + 1] = rec
	return function()
		if not rec.active then
			return
		end
		rec.active = false
		for i = #list, 1, -1 do
			if list[i] == rec then
				table.remove(list, i)
			end
		end
	end
end

function Window:FireFlag(flag, value)
	local list = self.flagListeners[flag]
	if not list then
		return
	end
	for _, rec in ipairs(list) do
		if rec.active then
			self:RunCallback(rec.fn, value)
		end
	end
end

function Window:Set(flag, value)
	local el = self.flags[flag]
	if not el or not el.alive then
		return false
	end
	if el.type == "Toggle" then
		el:Set(value == true)
		return true
	elseif el.Set then
		el:Set(value)
		return true
	end
	return false
end

function Window:Get(flag)
	return self.Flags[flag]
end

function Window:GetElement(flag)
	return self.flags[flag]
end

-- ── callbacks & errors ───────────────────────────────────────────────────────

function Window:RunCallback(fn, ...)
	if type(fn) ~= "function" then
		return
	end
	local n = select("#", ...)
	local args = { ... }
	local ok, err = xpcall(function()
		return fn(Util.unpack(args, 1, n))
	end, function(e)
		local trace = debug.traceback("", 2)
		return tostring(e) .. "\n" .. tostring(trace)
	end)
	if not ok then
		self:ReportError("callback", err)
	end
end

function Window:ReportError(source, err, trace)
	local entry
	if Sable.ErrorLog then
		local ok, res = pcall(Sable.ErrorLog.Push, Sable.ErrorLog, source, err, trace)
		if ok then
			entry = res
		end
	end
	if entry == nil then
		entry = {
			source = tostring(source or "callback"),
			message = tostring(err or "error"),
			stack = "",
			time = "",
			full = tostring(source or "callback") .. "\n" .. tostring(err or "error"),
		}
	end
	self.lastError = entry
	if Sable.NotifyOnError ~= false and self.notify and self._alive then
		self.notify:Push({
			Kind = "error",
			Title = "Callback error",
			Content = entry.source .. " · " .. entry.message,
			Duration = 8,
			Sticky = false,
			Actions = {
				{ Title = "Copy", Style = "ghost", Copy = entry.full },
				{ Title = "Dismiss", Style = "ghost", Close = true },
			},
		})
	end
	return entry
end

-- ── layers & commands ────────────────────────────────────────────────────────

function Window:ShowPopover(anchor, width, height, onClose)
	return Sable.Popover.show(self, anchor, width, height, onClose)
end

-- Free-positioned popover at viewport coordinates (element context menu).
function Window:ShowPopoverAt(x, y, width, height, onClose)
	return Sable.Popover.showAt(self, x, y, width, height, onClose)
end

function Window:ClosePopover()
	if self._popover then
		Sable.Popover.close(self)
	end
end

-- ── element context menu (F-15) ──────────────────────────────────────────────

function Window:ShowContextMenu(el, x, y)
	if not self._alive or self.closed or not el or not el.alive then
		return nil
	end
	if self.root and self.root.Visible == false then
		return nil
	end
	if x == nil or y == nil then
		x = 0
		y = 0
		if el.Frame then
			local ok, pos, size = pcall(function()
				return el.Frame.AbsolutePosition, el.Frame.AbsoluteSize
			end)
			if ok and pos and size then
				x = pos.X + math.min(size.X * 0.5, 120)
				y = pos.Y + math.max(size.Y * 0.5, 12)
			end
		end
	end
	return Sable.ContextMenu and Sable.ContextMenu.Show(self, el, x, y) or nil
end

function Window:CloseContextMenu()
	if Sable.ContextMenu then
		Sable.ContextMenu.Close(self)
	end
end

-- True briefly after a long-press opened the context menu so the release does
-- not also activate the control underneath.
function Window:ClickBlocked()
	if self._clickHeld then
		return true
	end
	return self._clickBlockUntil ~= nil and os.clock() < self._clickBlockUntil
end

-- ── notification center (F-14) ───────────────────────────────────────────────

function Window:_RefreshNotifyBadge()
	if not self.bellBadge or not self.bellBadgeText then
		return
	end
	local n = (self.notify and self.notify:Unread()) or 0
	if n > 0 then
		self.bellBadge.Visible = true
		self.bellBadgeText.Text = n > 9 and "9+" or tostring(n)
	else
		self.bellBadge.Visible = false
		self.bellBadgeText.Text = ""
	end
end

function Window:OpenNotificationCenter()
	if not self._alive or not self.notify or not self.bellBtn then
		return false
	end
	if self.root and self.root.Visible == false then
		self:Restore()
	end
	return self.notify:OpenCenter(self.bellBtn)
end

function Window:CloseNotificationCenter()
	if self.notify then
		self.notify:CloseCenter()
	end
end

function Window:ToggleNotificationCenter()
	if not self._alive or not self.notify or not self.bellBtn then
		return false
	end
	if self.closed then
		return false
	end
	if self.root and self.root.Visible == false then
		self:Restore()
	end
	return self.notify:ToggleCenter(self.bellBtn)
end

function Window:NotificationHistory()
	if not self.notify then
		return {}
	end
	return self.notify:History()
end

function Window:ClearNotificationHistory()
	if not self.notify then
		return 0
	end
	return self.notify:ClearHistory()
end

function Window:AddCommand(cmd)
	if type(cmd) ~= "table" or type(cmd.Run) ~= "function" then
		return nil
	end
	cmd.Title = tostring(cmd.Title or "Action")
	cmd.Category = cmd.Category or "Action"
	cmd.Icon = cmd.Icon or "command"
	if type(cmd.Keywords) ~= "table" then
		cmd.Keywords = {}
	end
	self.commands[#self.commands + 1] = cmd
	return cmd
end

function Window:Bind(combo, fn)
	if type(combo) ~= "string" or type(fn) ~= "function" then
		return nil
	end
	local rec = { combo = Util.parseCombo(combo), raw = combo, fn = fn, active = true }
	self.binds[#self.binds + 1] = rec
	local handle = {}
	function handle:Disconnect()
		if not rec.active then
			return
		end
		rec.active = false
		for i = #self.binds, 1, -1 do
			if self.binds[i] == rec then
				table.remove(self.binds, i)
			end
		end
	end
	handle.Remove = handle.Disconnect
	handle.Unbind = handle.Disconnect
	return handle
end

function Window:_RegisterBuiltins()
	self:Bind("Ctrl+K", function()
		if self.closed then
			return
		end
		self:TogglePalette()
	end)
	self:Bind("Ctrl+S", function()
		if self.closed then
			return
		end
		self:SaveNow()
	end)
	self:Bind("Ctrl+Shift+N", function()
		if self.closed then
			return
		end
		self:ToggleNotificationCenter()
	end)
	for i = 1, 9 do
		self:Bind("Ctrl+" .. tostring(i), function()
			if self.closed then
				return
			end
			if self.tabs[i] then
				if self.root.Visible == false then
					self:Restore()
				end
				self:SelectTab(self.tabs[i])
			end
		end)
	end

	self:AddCommand({
		Title = "Save config",
		Category = "Config",
		Icon = "save",
		Keywords = { "write", "profile", "ctrl+s" },
		Run = function()
			self:SaveNow()
		end,
	})
	self:AddCommand({
		Title = "Reload active profile",
		Category = "Config",
		Icon = "refresh-cw",
		Keywords = { "restore", "load", "discard" },
		Run = function()
			self:PromptReloadProfile()
		end,
	})
	self:AddCommand({
		Title = "Reset current tab",
		Category = "Config",
		Icon = "rotate-ccw",
		Keywords = { "default", "factory", "clear", "restore" },
		Run = function()
			self:PromptResetTab()
		end,
	})
	self:AddCommand({
		Title = "Reset all to defaults",
		Category = "Config",
		Icon = "rotate-ccw",
		Keywords = { "factory", "reset", "clear", "restore" },
		Run = function()
			self:PromptResetAll()
		end,
	})
	self:AddCommand({
		Title = "Notification center",
		Category = "Window",
		Icon = "bell",
		Keywords = { "notifications", "history", "toasts", "bell", "alerts" },
		Run = function()
			self:ToggleNotificationCenter()
		end,
	})
	self:AddCommand({
		Title = "Clear notification history",
		Category = "Window",
		Icon = "trash-2",
		Keywords = { "notifications", "clear", "history", "bell" },
		Run = function()
			local n = self:ClearNotificationHistory()
			self:Notify({ Kind = "info", Title = "Notifications cleared", Content = tostring(n) .. " removed from history", Duration = 1.8, Sticky = false, History = false })
		end,
	})
	self:AddCommand({
		Title = "Toggle skin",
		Category = "Theme",
		Icon = "layers",
		Keywords = { "dark", "light", "paper", "appearance" },
		Run = function()
			self:ToggleSkin()
		end,
	})
	self:AddCommand({
		Title = "Next accent",
		Category = "Theme",
		Icon = "palette",
		Keywords = { "color", "signal", "mint", "iris", "rose", "ice", "mono" },
		Run = function()
			self:NextAccent()
		end,
	})
	self:AddCommand({
		Title = "Minimize window",
		Category = "Window",
		Icon = "minus",
		Keywords = { "hide", "collapse", "pill" },
		Run = function()
			self:Minimize()
		end,
	})
	self:AddCommand({
		Title = "Copy last error",
		Category = "Debug",
		Icon = "clipboard-copy",
		Keywords = { "debug", "traceback", "log" },
		Run = function()
			local entry = Sable.ErrorLog and Sable.ErrorLog:Last()
			if entry then
				Util.setClipboard(entry.full)
				self:Notify({ Kind = "success", Title = "Error copied", Content = entry.source .. " · " .. entry.time, Duration = 1.8, Sticky = false })
			else
				self:Notify({ Kind = "info", Title = "No errors", Content = "Error history is empty", Duration = 1.8, Sticky = false })
			end
		end,
	})
	self:AddCommand({
		Title = "Copy share code",
		Category = "Config",
		Icon = "clipboard-copy",
		Keywords = { "export", "share", "sable://" },
		Run = function()
			if not self.config then
				return
			end
			local code = self.config:Export()
			if code then
				Util.setClipboard(code)
				self:Notify({ Kind = "success", Title = "Share code copied", Content = "Profile: " .. self.config.active, Duration = 2.2, Sticky = false })
			else
				self:Notify({ Kind = "error", Title = "Export failed", Content = "Could not build a share code", Duration = 2.6, Sticky = false })
			end
		end,
	})
end

-- ── notifications & dialogs ──────────────────────────────────────────────────

function Window:Notify(opts)
	if type(opts) == "string" then
		opts = { Content = opts, Kind = "info" }
	end
	if type(opts) ~= "table" or not self.notify or not self._alive then
		return nil
	end
	return self.notify:Push(opts)
end

function Window:Dialog(opts)
	if not self._alive then
		return nil
	end
	return Sable.Dialog.open(self, opts or {})
end

function Window:Confirm(opts)
	opts = opts or {}
	local o = {}
	for k, v in pairs(opts) do
		o[k] = v
	end
	if o.CancelText == nil then
		o.CancelText = "Cancel"
	end
	if o.ConfirmText == nil then
		o.ConfirmText = "Confirm"
	end
	if o.Title == nil then
		o.Title = "Confirm"
	end
	return Sable.Dialog.open(self, o)
end

function Window:OpenPalette()
	-- A closed window stays closed: Ctrl+K must not resurrect it (only Minimize is hotkey-restorable).
	if not self._alive or self._dialog or self.closed then
		return
	end
	if self._contextMenu then
		self:CloseContextMenu()
	end
	if self.root.Visible == false then
		self:Restore()
	end
	if self.palette then
		self.palette:Open()
	end
end

function Window:ClosePalette()
	if self.palette then
		self.palette:Close()
	end
end

function Window:TogglePalette()
	if not self._alive then
		return
	end
	if self.palette and self.palette:IsOpen() then
		self:ClosePalette()
	else
		self:OpenPalette()
	end
end

function Window:JumpToElement(el, highlight)
	if not el or not el.alive then
		return false
	end
	local section = el.section
	local tab = section and section.tab
	if not tab then
		return false
	end
	if self.activeTab ~= tab then
		self:SelectTab(tab)
	elseif self._popover then
		self:ClosePopover()
	end
	if section.collapsed then
		section:SetCollapsed(false)
	end
	if el.visible == false then
		return false
	end
	local scroll = tab.Scroll
	if not scroll then
		return false
	end
	task.defer(function()
		if not self._alive or not el.alive or not scroll.Parent then
			return
		end
		local s = self.scale or 1
		local top = (el.Frame.AbsolutePosition.Y - scroll.AbsolutePosition.Y) / s + scroll.CanvasPosition.Y
		scroll.CanvasPosition = Vector2.new(0, math.max(0, top - 64))
		if highlight then
			task.delay(0.05, function()
				if el.alive then
					el:Highlight()
				end
			end)
		end
	end)
	return true
end

-- ── config actions ───────────────────────────────────────────────────────────

function Window:Configs()
	return self.config
end

function Window:SaveNow()
	if not self.config then
		return false
	end
	local ok, res = self.config:Save(self.config.active)
	if ok then
		self:Notify({
			Kind = "success",
			Title = "Config saved",
			Content = self.config.active .. " · " .. tostring(res or 0) .. " elements",
			Duration = 1.8,
			Sticky = false,
		})
		if self.settings then
			self.settings:Save()
		end
		return true
	end
	self:Notify({
		Kind = "error",
		Title = "Save failed",
		Content = tostring(res or "unknown error"),
		Duration = 3,
		Sticky = false,
	})
	return false
end

function Window:SwitchProfile(name, opts)
	if not self.config then
		return false
	end
	opts = opts or {}
	if opts.Preview and self.config:Exists(name) and name ~= self.config.active then
		local diff = self.config:DiffProfile(name)
		if diff and diff.changed > 0 then
			local body = string.format("%d of %d values will change when switching to \"%s\".\n%s", diff.changed, diff.matched, diff.name or tostring(name), Sable.Config.FormatChanges(diff.items, 5))
			self:Confirm({
				Title = "Switch profile?",
				Content = body,
				Icon = "refresh-cw",
				ConfirmText = "Switch",
				OnConfirm = function()
					self:SwitchProfile(name)
				end,
				OnCancel = function()
					-- Revert the built-in profile dropdown label to the still-active profile.
					if type(self.RefreshBuiltinConfigs) == "function" then
						pcall(self.RefreshBuiltinConfigs)
					end
				end,
			})
			return true
		end
	end
	local ok, applied, extra = self.config:SwitchTo(name)
	if ok then
		local target = self.config.active
		if extra == "created" then
			self:Notify({
				Kind = "success",
				Title = "Profile created",
				Content = "Saved current values as " .. target,
				Duration = 2.4,
				Sticky = false,
			})
		elseif (applied or 0) > 0 then
			self:Notify({
				Kind = "info",
				Title = "Profile loaded",
				Content = target .. " · " .. tostring(applied) .. " values applied",
				Duration = 2.4,
				Sticky = false,
			})
		else
			self:Notify({
				Kind = "info",
				Title = "Profile",
				Content = target,
				Duration = 2,
				Sticky = false,
			})
		end
		self:UpdateProfileLabel()
		self:RefreshQuickProfiles()
		return true
	end
	self:Notify({
		Kind = "error",
		Title = "Could not switch profile",
		Content = tostring(extra or "unknown error"),
		Duration = 3,
		Sticky = false,
	})
	return false
end

-- Shows a diff preview and reloads the active profile after confirmation (F-23).
function Window:PromptReloadProfile()
	if not self.config then
		return false
	end
	local active = self.config.active
	if not self.config:Exists(active) then
		self:Notify({
			Kind = "warn",
			Title = "Nothing to reload",
			Content = tostring(active) .. " has not been saved yet",
			Duration = 2.6,
			Sticky = false,
		})
		return false
	end
	local diff, err = self.config:DiffProfile(active)
	if not diff then
		self:Notify({
			Kind = "warn",
			Title = "Nothing to reload",
			Content = tostring(err or "profile not found"),
			Duration = 2.6,
			Sticky = false,
		})
		return false
	end
	if diff.changed == 0 then
		self:Notify({
			Kind = "info",
			Title = "Profile up to date",
			Content = tostring(active) .. " already matches the current values",
			Duration = 2.2,
			Sticky = false,
		})
		return false
	end
	local body = string.format("%d of %d values will change in \"%s\":\n%s", diff.changed, diff.matched, tostring(diff.name or active), Sable.Config.FormatChanges(diff.items, 5))
	self:Confirm({
		Title = "Reload profile?",
		Content = body,
		Icon = "rotate-ccw",
		ConfirmText = "Reload",
		OnConfirm = function()
			local ok, appliedOrErr = self.config:Reload()
			if ok then
				self:Notify({
					Kind = "info",
					Title = "Profile reloaded",
					Content = self.config.active .. " · " .. tostring(appliedOrErr or 0) .. " values applied",
					Duration = 2.2,
					Sticky = false,
				})
			else
				self:Notify({
					Kind = "warn",
					Title = "Nothing to reload",
					Content = tostring(appliedOrErr or "profile not found"),
					Duration = 2.6,
					Sticky = false,
				})
			end
		end,
	})
	return true
end

-- ── reset to defaults (F-20) ─────────────────────────────────────────────────

function Window:_ResetElements(list)
	local previousLoading = self._loadingConfig
	local previousBatch = self._batching
	self._batching = true
	self._loadingConfig = true
	local reset, changed, total = 0, 0, 0
	for _, el in ipairs(list) do
		if el and el.alive and el._hasDefault and type(el.Serialize) == "function" then
			total = total + 1
			local okSer, current = pcall(el.Serialize, el)
			local differs = okSer and not Util.deepEqual(current, el._default)
			if el:Reset(false, true) then
				reset = reset + 1
				if differs then
					changed = changed + 1
				end
			end
		end
	end
	self._batching = previousBatch
	self._loadingConfig = previousLoading
	if reset > 0 then
		self:RefreshDeps()
		if not previousLoading and not previousBatch and self._ready and self.config then
			self.config:MarkDirty()
		end
	end
	if self.RefreshKeybindConflicts then
		self:RefreshKeybindConflicts()
	end
	return changed, reset, total
end

function Window:_ResolveTab(target)
	if type(target) == "number" then
		return self.tabs[target]
	end
	if type(target) == "table" and target.elements ~= nil then
		return target
	end
	if type(target) == "string" then
		local lower = string.lower(target)
		for _, t in ipairs(self.tabs) do
			if string.lower(t.title) == lower then
				return t
			end
		end
	end
	return nil
end

-- Resets every element with a construction-time default in one tab.
-- target = tab table, tab index, or tab title. Returns changed, reset, total.
function Window:ResetTab(target)
	local tab = self:_ResolveTab(target)
	if not tab then
		return 0, 0, 0
	end
	return self:_ResetElements(tab.elements)
end

-- Resets all user tabs to their defaults. The built-in "Sable" tab is skipped so
-- appearance settings (accent, skin, scale, toggle key) stay as configured.
function Window:ResetAll()
	local list = {}
	for _, tab in ipairs(self.tabs) do
		if tab ~= self.builtinTab then
			for _, el in ipairs(tab.elements) do
				list[#list + 1] = el
			end
		end
	end
	return self:_ResetElements(list)
end

function Window:_ResetStats(elements)
	local pending, total = 0, 0
	for _, el in ipairs(elements) do
		if el and el.alive and el._hasDefault and type(el.Serialize) == "function" then
			total = total + 1
			local okSer, current = pcall(el.Serialize, el)
			if okSer and not Util.deepEqual(current, el._default) then
				pending = pending + 1
			end
		end
	end
	return pending, total
end

function Window:_TargetResetTab()
	local tab = self._lastUserTab
	if tab and tab ~= self.builtinTab and tab.Scroll and tab.Scroll.Parent then
		return tab
	end
	for _, t in ipairs(self.tabs) do
		if t ~= self.builtinTab then
			return t
		end
	end
	return nil
end

-- Confirm dialog for resetting the last viewed user tab (F-20).
function Window:PromptResetTab(target)
	local tab = self:_ResolveTab(target) or self:_TargetResetTab()
	if not tab or tab == self.builtinTab then
		self:Notify({
			Kind = "info",
			Title = "Nothing to reset",
			Content = "No user tab is available",
			Duration = 2,
			Sticky = false,
		})
		return false
	end
	local pending, total = self:_ResetStats(tab.elements)
	if pending == 0 then
		self:Notify({
			Kind = "info",
			Title = "Already at defaults",
			Content = tostring(tab.title) .. " has no changed values",
			Duration = 2.2,
			Sticky = false,
		})
		return false
	end
	self:Confirm({
		Title = "Reset " .. tostring(tab.title) .. "?",
		Content = string.format("%d of %d values in this tab differ from their defaults. Resetting restores the values the elements were created with.", pending, total),
		Danger = true,
		Icon = "rotate-ccw",
		ConfirmText = "Reset",
		OnConfirm = function()
			local changed = self:ResetTab(tab)
			self:Notify({
				Kind = "success",
				Title = "Tab reset",
				Content = string.format("%s · %d values restored", tostring(tab.title), tonumber(changed) or 0),
				Duration = 2.2,
				Sticky = false,
			})
		end,
	})
	return true
end

-- Confirm dialog for resetting every user tab to defaults (F-20).
function Window:PromptResetAll()
	local elements = {}
	for _, tab in ipairs(self.tabs) do
		if tab ~= self.builtinTab then
			for _, el in ipairs(tab.elements) do
				elements[#elements + 1] = el
			end
		end
	end
	local pending, total = self:_ResetStats(elements)
	if total == 0 then
		self:Notify({
			Kind = "info",
			Title = "Nothing to reset",
			Content = "No defaultable elements found",
			Duration = 2.2,
			Sticky = false,
		})
		return false
	end
	if pending == 0 then
		self:Notify({
			Kind = "info",
			Title = "Already at defaults",
			Content = "Every tab matches its default values",
			Duration = 2.2,
			Sticky = false,
		})
		return false
	end
	self:Confirm({
		Title = "Reset all to defaults?",
		Content = string.format("%d of %d values across every tab differ from their defaults. Built-in appearance settings are kept.", pending, total),
		Danger = true,
		Icon = "rotate-ccw",
		ConfirmText = "Reset all",
		OnConfirm = function()
			local changed = self:ResetAll()
			self:Notify({
				Kind = "success",
				Title = "Reset complete",
				Content = tostring(tonumber(changed) or 0) .. " values restored to defaults",
				Duration = 2.4,
				Sticky = false,
			})
		end,
	})
	return true
end

-- ── teleport flush (F-25) ────────────────────────────────────────────────────

function Window:_FlushBeforeTeleport()
	if not self._alive then
		return
	end
	if self.config and self.config.ready then
		pcall(function()
			if self.config.dirty then
				self.config:Save(self.config.active, { silent = true })
			else
				self.config.autosaveToken = self.config.autosaveToken + 1
			end
		end)
	end
	if self.settings then
		pcall(function()
			self.settings:Save()
		end)
	end
end

function Window:_HookTeleport()
	local function attach(player)
		if self._teleportHooked or not player or not self._alive then
			return
		end
		self._teleportHooked = true
		local ok, conn = pcall(function()
			return player.OnTeleport:Connect(function()
				self:_FlushBeforeTeleport()
			end)
		end)
		if ok and conn then
			self:Track(conn)
		end
	end
	local ok, lp = pcall(function()
		return Players.LocalPlayer
	end)
	if ok and lp then
		attach(lp)
		return
	end
	pcall(function()
		self:Track(Players.PlayerAdded:Connect(function(player)
			if not self._teleportHooked and Players.LocalPlayer == player then
				attach(player)
			end
		end))
	end)
end

-- ── theme / appearance ───────────────────────────────────────────────────────

function Window:SetAccent(name)
	if not Theme:SetAccent(name) then
		return false
	end
	self:MarkSetting("accent", Theme.accents[Theme.accentIndex].name)
	return true
end

function Window:NextAccent()
	local nextIndex = (Theme.accentIndex % #Theme.accents) + 1
	return self:SetAccent(Theme.accents[nextIndex].name)
end

function Window:SetSkin(name)
	if not Theme:SetSkin(name) then
		return false
	end
	self:MarkSetting("skin", Theme.skin)
	return true
end

function Window:ToggleSkin()
	return self:SetSkin(Theme.skin == "Dark" and "Light" or "Dark")
end

function Window:SetDensity(name)
	if not Theme:SetDensity(name) then
		return false
	end
	for _, el in ipairs(self.elements) do
		if el.alive and not el.isBlock and el.ApplyLayout then
			pcall(el.ApplyLayout, el)
		end
	end
	self:MarkSetting("density", Theme.density)
	return true
end

function Window:SetScale(value)
	local user = Util.clamp(tonumber(value) or self.userScale or self.scale, 0.75, 1.25)
	self.userScale = user
	self:MarkSetting("scale", user)
	if self._scaleTween then
		pcall(function()
			self._scaleTween:Cancel()
		end)
		self._scaleTween = nil
	end
	local effective = self:_ComputeEffectiveScale()
	self.scale = effective
	if self.scaleObj then
		self.scaleObj.Scale = effective
	end
	if self.notifyScale then
		self.notifyScale.Scale = effective
	end
	self:_UpdateNotifyPlacement()
	if self._popover then
		self:ClosePopover()
	end
	if self.tooltip then
		self.tooltip:Hide()
	end
	self:_ClampPosition()
	self:_UpdateDragArea()
	return effective
end

function Window:SetAcrylic(enabled)
	enabled = enabled == true
	if enabled and not self.blur then
		enabled = false
	end
	self.acrylic = enabled
	if self.blur then
		pcall(function()
			self.blur.Enabled = enabled
		end)
	end
	if self.root then
		self.root.BackgroundTransparency = enabled and 0.18 or 0
	end
	if self.pill then
		self.pill.BackgroundTransparency = enabled and 0.3 or 0
	end
	self:MarkSetting("acrylic", enabled)
	return enabled
end

function Window:SetToggleKey(key)
	local name = normalizeKey(key) or "RightControl"
	self.toggleKey = name
	self.settings.data.toggleKey = name
	self.settings:MarkDirty()
	if self.pillKey then
		self.pillKey.Text = Util.keyLabel(name)
	end
end

function Window:SetAutoload(enabled)
	enabled = enabled == true
	self.settings:Set("autoload", enabled, true)
	return enabled
end

-- ── window visibility ────────────────────────────────────────────────────────

function Window:_DismissTransient()
	if self._contextMenu then
		self:CloseContextMenu()
	end
	if self._popover then
		self:ClosePopover()
	end
	if self._dialog then
		pcall(self._dialog.Cancel, self._dialog)
	end
	if self.palette and self.palette:IsOpen() then
		self.palette:Close()
	end
	if self.capturing then
		self:EndCapture()
	end
	if self.tooltip then
		self.tooltip:Hide()
	end
end

-- Minimize (— button, palette action, toggle key while open): hides the window but keeps it reachable
-- from the floating pill, the toggle key, Ctrl+K / Ctrl+1..9 and OpenPalette().
function Window:Minimize()
	if not self._alive or self.minimized then
		return
	end
	self:_RestoreKeyboardShift()
	self:_DismissTransient()
	self.minimized = true
	self.closed = false
	self.root.Visible = false
	if self.pill then
		self.pill.Visible = true
	end
	self:_UpdateNotifyPlacement()
end

-- Close (× button): a real close, not a hide. Saves pending config changes, then tears the window
-- down completely (Destroy): GUI, layers, toasts, palette/dialog/popover, connections, keybinds and
-- binds. The instance stays dead; the toggle key and window shortcuts do nothing. To go back to the
-- UI, create a new window with Sable:Window(cfg). Use Minimize() for a restorable hide.
function Window:Close()
	if not self._alive then
		return
	end
	self.closed = true
	self.minimized = true
	self._kbShift = nil
	self:_DismissTransient()
	self:Destroy()
end

-- Explicit API show: only re-opens a minimized window. A closed/destroyed window stays gone.
function Window:Restore()
	if not self._alive then
		return
	end
	self.minimized = false
	self.closed = false
	self.root.Visible = true
	if self.pill then
		self.pill.Visible = false
	end
	self:_ClampPosition()
	self:_Raise()
end

-- Toggle-key / pill behaviour: hides a visible window, restores a minimized one, ignores a dead one.
function Window:Toggle()
	if not self._alive or self.closed then
		return
	end
	if self.root.Visible then
		self:Minimize()
	else
		self:Restore()
	end
end

-- ── input ────────────────────────────────────────────────────────────────────

function Window:RegisterKeyHandle(handle)
	if handle then
		self.keyHandles[#self.keyHandles + 1] = handle
		if self._alive then
			self:RefreshKeybindConflicts()
		end
	end
end

function Window:UnregisterKeyHandle(handle)
	if not handle then
		return
	end
	for i = #self.keyHandles, 1, -1 do
		if self.keyHandles[i] == handle then
			table.remove(self.keyHandles, i)
		end
	end
	handle.conflicts = nil
	if self._alive then
		self:RefreshKeybindConflicts()
	end
end

-- Recomputes which live, unlocked keybinds share a key (F-11). Each conflicting handle
-- gets handle.conflicts = { "Other element title", ... } and a warning badge/tooltip.
function Window:RefreshKeybindConflicts()
	local byKey = {}
	for _, handle in ipairs(self.keyHandles) do
		local owner = handle and handle.el
		if handle and owner and owner.alive and not owner.locked and handle.key and handle.key ~= "None" then
			local list = byKey[handle.key]
			if not list then
				list = {}
				byKey[handle.key] = list
			end
			list[#list + 1] = handle
		end
	end

	local changed = false
	for _, handle in ipairs(self.keyHandles) do
		local owner = handle and handle.el
		local list = handle.key and byKey[handle.key]
		local conflicts = nil
		if list and #list > 1 and owner and owner.alive and not owner.locked then
			conflicts = {}
			for _, other in ipairs(list) do
				if other ~= handle then
					local title = other.el and other.el.TitleLabel and other.el.TitleLabel.Text
					if type(title) ~= "string" or title == "" then
						title = "Untitled"
					end
					conflicts[#conflicts + 1] = title
				end
			end
		end
		local prev = handle.conflicts
		local same = false
		if prev == nil and conflicts == nil then
			same = true
		elseif prev and conflicts and #prev == #conflicts then
			same = true
			for i = 1, #prev do
				if prev[i] ~= conflicts[i] then
					same = false
					break
				end
			end
		end
		if not same then
			handle.conflicts = conflicts
			changed = true
		end
	end

	if changed then
		for _, handle in ipairs(self.keyHandles) do
			if handle.render then
				handle.render()
			end
		end
	end
end

function Window:BeginCapture(handle)
	if not handle then
		return
	end
	if self.capturing == handle then
		self:EndCapture()
		return
	end
	local previous = self.capturing
	self.capturing = handle
	if previous and previous.render then
		previous.render()
	end
	if handle.render then
		handle.render()
	end
end

function Window:EndCapture()
	local handle = self.capturing
	self.capturing = nil
	if handle and handle.render then
		handle.render()
	end
end

function Window:_HandleCapture(input)
	local t = input.UserInputType
	local isKey = t == Enum.UserInputType.Keyboard
	local isMouse = t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.MouseButton2 or t == Enum.UserInputType.MouseButton3
	if not isKey and not isMouse then
		return
	end
	if isKey then
		local kc = input.KeyCode
		if kc == Enum.KeyCode.Escape then
			self:EndCapture()
			return
		elseif kc == Enum.KeyCode.Backspace or kc == Enum.KeyCode.Delete then
			local handle = self.capturing
			self:EndCapture()
			if handle and handle.setKey then
				handle.setKey("None")
			end
			return
		elseif MODIFIER_KEYS[kc.Name] then
			return
		end
	end
	local name = Util.keyName(input)
	if not name or name == "" then
		return
	end
	local handle = self.capturing
	self:EndCapture()
	if handle and handle.setKey then
		handle.setKey(name)
	end
end

function Window:_HandleKeyHandles(input)
	for _, handle in ipairs(self.keyHandles) do
		if handle and handle._down ~= true and handle.key and handle.key ~= "None" and Util.inputMatches(input, handle.key) then
			local owner = handle.el
			if not owner or (owner.alive and not owner.locked) then
				handle._down = true
				local mode = handle.mode
				if mode == "Hold" then
					handle.activate(true)
				elseif mode == "Always" then
					handle.activate(true)
				else
					handle.activate(not handle.state)
				end
			end
		end
	end
end

function Window:_HandleBinds(input)
	local fired = false
	for i = 1, #self.binds do
		local rec = self.binds[i]
		if rec and rec.active and Util.comboMatches(rec.combo, input) then
			fired = true
			self:RunCallback(rec.fn, input)
		end
	end
	return fired
end

function Window:_OnInputBegan(input, gameProcessed)
	if not self._alive then
		return
	end
	-- Clicking/tapping inside a visible window brings it above other Sable windows.
	if self.root and self.root.Visible then
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			local pos = input.Position
			local s = self.scale or 1
			local rx, ry = self.root.Position.X.Offset, self.root.Position.Y.Offset
			if pos.X >= rx and pos.X <= rx + self.designW * s and pos.Y >= ry and pos.Y <= ry + self.designH * s then
				self:_Raise()
			end
		end
	end
	if self.capturing then
		self:_HandleCapture(input)
		return
	end
	if self._dialog then
		if input.UserInputType == Enum.UserInputType.Keyboard then
			self._dialog:HandleInput(input)
		end
		return
	end
	if self.palette and self.palette:IsOpen() then
		if input.UserInputType == Enum.UserInputType.Keyboard then
			self.palette:HandleInput(input)
		end
		return
	end
	if self._contextMenu then
		if self._contextMenu:HandleKey(input) then
			return
		end
	end

	local isKeyboard = input.UserInputType == Enum.UserInputType.Keyboard

	-- Ctrl+K works even while a TextBox is focused (the input would otherwise swallow it),
	-- so the command palette is always one shortcut away.
	if isKeyboard and not self.closed and input.KeyCode == Enum.KeyCode.K then
		local ctrl = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
		if ctrl and (not gameProcessed or UIS:GetFocusedTextBox() ~= nil) then
			self:TogglePalette()
			return
		end
	end

	if isKeyboard and input.KeyCode == Enum.KeyCode.Escape then
		if self._popover then
			self:ClosePopover()
			return
		end
		if self.tooltip then
			self.tooltip:Hide()
		end
	end

	if not isKeyboard then
		if Sable.ContextMenu and Sable.ContextMenu.press(self, input) then
			return
		end
		if gameProcessed or UIS:GetFocusedTextBox() ~= nil then
			return
		end
		self:_HandleKeyHandles(input)
		return
	end

	if UIS:GetFocusedTextBox() ~= nil then
		return
	end

	-- The toggle key is ignored while closed (and does not swallow the key from binds/keybinds).
	if not self.closed and self.toggleKey and self.toggleKey ~= "None" and Util.inputMatches(input, self.toggleKey) then
		if not gameProcessed then
			self:Toggle()
			return
		end
	end

	if gameProcessed then
		return
	end

	if self:_HandleBinds(input) then
		return
	end

	self:_HandleKeyHandles(input)
end

function Window:_OnInputEnded(input)
	if not self._alive then
		return
	end
	if Sable.ContextMenu then
		Sable.ContextMenu.release(self, input)
	end
	if self.capturing then
		return
	end
	for _, handle in ipairs(self.keyHandles) do
		if handle and handle._down and handle.key and handle.key ~= "None" and Util.inputMatches(input, handle.key) then
			handle._down = false
			if handle.mode == "Hold" and handle.state then
				handle.activate(false)
			end
		end
	end
end

-- ── deferred init ────────────────────────────────────────────────────────────

function Window:_DeferredInit(cfg)
	task.defer(function()
		if not self._alive then
			return
		end

		if Sable.BuildBuiltinTab then
			local ok, err = pcall(Sable.BuildBuiltinTab, self)
			if not ok then
				warn("[Sable] builtin tab error: " .. tostring(err))
			end
		end

		self:_UpdateResponsive()
		self:_RestoreLastTab()

		local cfgAuto = type(cfg.Config) == "table" and cfg.Config.AutoLoad or nil
		local allow = self.settings:Get("autoload") ~= false
		local target = nil
		if type(cfgAuto) == "string" and cfgAuto ~= "" then
			if allow then
				target = cfgAuto
			end
		elseif cfgAuto == false then
			target = nil
		elseif allow then
			target = self.settings:Get("lastProfile") or "main"
		end

		local okAuto, errAuto = pcall(function()
			if not self._alive then
				return
			end
			if target then
				if self.config:Exists(target) then
					self.config:Load(target)
				else
					self.config:SetActive(target)
				end
			end
			self._ready = true
			self.config.ready = true
			self:UpdateSaveState(self.config.dirty and "unsaved" or "saved")
		end)
		if not okAuto then
			self._ready = true
			self.config.ready = true
			self:ReportError("autoload", errAuto)
		end
	end)
end

-- ── teardown ─────────────────────────────────────────────────────────────────

function Window:Destroy()
	if not self._alive then
		return
	end

	if self.config and self.config.ready and self.config.dirty then
		pcall(function()
			self.config:Save(self.config.active, { silent = true })
		end)
	end
	if self.settings then
		pcall(function()
			self.settings:Save()
		end)
	end

	if self.capturing then
		self:EndCapture()
	end
	self.capturing = nil
	self._alive = false

	for _, conn in ipairs(self._conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	self._conns = {}

	for _, list in pairs(self.flagListeners) do
		for _, rec in ipairs(list) do
			rec.active = false
		end
	end
	self.flagListeners = {}

	for _, handle in ipairs(self.keyHandles) do
		handle._down = false
		handle.el = nil
	end
	self.keyHandles = {}
	self.binds = {}
	self.commands = {}

	-- Tear down tabs, sections and elements so tracked element connections (Theme.Changed, ...) are released.
	local tabs = {}
	for i, tab in ipairs(self.tabs) do
		tabs[i] = tab
	end
	for i = #tabs, 1, -1 do
		local tab = tabs[i]
		if tab then
			for j = #tab.sections, 1, -1 do
				local section = tab.sections[j]
				if section and section.Destroy then
					pcall(section.Destroy, section)
				end
			end
			tab.sections = {}
			tab.elements = {}
			if tab._nav and tab._nav.item then
				pcall(function()
					tab._nav.item:Destroy()
				end)
				tab._nav = nil
			end
			if tab.Scroll then
				pcall(function()
					tab.Scroll:Destroy()
				end)
				tab.Scroll = nil
			end
		end
	end
	-- Safety net for elements no longer owned by a section.
	local leftovers = {}
	for i, el in ipairs(self.elements) do
		leftovers[i] = el
	end
	for i = #leftovers, 1, -1 do
		local el = leftovers[i]
		if el and el.Destroy then
			pcall(el.Destroy, el)
		end
	end
	self.tabs = {}
	self.elements = {}
	self.activeTab = nil
	self.builtinTab = nil

	if self.config then
		pcall(function()
			self.config.Changed:DisconnectAll()
		end)
	end
	if self.notify then
		pcall(self.notify.Destroy, self.notify)
		self.notify = nil
	end
	if self.tooltip then
		pcall(self.tooltip.Destroy, self.tooltip)
		self.tooltip = nil
	end
	if self.palette then
		pcall(self.palette.Close, self.palette)
	end
	if self._dialog then
		pcall(self._dialog.Close, self._dialog)
	end
	self._dialog = nil
	self._contextMenu = nil
	self._ctxPress = nil
	self._clickHeld = false
	self._clickBlockUntil = nil
	self._popover = nil

	if self.blur then
		pcall(function()
			self.blur:Destroy()
		end)
		self.blur = nil
	end
	if self.gui then
		pcall(function()
			self.gui:Destroy()
		end)
	end

	Sable.Windows = Sable.Windows or {}
	for i = #Sable.Windows, 1, -1 do
		if Sable.Windows[i] == self then
			table.remove(Sable.Windows, i)
		end
	end
end

Sable.Window = Window
