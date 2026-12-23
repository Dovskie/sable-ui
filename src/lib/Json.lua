-- Sable · lib/Json.lua
-- Small dependency-free JSON encoder/decoder used by configs, settings and share codes.

local Json = {}

local ESCAPES = {
	['"'] = '\\"',
	["\\"] = "\\\\",
	["\b"] = "\\b",
	["\f"] = "\\f",
	["\n"] = "\\n",
	["\r"] = "\\r",
	["\t"] = "\\t",
}

local function encodeString(s)
	return '"' .. string.gsub(s, '[%c"\\]', function(c)
		return ESCAPES[c] or string.format("\\u%04x", string.byte(c))
	end) .. '"'
end

local function isArray(t)
	local n = 0
	for k in pairs(t) do
		if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then
			return false
		end
		n = n + 1
	end
	return n > 0 and n == #t
end

local function encodeValue(v, seen)
	local tv = type(v)
	if tv == "nil" then
		return "null"
	elseif tv == "boolean" then
		return v and "true" or "false"
	elseif tv == "number" then
		if v ~= v or v == math.huge or v == -math.huge then
			return "null"
		end
		if v == math.floor(v) and math.abs(v) < 1e15 then
			return string.format("%d", v)
		end
		return string.format("%.14g", v)
	elseif tv == "string" then
		return encodeString(v)
	elseif tv == "table" then
		if seen[v] then
			error("json: circular reference", 0)
		end
		seen[v] = true
		local out
		if isArray(v) then
			local parts = {}
			for i = 1, #v do
				parts[i] = encodeValue(v[i], seen)
			end
			out = "[" .. table.concat(parts, ",") .. "]"
		else
			local keys = {}
			for k in pairs(v) do
				keys[#keys + 1] = k
			end
			table.sort(keys, function(a, b)
				return tostring(a) < tostring(b)
			end)
			local parts = {}
			for i, k in ipairs(keys) do
				parts[i] = encodeString(tostring(k)) .. ":" .. encodeValue(v[k], seen)
			end
			out = "{" .. table.concat(parts, ",") .. "}"
		end
		seen[v] = nil
		return out
	end
	return "null"
end

function Json.encode(value)
	return encodeValue(value, {})
end

-- ── decoder ──────────────────────────────────────────────────────────────────

local function decodeError(pos, msg)
	error(string.format("json: %s at position %d", msg, pos), 0)
end

local function skipWS(str, pos)
	local _, e = string.find(str, "^[ \t\r\n]*", pos)
	return (e or (pos - 1)) + 1
end

local function utf8Char(code)
	if code < 0x80 then
		return string.char(code)
	elseif code < 0x800 then
		return string.char(0xC0 + math.floor(code / 0x40), 0x80 + code % 0x40)
	elseif code < 0x10000 then
		return string.char(0xE0 + math.floor(code / 0x1000), 0x80 + math.floor(code / 0x40) % 0x40, 0x80 + code % 0x40)
	end
	return string.char(
		0xF0 + math.floor(code / 0x40000),
		0x80 + math.floor(code / 0x1000) % 0x40,
		0x80 + math.floor(code / 0x40) % 0x40,
		0x80 + code % 0x40
	)
end

local function parseString(str, pos)
	local out = {}
	local i = pos + 1
	while true do
		local c = string.byte(str, i)
		if not c then
			decodeError(i, "unterminated string")
		end
		if c == 34 then
			return table.concat(out), i + 1
		elseif c == 92 then
			local n = string.sub(str, i + 1, i + 1)
			local simple = ({ ['"'] = '"', ["\\"] = "\\", ["/"] = "/", b = "\b", f = "\f", n = "\n", r = "\r", t = "\t" })[n]
			if simple then
				out[#out + 1] = simple
				i = i + 2
			elseif n == "u" then
				local hex = string.sub(str, i + 2, i + 5)
				if not string.match(hex, "^%x%x%x%x$") then
					decodeError(i, "bad unicode escape")
				end
				local code = tonumber(hex, 16)
				i = i + 6
				if code >= 0xD800 and code <= 0xDBFF then
					local nextHex = string.sub(str, i + 2, i + 5)
					if string.sub(str, i, i + 1) == "\\u" and string.match(nextHex, "^%x%x%x%x$") then
						local low = tonumber(nextHex, 16)
						if low >= 0xDC00 and low <= 0xDFFF then
							code = 0x10000 + (code - 0xD800) * 0x400 + (low - 0xDC00)
							i = i + 6
						end
					end
				end
				out[#out + 1] = utf8Char(code)
			else
				decodeError(i, "bad escape sequence")
			end
		else
			out[#out + 1] = string.sub(str, i, i)
			i = i + 1
		end
	end
end

-- Lua patterns have no "optional" quantifier, so the JSON number grammar
-- (-?int(.frac)?([eE][+-]?exp)?) is scanned step by step.
local function parseNumber(str, pos)
	local i = pos
	if string.sub(str, i, i) == "-" then
		i = i + 1
	end
	local _, digitsEnd = string.find(str, "^%d+", i)
	if not digitsEnd then
		decodeError(pos, "bad number")
	end
	i = digitsEnd + 1
	if string.sub(str, i, i) == "." then
		local _, fracEnd = string.find(str, "^%d+", i + 1)
		if not fracEnd then
			decodeError(pos, "bad number")
		end
		i = fracEnd + 1
	end
	local expMark = string.sub(str, i, i)
	if expMark == "e" or expMark == "E" then
		i = i + 1
		local sign = string.sub(str, i, i)
		if sign == "+" or sign == "-" then
			i = i + 1
		end
		local _, expEnd = string.find(str, "^%d+", i)
		if not expEnd then
			decodeError(pos, "bad number")
		end
		i = expEnd + 1
	end
	local value = tonumber(string.sub(str, pos, i - 1))
	if value == nil then
		decodeError(pos, "bad number")
	end
	return value, i
end

local parseValue

parseValue = function(str, pos, depth)
	if depth > 64 then
		decodeError(pos, "nesting too deep")
	end
	pos = skipWS(str, pos)
	local c = string.sub(str, pos, pos)
	if c == "" then
		decodeError(pos, "unexpected end of input")
	elseif c == "{" then
		local obj = {}
		pos = skipWS(str, pos + 1)
		if string.sub(str, pos, pos) == "}" then
			return obj, pos + 1
		end
		while true do
			pos = skipWS(str, pos)
			if string.sub(str, pos, pos) ~= '"' then
				decodeError(pos, "expected string key")
			end
			local key
			key, pos = parseString(str, pos)
			pos = skipWS(str, pos)
			if string.sub(str, pos, pos) ~= ":" then
				decodeError(pos, "expected ':'")
			end
			local val
			val, pos = parseValue(str, pos + 1, depth + 1)
			obj[key] = val
			pos = skipWS(str, pos)
			local ch = string.sub(str, pos, pos)
			if ch == "," then
				pos = pos + 1
			elseif ch == "}" then
				return obj, pos + 1
			else
				decodeError(pos, "expected ',' or '}'")
			end
		end
	elseif c == "[" then
		local arr = {}
		pos = skipWS(str, pos + 1)
		if string.sub(str, pos, pos) == "]" then
			return arr, pos + 1
		end
		while true do
			local val
			val, pos = parseValue(str, pos, depth + 1)
			arr[#arr + 1] = val
			pos = skipWS(str, pos)
			local ch = string.sub(str, pos, pos)
			if ch == "," then
				pos = pos + 1
			elseif ch == "]" then
				return arr, pos + 1
			else
				decodeError(pos, "expected ',' or ']'")
			end
		end
	elseif c == '"' then
		return parseString(str, pos)
	elseif c == "-" or (c >= "0" and c <= "9") then
		return parseNumber(str, pos)
	elseif string.sub(str, pos, pos + 3) == "true" then
		return true, pos + 4
	elseif string.sub(str, pos, pos + 4) == "false" then
		return false, pos + 5
	elseif string.sub(str, pos, pos + 3) == "null" then
		return nil, pos + 4
	end
	decodeError(pos, "unexpected character '" .. c .. "'")
end

function Json.decode(text)
	if type(text) ~= "string" then
		error("json: expected string", 0)
	end
	local value, pos = parseValue(text, 1, 0)
	pos = skipWS(text, pos)
	if pos <= #text then
		decodeError(pos, "trailing characters")
	end
	return value
end

-- Convenience wrappers that never throw.
function Json.tryDecode(text)
	local ok, result = pcall(Json.decode, text)
	if ok then
		return result, nil
	end
	return nil, tostring(result)
end

Sable.Json = Json
