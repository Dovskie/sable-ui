-- Sable · systems/Settings.lua
-- Per-game UI state: theme, scale, window position/size, last tab, minimize state, autoload.

local Util = Sable.Util
local Json = Sable.Json

local Settings = {}
Settings.__index = Settings

local DEFAULTS = {
	__version = 1,
	accent = "Signal",
	skin = "Dark",
	density = "Comfortable",
	scale = 1,
	acrylic = false,
	toggleKey = "RightControl",
	autoload = true,
	lastProfile = nil,
	lastTab = nil,
	minimized = false,
	x = nil,
	y = nil,
	w = nil,
	h = nil,
}

local function isFiniteNumber(v)
	return type(v) == "number" and v == v and v ~= math.huge and v ~= -math.huge
end

function Settings.new(win, dir)
	local self = setmetatable({
		win = win,
		dir = dir,
		path = dir .. "/settings.json",
		data = Util.deepCopy(DEFAULTS),
		writeToken = 0,
	}, Settings)
	self.loaded = self:Load()
	return self
end

function Settings:Load()
	local raw = Util.fs.read(self.path)
	if type(raw) ~= "string" or raw == "" then
		return false
	end
	local decoded = Json.tryDecode(raw)
	if type(decoded) ~= "table" then
		return false
	end
	local data = self.data

	if type(decoded.accent) == "string" then
		data.accent = decoded.accent
	end
	if decoded.skin == "Dark" or decoded.skin == "Light" then
		data.skin = decoded.skin
	end
	if decoded.density == "Comfortable" or decoded.density == "Compact" then
		data.density = decoded.density
	end
	if isFiniteNumber(decoded.scale) then
		data.scale = Util.clamp(decoded.scale, 0.75, 1.25)
	end
	if type(decoded.acrylic) == "boolean" then
		data.acrylic = decoded.acrylic
	end
	if type(decoded.toggleKey) == "string" and decoded.toggleKey ~= "" then
		data.toggleKey = decoded.toggleKey
	end
	if type(decoded.autoload) == "boolean" then
		data.autoload = decoded.autoload
	end
	if type(decoded.lastProfile) == "string" then
		data.lastProfile = decoded.lastProfile
	end
	if type(decoded.lastTab) == "string" then
		data.lastTab = decoded.lastTab
	end
	if type(decoded.minimized) == "boolean" then
		data.minimized = decoded.minimized
	end
	for _, key in ipairs({ "x", "y", "w", "h" }) do
		if isFiniteNumber(decoded[key]) then
			data[key] = decoded[key]
		end
	end
	return true
end

function Settings:Save()
	local ok, encoded = pcall(Json.encode, self.data)
	if not ok then
		return false
	end
	Util.fs.mkdir(self.dir)
	Util.fs.write(self.path, encoded)
	return true
end

function Settings:MarkDirty()
	self.writeToken = self.writeToken + 1
	local token = self.writeToken
	task.delay(0.35, function()
		if token == self.writeToken then
			self:Save()
		end
	end)
end

function Settings:Set(key, value, immediate)
	self.data[key] = value
	if immediate then
		self:Save()
	else
		self:MarkDirty()
	end
end

function Settings:Get(key)
	return self.data[key]
end

Settings.DEFAULTS = DEFAULTS

Sable.Settings = Settings
