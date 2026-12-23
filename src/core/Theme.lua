-- Sable · core/Theme.lua
-- Design tokens, accents, skins, density and the token binding registry.

local Util = Sable.Util
local Theme = {}

local Color = Color3.fromHex

Theme.accents = {
	{ name = "Signal", main = Color("#FF8A3D"), hi = Color("#FFB86B") },
	{ name = "Mint", main = Color("#34D399"), hi = Color("#6EE7B7") },
	{ name = "Iris", main = Color("#7C6CFF"), hi = Color("#A99BFF") },
	{ name = "Rose", main = Color("#FF5C8A"), hi = Color("#FF8FB0") },
	{ name = "Ice", main = Color("#38BDF8"), hi = Color("#7DD3FC") },
	{ name = "Mono", main = Color("#D9DEE6"), hi = Color("#FFFFFF") },
}

Theme.skins = { "Dark", "Light" }
Theme.densities = { "Comfortable", "Compact" }

local SKINS = {
	Dark = {
		canvas = Color("#07080A"),
		surface = Color("#101114"),
		surface2 = Color("#15171B"),
		raised = Color("#1B1E23"),
		inset = Color("#0B0C0F"),
		line = Color("#FFFFFF"),
		lineT = 0.925,
		lineSoft = Color("#FFFFFF"),
		lineSoftT = 0.957,
		text = Color("#E9EBEE"),
		text2 = Color("#9BA1AB"),
		text3 = Color("#6A7079"),
		muted = Color("#565C66"),
		good = Color("#4ADE9B"),
		bad = Color("#FF5C5C"),
		warn = Color("#F5B955"),
		scrim = Color("#050608"),
		scrimT = 0.45,
		onAccent = Color("#1A0E04"),
		knob = Color("#FFFFFF"),
		trackOff = Color("#22262D"),
		thumbOff = Color("#7C838E"),
		scroll = Color("#2A2E36"),
		white = Color("#FFFFFF"),
	},
	Light = {
		canvas = Color("#E9EBEF"),
		surface = Color("#F7F8FA"),
		surface2 = Color("#FFFFFF"),
		raised = Color("#ECEFF3"),
		inset = Color("#FFFFFF"),
		line = Color("#0B0D12"),
		lineT = 0.86,
		lineSoft = Color("#0B0D12"),
		lineSoftT = 0.93,
		text = Color("#14161A"),
		text2 = Color("#4B5563"),
		text3 = Color("#737B87"),
		muted = Color("#8A9099"),
		good = Color("#0E9F6E"),
		bad = Color("#E02424"),
		warn = Color("#C27803"),
		scrim = Color("#0B0D12"),
		scrimT = 0.32,
		onAccent = Color("#1A0E04"),
		knob = Color("#FFFFFF"),
		trackOff = Color("#D5DAE1"),
		thumbOff = Color("#98A1AD"),
		scroll = Color("#C3C9D2"),
		white = Color("#FFFFFF"),
	},
}

Theme.accentIndex = 1
Theme.skin = "Dark"
Theme.density = "Comfortable"
Theme.rowH = 46
Theme.compactRowH = 38
Theme.tokens = {}
Theme.registry = setmetatable({}, { __mode = "k" })
Theme.Changed = Util.Signal.new()

local function accentByName(name)
	for i, a in ipairs(Theme.accents) do
		if a.name == name then
			return a, i
		end
	end
	return nil, nil
end

local function rebuild()
	local accent = Theme.accents[Theme.accentIndex]
	local base = SKINS[Theme.skin] or SKINS.Dark
	local t = {}
	for k, v in pairs(base) do
		t[k] = v
	end
	t.accent = accent.main
	t.accentHi = accent.hi
	t.accentName = accent.name
	t.accentSoft = Util.lerpColor(base.raised, accent.main, 0.22)
	t.accentHaloT = 0.72
	t.accentBgT = Theme.skin == "Light" and 0.86 or 0.88
	t.accentStrokeT = Theme.skin == "Light" and 0.7 or 0.8
	t.badSoft = Util.lerpColor(base.bad, Color("#FFFFFF"), 0.3)
	t.badBg = base.bad
	t.badBgT = Theme.skin == "Light" and 0.88 or 0.9
	t.badStrokeT = 0.78
	t.hoverT = Theme.skin == "Light" and 0.94 or 0.95
	Theme.tokens = t
	Theme.rowH = Theme.density == "Compact" and Theme.compactRowH or 46
end

rebuild()

function Theme.Token(name)
	return Theme.tokens[name]
end

-- Binds properties of an instance to tokens. map = { BackgroundColor3 = "surface2", TextTransparency = "lineT" }
function Theme:Bind(inst, map)
	if not inst or type(map) ~= "table" then
		return
	end
	self.registry[inst] = map
	for prop, token in pairs(map) do
		local value = self.tokens[token]
		if value ~= nil then
			inst[prop] = value
		end
	end
	return inst
end

function Theme:Unbind(inst)
	self.registry[inst] = nil
end

function Theme:Apply(inst)
	local map = self.registry[inst]
	if not map then
		return
	end
	for prop, token in pairs(map) do
		local value = self.tokens[token]
		if value ~= nil then
			local ok = pcall(function()
				inst[prop] = value
			end)
			if not ok then
				self.registry[inst] = nil
				return
			end
		end
	end
end

function Theme:Refresh()
	for inst in pairs(self.registry) do
		local ok, alive = pcall(function()
			return inst.Parent ~= nil
		end)
		if not ok or not alive then
			self.registry[inst] = nil
		else
			self:Apply(inst)
		end
	end
end

function Theme:SetAccent(name)
	local accent, index = accentByName(name)
	if not accent then
		return false
	end
	self.accentIndex = index
	rebuild()
	self:Refresh()
	self.Changed:Fire()
	return true
end

function Theme:SetSkin(name)
	local resolved = name
	if name == "dark" then
		resolved = "Dark"
	elseif name == "light" then
		resolved = "Light"
	end
	if resolved ~= "Dark" and resolved ~= "Light" then
		return false
	end
	self.skin = resolved
	rebuild()
	self:Refresh()
	self.Changed:Fire()
	return true
end

function Theme:SetDensity(name)
	if name == "compact" then
		name = "Compact"
	elseif name == "comfortable" then
		name = "Comfortable"
	end
	if name ~= "Comfortable" and name ~= "Compact" then
		return false
	end
	self.density = name
	rebuild()
	self.Changed:Fire()
	return true
end

function Theme:AccentNames()
	local names = {}
	for _, a in ipairs(self.accents) do
		table.insert(names, a.name)
	end
	return names
end

Sable.Theme = Theme
