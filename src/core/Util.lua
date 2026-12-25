-- Sable · core/Util.lua
-- Shared helpers: executor shims, signals, fuzzy matching, base64, keys, drag tracking.

local Util = {}

local cloneref = cloneref or clonereference or function(instance)
	return instance
end
Util.cloneref = cloneref

local services = {}
function Util.svc(name)
	local cached = services[name]
	if not cached then
		cached = cloneref(game:GetService(name))
		services[name] = cached
	end
	return cached
end

local Players = Util.svc("Players")
local UIS = Util.svc("UserInputService")
local HttpService = Util.svc("HttpService")

Util.unpack = table.unpack or unpack

-- ── Filesystem shim (optional on executor / Studio) ──────────────────────────

local fs = {
	ok = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function",
	folders = type(makefolder) == "function" and type(isfolder) == "function",
	listing = type(listfiles) == "function",
	removal = type(delfile) == "function",
	memory = {},
}
Util.fs = fs

function Util.fs.mkdir(path)
	if not fs.folders then
		return false
	end
	local acc = ""
	for part in string.gmatch(path, "[^/]+") do
		acc = acc == "" and part or (acc .. "/" .. part)
		if not isfolder(acc) then
			pcall(makefolder, acc)
		end
	end
	return isfolder(path)
end

function Util.fs.exists(path)
	return fs.ok and isfile(path) or fs.memory[path] ~= nil
end

function Util.fs.write(path, data)
	fs.memory[path] = data
	if fs.ok then
		local ok = pcall(writefile, path, data)
		return ok
	end
	return false
end

function Util.fs.read(path)
	if fs.ok and isfile(path) then
		local ok, data = pcall(readfile, path)
		if ok then
			return data
		end
	end
	return fs.memory[path]
end

function Util.fs.del(path)
	fs.memory[path] = nil
	if fs.removal and isfile(path) then
		pcall(delfile, path)
		return true
	end
	return false
end

