-- Sable · overlay/NotifyHistory.lua
-- Bounded notification history for the notification center (F-14): newest first,
-- 50 entries by default. Pure Lua, no Roblox APIs.

local NotifyHistory = {}
NotifyHistory.__index = NotifyHistory
NotifyHistory.MAX = 50

function NotifyHistory.new(max)
	local self = setmetatable({}, NotifyHistory)
	local limit = tonumber(max) or NotifyHistory.MAX
	if limit < 1 then
		limit = 1
	end
	self.max = math.floor(limit)
	self.entries = {}
	self.nextId = 1
	return self
end

function NotifyHistory:Add(entry)
	if type(entry) ~= "table" then
		return nil
	end
	local record = {
		id = self.nextId,
		kind = entry.kind or "info",
		title = entry.title ~= nil and tostring(entry.title) or "",
		content = entry.content ~= nil and tostring(entry.content) or nil,
		time = entry.time ~= nil and tostring(entry.time) or "",
		opts = entry.opts,
		read = entry.read == true,
	}
	self.nextId = self.nextId + 1
	table.insert(self.entries, 1, record)
	while #self.entries > self.max do
		table.remove(self.entries)
	end
	return record
end

function NotifyHistory:All()
	return self.entries
end

function NotifyHistory:Count()
	return #self.entries
end

function NotifyHistory:Unread()
	local n = 0
	for _, entry in ipairs(self.entries) do
		if not entry.read then
			n = n + 1
		end
	end
	return n
end

function NotifyHistory:MarkAllRead()
	local changed = 0
	for _, entry in ipairs(self.entries) do
		if not entry.read then
			entry.read = true
			changed = changed + 1
		end
	end
	return changed
end

function NotifyHistory:Find(id)
	for _, entry in ipairs(self.entries) do
		if entry.id == id then
			return entry
		end
	end
	return nil
end

function NotifyHistory:Clear()
	local n = #self.entries
	self.entries = {}
	return n
end

Sable.NotifyHistory = NotifyHistory
