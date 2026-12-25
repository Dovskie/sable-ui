-- Sable · lib/OptionList.lua
-- Pure option-list helpers for Dropdown (F-13): group headers, filtering,
-- max-selected limits and selection map normalization. No Roblox APIs.

local Util = Sable.Util

local OptionList = {}

local function text(value)
	if value == nil then
		return ""
	end
	return tostring(value)
end

-- Normalizes an Options source into an ordered display list and a selectable option list.
-- Supported shapes:
--   "String"
--   { Label = "…", Value = "…", Disabled = true }
--   { header = "Group" }            -- standalone group header marker
--   { Group = "Group" }             -- marker when no label/value is present
--   { Label = "…", Group = "Group" } -- explicit group on an option
--   { group = "Group", options = { … } } -- nested group
-- Returns: items, options
--   items: ordered { kind = "header", label } / { kind = "option", label, value, disabled, group }
--   options: selectable option entries in display order (same tables that appear in items)
function OptionList.normalize(source)
	local items = {}
	local options = {}
	local currentGroup = nil

	local function addHeader(label)
		label = text(label)
		if label == "" or currentGroup == label then
			return
		end
		currentGroup = label
		items[#items + 1] = { kind = "header", label = label }
	end

	local function addOption(label, value, disabled, group)
		local g
		if group ~= nil and text(group) ~= "" then
			g = text(group)
			addHeader(g)
		else
			g = currentGroup
		end
		local entry = {
			kind = "option",
			label = text(label),
			value = text(value),
			disabled = disabled == true,
			group = g,
		}
		items[#items + 1] = entry
		options[#options + 1] = entry
	end

	local function visit(list, inheritedGroup)
		if type(list) ~= "table" then
			return
		end
		for _, item in ipairs(list) do
			if type(item) == "table" then
				local nested = item.options
				if nested == nil then
					nested = item.Options
				end
				if nested == nil then
					nested = item.items
				end
				if nested == nil then
					nested = item.Items
				end
				local header = item.header
				if header == nil then
					header = item.Header
				end
				local markerGroup = item.group
				if markerGroup == nil then
					markerGroup = item.Group
				end
				local label = item.label
				if label == nil then
					label = item.Label
				end
				if label == nil then
					label = item[1]
				end

				if type(nested) == "table" then
					local g = header
					if g == nil then
						g = markerGroup
					end
					if g == nil then
						g = label
					end
					if g == nil then
						g = item.title
					end
					if g == nil then
						g = item.Title
					end
					if g == nil then
						g = "Group"
					end
					addHeader(g)
					visit(nested, text(g))
				elseif header ~= nil or (markerGroup ~= nil and item.value == nil and item.Value == nil and item.label == nil and item.Label == nil and item[1] == nil) then
					addHeader(header ~= nil and header or markerGroup)
				else
					local raw = item.value
					if raw == nil then
						raw = item.Value
					end
					if raw == nil then
						raw = item.label
					end
					if raw == nil then
						raw = item.Label
					end
					if raw == nil then
						raw = item[1]
					end
					local lbl = item.label
					if lbl == nil then
						lbl = item.Label
					end
					if lbl == nil then
						lbl = item[1]
					end
					if lbl == nil then
						lbl = raw
					end
					local g = markerGroup
					if g == nil and inheritedGroup ~= nil then
						g = inheritedGroup
					end
					local disabled = item.disabled == true or item.Disabled == true
					addOption(lbl, raw or "", disabled, g)
				end
			else
				addOption(item, item, false, inheritedGroup)
			end
		end
	end

	visit(source, nil)
	return items, options
end

-- Returns the ordered items visible for a query: matching options plus the group
-- headers that still have a visible child. A header matching the query shows its group.
function OptionList.visible(items, query)
	items = items or {}
	query = text(query)
	local out = {}
	if query == "" then
		for i = 1, #items do
			out[i] = items[i]
		end
		return out
	end

	local headerFor = {}
	local currentHeader = nil
	for i = 1, #items do
		local item = items[i]
		if item.kind == "header" then
			currentHeader = item
			headerFor[i] = false
		else
			headerFor[i] = currentHeader
		end
	end

	local optionVisible = {}
	for i = 1, #items do
		local item = items[i]
		if item.kind == "option" then
			local h = headerFor[i]
			local matched = Util.fuzzy(query, item.label) ~= nil
			if not matched and h and Util.fuzzy(query, h.label) ~= nil then
				matched = true
			end
			optionVisible[i] = matched
		end
	end

	local keepHeader = {}
	local activeHeader = nil
	for i = 1, #items do
		local item = items[i]
		if item.kind == "header" then
			activeHeader = i
		elseif optionVisible[i] and activeHeader then
			keepHeader[activeHeader] = true
		end
	end

	for i = 1, #items do
		local item = items[i]
		if item.kind == "header" then
			if keepHeader[i] then
				out[#out + 1] = item
			end
		elseif optionVisible[i] then
			out[#out + 1] = item
		end
	end
	return out
end

function OptionList.find(options, value)
	for _, opt in ipairs(options or {}) do
		if opt.value == value then
			return opt
		end
	end
	return nil
end

function OptionList.count(selected, options)
	local n = 0
	if type(selected) ~= "table" then
		return 0
	end
	for _, opt in ipairs(options or {}) do
		if selected[opt.value] then
			n = n + 1
		end
	end
	return n
end

local function limitValue(maxSelected)
	local limit = tonumber(maxSelected)
	if not limit then
		return nil
	end
	limit = math.floor(limit)
	if limit < 1 then
		return nil
	end
	return limit
end

-- Keeps only values that exist in options, in option order, capped to maxSelected.
function OptionList.applyLimit(selected, options, maxSelected)
	local out = {}
	if type(selected) ~= "table" then
		return out
	end
	local limit = limitValue(maxSelected)
	local count = 0
	for _, opt in ipairs(options or {}) do
		if selected[opt.value] and not opt.disabled then
			if limit and count >= limit then
				break
			end
			out[opt.value] = true
			count = count + 1
		end
	end
	return out
end

-- Normalizes a list or map value (config payload / Default) into a limited selection map.
function OptionList.selectedMap(value, options, maxSelected)
	local map = {}
	if type(value) == "table" then
		for k, v in pairs(value) do
			if type(k) == "number" then
				if v ~= nil and v ~= false then
					map[text(v)] = true
				end
			elseif v then
				map[text(k)] = true
			end
		end
	end
	return OptionList.applyLimit(map, options, maxSelected)
end

function OptionList.toggle(selected, value, options, maxSelected)
	local current = OptionList.applyLimit(selected, options, maxSelected)
	local opt = OptionList.find(options, value)
	if not opt or opt.disabled then
		return current, false
	end
	if current[opt.value] then
		current[opt.value] = nil
		return current, true
	end
	local limit = limitValue(maxSelected)
	if limit and OptionList.count(current, options) >= limit then
		return current, false
	end
	current[opt.value] = true
	return current, true
end

function OptionList.selectAll(selected, options, maxSelected)
	local out = OptionList.applyLimit(selected, options, maxSelected)
	local limit = limitValue(maxSelected)
	local count = OptionList.count(out, options)
	for _, opt in ipairs(options or {}) do
		if limit and count >= limit then
			break
		end
		if not opt.disabled and not out[opt.value] then
			out[opt.value] = true
			count = count + 1
		end
	end
	return out
end

function OptionList.isFull(selected, options, maxSelected)
	local limit = limitValue(maxSelected)
	if not limit then
		return false
	end
	return OptionList.count(selected, options) >= limit
end

Sable.OptionList = OptionList
