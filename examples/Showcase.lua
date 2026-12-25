-- Sable · examples/Showcase.lua
-- Runnable demo of every feature through v1.2: all ten elements, flag dependencies,
-- visibility/locking, keybinds, palette commands, toasts, dialogs, configs,
-- share codes, theme controls and the handled error log.
--
-- How to run: put `dist/Sable.lua` next to this script (the executor's
-- workspace folder) OR point SOURCE_URL at a hosted copy of dist/Sable.lua,
-- then execute this file.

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
		error("[Showcase] could not load Sable: " .. tostring(err))
	end
	return fn()
end

local Sable = loadSable()

-- ── window ───────────────────────────────────────────────────────────────────
-- Settings (accent, skin, density, scale, toggle key, bounds) are persisted
-- per game under Sable/<Game>_<PlaceId>/settings.json.
local win = Sable:Window({
	Title = "Sable",
	Subtitle = "Showcase",
	Version = "v" .. Sable.Version,
	Size = UDim2.fromOffset(760, 500),
	Accent = "Signal",
	Skin = "Dark",
	Density = "Comfortable",
	Scale = 1,
	Acrylic = false, -- uses a Lighting BlurEffect when the environment supports it
	ToggleKey = Enum.KeyCode.RightControl,
	Config = {
		Folder = "SableShowcase",
		AutoLoad = "main",
		QuickProfiles = { "main", "alt", "testing" },
	},
})

-- Demo state shared by the callbacks below.
local state = {
	paused = false,
	aimHeld = false,
	runs = 0,
}
local startClock = os.clock()

-- ── Dashboard ────────────────────────────────────────────────────────────────
local dash = win:Tab({ Title = "Dashboard", Icon = "layout-dashboard" })

local overview = dash:Section("Overview")
overview:Paragraph({
	Title = "Welcome to Sable",
	Content = {
		"This window is made of flat rows over graphite, with one amber signal accent.",
		"Ctrl+K searches every flagged element, tab and custom action.",
		"Ctrl+1..9 switches tabs, Esc closes the topmost layer, Ctrl+S saves the config.",
	},
})
overview:Divider()
overview:Tag({ Title = "Channel", Text = "BETA" })
overview:Tag({ Title = "Build", Text = Sable.Version })
overview:Tag({ Title = "Icons", Text = "Lucide" })

-- A paragraph whose text is rewritten from flag listeners (see bottom).
local statusPara = dash:Section("Live status"):Paragraph({
	Title = "Status",
	Content = { "Waiting for the first flag change…" },
})

local core = dash:Section("Core")
local enabledEl = core:Toggle({
	Title = "Enabled",
	Desc = "Master switch · bound to F5",
	Flag = "Enabled",
	Default = true,
	Keybind = "F5",
	Callback = function(value)
		if not value then
			state.paused = false
		end
	end,
})

core:Toggle({
	Title = "Safe mode",
	Desc = "Locks Speed and the ESP refresh slider",
	Flag = "SafeMode",
	Default = false,
})

core:Slider({
	Title = "Speed",
	Desc = "Walk speed in studs",
	Flag = "Speed",
	Min = 8,
	Max = 64,
	Default = 28,
	Step = 1,
	Suffix = " studs",
	DependsOn = { Enabled = true },
	Locked = function(flags)
		return flags.SafeMode == true
	end,
	LockedTitle = "Turn Safe mode off to change Speed",
	Callback = function(value)
		if state.paused then
			return
		end
		-- real scripts would call their movement code here
		state.speed = value
	end,
})

core:Dropdown({
	Title = "Weapon",
	Desc = "Preferred melee weapon",
	Flag = "Weapon",
	Options = { "Dark Blade", "Saber", "Fist" },
	Default = "Saber",
	DependsOn = { Enabled = true },
})

core:Dropdown({
	Title = "Targets",
	Desc = "Grouped multi-select · max 3",
	Flag = "Targets",
	Multi = true,
	Searchable = true,
	MaxSelected = 3,
	Options = {
		{ group = "Creatures", options = {
			{ Label = "Mobs", Value = "mobs" },
			{ Label = "NPCs", Value = "npcs" },
			{ Label = "Bosses", Value = "bosses" },
		} },
		{ group = "Objects", options = {
			{ Label = "Chests", Value = "chests", Disabled = true },
			{ Label = "Drops", Value = "drops" },
		} },
	},
	Default = { "mobs", "npcs" },
	DependsOn = { Enabled = true },
})

core:Input({
	Title = "Webhook",
	Desc = "Committed when the box loses focus",
	Flag = "Webhook",
	Placeholder = "https://discord.com/api/webhooks/…",
	Finished = true,
})

core:Input({
	Title = "Max retries",
	Desc = "Numeric input · digits and one dot only",
	Flag = "Retries",
	Numeric = true,
	Default = "3",
})

