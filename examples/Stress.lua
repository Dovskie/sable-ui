-- Sable · examples/Stress.lua
-- Stress/demo scene with 240+ interactive elements across 6 tabs and 24 sections,
-- built in a loop. Measures construction, dependency refreshes and command-palette
-- search, then reports the numbers as a toast and on the console.
--
-- How to run: execute this file with an executor. It loads dist/Sable.lua from
-- the workspace (`Sable.lua` or `dist/Sable.lua`) when readfile exists, else
-- from SOURCE_URL.

local SOURCE_URL = "https://raw.githubusercontent.com/Dovskie/sable-ui/main/dist/Sable.lua"

local function loadSable()
	if type(readfile) == "function" and type(isfile) == "function" and type(loadstring) == "function" then
		for _, candidate in ipairs({ "Sable.lua", "dist/Sable.lua" }) do
			local okFile, exists = pcall(isfile, candidate)
			if okFile and exists then
				local ok, lib = pcall(function()
					local fn = loadstring(readfile(candidate))
					return fn and fn()
				end)
				if ok and type(lib) == "table" and lib.Window then
					return lib
				end
			end
		end
	end
	local fn, err = loadstring(game:HttpGet(SOURCE_URL))
	if not fn then
		error("[Stress] could not load Sable: " .. tostring(err))
	end
	return fn()
end

local Sable = loadSable()

local TAB_COUNT = 6
local SECTION_COUNT = 4
local COLORS = {
	Color3.fromHex("#FF8A3D"),
	Color3.fromHex("#4ADE9B"),
	Color3.fromHex("#7C6CFF"),
	Color3.fromHex("#60A5FA"),
	Color3.fromHex("#F472B6"),
	Color3.fromHex("#FACC15"),
}
local WEAPONS = { "Dark Blade", "Saber", "Fist", "Katana", "Hammer", "Bow", "Staff", "Dagger" }
local TARGETS = {
	{ Label = "Mobs", Value = "mobs" },
	{ Label = "NPCs", Value = "npcs" },
	{ Label = "Bosses", Value = "bosses" },
	{ Label = "Chests", Value = "chests" },
	{ Label = "Players", Value = "players", Disabled = true },
}

local state = {
	clicks = 0,
	callbacks = 0,
	clickEl = nil,
}

-- ── window ──────────────────────────────────────────────────────────────────

local win = Sable:Window({
	Title = "Sable Stress",
	Subtitle = "240+ elements",
	Version = "v" .. Sable.Version,
	Size = UDim2.fromOffset(820, 520),
	Accent = "Iris",
	Skin = "Dark",
	Density = "Comfortable",
	Scale = 1,
	Acrylic = false,
	ToggleKey = Enum.KeyCode.RightControl,
	Config = {
		Folder = "SableStress",
		AutoLoad = false,
		QuickProfiles = { "stress", "baseline" },
	},
})

local benchmarkSection = win:Tab({ Title = "Benchmark", Icon = "cpu" }):Section("Live report")

local reportPara = benchmarkSection:Paragraph({
	Title = "Building scene…",
	Content = { "Generating 240 elements across 6 tabs and 24 sections." },
})

local report = {
	create = 0,
	elements = 0,
	total = 0,
	tabs = TAB_COUNT,
	refresh = 0,
	flip = 0,
	paletteOpen = 0,
	paletteSearch = 0,
}
state.clickEl = reportPara

-- ── generated scene ─────────────────────────────────────────────────────────

local buildStart = os.clock()
local generated = 0
local createdTabs = {}
local firstSliderEl = nil
local lastButtonEl = nil

