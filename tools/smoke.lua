-- Pure-Lua smoke tests for Sable (Util, Json, Config). Runs under fengari with Roblox stubs.

local passed, failed = 0, 0
local function check(name, cond, detail)
	if cond then
		passed = passed + 1
	else
		failed = failed + 1
		print("FAIL " .. name .. (detail ~= nil and (" :: " .. tostring(detail)) or ""))
	end
end

local function deepeq(a, b)
	if type(a) ~= type(b) then
		return false
	end
	if type(a) ~= "table" then
		return a == b
	end
	for k, v in pairs(a) do
		if not deepeq(v, b[k]) then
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

-- ── Roblox API stubs ─────────────────────────────────────────────────────────
local keyDown = {}
local uis = {
	IsKeyDown = function(_, kc)
		return keyDown[kc.Name] == true
	end,
	TouchEnabled = false,
	KeyboardEnabled = true,
}

game = {
	PlaceId = 123456,
	Name = "Blox Fruits",
	GetService = function(_, name)
		if name == "UserInputService" then
			return uis
		end
		if name == "HttpService" then
			return {
				JSONEncode = function(_, t)
					return "{}"
				end,
				JSONDecode = function(_, s)
					return {}
				end,
				GenerateGUID = function()
					return "{stub}"
				end,
			}
		end
		return {}
	end,
}

local function enumFamily()
	return setmetatable({}, {
		__index = function(t, k)
			local v = setmetatable({ Name = k, Value = 0 }, {
				__tostring = function()
					return k
				end,
			})
			rawset(t, k, v)
			return v
		end,
	})
end
Enum = setmetatable({}, {
	__index = function(t, k)
		local f = enumFamily()
		rawset(t, k, f)
		return f
	end,
})
typeof = function(v)
	return type(v)
end
task = {
	delay = function() end,
	spawn = function() end,
	defer = function() end,
}
warn = function() end
cloneref = nil

-- ── module loader ────────────────────────────────────────────────────────────
local function loadWith(src, sable)
	local chunk, err = load("local Sable = ...\n" .. src .. "\nreturn Sable", "=module", "t", _G)
	assert(chunk, err)
	return chunk(sable)
end

local function loadSable(src)
	return loadWith(src, {})
end

local Util = loadSable(__SRC_UTIL).Util
local Json = loadSable(__SRC_JSON).Json
local SableCfg = { Util = Util, Json = Json, ErrorLog = { Push = function() end } }
local Config = loadWith(__SRC_CONFIG, SableCfg).Config

-- ── Util: base64 ─────────────────────────────────────────────────────────────
check("b64 encode", Util.base64Encode("hello world") == "aGVsbG8gd29ybGQ=", Util.base64Encode("hello world"))
check("b64 empty", Util.base64Encode("") == "", Util.base64Encode(""))
check("b64 decode", Util.base64Decode("aGVsbG8gd29ybGQ=") == "hello world")
check("b64 decode ws", Util.base64Decode("aGVs\nbG8g d29y\tbGQ=") == "hello world")
check("b64 utf8 roundtrip", Util.base64Decode(Util.base64Encode("Sable — graphite & amber · ◈")) == "Sable — graphite & amber · ◈")