core:Keybind({
	Title = "Panic key",
	Desc = "Hold mode · clears on release · Esc cancels capture",
	Flag = "PanicKey",
	Default = "F8",
	Mode = "Hold",
	OnState = function(down)
		state.paused = down
		if statusPara then
			statusPara:SetContent(down and "Panic key held — callbacks short-circuit." or "Panic released.")
		end
	end,
})

-- ── Combat ───────────────────────────────────────────────────────────────────
local combat = win:Tab({ Title = "Combat", Icon = "swords" })

local aim = combat:Section("Aim")
local aimKeyEl = aim:Keybind({
	Title = "Aim assist key",
	Desc = "Toggle mode · press to flip, Esc cancels capture",
	Flag = "AimKey",
	Default = "E",
	Mode = "Toggle",
	OnState = function(down)
		state.aimHeld = down
	end,
})
aim:Slider({
	Title = "FOV",
	Desc = "Aim cone in degrees",
	Flag = "Fov",
	Min = 10,
	Max = 360,
	Default = 120,
	Step = 5,
	Suffix = " deg",
	DependsOn = { AimKey = "E" },
})
aim:Toggle({
	Title = "Silent aim",
	Desc = "Hidden while ESP is switched off (Visible predicate)",
	Flag = "SilentAim",
	Default = false,
	Keybind = "F6",
	Visible = function(flags)
		return flags.Esp ~= false
	end,
})

local safety = combat:Section("Safety")
safety:Toggle({
	Title = "Auto sell",
	Desc = "Fires the sell routine on an interval",
	Flag = "AutoSell",
	Keybind = "F7",
})
safety:Slider({
	Title = "Sell interval",
	Desc = "Seconds between sells",
	Flag = "SellEvery",
	Min = 5,
	Max = 120,
	Default = 30,
	Step = 5,
	Suffix = "s",
	DependsOn = { AutoSell = true },
})