function Util.fs.list(dir)
	local out = {}
	if fs.listing and fs.folders and isfolder(dir) then
		local ok, files = pcall(listfiles, dir)
		if ok and type(files) == "table" then
			for _, f in ipairs(files) do
				local name = string.match(f, "([^\\/]+)$")
				if name then
					table.insert(out, name)
				end
			end
			return out
		end
	end
	local prefix = dir .. "/"
	for path in pairs(fs.memory) do
		if string.sub(path, 1, #prefix) == prefix then
			local name = string.sub(path, #prefix + 1)
			if not string.find(name, "/", 1, true) then
				table.insert(out, name)
			end
		end
	end
	return out
end

-- ── Clipboard ────────────────────────────────────────────────────────────────

function Util.setClipboard(text)
	if type(setclipboard) == "function" then
		local ok = pcall(setclipboard, text)
		if ok then
			return true
		end
	end
	return false
end

function Util.getClipboard()
	if type(getclipboard) == "function" then
		local ok, text = pcall(getclipboard)
		if ok and type(text) == "string" then
			return text
		end
	end
	return nil
end

-- ── Misc helpers ─────────────────────────────────────────────────────────────

function Util.guid()
	local ok, id = pcall(function()
		return HttpService:GenerateGUID(false)
	end)
	return ok and id or tostring(math.random(100000, 999999))
end

function Util.clamp(n, lo, hi)
	return math.max(lo, math.min(hi, n))
end

function Util.round(n, step)
	if step <= 0 then
		return n
	end
	return math.floor(n / step + 0.5) * step
end

function Util.fmtNum(n)
	if n == math.floor(n) then
		return tostring(math.floor(n))
	end
	local s = string.format("%.3f", n)
	return (string.gsub(s, "0+$", "")):gsub("%.$", "")
end

function Util.colorHex(c)
	return string.format("#%02X%02X%02X", math.floor(c.R * 255 + 0.5), math.floor(c.G * 255 + 0.5), math.floor(c.B * 255 + 0.5))
end

function Util.lerpColor(a, b, t)
	return Color3.new(a.R + (b.R - a.R) * t, a.G + (b.G - a.G) * t, a.B + (b.B - a.B) * t)
end

function Util.deepCopy(t)
	if type(t) ~= "table" then
		return t
	end
	local out = {}
	for k, v in pairs(t) do
		out[k] = Util.deepCopy(v)
	end
	return out
end

function Util.deepEqual(a, b)
	if a == b then
		return true
	end
	if type(a) ~= "table" or type(b) ~= "table" then
		return false
	end
	for k, v in pairs(a) do
		if not Util.deepEqual(v, b[k]) then
			return false
		end
	end
	for k in pairs(b) do
		if a[k] == nil then
			return false
		end
	end
	return true
end

function Util.tween(inst, time, props, style)
	local TweenService = Util.svc("TweenService")
	local info = TweenInfo.new(time or 0.14, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	local t = TweenService:Create(inst, info, props)
	t:Play()
	return t
end

function Util.isMobile()
	return UIS.TouchEnabled and not UIS.KeyboardEnabled
end

function Util.sanitizeName(name)
	local clean = string.gsub(tostring(name or ""), "[^%w_%-]", "-")
	return string.sub(clean, 1, 28)
end

-- ── Signal ───────────────────────────────────────────────────────────────────

local Signal = {}
Signal.__index = Signal

function Signal.new()
	return setmetatable({ listeners = {} }, Signal)
end

function Signal:Connect(fn)
	local listener = { fn = fn, connected = true }
	table.insert(self.listeners, listener)
	return {
		Disconnect = function()
			listener.connected = false
		end,
	}
end

function Signal:Fire(...)
	for _, listener in ipairs(self.listeners) do
		if listener.connected then
			local ok, err = pcall(listener.fn, ...)
			if not ok then
				warn("[Sable] listener error: " .. tostring(err))
			end
		end
	end
end

function Signal:DisconnectAll()
	for _, listener in ipairs(self.listeners) do
		listener.connected = false
	end
end

Util.Signal = Signal

-- ── Debounce ─────────────────────────────────────────────────────────────────

function Util.debounce(fn, ms)
	local token = 0
	return function(...)
		token = token + 1
		local mine = token
		local args = { ... }
		task.delay((ms or 200) / 1000, function()
			if token == mine then
				fn(Util.unpack(args))
			end
		end)
	end
end

-- ── Base64 ───────────────────────────────────────────────────────────────────

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

function Util.base64Encode(data)
	local out = {}
	local i = 1
	local len = #data
	while i <= len do
		local a = string.byte(data, i)
		local b = string.byte(data, i + 1) or 0
		local c = string.byte(data, i + 2) or 0
		local x = a * 65536 + b * 256 + c
		local c1 = math.floor(x / 262144) % 64 + 1
		local c2 = math.floor(x / 4096) % 64 + 1
		local c3 = math.floor(x / 64) % 64 + 1
		local c4 = x % 64 + 1
		out[#out + 1] = string.sub(B64, c1, c1)
		out[#out + 1] = string.sub(B64, c2, c2)
		out[#out + 1] = (i + 1 <= len) and string.sub(B64, c3, c3) or "="
		out[#out + 1] = (i + 2 <= len) and string.sub(B64, c4, c4) or "="
		i = i + 3
	end
	return table.concat(out)
end

local B64_MAP = {}
for i = 1, 64 do
	B64_MAP[string.sub(B64, i, i)] = i - 1
end

function Util.base64Decode(data)
	data = string.gsub(tostring(data or ""), "[^%w%+/%=]", "")
	local out = {}
	local len = #data
	local i = 1
	while i <= len do
		local a = B64_MAP[string.sub(data, i, i)] or 0
		local b = B64_MAP[string.sub(data, i + 1, i + 1)] or 0
		local c = B64_MAP[string.sub(data, i + 2, i + 2)]
		local d = B64_MAP[string.sub(data, i + 3, i + 3)]
		local x = a * 262144 + b * 4096 + (c or 0) * 64 + (d or 0)
		-- Luau has no bit ops in Lua 5.1 parser mode we target for validation; use arithmetic
		local b1 = math.floor(x / 65536) % 256
		local b2 = math.floor(x / 256) % 256
		local b3 = x % 256
		out[#out + 1] = string.char(b1)
		if c then
			out[#out + 1] = string.char(b2)
		end
		if d then
			out[#out + 1] = string.char(b3)
		end
		i = i + 4
	end
	return table.concat(out)
end

-- ── Fuzzy matching ───────────────────────────────────────────────────────────

local function isBoundary(str, index)
	if index <= 1 then
		return true
	end
	local prev = string.sub(str, index - 1, index - 1)
	return string.find(" _-./:", prev, 1, true) ~= nil
end

-- Returns a score (higher is better) or nil when the query does not match.
function Util.fuzzy(query, target)
	query = string.lower(query or "")
	target = string.lower(target or "")
	if query == "" then
		return 1
	end
	if query == target then
		return 1000
	end

	local score = 0
	local direct = string.find(target, query, 1, true)
	if direct then
		score = 400 - (direct - 1) * 4
		if direct == 1 then
			score = score + 80
		end
	end

	local qi, ti, streak = 1, 1, 0
	local qlen, tlen = #query, #target
	while qi <= qlen and ti <= tlen do
		if string.sub(query, qi, qi) == string.sub(target, ti, ti) then
			streak = streak + 1
			score = score + 8 + streak * 3
			if isBoundary(target, ti) then
				score = score + 14
			end
			qi = qi + 1
		else
			streak = 0
		end
		ti = ti + 1
	end
	if qi <= qlen then
		return nil
	end
	return score - #target * 0.15
end

-- ── Input helpers ────────────────────────────────────────────────────────────

local MOUSE_NAMES = {
	[Enum.UserInputType.MouseButton1] = "MB1",
	[Enum.UserInputType.MouseButton2] = "MB2",
	[Enum.UserInputType.MouseButton3] = "MB3",
}

function Util.keyName(input)
	if input.KeyCode and input.KeyCode ~= Enum.KeyCode.Unknown then
		return input.KeyCode.Name
	end
	return MOUSE_NAMES[input.UserInputType]
end

local PRETTY_KEYS = {
	LeftControl = "Ctrl",
	RightControl = "RCtrl",
	LeftShift = "Shift",
	RightShift = "RShift",
	LeftAlt = "Alt",
	RightAlt = "RAlt",
	Backspace = "Bksp",
	Escape = "Esc",
	Return = "Enter",
	KeypadEnter = "Enter",
	MouseButton1 = "MB1",
	MouseButton2 = "MB2",
	MouseButton3 = "MB3",
	None = "—",
}

function Util.keyLabel(name)
	if name == nil or name == "" or name == "None" then
		return "—"
	end
	return PRETTY_KEYS[name] or name
end

-- Digit keys are named One..Nine in Enum.KeyCode, while combos are written "Ctrl+1".
local KEY_ALIASES = {
	["0"] = "Zero",
	["1"] = "One",
	["2"] = "Two",
	["3"] = "Three",
	["4"] = "Four",
	["5"] = "Five",
	["6"] = "Six",
	["7"] = "Seven",
	["8"] = "Eight",
	["9"] = "Nine",
}

-- Converts "MB1" / "F5" / "RightControl" / "1" to the matching input name on an InputObject.
function Util.inputMatches(input, key)
	if not key then
		return false
	end
	local name = Util.keyName(input)
	if name == nil then
		return false
	end
	return name == key or name == KEY_ALIASES[key]
end

-- Parses "Ctrl+Shift+S" into a combo table.
function Util.parseCombo(combo)
	local parsed = { ctrl = false, shift = false, alt = false }
	for part in string.gmatch(combo, "[^+]+") do
		local p = string.lower(part)
		if p == "ctrl" or p == "control" then
			parsed.ctrl = true
		elseif p == "shift" then
			parsed.shift = true
		elseif p == "alt" then
			parsed.alt = true
		else
			parsed.key = part
		end
	end
	return parsed
end

function Util.comboMatches(combo, input)
	local ctrlDown = UIS:IsKeyDown(Enum.KeyCode.LeftControl) or UIS:IsKeyDown(Enum.KeyCode.RightControl)
	local shiftDown = UIS:IsKeyDown(Enum.KeyCode.LeftShift) or UIS:IsKeyDown(Enum.KeyCode.RightShift)
	local altDown = UIS:IsKeyDown(Enum.KeyCode.LeftAlt) or UIS:IsKeyDown(Enum.KeyCode.RightAlt)
	if combo.ctrl ~= ctrlDown or combo.shift ~= shiftDown or combo.alt ~= altDown then
		return false
	end
	if not combo.key then
		return false
	end
	return Util.inputMatches(input, combo.key)
end

-- Tracks an active press (mouse or touch). Calls move(input) on movement and stop() on release.
function Util.trackDrag(startInput, move, stop)
	local startType = startInput.UserInputType
	local changedConn
	local endedConn
	local finished = false

	local function finish()
		if finished then
			return
		end
		finished = true
		if changedConn then
			changedConn:Disconnect()
			changedConn = nil
		end
		if endedConn then
			endedConn:Disconnect()
			endedConn = nil
		end
		if stop then
			stop()
		end
	end

	changedConn = UIS.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			move(input)
		end
	end)

	endedConn = UIS.InputEnded:Connect(function(input)
		local t = input.UserInputType
		if t == startType or (t == Enum.UserInputType.Touch and startType == Enum.UserInputType.Touch) or (t == Enum.UserInputType.MouseButton1 and startType == Enum.UserInputType.MouseButton1) then
			finish()
		end
	end)

	return finish
end

-- True when the local player is currently typing in any TextBox (chat, our inputs, ...).
function Util.isTyping()
	local focused = UIS:GetFocusedTextBox()
	return focused ~= nil
end

function Util.executorName()
	local ok, name = pcall(function()
		if type(identifyexecutor) == "function" then
			return identifyexecutor()
		end
		return nil
	end)
	if ok and type(name) == "string" and name ~= "" then
		return name
	end
	return "Executor"
end

function Util.isStudio()
	local ok, res = pcall(function()
		return Util.svc("RunService"):IsStudio()
	end)
	return ok and res or false
end

Util.Players = Players

Sable.Util = Util