for t = 1, TAB_COUNT do
	local tab = win:Tab({
		Title = "Tab " .. t,
		Icon = (t % 4 == 1 and "box") or (t % 4 == 2 and "layers") or (t % 4 == 3 and "target") or "sparkles",
		Badge = t == 1 and "240" or nil,
	})
	createdTabs[#createdTabs + 1] = tab

	local overview = tab:Section("Overview " .. t)
	overview:Paragraph({
		Title = "Generated tab " .. t,
		Content = {
			"Sections and rows below are created in a loop from examples/Stress.lua.",
			"Toggle rows gate sliders with DependsOn; Global lock flips in the Benchmark tab.",
		},
	})
	overview:Divider()
	if t == 1 then
		overview:Toggle({
			Title = "Global lock",
			Desc = "Locks every slider with a Locked predicate (tests dependency refresh)",
			Flag = "GlobalLock",
			Default = false,
		})
	end

	for s = 1, SECTION_COUNT do
		local index = (t - 1) * SECTION_COUNT + s
		local prefix = string.format("S%d_%d_", t, s)
		local section = tab:Section(string.format("Group %d.%d", t, s))
		local firstFlag = prefix .. "On"

		-- 1. Toggle A
		section:Toggle({
			Title = "Feature " .. index .. ".A",
			Desc = "Master row · gates the group",
			Flag = firstFlag,
			Default = (index % 2 == 0),
			Callback = function()
				state.callbacks = state.callbacks + 1
			end,
		})

		-- 2. Toggle B (Visible predicate)
		section:Toggle({
			Title = "Feature " .. index .. ".B",
			Desc = "Visible only while A is on",
			Flag = prefix .. "Sub",
			Default = true,
			Visible = function(flags)
				return flags[firstFlag] == true
			end,
			Callback = function()
				state.callbacks = state.callbacks + 1
			end,
		})

		-- 3. Slider 1 (DependsOn)
		local slider1 = section:Slider({
			Title = "Range " .. index,
			Desc = "Depends on Feature " .. index .. ".A",
			Flag = prefix .. "Range",
			Min = 0,
			Max = 100,
			Default = (index * 7) % 101,
			Step = 1,
			Suffix = " u",
			DependsOn = { [firstFlag] = true },
			Callback = function()
				state.callbacks = state.callbacks + 1
			end,
		})
		if not firstSliderEl then
			firstSliderEl = slider1
		end

		-- 4. Slider 2 (Locked predicate)
		section:Slider({
			Title = "Rate " .. index,
			Desc = "Locked while Global lock is on",
			Flag = prefix .. "Rate",
			Min = 1,
			Max = 60,
			Default = 10 + (index % 20),
			Step = 1,
			Suffix = " hz",
			Locked = function(flags)
				return flags.GlobalLock == true
			end,
			LockedTitle = "Turn Global lock off to edit",
		})

		-- 5. Dropdown (single)
		section:Dropdown({
			Title = "Weapon " .. index,
			Desc = "Single-select dropdown",
			Flag = prefix .. "Weapon",
			Options = WEAPONS,
			Default = WEAPONS[(index % #WEAPONS) + 1],
		})

		-- 6. Dropdown (multi, searchable)
		section:Dropdown({
			Title = "Targets " .. index,
			Desc = "Multi-select with filter",
			Flag = prefix .. "Targets",
			Multi = true,
			Searchable = true,
			Options = TARGETS,
			Default = { "mobs", "chests" },
		})

		-- 7. Input (numeric)
		section:Input({
			Title = "Retries " .. index,
			Desc = "Numeric input · digits and one dot",
			Flag = prefix .. "Retries",
			Numeric = true,
			Default = tostring(1 + (index % 9)),
			Width = 110,
		})

		-- 8. Colorpicker
		section:Colorpicker({
			Title = "Tint " .. index,
			Desc = "Colorpicker with alpha",
			Flag = prefix .. "Tint",
			Default = COLORS[(index % #COLORS) + 1],
			Transparency = (s % 2 == 0),
		})

		-- 9. Keybind
		section:Keybind({
			Title = "Hotkey " .. index,
			Desc = "Click the keycap to capture a key",
			Flag = prefix .. "Key",
			Default = "None",
			Mode = (index % 3 == 0 and "Hold") or "Toggle",
		})

		-- 10. Button
		local button = section:Button({
			Title = "Run action " .. index,
			Desc = "Counts clicks and shows a toast",
			Style = (index % 5 == 0 and "primary") or "ghost",
			Icon = "zap",
			Callback = function()
				state.clicks = state.clicks + 1
				if state.clicks % 10 == 0 then
					win:Notify({
						Kind = "info",
						Title = "Action clicked",
						Content = state.clicks .. " clicks so far",
						Duration = 1.6,
						Sticky = false,
					})
				end
			end,
		})
		lastButtonEl = button

		-- an extra divider so sections have visual separation under load
		section:Divider()
		generated = generated + 10
	end
end

report.elements = generated
report.total = #win.elements
report.create = (os.clock() - buildStart) * 1000

-- ── benchmark helpers ───────────────────────────────────────────────────────

local function timeIt(fn)
	local start = os.clock()
	local ok, res = pcall(fn)
	local elapsed = (os.clock() - start) * 1000
	return ok, res, elapsed
end

local function refreshReport()
	reportPara:SetContent({
		string.format("%d generated rows (%d total with headers/dividers) · %d tabs · %d groups", report.elements, report.total, report.tabs, TAB_COUNT * SECTION_COUNT),
		string.format("Build: %.1f ms", report.create),
		string.format("RefreshDeps: %.2f ms", report.refresh),
		string.format("20 flag flips: %.1f ms", report.flip),
		string.format("Palette open: %.1f ms · search: %.2f ms", report.paletteOpen, report.paletteSearch),
		string.format("Callbacks: %d · clicks: %d", state.callbacks, state.clicks),
	})
end

local function runBenchmark()
	local ok, err, elapsed = timeIt(function()
		win:RefreshDeps()
	end)
	if ok then
		report.refresh = elapsed
	end

	local flags = {}
	for i = 1, 20 do
		local t = ((i - 1) % TAB_COUNT) + 1
		local s = (math.floor((i - 1) / TAB_COUNT) % SECTION_COUNT) + 1
		flags[#flags + 1] = string.format("S%d_%d_On", t, s)
	end
	local okFlip, errFlip, flipMs = timeIt(function()
		for _, flag in ipairs(flags) do
			win:Set(flag, not win:Get(flag))
		end
	end)
	if okFlip then
		report.flip = flipMs
	end

	local okOpen, _, openMs = timeIt(function()
		win:OpenPalette()
	end)
	if okOpen then
		report.paletteOpen = openMs
		local okSearch, _, searchMs = timeIt(function()
			if win.palette then
				win.palette:Rebuild("range")
				win.palette:Rebuild("weapon")
				win.palette:Rebuild("")
			end
		end)
		if okSearch then
			report.paletteSearch = searchMs
		end
		win:ClosePalette()
	end

	refreshReport()
	local summary = string.format(
		"%d elements in %.1f ms · refresh %.2f ms · flips %.1f ms · palette %.1f ms / search %.2f ms",
		report.elements,
		report.create,
		report.refresh,
		report.flip,
		report.paletteOpen,
		report.paletteSearch
	)
	if Sable.Util and type(warn) == "function" then
		warn("[Stress] " .. summary)
	end
	win:Notify({
		Kind = "success",
		Title = "Stress benchmark complete",
		Content = summary,
		Duration = 8,
		Sticky = false,
		Actions = {
			{
				Title = "Jump to first slider",
				Callback = function()
					if firstSliderEl then
						win:JumpToElement(firstSliderEl, true)
					end
				end,
			},
		},
	})
end

-- ── benchmark controls ──────────────────────────────────────────────────────

benchmarkSection:Button({
	Title = "Run benchmark again",
	Desc = "RefreshDeps + 20 flag flips + palette open/search",
	Style = "primary",
	Icon = "rocket",
	Callback = function()
		runBenchmark()
	end,
})
benchmarkSection:Button({
	Title = "Jump to last generated button",
	Desc = "Switches to its tab, scrolls and flashes it",
	Style = "ghost",
	Icon = "crosshair",
	Callback = function()
		if lastButtonEl then
			win:JumpToElement(lastButtonEl, true)
		end
	end,
})
benchmarkSection:Button({
	Title = "Clear all text inputs",
	Desc = "Sets every Retries flag to an empty string silently",
	Style = "ghost",
	Icon = "rotate-ccw",
	Callback = function()
		for t = 1, TAB_COUNT do
			for s = 1, SECTION_COUNT do
				local flag = string.format("S%d_%d_Retries", t, s)
				win:Set(flag, "")
			end
		end
		win:Notify({ Kind = "info", Title = "Inputs cleared", Content = "All generated text inputs are empty", Duration = 1.8, Sticky = false })
	end,
})

win:AddCommand({
	Title = "Stress: Run benchmark",
	Category = "Stress",
	Icon = "cpu",
	Keywords = { "benchmark", "perf", "speed" },
	Run = function()
		runBenchmark()
	end,
})
win:AddCommand({
	Title = "Stress: Toggle every group",
	Category = "Stress",
	Icon = "layers",
	Keywords = { "toggle", "all", "groups" },
	Run = function(w)
		for t = 1, TAB_COUNT do
			for s = 1, SECTION_COUNT do
				local flag = string.format("S%d_%d_On", t, s)
				w:Set(flag, not w:Get(flag))
			end
		end
		w:Notify({ Kind = "info", Title = "Groups toggled", Content = "All 24 master rows flipped", Duration = 1.8, Sticky = false })
	end,
})
win:AddCommand({
	Title = "Stress: Toggle global lock",
	Category = "Stress",
	Icon = "shield",
	Keywords = { "lock", "global" },
	Run = function(w)
		w:Set("GlobalLock", not w:Get("GlobalLock"))
	end,
})
win:AddCommand({
	Title = "Stress: Refresh dependencies",
	Category = "Stress",
	Icon = "refresh-cw",
	Keywords = { "deps", "refresh" },
	Run = function(w)
		w:RefreshDeps()
		w:Notify({ Kind = "info", Title = "Dependencies refreshed", Content = "Rule rows re-evaluated", Duration = 1.6, Sticky = false })
	end,
})

win:Bind("Ctrl+Shift+X", function()
	win:Set("GlobalLock", not win:Get("GlobalLock"))
end)

-- ── first run ───────────────────────────────────────────────────────────────

task.defer(function()
	refreshReport()
	task.defer(function()
		if win._alive then
			runBenchmark()
		end
	end)
end)

_G.SableStress = {
	win = win,
	Sable = Sable,
	state = state,
	report = report,
	runBenchmark = runBenchmark,
	firstSliderEl = firstSliderEl,
	lastButtonEl = lastButtonEl,
	tabs = createdTabs,
}