-- Search → jump → flash highlight (F-08). The target may be on another tab.
local demo = combat:Section("Element showcase")
demo:Button({
	Title = "Jump to aim key",
	Desc = "Switches tab, scrolls to the row and flashes it",
	Style = "ghost",
	Icon = "crosshair",
	Callback = function()
		win:JumpToElement(aimKeyEl, true)
	end,
})
demo:Button({
	Title = "Copy share code",
	Desc = "sable://<base64 JSON> of the active profile",
	Style = "ghost",
	Icon = "copy",
	Callback = function()
		local code = win:Configs():Export()
		if Sable.Util.setClipboard(code) then
			win:Notify({ Kind = "success", Title = "Share code copied", Content = #code .. " characters", Duration = 2.2, Sticky = false })
		else
			win:Notify({ Kind = "warn", Title = "Clipboard unavailable", Content = "This executor has no setclipboard", Duration = 2.6, Sticky = false })
		end
	end,
})

-- ── Visuals ──────────────────────────────────────────────────────────────────
local visuals = win:Tab({ Title = "Visuals", Icon = "eye", Badge = "on" })

local esp = visuals:Section("ESP")
esp:Toggle({
	Title = "ESP",
	Desc = "Draw boxes around targets",
	Flag = "Esp",
	Default = true,
})
esp:Dropdown({
	Title = "ESP mode",
	Flag = "EspMode",
	Options = { "Box", "Skeleton", "Chams" },
	Default = "Box",
	DependsOn = { Esp = true },
})
esp:Colorpicker({
	Title = "Box color",
	Desc = "Accent gradient on the box outline",
	Flag = "BoxColor",
	Default = Color3.fromHex("#FF8A3D"),
	Transparency = false,
	DependsOn = { Esp = true },
})
visuals:Section("ESP"):Colorpicker({
	Title = "Glow color",
	Desc = "With alpha channel enabled",
	Flag = "GlowColor",
	Default = Color3.fromHex("#7C6CFF"),
	Transparency = true,
	DependsOn = { Esp = true },
})
visuals:Section("ESP"):Slider({
	Title = "Refresh rate",
	Desc = "Lower this if frames drop",
	Flag = "EspRate",
	Min = 1,
	Max = 30,
	Default = 12,
	Step = 1,
	Suffix = " hz",
	DependsOn = { Esp = true },
	Locked = function(flags)
		return flags.SafeMode == true
	end,
	LockedTitle = "Turn Safe mode off to change Refresh rate",
})

local interface = visuals:Section("Interface")
interface:Toggle({
	Title = "ESP labels",
	Desc = "Shown only while ESP is on (Visible predicate)",
	Flag = "EspLabels",
	Default = true,
	Visible = function(flags)
		return flags.Esp == true
	end,
})

-- ── Advanced ─────────────────────────────────────────────────────────────────
local adv = win:Tab({ Title = "Advanced", Icon = "terminal" })

local profiles = adv:Section("Profiles")
profiles:Paragraph({
	Content = {
		"Configs live in SableShowcase/<Game>_<PlaceId>/configs/*.json.",
		"Changes autosave 0.4 s after the last edit (Ctrl+S saves immediately).",
		"Share codes carry the whole profile as sable://<base64 JSON>.",
	},
})
profiles:Button({
	Title = "Save now",
	Style = "primary",
	Icon = "save",
	Callback = function()
		win:SaveNow()
	end,
})
profiles:Button({
	Title = "Switch to 'alt'",
	Desc = "Creates the profile when missing, otherwise loads it",
	Style = "ghost",
	Icon = "layers",
	Callback = function()
		if not win:SwitchProfile("alt") then
			win:Notify({ Kind = "warn", Title = "Switch failed", Content = "'alt' could not be loaded", Duration = 2.4, Sticky = false })
		end
	end,
})
profiles:Button({
	Title = "Delete active profile",
	Desc = "Danger style with a confirm dialog",
	Style = "danger",
	Icon = "trash-2",
	Confirm = {
		Title = "Delete active profile?",
		Content = "The saved JSON file is removed. This cannot be undone.",
		Danger = true,
		ConfirmText = "Delete",
	},
	Callback = function()
		local active = win:Configs().active
		local ok = win:Configs():Delete(active)
		win:Notify({
			Kind = ok and "success" or "error",
			Title = ok and "Profile deleted" or "Delete failed",
			Content = active,
			Duration = 2.2,
			Sticky = false,
		})
	end,
})

local share = adv:Section("Share codes")
local shareInput = share:Input({
	Title = "Share code",
	Placeholder = "sable://…",
	Finished = true,
})
share:Button({
	Title = "Preview & apply code",
	Desc = "Shows how many elements match before applying",
	Style = "ghost",
	Icon = "clipboard-paste",
	Callback = function()
		local code = tostring(shareInput:Get() or "")
		local preview, err = win:Configs():Preview(code)
		if not preview then
			win:Notify({ Kind = "error", Title = "Invalid share code", Content = tostring(err or "unreadable"), Duration = 3, Sticky = false })
			return
		end
		local body = string.format("Profile “%s” · %d of %d elements match this window · %d will change", preview.name, preview.count, preview.total, preview.changed or 0)
		local diffText = win:Configs().FormatChanges(preview.changes, 4)
		if diffText ~= "" then
			body = body .. "\n" .. diffText
		end
		win:Confirm({
			Title = "Apply share code?",
			Content = body,
			ConfirmText = "Apply",
			OnConfirm = function()
				local ok, applied, skipped = win:Configs():Apply(code)
				if ok then
					win:Notify({
						Kind = "success",
						Title = "Share code applied",
						Content = string.format("%d applied · %d skipped", applied, skipped),
						Duration = 2.4,
						Sticky = false,
					})
				else
					win:Notify({ Kind = "error", Title = "Apply failed", Content = tostring(applied), Duration = 3, Sticky = false })
				end
			end,
		})
	end,
})

local diagnostics = adv:Section("Diagnostics")
diagnostics:Button({
	Title = "Throw a handled error",
	Desc = "Routed to the Errors section of the built-in Sable tab",
	Style = "ghost",
	Icon = "triangle-alert",
	Callback = function()
		error("Showcase: deliberate callback error")
	end,
})
diagnostics:Button({
	Title = "Toast with action",
	Desc = "Notification with a button that jumps to a slider",
	Style = "ghost",
	Icon = "bell",
	Callback = function()
		win:Notify({
			Kind = "info",
			Title = "Quick jump",
			Content = "This toast has an action button.",
			Duration = 6,
			Sticky = false,
			Actions = {
				{
					Title = "Speed slider",
					Callback = function()
						win:JumpToElement(win:GetElement("Speed"), true)
					end,
				},
			},
		})
	end,
})
diagnostics:Button({
	Title = "Rename active profile",
	Desc = "Dialog with a text input",
	Style = "ghost",
	Icon = "pencil",
	Callback = function()
		win:Dialog({
			Title = "Rename profile",
			Content = "Spaces become dashes; max 28 characters.",
			Input = { Default = win:Configs().active, Placeholder = "profile name" },
			ConfirmText = "Rename",
			OnConfirm = function(value)
				local ok, err = win:Configs():Rename(win:Configs().active, value)
				win:Notify({
					Kind = ok and "success" or "error",
					Title = ok and "Profile renamed" or "Rename failed",
					Content = tostring(ok and value or err or "unknown error"),
					Duration = 2.4,
					Sticky = false,
				})
			end,
		})
	end,
})
diagnostics:Button({
	Title = "Accent / density / skin",
	Desc = "Theme controls from code",
	Style = "ghost",
	Icon = "palette",
	Callback = function()
		win:NextAccent()
		win:SetDensity(Sable.Theme.density == "Compact" and "Comfortable" or "Compact")
		win:ToggleSkin()
		win:Notify({ Kind = "info", Title = "Theme cycled", Content = Sable.Theme.density .. " density", Duration = 1.8, Sticky = false })
	end,
})
diagnostics:Button({
	Title = "Open command palette",
	Desc = "Same as Ctrl+K",
	Style = "ghost",
	Icon = "search",
	Callback = function()
		win:OpenPalette()
	end,
})

-- ── palette commands ─────────────────────────────────────────────────────────
win:AddCommand({
	Title = "Toggle master switch",
	Category = "Showcase",
	Icon = "power",
	Keywords = { "enable", "disable", "power" },
	Run = function(w)
		w:Set("Enabled", not w:Get("Enabled"))
	end,
})
win:AddCommand({
	Title = "Reset demo defaults",
	Category = "Showcase",
	Icon = "rotate-ccw",
	Keywords = { "reset", "defaults" },
	Run = function(w)
		w:Set("Enabled", true)
		w:Set("SafeMode", false)
		w:Set("Speed", 28)
		w:Set("Weapon", "Saber")
		w:Set("Targets", { "mobs", "npcs" })
		w:Set("Esp", true)
		w:Set("EspRate", 12)
		w:Notify({ Kind = "success", Title = "Defaults restored", Content = "Demo flags reset", Duration = 2, Sticky = false })
	end,
})
win:AddCommand({
	Title = "Show uptime",
	Category = "Showcase",
	Icon = "clock",
	Keywords = { "status", "uptime", "info" },
	Run = function(w)
		w:Notify({
			Kind = "info",
			Title = "Uptime",
			Content = string.format("%.1f s · %d runs", os.clock() - startClock, state.runs),
			Duration = 2.2,
			Sticky = false,
		})
	end,
})

-- ── keyboard shortcuts ───────────────────────────────────────────────────────
-- Ctrl+K (palette), Ctrl+S (save), Ctrl+1..9 (tabs) and Ctrl+Z are built in.
win:Bind("Ctrl+Shift+R", function()
	state.runs = state.runs + 1
	win:Notify({
		Kind = "success",
		Title = "Custom bind fired",
		Content = "Ctrl+Shift+R · run #" .. state.runs,
		Duration = 2,
		Sticky = false,
	})
end)

-- ── flag listeners ───────────────────────────────────────────────────────────
win:OnFlagChanged("Enabled", function(value)
	enabledEl:SetDesc(value and "Master switch · bound to F5" or "Everything below is paused")
	statusPara:SetContent(value and "Master switch is ON — dependent rows are visible." or "Master switch is OFF — dependent rows are hidden.")
end)

win:OnFlagChanged("SafeMode", function(value)
	statusPara:SetContent(value and "Safe mode is ON — Speed and ESP refresh are locked." or "Safe mode is OFF.")
end)

win:OnFlagChanged("Speed", function(value)
	if not state.paused then
		statusPara:SetContent("Speed set to " .. Sable.Util.fmtNum(value) .. " studs.")
	end
end)

win:OnFlagChanged("Webhook", function(value)
	local shown = value ~= "" and value or "(empty)"
	if #shown > 36 then
		shown = string.sub(shown, 1, 33) .. "…"
	end
	statusPara:SetContent("Webhook committed: " .. shown)
end)

win:OnFlagChanged("Esp", function(value)
	visuals:SetBadge(value and "on" or nil)
end)

win:OnFlagChanged("PanicKey", function()
	if statusPara then
		statusPara:SetContent("Panic key is now " .. Sable.Util.keyLabel(win:Get("PanicKey")) .. ".")
	end
end)

-- Imperative equivalents of the declarative rules above:
--   win:GetElement("SilentAim"):SetVisible(false)     -- hide a row
--   win:GetElement("Speed"):SetLocked(true, "reason") -- lock a row with a tooltip
--   win:RefreshDeps()                                 -- re-evaluate after external flag writes

-- ── first run ────────────────────────────────────────────────────────────────
statusPara:SetContent({
	"Sable " .. Sable.Version .. " showcase is ready.",
	"Press Ctrl+K to search, or edit any control to autosave.",
})

win:Notify({
	Kind = "success",
	Title = "Showcase ready",
	Content = "Ctrl+K opens the palette · Ctrl+S saves",
	Duration = 3.2,
	Sticky = false,
})

-- Keep a reference so the demo state is inspectable from the executor console:
-- state, win, Sable (e.g. `Sable.Util.setClipboard(win:Configs():Export())`).
_G.SableShowcase = { win = win, Sable = Sable, state = state }
