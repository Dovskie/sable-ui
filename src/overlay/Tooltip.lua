-- Sable · overlay/Tooltip.lua
-- Hover tooltip in a dedicated top layer, clamped to the viewport.

local Util = Sable.Util
local Theme = Sable.Theme
local Creator = Sable.Creator

local Tooltip = {}
Tooltip.__index = Tooltip

local MAX_W = 230
local DELAY = 0.22

function Tooltip.new(win)
	local self = setmetatable({
		win = win,
		token = 0,
		current = nil,
		conns = {},
	}, Tooltip)
	return self
end

function Tooltip.Hide(self)
	self.token = self.token + 1
	if self.current then
		local label = self.current
		self.current = nil
		pcall(function()
			label:Destroy()
		end)
	end
end

function Tooltip:Cancel()
	self:Hide()
end

function Tooltip:_show(target, text)
	local win = self.win
	if type(text) == "function" then
		local ok, res = pcall(text)
		text = ok and res or nil
	end
	if text == nil or text == "" then
		return
	end
	text = tostring(text)

	local layer = win.layers and win.layers.tooltip
	if not layer then
		return
	end
	local okTarget, pos, size = pcall(function()
		return target.AbsolutePosition, target.AbsoluteSize
	end)
	if not okTarget then
		return
	end

	self:Hide()

	local s = win.scale or 1
	local TextService = Util.svc("TextService")
	local boundsOk, bounds = pcall(function()
		return TextService:GetTextSize(text, 11, Enum.Font.Gotham, MAX_W)
	end)
	local textW = boundsOk and math.min(MAX_W, math.ceil(bounds.X) + 4) or 100
	local textH = boundsOk and math.ceil(bounds.Y) or 16
	local padX, padY = 9, 6
	local w, h = textW + padX * 2, textH + padY * 2

	local label = Creator.New("TextLabel", {
		Name = "Tooltip",
		BackgroundColor3 = Theme.Token("raised"),
		BorderSizePixel = 0,
		Size = UDim2.fromOffset(w, h),
		Font = Enum.Font.Gotham,
		TextSize = 11,
		Text = text,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		TextColor3 = Theme.Token("text"),
		ZIndex = 2,
		Parent = layer,
	})
	Creator.corner(label, 6)
	Creator.New("UIStroke", {
		Thickness = 1,
		Color = Theme.Token("line"),
		Transparency = Theme.Token("lineT"),
		Parent = label,
	})
	Creator.New("UIScale", {
		Scale = s,
		Parent = label,
	})

	local camera = workspace.CurrentCamera
	local viewport = camera and camera.ViewportSize or Vector2.new(1280, 720)
	local rw, rh = w * s, h * s
	local x = pos.X + size.X / 2 - rw / 2
	local y = pos.Y - rh - 8
	if y < 6 then
		y = pos.Y + size.Y + 8
	end
	x = Util.clamp(x, 6, math.max(6, viewport.X - rw - 6))
	y = Util.clamp(y, 6, math.max(6, viewport.Y - rh - 6))
	label.Position = UDim2.fromOffset(x, y)

	self.current = label
end

function Tooltip:Request(target, text)
	self:Hide()
	local token = self.token
	task.delay(DELAY, function()
		if self.token ~= token then
			return
		end
		local ok, parent = pcall(function()
			return target.Parent
		end)
		if not (ok and parent) then
			return
		end
		-- GuiObjects only have Enabled on some classes (buttons); frames raise on access.
		local propOk, enabled = pcall(function()
			return target.Enabled
		end)
		if propOk and enabled == false then
			return
		end
		self:_show(target, text)
	end)
end

-- Attaches a hover tooltip. `text` can be a string or a function returning one.
function Tooltip:Attach(target, text)
	if not target then
		return
	end
	local enter = target.MouseEnter:Connect(function()
		self:Request(target, text)
	end)
	local leave = target.MouseLeave:Connect(function()
		self:Cancel()
	end)
	table.insert(self.conns, enter)
	table.insert(self.conns, leave)
	return function()
		pcall(function()
			enter:Disconnect()
			leave:Disconnect()
		end)
	end
end

function Tooltip:Destroy()
	self:Hide()
	for _, conn in ipairs(self.conns) do
		pcall(function()
			conn:Disconnect()
		end)
	end
	self.conns = {}
end

Sable.Tooltip = Tooltip
