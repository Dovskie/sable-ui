-- Sable · systems/Config.lua
-- Multi-profile config store with per-game namespace (F-09), autosave (F-05),
-- versioned schema + migration, and `sable://` share codes (F-03).
-- Falls back to in-memory storage when the executor has no filesystem.

local Util = Sable.Util
local Json = Sable.Json

local Config = {}
Config.__index = Config
Config.VERSION = 2

local SKIP_TYPES = { Button = true, Paragraph = true, Divider = true, Tag = true }
local SHARE_PREFIX = "sable://"

local function placeId()
	local ok, id = pcall(function()
		return game.PlaceId
	end)
	return ok and tostring(id) or "0"
end

local function gameName()
	local ok, name = pcall(function()
		return game.Name
	end)
	if ok and type(name) == "string" and name ~= "" then
		local clean = Util.sanitizeName(name)
		if clean ~= "" and clean ~= "-" then
			return clean
		end
	end
	return "game"
end

-- Per-game folder: <Folder>/<GameName>_<PlaceId>
function Config.dirFor(folder)
	local clean = Util.sanitizeName(folder or "Sable")
	if clean == "" then
		clean = "Sable"
	end
	return clean .. "/" .. gameName() .. "_" .. placeId()
end

local function sanitizeProfile(name)
	local clean = Util.sanitizeName(name)
	if clean == "" then
		clean = "default"
	end
	return clean
end

function Config.new(win, dir)
	local self = setmetatable({
		win = win,
		dir = dir,
		profilesDir = dir .. "/configs",
		active = "main",
		dirty = false,
		ready = false,
		autosave = true,
		autosaveToken = 0,
		Changed = Util.Signal.new(),
	}, Config)
	Util.fs.mkdir(self.profilesDir)
	return self
end

function Config:_path(name)
	return self.profilesDir .. "/" .. sanitizeProfile(name) .. ".json"
end

function Config:_isSavable(el)
	local flag = el.flag
	if not flag or flag == "" then
		return false
	end
	if string.sub(flag, 1, 2) == "__" then
		return false
	end
	if el.cfg.Save == false or el.cfg.Ignore == true then
		return false
	end
	if SKIP_TYPES[el.type] then
		return false
	end
	return type(el.Serialize) == "function"
end

-- ── snapshot & apply ─────────────────────────────────────────────────────────

function Config:Snapshot()
	local flags = {}
	local count = 0
	for _, el in ipairs(self.win.elements) do
		if el.alive and self:_isSavable(el) then
			local ok, data = pcall(el.Serialize, el)
			if ok and type(data) == "table" then
				flags[el.flag] = data
				count = count + 1
			end
		end
	end
	return flags, count
end

function Config:CountMatches(flags)
	local n = 0
	for _, el in ipairs(self.win.elements) do
		if el.alive and self:_isSavable(el) then
			local data = flags[el.flag]
			if type(data) == "table" and (data.__type == nil or data.__type == el.type) then
				n = n + 1
			end
		end
	end
	return n
end

-- ── diff / preview helpers (F-23) ────────────────────────────────────────────

local function shortTitle(text, maxLen)
	local s = tostring(text or "")
	maxLen = maxLen or 30
	if #s > maxLen then
		s = string.sub(s, 1, maxLen - 1) .. "…"
	end
	return s
end

local function elementTitle(el)
	local title = el.TitleLabel and el.TitleLabel.Text
	if type(title) == "string" and title ~= "" then
		return title
	end
	if el.cfg and type(el.cfg.Title) == "string" and el.cfg.Title ~= "" then
		return el.cfg.Title
	end
	return tostring(el.flag or el.type or "Element")
end