local bytes = {}
for i = 0, 255 do
	bytes[#bytes + 1] = string.char(i)
end
bytes = table.concat(bytes)
check("b64 binary 256 roundtrip", Util.base64Decode(Util.base64Encode(bytes)) == bytes)
for len = 0, 17 do
	local s = string.sub(bytes, 1, len)
	if Util.base64Decode(Util.base64Encode(s)) ~= s then
		check("b64 roundtrip len " .. len, false)
	end
end
check("b64 roundtrip lens 0..17", true)

-- ── Util: fuzzy ──────────────────────────────────────────────────────────────
check("fuzzy direct", Util.fuzzy("ka", "Kill Aura") ~= nil)
check("fuzzy miss", Util.fuzzy("zz", "Kill Aura") == nil)
check("fuzzy miss2", Util.fuzzy("ka", "Kill") == nil)
check("fuzzy case", Util.fuzzy("KILL", "kill aura") ~= nil)
check("fuzzy exact", Util.fuzzy("Kill Aura", "kill aura") == 1000)
do
	local direct = Util.fuzzy("aura", "Kill Aura") or 0
	local sub = Util.fuzzy("klr", "Kill Aura") or 0
	check("fuzzy direct > subsequence", direct > sub, direct .. " vs " .. sub)
	local start = Util.fuzzy("ki", "Kill Aura") or 0
	local mid = Util.fuzzy("il", "Kill Aura") or 0
	check("fuzzy prefix > infix", start > mid, start .. " vs " .. mid)
end
check("fuzzy empty", Util.fuzzy("", "anything") == 1)

-- ── Util: keys & combos ──────────────────────────────────────────────────────
do
	local c = Util.parseCombo("Ctrl+Shift+S")
	check("combo parse mods", c.ctrl and c.shift and not c.alt and c.key == "S")
	local ctrl = Util.parseCombo("Control+K")
	check("combo parse Control alias", ctrl.ctrl and ctrl.key == "K" and not ctrl.shift)
	keyDown.LeftControl = true
	keyDown.LeftShift = true
	local input = { KeyCode = Enum.KeyCode.S, UserInputType = Enum.UserInputType.Keyboard }
	check("combo match", Util.comboMatches(c, input) == true)
	check("combo missing shift", Util.comboMatches(Util.parseCombo("Ctrl+S"), input) == false)
	local cDigit = Util.parseCombo("Ctrl+1")
	keyDown.LeftShift = nil
	check("combo digit alias", Util.comboMatches(cDigit, { KeyCode = Enum.KeyCode.One, UserInputType = Enum.UserInputType.Keyboard }) == true)
	keyDown.LeftControl = nil
	check("combo no modifier held", Util.comboMatches(cDigit, { KeyCode = Enum.KeyCode.One, UserInputType = Enum.UserInputType.Keyboard }) == false)
	check("inputMatches mouse", Util.inputMatches({ UserInputType = Enum.UserInputType.MouseButton1 }, "MB1") == true)
	check("inputMatches nil key", Util.inputMatches({ UserInputType = Enum.UserInputType.MouseButton1 }, nil) == false)
	check("keyLabel", Util.keyLabel("LeftControl") == "Ctrl" and Util.keyLabel("None") == "—" and Util.keyLabel(nil) == "—")
end

-- ── Util: misc ───────────────────────────────────────────────────────────────
check("sanitizeName", Util.sanitizeName("Blox Fruits") == "Blox-Fruits", Util.sanitizeName("Blox Fruits"))
check("sanitizeName long", #Util.sanitizeName(string.rep("a", 60)) == 28)
check("sanitizeName empty", Util.sanitizeName("") == "")
check("clamp", Util.clamp(5, 0, 3) == 3 and Util.clamp(-1, 0, 3) == 0 and Util.clamp(2, 0, 3) == 2)
check("round", math.abs(Util.round(1.26, 0.1) - 1.3) < 1e-9, Util.round(1.26, 0.1))
check("deepCopy", deepeq(Util.deepCopy({ a = { 1, 2 }, b = "x" }), { a = { 1, 2 }, b = "x" }))
do
	local src = { a = 1 }
	local copy = Util.deepCopy(src)
	copy.a = 2
	check("deepCopy independent", src.a == 1)
end
check("fmtNum int", Util.fmtNum(28) == "28", Util.fmtNum(28))
check("fmtNum float", Util.fmtNum(1.5) == "1.5", Util.fmtNum(1.5))
check("deepEqual same", Util.deepEqual({ a = 1, b = { 2, 3 } }, { a = 1, b = { 2, 3 } }) == true)
check("deepEqual diff value", Util.deepEqual({ a = 1 }, { a = 2 }) == false)
check("deepEqual extra key", Util.deepEqual({ a = 1 }, { a = 1, b = 2 }) == false)
check("deepEqual type mismatch", Util.deepEqual({ a = 1 }, { a = "1" }) == false)
check("deepEqual nested diff", Util.deepEqual({ a = { b = true } }, { a = { b = false } }) == false)

-- ── Json ─────────────────────────────────────────────────────────────────────
do
	local obj = {
		a = 1,
		b = "x\ny \"q\" \\ \t",
		c = { 1, 2, 3 },
		d = true,
		e = false,
		nested = { k = "v", n = -12.5 },
		deep = { { { "x" } } },
	}
	local enc = Json.encode(obj)
	local dec = Json.decode(enc)
	check("json roundtrip", deepeq(dec, obj), enc)
	check("json false kept", dec.e == false)
	check("json array shape", #dec.c == 3 and dec.c[1] == 1 and dec.c[3] == 3, enc)
	check("json key order", Json.encode({ b = 1, a = 2 }) == '{"a":2,"b":1}', Json.encode({ b = 1, a = 2 }))
end
check("json encode string escapes", Json.encode("a\"b\\c\nd") == '"a\\"b\\\\c\\nd"', Json.encode("a\"b\\c\nd"))
check("json encode control", Json.encode("\1") == '"\\u0001"', Json.encode("\1"))
check("json encode nan", Json.encode({ x = 0 / 0 }) == '{"x":null}', Json.encode({ x = 0 / 0 }))
check("json encode inf", Json.encode({ x = math.huge }) == '{"x":null}')
check("json encode int", Json.decode("42") == 42)
check("json encode neg", Json.decode("-42") == -42)
check("json float", Json.decode("3.5") == 3.5)
check("json float neg", Json.decode("-0.25") == -0.25)
check("json exp", Json.decode("1e3") == 1000, Json.decode("1e3"))
check("json exp neg", Json.decode("1.5E-2") == 0.015, Json.decode("1.5E-2"))
check("json exp plus", Json.decode("-2.5e+1") == -25, Json.decode("-2.5e+1"))
check("json num in array", deepeq(Json.decode("[1, 2.5, -3e2]"), { 1, 2.5, -300 }))
check("json obj in array", deepeq(Json.decode('[{"a":1},{"a":2}]'), { { a = 1 }, { a = 2 } }))
check("json null in obj", Json.decode('{"a":null,"b":1}').a == nil and Json.decode('{"a":null,"b":1}').b == 1)
check("json null literal", Json.decode("null") == nil)
check("json true", Json.decode("true") == true)
check("json false", Json.decode(" false ") == false)
check("json ws", deepeq(Json.decode(' \n\t{ "a" : [ 1 , 2 ] } \r\n'), { a = { 1, 2 } }))
check("json empty obj", deepeq(Json.decode("{}"), {}))
check("json empty arr", deepeq(Json.decode("[]"), {}))
check("json empty string", Json.decode('""') == "")
check("json escapes", Json.decode('"\\u0041\\u00e9\\ud83d\\ude00\\n\\t\\r\\b\\f\\/\\\\\\""') == "Aé😀\n\t\r\b\f/\\\"", Json.decode('"\\u0041\\u00e9\\ud83d\\ude00\\n\\t\\r\\b\\f\\/\\\\\\""'))
check("json big int", Json.decode("1234567890123") == 1234567890123)
check("json bad trailing", not pcall(Json.decode, "1 2"))
check("json bad dot", not pcall(Json.decode, "1."))
check("json bad dot2", not pcall(Json.decode, ".5"))
check("json bad exp", not pcall(Json.decode, "1e"))
check("json bad minus", not pcall(Json.decode, "-"))
check("json bad unterminated", not pcall(Json.decode, '"abc'))
check("json bad escape", not pcall(Json.decode, '"\\x"'))
check("json bad key", not pcall(Json.decode, "{a:1}"))
check("json bad type", not pcall(Json.decode, 123))
check("json tryDecode ok", (Json.tryDecode('{"a":1}')).a == 1)
check("json tryDecode bad", Json.tryDecode("{") == nil)
check("json depth", not pcall(Json.decode, string.rep("[", 70) .. string.rep("]", 70)))
do
	local ok, err = pcall(Json.encode, { a = {} })
	check("json self-ref guard", ok and err ~= nil)
	local circular = {}
	circular.self = circular
	check("json circular errors", not pcall(Json.encode, circular))
end

-- ── Config ───────────────────────────────────────────────────────────────────
local function makeWin()
	local win = { elements = {}, Flags = {}, _alive = true, _loadingConfig = false, applied = 0 }
	function win:RefreshDeps() end
	function win:RefreshSections() end
	function win:UpdateSaveState(s)
		self.saveState = s
	end
	function win:SaveSettingsKey(k, v)
		self.settings = self.settings or {}
		self.settings[k] = v
	end
	function win:add(flag, typ, value, cfgExtra)
		local el = { flag = flag, type = typ, alive = true, cfg = cfgExtra or {}, value = value }
		function el:Serialize()
			return { __type = self.type, value = self.value }
		end
		function el:Deserialize(data)
			self.value = data.value
			win.applied = win.applied + 1
		end
		win.elements[#win.elements + 1] = el
		if flag then
			win.Flags[flag] = value
		end
		return el
	end
	return win
end

check("dirFor", Config.dirFor("sable") == "sable/Blox-Fruits_123456", Config.dirFor("sable"))
check("dirFor empty", Config.dirFor("") == "Sable/Blox-Fruits_123456", Config.dirFor(""))

do
	local dir = Config.dirFor("sable")
	local win = makeWin()
	win:add("KillAura", "Toggle", true)
	win:add("Radius", "Slider", 28)
	win:add("Btn", "Button", nil)
	win:add("NoSave", "Toggle", false, { Save = false })
	win:add("Ignored", "Toggle", false, { Ignore = true })
	win:add("__internal", "Toggle", false)
	win:add(nil, "Toggle", false)

	local cfg = Config.new(win, dir)
	cfg.ready = true
	local flags, count = cfg:Snapshot()
	check("snapshot count", count == 2, count)
	check("snapshot values", flags.KillAura.value == true and flags.Radius.value == 28)

	local ok, savedCount = cfg:Save("main")
	check("save ok", ok == true and savedCount == 2, tostring(savedCount))
	local raw = Util.fs.memory[dir .. "/configs/main.json"]
	check("save wrote file", type(raw) == "string")
	local disk = Json.decode(raw)
	check("file schema", disk.__version == Config.VERSION and disk.__meta.name == "main" and disk.__meta.elements == 2 and disk.__meta.place == "123456")
	check("file flags", disk.flags.KillAura.value == true and disk.flags.Radius.value == 28)
	check("file meta time", type(disk.__meta.savedAt) == "number")
	check("save clean", cfg.dirty == false and win.saveState == "saved" and cfg.active == "main")
	check("save settings key", win.settings.lastProfile == "main")

	-- mutate then load back
	win.elements[1].value = false
	win.elements[2].value = 50
	local loaded = cfg:Load("main")
	check("load ok", loaded == true, tostring(loaded))
	check("load restored", win.elements[1].value == true and win.elements[2].value == 28)
	check("load not dirty", cfg.dirty == false and win._loadingConfig == false)

	-- dirty + autosave + flush
	cfg:MarkDirty()
	check("dirty state", cfg.dirty == true and win.saveState == "unsaved")
	local okFlush = cfg:Flush()
	check("flush saves", okFlush == true and cfg.dirty == false and win.saveState == "saved")

	-- share codes
	local code = cfg:Export()
	check("export prefix", type(code) == "string" and string.sub(code, 1, 8) == "sable://", type(code))
	local payload = Config.Decode(code)
	check("decode ok", payload ~= nil and payload.name == "main" and payload.v == Config.VERSION)
	check("decode flags", payload and payload.flags.KillAura.value == true and payload.flags.Radius.value == 28)
	local preview = cfg:Preview(code)
	check("preview", preview ~= nil and preview.count == 2 and preview.total == 2, preview and (tostring(preview.count) .. "/" .. tostring(preview.total)))
	check("preview unchanged", preview.changed == 0 and #preview.changes == 0, preview.changed)
	check("preview bad", cfg:Preview("sable://") == nil)

	-- diff compares by effect: legacy shapes and raw values match without reporting changes
	local legacyDiff = cfg:DiffFlags({ KillAura = { value = true }, Radius = { value = 28 } })
	check("diff legacy shapes unchanged", legacyDiff.changed == 0 and legacyDiff.matched == 2, tostring(legacyDiff.changed))
	local rawDiff = cfg:DiffFlags({ KillAura = true, Radius = { __type = "Slider", value = 28 } })
	check("diff raw value unchanged", rawDiff.changed == 0 and rawDiff.matched == 2, tostring(rawDiff.changed))
	local wrongDiff = cfg:DiffFlags({ Radius = { __type = "Toggle", value = true } })
	check("diff wrong type unmapped", wrongDiff.changed == 0 and wrongDiff.unmapped == 1 and wrongDiff.matched == 0, tostring(wrongDiff.unmapped))

	-- diff vs current values
	win.elements[1].value = false
	win.elements[2].value = 50
	local preview2 = cfg:Preview(code)
	check("preview changed count", preview2.changed == 2 and #preview2.changes == 2, tostring(preview2.changed))
	local c1 = preview2.changes[1]
	check("preview change fields", c1 and c1.flag == "KillAura" and c1.from == "OFF" and c1.to == "ON", c1 and (tostring(c1.from) .. "->" .. tostring(c1.to)))
	local diffProfile = cfg:DiffProfile("main")
	check("diff profile", diffProfile ~= nil and diffProfile.changed == 2 and diffProfile.matched == 2 and diffProfile.name == "main", diffProfile and tostring(diffProfile.changed))
	check("diff profile missing", cfg:DiffProfile("nope") == nil)
	local changeText = Config.FormatChanges(preview2.changes, 5)
	check("format changes", string.find(changeText, "KillAura", 1, true) ~= nil and string.find(changeText, "OFF → ON", 1, true) ~= nil, changeText)
	local manyItems = {}
	for i = 1, 8 do
		manyItems[i] = { label = "Item" .. i, from = "a", to = "b" }
	end
	local limited = Config.FormatChanges(manyItems, 3)
	check("format changes limit", string.find(limited, "… and 5 more", 1, true) ~= nil, limited)
	check("format changes empty", Config.FormatChanges({}, 3) == "")

	-- preview with unmatched + legacy shapes
	local extraPayload = { v = Config.VERSION, n = "extra", f = { KillAura = false, Radius = { __type = "Slider", value = 28 }, Extra = { __type = "Toggle", value = true } } }
	local extraCode = "sable://" .. Util.base64Encode(Json.encode(extraPayload))
	local preview3 = cfg:Preview(extraCode)
	check("preview extra total", preview3.total == 3 and preview3.count == 2 and preview3.changed == 1, tostring(preview3.total) .. "/" .. tostring(preview3.count) .. "/" .. tostring(preview3.changed))
	-- restore current values for later checks
	win.elements[1].value = true
	win.elements[2].value = 28

	-- apply on a fresh window
	local win2 = makeWin()
	win2:add("KillAura", "Toggle", false)
	win2:add("Radius", "Slider", 1)
	win2:add("Other", "Input", "")
	local cfg2 = Config.new(win2, dir)
	cfg2.ready = true
	local okA, applied, skipped = cfg2:Apply(code)
	check("apply counts", okA == true and applied == 2 and skipped == 0, tostring(okA) .. "/" .. tostring(applied) .. "/" .. tostring(skipped))
	check("apply values", win2.elements[1].value == true and win2.elements[2].value == 28 and win2.elements[3].value == "")
	check("apply dirty", cfg2.dirty == true and win2.saveState == "unsaved")

	-- wrong typed payload is skipped, never executed
	local a2, s2 = cfg2:ApplyFlags({ KillAura = { __type = "Slider", value = 99 }, Radius = { __type = "Slider", value = 12 } })
	check("apply wrong type skipped", a2 == 1 and s2 == 1 and win2.elements[1].value == true and win2.elements[2].value == 12, tostring(a2) .. "/" .. tostring(s2))

	-- legacy value shape (non-table) is wrapped
	local a3 = cfg2:ApplyFlags({ KillAura = false })
	check("apply raw value", a3 == 1 and win2.elements[1].value == false)

	-- bad codes
	check("decode wrong prefix", Config.Decode("http://abc") == nil)
	check("decode empty", Config.Decode("sable://") == nil)
	check("decode garbage", Config.Decode("sable://!!!!") == nil)
	check("decode torn", Config.Decode(string.sub(code, 1, #code - 12)) == nil)
	check("decode non-string", Config.Decode(123) == nil)
	check("decode valid json wrong shape", Config.Decode("sable://" .. Util.base64Encode('{"x":1}')) == nil)

	-- migration
	local migrated = Config.migrate({ KillAura = { __type = "Toggle", value = true }, __version = 1 })
	check("migrate v1", migrated.__version == Config.VERSION and migrated.flags.KillAura.value == true)
	local migrated2 = Config.migrate({ __version = 5, flags = { A = { value = 1 } }, __meta = { name = "x" } })
	check("migrate future", migrated2.__version == 5 and migrated2.flags.A.value == 1 and migrated2.__meta.name == "x")

	-- path safety
	local evilPath = cfg:_path("../../evil")
	check("profile path safe", string.find(evilPath, "..", 1, true) == nil, evilPath)
	check("profile path under configs", string.sub(evilPath, 1, #(dir .. "/configs/")) == dir .. "/configs/", evilPath)
	local okEvil = cfg:Save("../../evil")
	check("save weird name ok", okEvil == true)
	check("weird name stored sanitized", cfg.active ~= "../../evil" and string.find(cfg.active, "/", 1, true) == nil, cfg.active)

	-- missing profile
	local okLoad = cfg:Load("does-not-exist")
	check("load missing fails cleanly", okLoad == false)

	-- autosave toggle
	cfg:SetAutosave(false)
	check("autosave off", cfg.autosave == false)
	cfg:SetAutosave(true)
	check("autosave on", cfg.autosave == true)

	-- list
	local list = cfg:List()
	check("list returns table", type(list) == "table")
end

print(string.format("smoke: %d passed, %d failed", passed, failed))
if failed > 0 then
	os.exit(1)
end
