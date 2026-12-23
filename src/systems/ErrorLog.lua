-- Sable · systems/ErrorLog.lua
-- Keeps the last 20 callback errors so the UI never crashes silently (F-04).

local Util = Sable.Util

local ErrorLog = {
	max = 20,
	entries = {},
	Changed = Util.Signal.new(),
}

local function clock()
	local ok, res = pcall(os.date, "%H:%M:%S")
	return ok and res or ""
end

local function splitLines(text)
	local out = {}
	for line in string.gmatch(tostring(text or "") .. "\n", "(.-)\n") do
		out[#out + 1] = line
	end
	return out
end

-- source: short label ("Toggle · Kill Aura" / "callback"), err: error string, trace: optional traceback
function ErrorLog:Push(source, err, trace)
	local message = tostring(err or "unknown error")
	local firstLine = message
	local newline = string.find(message, "\n", 1, true)
	if newline then
		firstLine = string.sub(message, 1, newline - 1)
	end

	local stackLines = {}
	local function collect(text)
		for _, line in ipairs(splitLines(text)) do
			local trimmed = string.match(line, "^%s*(.-)%s*$")
			if trimmed ~= "" and trimmed ~= message and trimmed ~= firstLine and not string.find(trimmed, "stack traceback", 1, true) then
				if #stackLines < 3 then
					table.insert(stackLines, trimmed)
				end
			end
		end
	end
	if trace and trace ~= "" then
		collect(trace)
	end
	if #stackLines == 0 and newline then
		collect(string.sub(message, newline + 1))
	end

	local stack = table.concat(stackLines, "\n")
	local entry = {
		source = tostring(source or "callback"),
		message = firstLine,
		stack = stack,
		time = clock(),
		at = os.time and os.time() or 0,
	}
	entry.full = entry.source .. " · " .. entry.time .. "\n" .. firstLine .. (stack ~= "" and ("\n" .. stack) or "")

	table.insert(self.entries, 1, entry)
	while #self.entries > self.max do
		table.remove(self.entries)
	end
	self.Changed:Fire(entry)
	return entry
end

function ErrorLog:Clear()
	self.entries = {}
	self.Changed:Fire(nil)
end

function ErrorLog:Count()
	return #self.entries
end

function ErrorLog:Last()
	return self.entries[1]
end

function ErrorLog:All()
	local copy = {}
	for i, entry in ipairs(self.entries) do
		copy[i] = entry
	end
	return copy
end

Sable.ErrorLog = ErrorLog