local function describeData(el, data)
	if type(data) ~= "table" then
		return tostring(data)
	end
	local typ = el.type or data.__type
	if typ == "Toggle" then
		return data.value == true and "ON" or "OFF"
	elseif typ == "Slider" then
		local suffix = (el.cfg and el.cfg.Suffix) or ""
		return Util.fmtNum(tonumber(data.value) or 0) .. tostring(suffix)
	elseif typ == "Dropdown" then
		local v = data.value
		if type(v) == "table" then
			if #v == 0 then
				return "(none)"
			end
			local parts = {}
			for i = 1, math.min(#v, 6) do
				parts[i] = tostring(v[i])
			end
			local text = table.concat(parts, ", ")
			if #v > 6 then
				text = text .. "…"
			end
			return text
		end
		return v == nil and "(none)" or tostring(v)
	elseif typ == "Keybind" then
		local key = data.key or data.value or "None"
		local mode = data.mode
		local label = Util.keyLabel(key)
		if mode and mode ~= "" then
			return label .. " · " .. tostring(mode)
		end
		return label
	elseif typ == "Colorpicker" then
		local text = tostring(data.color or data.value or "#FF8A3D")
		local t = tonumber(data.transparency)
		if t and t > 0 then
			text = text .. string.format(" · %d%%", math.floor(t * 100 + 0.5))
		end
		return text
	end
	if data.value ~= nil then
		return tostring(data.value)
	end
	if data.key ~= nil then
		return tostring(data.key)
	end
	return "—"
end

local function flagCount(flags)
	local n = 0
	if type(flags) == "table" then
		for _ in pairs(flags) do
			n = n + 1
		end
	end
	return n
end

-- Projects a serialized payload onto what Deserialize would actually produce,
-- so legacy or partially-specified payloads compare by effect, not by shape.
local function canonicalData(el, data, current)
	if type(data) ~= "table" then
		return nil
	end
	local typ = el.type
	if typ == "Toggle" then
		local key = nil
		if el._handle then
			if data.key ~= nil then
				key = tostring(data.key)
			elseif current and current.key ~= nil then
				key = tostring(current.key)
			end
		end
		return { value = data.value == true, key = key }
	elseif typ == "Slider" then
		local n = tonumber(data.value)
		if n == nil and current then
			n = tonumber(current.value)
		end
		local projected = { value = n }
		-- Slider Set clamps and rounds; mirror that so a typed 28.0001 or out-of-range payload matches.
		if el.step and n ~= nil then
			local min = tonumber(el.min) or 0
			local max = tonumber(el.max) or 100
			local v = Util.round(Util.clamp(n, min, max), el.step)
			projected.value = math.floor(Util.clamp(v, min, max) * 1e6 + 0.5) / 1e6
		end
		return projected
	elseif typ == "Input" then
		return { value = tostring(data.value == nil and "" or data.value) }
	elseif typ == "Dropdown" then
		local multi = current ~= nil and type(current.value) == "table"
		local v = data.value
		if multi then
			local list = {}
			if type(v) == "table" then
				for k, item in pairs(v) do
					if type(k) == "number" then
						if item ~= nil and item ~= false then
							list[#list + 1] = tostring(item)
						end
					elseif item then
						list[#list + 1] = tostring(k)
					end
				end
			end
			table.sort(list)
			return { multi = true, list = table.concat(list, "|") }
		end
		if v == nil then
			if current then
				return { value = tostring(current.value) }
			end
			return nil
		end
		return { value = tostring(v) }
	elseif typ == "Keybind" then
		local mode
		if data.mode ~= nil and data.mode ~= false then
			mode = tostring(data.mode)
		else
			mode = tostring((current and current.mode) or "Toggle")
		end
		return { key = tostring(data.key or data.value or "None"), mode = mode }
	elseif typ == "Colorpicker" then
		local c = data.color or data.value
		if c == nil and current then
			c = current.color or current.value
		end
		local s = tostring(c or "")
		if string.sub(s, 1, 1) == "#" then
			s = string.upper(s)
		end
		return { color = s, transparency = tonumber(data.transparency) or 0 }
	end
	local normalized = {}
	for k, v in pairs(data) do
		normalized[k] = v
	end
	if normalized.__type == nil then
		normalized.__type = typ
	end
	return normalized
end

-- Compares a flags map against the window's current values. Returns
-- { changed, matched, unmapped, items = { { flag, label, tab, section, from, to }, ... } }.
function Config:DiffFlags(flags)
	local result = { changed = 0, matched = 0, unmapped = 0, items = {} }
	if type(flags) ~= "table" then
		return result
	end
	local current = self:Snapshot()
	for _, el in ipairs(self.win.elements) do
		if el.alive and self:_isSavable(el) then
			local data = flags[el.flag]
			if data ~= nil then
				if type(data) ~= "table" then
					data = { __type = el.type, value = data }
				end
				if data.__type == nil or data.__type == el.type then
					result.matched = result.matched + 1
					local before = current[el.flag]
					local canonBefore = canonicalData(el, before, before)
					local canonAfter = canonicalData(el, data, before)
					local same = canonBefore ~= nil and canonAfter ~= nil and Util.deepEqual(canonBefore, canonAfter)
					if not same then
						result.changed = result.changed + 1
						result.items[#result.items + 1] = {
							flag = el.flag,
							label = shortTitle(elementTitle(el)),
							tab = el.section and el.section.tab and el.section.tab.title or nil,
							section = el.section and el.section.title or nil,
							from = describeData(el, before),
							to = describeData(el, data),
						}
					end
				else
					result.unmapped = result.unmapped + 1
				end
			end
		end
	end
	return result
end

-- Diff of a saved profile against the window's current values (before Load/Switch).
function Config:DiffProfile(name)
	local target = sanitizeProfile(name or self.active or "default")
	local data, err = self:_read(target)
	if not data then
		return nil, err
	end
	local diff = self:DiffFlags(data.flags)
	diff.total = flagCount(data.flags)
	diff.name = (data.__meta and type(data.__meta.name) == "string" and data.__meta.name) or target
	return diff
end

-- Formats diff items as short dialog lines: "• Label: old → new".
function Config.FormatChanges(items, limit)
	if type(items) ~= "table" or #items == 0 then
		return ""
	end
	limit = tonumber(limit) or 6
	local lines = {}
	local shown = math.min(limit, #items)
	for i = 1, shown do
		local it = items[i]
		lines[#lines + 1] = string.format("• %s: %s → %s", tostring(it.label), tostring(it.from), tostring(it.to))
	end
	if #items > shown then
		lines[#lines + 1] = string.format("… and %d more", #items - shown)
	end
	return table.concat(lines, "\n")
end

-- Applies a flags map to matching elements. Wrong-typed values are skipped, never executed.
function Config:ApplyFlags(flags)
	local win = self.win
	local applied, skipped = 0, 0
	local previous = win._loadingConfig
	win._loadingConfig = true
	for _, el in ipairs(win.elements) do
		if el.alive and self:_isSavable(el) then
			local data = flags[el.flag]
			if data ~= nil then
				if type(data) ~= "table" then
					data = { __type = el.type, value = data }
				end
				if data.__type == nil or data.__type == el.type then
					local ok, err = pcall(el.Deserialize, el, data)
					if ok then
						applied = applied + 1
					else
						skipped = skipped + 1
						Sable.ErrorLog:Push("config:" .. tostring(el.flag), err)
					end
				else
					skipped = skipped + 1
				end
			end
		end
	end
	win._loadingConfig = previous
	win:RefreshDeps()
	return applied, skipped
end

-- ── profiles ─────────────────────────────────────────────────────────────────

function Config:List()
	local seen, out = {}, {}
	for _, file in ipairs(Util.fs.list(self.profilesDir)) do
		local base = string.match(file, "^(.+)%.json$")
		if base and not seen[base] then
			seen[base] = true
			out[#out + 1] = base
		end
	end
	table.sort(out, function(a, b)
		return string.lower(a) < string.lower(b)
	end)
	return out
end

function Config:Exists(name)
	return Util.fs.exists(self:_path(name)) or Util.fs.memory[self:_path(name)] ~= nil
end

function Config:_read(name)
	local raw = Util.fs.read(self:_path(name))
	if type(raw) ~= "string" or raw == "" then
		return nil, "config not found"
	end
	local decoded = Json.tryDecode(raw)
	if type(decoded) ~= "table" then
		return nil, "invalid config file"
	end
	return Config.migrate(decoded)
end

-- Normalizes old payloads (v1 stored flags at the top level without a `flags` table).
function Config.migrate(data)
	if type(data) ~= "table" then
		return nil
	end
	local flags = {}
	if type(data.flags) == "table" then
		for k, v in pairs(data.flags) do
			flags[k] = v
		end
	else
		for k, v in pairs(data) do
			if type(k) == "string" and string.sub(k, 1, 2) ~= "__" and type(v) == "table" then
				flags[k] = v
			end
		end
	end
	local version = tonumber(data.__version) or 1
	return {
		__version = math.max(version, Config.VERSION),
		__meta = type(data.__meta) == "table" and data.__meta or {},
		flags = flags,
	}
end

function Config:Save(name, opts)
	opts = opts or {}
	local win = self.win
	if not win or not win._alive then
		return false, "window closed"
	end
	local target = sanitizeProfile(name or self.active or "default")
	local flags, count = self:Snapshot()
	local payload = {
		__version = Config.VERSION,
		__meta = {
			name = target,
			savedAt = os.time and os.time() or 0,
			elements = count,
			place = placeId(),
		},
		flags = flags,
	}
	local okEnc, encoded = pcall(Json.encode, payload)
	if not okEnc then
		return false, "could not encode config"
	end
	Util.fs.mkdir(self.profilesDir)
	local wrote = Util.fs.write(self:_path(target), encoded)
	if not wrote and Util.fs.ok then
		return false, "could not write config file"
	end
	self.active = target
	self.dirty = false
	self.autosaveToken = self.autosaveToken + 1
	if win.SaveSettingsKey then
		win:SaveSettingsKey("lastProfile", target)
	end
	win:UpdateSaveState("saved")
	self.Changed:Fire("save", target)
	return true, count
end

function Config:Load(name, opts)
	opts = opts or {}
	local target = sanitizeProfile(name or self.active or "default")
	local data, err = self:_read(target)
	if not data then
		return false, err
	end
	local applied, skipped = self:ApplyFlags(data.flags)
	self.active = target
	self.dirty = false
	self.autosaveToken = self.autosaveToken + 1
	if self.win.SaveSettingsKey then
		self.win:SaveSettingsKey("lastProfile", target)
	end
	self.win:UpdateSaveState("saved")
	self.Changed:Fire("load", target, applied)
	return true, applied, skipped
end

function Config:Reload()
	if not self:Exists(self.active) then
		return false, "config not found"
	end
	return self:Load(self.active)
end

function Config:Delete(name)
	local target = sanitizeProfile(name or self.active)
	if not self:Exists(target) then
		return false, "config not found"
	end
	Util.fs.del(self:_path(target))
	if self.active == target then
		local list = self:List()
		self.active = list[1] or "default"
		self.dirty = false
		if self.win.SaveSettingsKey then
			self.win:SaveSettingsKey("lastProfile", self.active)
		end
		self.win:UpdateSaveState("saved")
	end
	self.Changed:Fire("delete", target)
	return true
end

function Config:Rename(oldName, newName)
	local source = sanitizeProfile(oldName or self.active)
	local target = sanitizeProfile(newName)
	if source == target then
		return false, "name unchanged"
	end
	if self:Exists(target) then
		return false, "profile already exists"
	end
	local data, err = self:_read(source)
	if not data then
		return false, err
	end
	data.__meta.name = target
	data.__meta.savedAt = os.time and os.time() or 0
	local okEnc, encoded = pcall(Json.encode, data)
	if not okEnc then
		return false, "could not encode config"
	end
	Util.fs.mkdir(self.profilesDir)
	Util.fs.write(self:_path(target), encoded)
	Util.fs.del(self:_path(source))
	if self.active == source then
		self.active = target
		if self.win.SaveSettingsKey then
			self.win:SaveSettingsKey("lastProfile", target)
		end
	end
	self.Changed:Fire("rename", target)
	return true, target
end

function Config:Duplicate(oldName, newName)
	local source = sanitizeProfile(oldName or self.active)
	local target = sanitizeProfile(newName)
	if source == target then
		return false, "name unchanged"
	end
	if self:Exists(target) then
		return false, "profile already exists"
	end
	local data, err = self:_read(source)
	if not data then
		return false, err
	end
	data.__meta.name = target
	data.__meta.savedAt = os.time and os.time() or 0
	local okEnc, encoded = pcall(Json.encode, data)
	if not okEnc then
		return false, "could not encode config"
	end
	Util.fs.mkdir(self.profilesDir)
	Util.fs.write(self:_path(target), encoded)
	self.Changed:Fire("duplicate", target)
	return true, target
end

-- Switches the active profile: saves pending changes, loads an existing profile,
-- or creates it from the current values.
function Config:SwitchTo(name)
	local target = sanitizeProfile(name)
	if target == self.active and self:Exists(target) then
		return true, 0
	end
	if self.dirty and self:Exists(self.active) then
		self:Save(self.active, { silent = true })
	end
	if self:Exists(target) then
		return self:Load(target)
	end
	local ok, count = self:Save(target, { silent = true })
	return ok, count, "created"
end

function Config:Flush()
	if self.dirty then
		return self:Save(self.active, { silent = true })
	end
	return true
end

function Config:SetActive(name)
	self.active = sanitizeProfile(name)
end

-- ── autosave (F-05) ──────────────────────────────────────────────────────────

function Config:_scheduleAutosave()
	self.autosaveToken = self.autosaveToken + 1
	local token = self.autosaveToken
	task.delay(0.4, function()
		if token == self.autosaveToken and self.autosave and self.dirty and self.ready and not self.win._loadingConfig and self.win._alive then
			self:Save(self.active, { silent = true })
		end
	end)
end

function Config:MarkDirty()
	if not self.ready or not self.win._alive or self.win._loadingConfig then
		return
	end
	self.dirty = true
	self.win:UpdateSaveState("unsaved")
	if self.autosave then
		self:_scheduleAutosave()
	end
end

function Config:SetAutosave(enabled)
	self.autosave = enabled == true
	if self.autosave and self.dirty and self.ready then
		self:_scheduleAutosave()
	end
end

-- ── share codes (F-03) ───────────────────────────────────────────────────────

function Config:Export(name)
	local target = sanitizeProfile(name or self.active or "default")
	local data = self:_read(target)
	local flags, label
	if data then
		flags = data.flags
		label = (data.__meta and data.__meta.name) or target
	else
		flags = self:Snapshot()
		label = target
	end
	local payload = { v = Config.VERSION, n = label, f = flags }
	local okEnc, encoded = pcall(Json.encode, payload)
	if not okEnc then
		return nil, "could not encode config"
	end
	return SHARE_PREFIX .. Util.base64Encode(encoded)
end

function Config.Decode(code)
	if type(code) ~= "string" then
		return nil, "share code must be text"
	end
	local trimmed = string.match(code, "^%s*(.-)%s*$") or ""
	if string.sub(string.lower(trimmed), 1, #SHARE_PREFIX) ~= SHARE_PREFIX then
		return nil, "share code must start with sable://"
	end
	local b64 = string.sub(trimmed, #SHARE_PREFIX + 1)
	if b64 == "" then
		return nil, "share code is empty"
	end
	local decoded = Json.tryDecode(Util.base64Decode(b64))
	if type(decoded) ~= "table" or type(decoded.f) ~= "table" then
		return nil, "share code is corrupted"
	end
	return {
		v = tonumber(decoded.v) or Config.VERSION,
		name = type(decoded.n) == "string" and sanitizeProfile(decoded.n) or "shared",
		flags = decoded.f,
	}
end

function Config:Preview(code)
	local payload, err = Config.Decode(code)
	if not payload then
		return nil, err
	end
	local total = flagCount(payload.flags)
	local diff = self:DiffFlags(payload.flags)
	return {
		name = payload.name,
		count = diff.matched,
		total = total,
		changed = diff.changed,
		changes = diff.items,
		payload = payload,
	}
end

function Config:Apply(code, opts)
	opts = opts or {}
	local payload, err
	if type(code) == "string" then
		payload, err = Config.Decode(code)
		if not payload then
			return false, err
		end
	elseif type(code) == "table" and type(code.flags) == "table" then
		payload = code
	else
		return false, "invalid share code"
	end
	local applied, skipped = self:ApplyFlags(payload.flags)
	if opts.Save then
		self.active = sanitizeProfile(opts.Name or payload.name or self.active)
		self.dirty = true
		self:Save(self.active, { silent = true })
	else
		self.dirty = true
		self.win:UpdateSaveState("unsaved")
		if self.autosave and self.ready then
			self:_scheduleAutosave()
		end
		self.Changed:Fire("apply", self.active)
	end
	return true, applied, skipped, payload.name
end

Sable.Config = Config
