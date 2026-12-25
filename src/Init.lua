-- Sable · Init.lua
-- Public entry points + the built-in "Sable" tab (interface, configs, errors, about).

local Util = Sable.Util
local Theme = Sable.Theme
local Icons = Sable.Icons
local ErrorLog = Sable.ErrorLog
-- Keep the class table: `Sable.Window` below is replaced by the public constructor function.
local Window = Sable.Window

Sable.Version = "1.2.0"
Sable.Windows = Sable.Windows or {}
Sable.NotifyOnError = true
Sable.Unloaded = false

function Sable:Window(cfg)
	return Window.new(cfg or {})
end

function Sable:CreateWindow(cfg)
	return Window.new(cfg or {})
end

function Sable:AddIcon(name, assetId)
	if type(name) == "string" and type(assetId) == "string" then
		Icons.add(name, assetId)
	end
end

function Sable:GetWindows()
	return Sable.Windows
end

-- Destroys every open window and flags the library as unloaded.
function Sable:Unload()
	Sable.Unloaded = true
	local list = {}
	for i, win in ipairs(Sable.Windows) do
		list[i] = win
	end
	for i = #list, 1, -1 do
		pcall(list[i].Destroy, list[i])
	end
end

-- ── built-in tab ─────────────────────────────────────────────────────────────

local function formatErrors()
	local entries = ErrorLog:All()
	if #entries == 0 then
		return "No errors recorded."
	end
	local lines = {}
	local shown = math.min(3, #entries)
	for i = 1, shown do
		local entry = entries[i]
		local line = string.format("%s  %s · %s", entry.source, entry.time, entry.message)
		if entry.stack and entry.stack ~= "" then
			local first = string.match(entry.stack, "([^\n]+)") or ""
			if first ~= "" then
				line = line .. "\n   " .. first
			end
		end
		lines[#lines + 1] = line
	end
	if #entries > shown then
		lines[#lines + 1] = string.format("… and %d more", #entries - shown)
	end
	return table.concat(lines, "\n")
end

local function trimmed(value)
	return string.match(tostring(value or ""), "^%s*(.-)%s*$") or ""
end

function Sable.BuildBuiltinTab(win)
	if not win or not win._alive then
		return nil
	end
	local tab = win:Tab({ Title = "Sable", Icon = "settings" })
	win.builtinTab = tab
	if win._lastUserTab == tab then
		win._lastUserTab = nil
	end

	local function profileOptions()
		local list = win.config:List()
		local active = win.config.active
		local has = false
		for _, name in ipairs(list) do
			if name == active then
				has = true
				break
			end
		end
		if not has and active then
			list[#list + 1] = active
		end
		if #list == 0 then
			list[1] = "main"
		end
		return list
	end

	-- ── Interface ────────────────────────────────────────────────────────────
	local iface = tab:Section("Interface")

	local accentNames = Theme:AccentNames()
	local currentAccent = Theme.accents[Theme.accentIndex] and Theme.accents[Theme.accentIndex].name or "Signal"

	local accentEl = iface:Dropdown({
		Title = "Accent",
		Desc = "Signal color for active controls and highlights",
		Options = accentNames,
		Default = currentAccent,
		Flag = "__sable_accent",
		Callback = function(value)
			win:SetAccent(value)
		end,
	})
	local skinEl = iface:Dropdown({
		Title = "Skin",
		Desc = "Graphite for night, Paper for daylight",
		Options = Theme.skins,
		Default = Theme.skin,
		Flag = "__sable_skin",
		Callback = function(value)
			win:SetSkin(value)
		end,
	})
	local densityEl = iface:Dropdown({
		Title = "Density",
		Desc = "Row height · Comfortable 46px, Compact 38px",
		Options = Theme.densities,
		Default = Theme.density,
		Flag = "__sable_density",
		Callback = function(value)
			win:SetDensity(value)
		end,
	})
	iface:Slider({
		Title = "UI scale",
		Desc = "Zoom the whole window from 0.75× to 1.25×",
		Min = 0.75,
		Max = 1.25,
		Step = 0.05,
		Default = win.userScale or win.scale,
		Suffix = "×",
		Width = 110,
		Flag = "__sable_scale",
		Callback = function(value)
			win:SetScale(value)
		end,
	})
	iface:Toggle({
		Title = "Acrylic",
		Desc = win.acrylicSupported and "Translucent backdrop with a live blur behind the window" or "BlurEffect is unavailable in this environment",
		Default = win.acrylic == true,
		Locked = not win.acrylicSupported,
		LockedTitle = "BlurEffect unavailable",
		Flag = "__sable_acrylic",
		Callback = function(value)
			win:SetAcrylic(value)
		end,
	})
	iface:Keybind({
		Title = "Toggle key",
		Desc = "Show or hide Sable from anywhere · ignored while typing",
		Default = win.toggleKey,
		Mode = "Toggle",
		Flag = "__sable_togglekey",
		Callback = function(value)
			win:SetToggleKey(value)
		end,
	})

	-- ── Configs ──────────────────────────────────────────────────────────────
	local configs = tab:Section("Configs")

	local profileEl = configs:Dropdown({
		Title = "Profile",
		Desc = "Active profile · one folder per game",
		Options = profileOptions(),
		Default = win.config.active,
		Flag = "__sable_profile",
		Callback = function(value)
			if value ~= win.config.active or not win.config:Exists(value) then
				win:SwitchProfile(value, { Preview = true })
			end
		end,
	})

	local function notifyResult(ok, value, okTitle, failTitle)
		if ok then
			win:Notify({ Kind = "success", Title = okTitle, Content = tostring(value or ""), Duration = 2.2, Sticky = false })
		else
			win:Notify({ Kind = "warn", Title = failTitle, Content = tostring(value or "unknown error"), Duration = 2.8, Sticky = false })
		end
	end

	configs:Button({
		Title = "Save",
		Desc = "Write current values to the active profile now · Ctrl+S",
		ButtonText = "Save",
		Style = "primary",
		Icon = "save",
		Callback = function()
			win:SaveNow()
		end,
	})

	configs:Button({
		Title = "Reload",
		Desc = "Preview which values will change, then re-apply the saved profile",
		ButtonText = "Reload",
		Icon = "rotate-ccw",
		Callback = function()
			win:PromptReloadProfile()
		end,
	})

	configs:Button({
		Title = "New profile",
		Desc = "Save the current values under a new name and switch to it",
		ButtonText = "New",
		Icon = "plus",
		Callback = function()
			win:Dialog({
				Title = "New profile",
				Content = "The current values are saved under the new name, which becomes the active profile.",
				Icon = "plus",
				Input = { Placeholder = "profile name", Default = "" },
				ConfirmText = "Create",
				OnConfirm = function(value)
					local name = trimmed(value)
					if name == "" then
						win:Notify({ Kind = "warn", Title = "Name required", Content = "Enter a profile name", Duration = 2, Sticky = false })
						return
					end
					if win.config:Exists(name) then
						win:Notify({ Kind = "warn", Title = "Profile exists", Content = "Pick another name or switch to it instead", Duration = 2.4, Sticky = false })
						return
					end
					local ok, count = win.config:Save(name)
					if ok then
						win:Notify({ Kind = "success", Title = "Profile created", Content = string.format("%s · %d elements", win.config.active, tonumber(count) or 0), Duration = 2.2, Sticky = false })
					else
						notifyResult(false, count, "Profile created", "Could not save profile")
					end
				end,
			})
		end,
	})

	configs:Button({
		Title = "Duplicate profile",
		Desc = "Copy the active profile under a new name",
		ButtonText = "Copy",
		Icon = "copy",
		Callback = function()
			win:Dialog({
				Title = "Duplicate profile",
				Content = "Copy " .. win.config.active .. " to a new profile.",
				Icon = "copy",
				Input = { Placeholder = "new name", Default = win.config.active .. "-copy" },
				ConfirmText = "Duplicate",
				OnConfirm = function(value)
					local ok, res = win.config:Duplicate(win.config.active, value)
					notifyResult(ok, res, "Profile duplicated", "Could not duplicate")
				end,
			})
		end,
	})

	configs:Button({
		Title = "Rename profile",
		Desc = "Rename the active profile",
		ButtonText = "Rename",
		Icon = "pencil",
		Callback = function()
			win:Dialog({
				Title = "Rename profile",
				Content = "Rename " .. win.config.active .. ".",
				Icon = "pencil",
				Input = { Placeholder = "new name", Default = win.config.active },
				ConfirmText = "Rename",
				OnConfirm = function(value)
					local ok, res = win.config:Rename(win.config.active, value)
					notifyResult(ok, ok and (res or "") or res, "Profile renamed", "Could not rename")
				end,
			})
		end,
	})

	configs:Button({
		Title = "Delete profile",
		Desc = "Remove the active profile from this game's folder",
		ButtonText = "Delete",
		Style = "danger",
		Icon = "trash-2",
		Confirm = {
			Title = "Delete active profile?",
			Content = "This permanently removes the active profile file for this game. Other profiles are untouched.",
			Danger = true,
			ConfirmText = "Delete",
		},
		Callback = function()
			local name = win.config.active
			local ok, err = win.config:Delete(name)
			if ok then
				win:Notify({ Kind = "success", Title = "Profile deleted", Content = name, Duration = 2.2, Sticky = false })
			else
				notifyResult(false, err, "Profile deleted", "Could not delete")
			end
		end,
	})

	configs:Button({
		Title = "Copy share code",
		Desc = "Export the active profile as a sable:// string to the clipboard",
		ButtonText = "Copy code",
		Icon = "clipboard-copy",
		Callback = function()
			local code, err = win.config:Export()
			if not code then
				notifyResult(false, err, "Share code copied", "Export failed")
				return
			end
			if Util.setClipboard(code) then
				win:Notify({ Kind = "success", Title = "Share code copied", Content = "Profile: " .. win.config.active .. string.format(" · %d characters", #code), Duration = 2.4, Sticky = false })
			else
				win:Notify({ Kind = "warn", Title = "Clipboard unavailable", Content = "This executor does not expose setclipboard", Duration = 3, Sticky = false })
			end
		end,
	})

	configs:Button({
		Title = "Import share code",
		Desc = "Paste a sable:// code, preview matching elements, then apply",
		ButtonText = "Import code",
		Icon = "clipboard-paste",
		Callback = function()
			local clip = Util.getClipboard()
			if type(clip) == "string" then
				clip = trimmed(clip)
				if string.sub(string.lower(clip), 1, 8) ~= "sable://" then
					clip = ""
				end
			else
				clip = ""
			end
			win:Dialog({
				Title = "Import share code",
				Content = "Paste a sable:// share code. Only values for flags that exist in this window are applied — nothing is executed.",
				Icon = "clipboard-paste",
				Input = { Placeholder = "sable://…", Default = clip },
				ConfirmText = "Preview",
				OnConfirm = function(text)
					local preview, err = win.config:Preview(text)
					if not preview then
						win:Notify({ Kind = "error", Title = "Invalid share code", Content = tostring(err or "could not read code"), Duration = 3, Sticky = false })
						return
					end
					local body = string.format("Profile \"%s\": %d of %d values match elements in this window; %d will change.", preview.name, preview.count, preview.total, preview.changed or 0)
					local diffText = Sable.Config.FormatChanges(preview.changes, 5)
					if diffText ~= "" then
						body = body .. "\n" .. diffText
					elseif (preview.count or 0) > 0 then
						body = body .. "\nNo values differ from current settings."
					end
					if (preview.total or 0) > (preview.count or 0) then
						body = body .. string.format("\n%d values have no matching element here.", preview.total - preview.count)
					end
					body = body .. string.format("\nApplying saves it as \"%s\".", preview.name)
					win:Confirm({
						Title = "Apply share code?",
						Content = body,
						Icon = "download",
						ConfirmText = "Apply",
						OnConfirm = function()
							local ok, applied, skipped, appliedName = win.config:Apply(text, { Save = true, Name = preview.name })
							if ok then
								win:Notify({
									Kind = "success",
									Title = "Share code applied",
									Content = string.format("%s · %d applied, %d unmatched", tostring(appliedName or preview.name), tonumber(applied) or 0, tonumber(skipped) or 0),
									Duration = 2.8,
									Sticky = false,
								})
							else
								notifyResult(false, applied, "Share code applied", "Could not apply share code")
							end
						end,
					})
				end,
			})
		end,
	})

	configs:Button({
		Title = "Reset tab",
		Desc = "Return every element in the last tab you viewed to its default value",
		ButtonText = "Reset tab",
		Icon = "rotate-ccw",
		Callback = function()
			win:PromptResetTab()
		end,
	})

	configs:Button({
		Title = "Reset all",
		Desc = "Return every user tab to the values the elements were created with",
		ButtonText = "Reset all",
		Style = "danger",
		Icon = "rotate-ccw",
		Callback = function()
			win:PromptResetAll()
		end,
	})

	configs:Toggle({
		Title = "Autoload",
		Desc = "Load the last profile when Sable is injected",
		Default = win.settings:Get("autoload") ~= false,
		Flag = "__sable_autoload",
		Callback = function(value)
			win:SetAutoload(value)
		end,
	})

	configs:Toggle({
		Title = "Live save",
		Desc = "Auto-save changes ~0.4s after the last edit",
		Default = win.config.autosave == true,
		Flag = "__sable_livesave",
		Callback = function(value)
			win.config:SetAutosave(value)
		end,
	})

	win.RefreshBuiltinConfigs = function()
		if not win._alive then
			return
		end
		if profileEl.alive then
			profileEl:SetOptions(profileOptions())
			profileEl:Set(win.config.active, true)
		end
	end

	-- ── Errors ───────────────────────────────────────────────────────────────
	local errors = tab:Section("Errors")

	local errorPara = errors:Paragraph({
		Title = "Recent errors",
		Content = formatErrors(),
	})

	local copyError = errors:Button({
		Title = "Copy last error",
		Desc = "Source, time, message and up to three traceback lines",
		ButtonText = "Copy",
		Icon = "clipboard-copy",
		Callback = function()
			local entry = ErrorLog:Last()
			if not entry then
				return
			end
			if Util.setClipboard(entry.full) then
				win:Notify({ Kind = "success", Title = "Error copied", Content = entry.source .. " · " .. entry.time, Duration = 1.8, Sticky = false })
			else
				win:Notify({ Kind = "warn", Title = "Clipboard unavailable", Content = "This executor does not expose setclipboard", Duration = 2.6, Sticky = false })
			end
		end,
	})

	local clearErrors = errors:Button({
		Title = "Clear history",
		Desc = "Forget the last 20 callback errors",
		ButtonText = "Clear",
		Icon = "trash-2",
		Callback = function()
			ErrorLog:Clear()
		end,
	})

	errors:Paragraph({
		Content = "Callback errors are caught, shown as an error toast (unless Sable.NotifyOnError = false) and kept here — 20 most recent. The traceback is worth reading before reporting a bug.",
	})

	local function refreshErrors()
		if errorPara.alive then
			errorPara:SetContent(formatErrors())
		end
		local count = ErrorLog:Count()
		if copyError.alive then
			copyError:SetLocked(count == 0, "No errors yet")
		end
		if clearErrors.alive then
			clearErrors:SetLocked(count == 0, "No errors yet")
		end
	end
	refreshErrors()

	win:Track(ErrorLog.Changed:Connect(function()
		if win._alive then
			refreshErrors()
		end
	end))

	-- keep theme dropdowns in sync when the theme is changed from the palette or API
	win:Track(Theme.Changed:Connect(function()
		if not win._alive then
			return
		end
		local accentName = Theme.accents[Theme.accentIndex] and Theme.accents[Theme.accentIndex].name or "Signal"
		if accentEl.alive then
			accentEl:Set(accentName, true)
		end
		if skinEl.alive then
			skinEl:Set(Theme.skin, true)
		end
		if densityEl.alive then
			densityEl:Set(Theme.density, true)
		end
	end))

	-- ── About ────────────────────────────────────────────────────────────────
	local about = tab:Section("About")
	about:Paragraph({
		Title = "Sable " .. tostring(Sable.Version),
		Content = "A keyboard-first Roblox UI library: flat divided rows, one signal accent, and a command palette instead of hunting through tabs. Flagged elements are saved per game; share codes only map values onto flags that already exist.",
	})
	about:Divider({ Title = "Shortcuts" })
	about:Paragraph({
		Content = {
			"Ctrl+K — command palette (fuzzy search, Enter runs, ←/→ adjusts sliders)",
			"Ctrl+S — save the active profile now",
			"Ctrl+Shift+N — notification center (or click the bell in the status bar)",
			"Click a slider value — type an exact number, Enter commits, Esc cancels",
			"Right-click an element — Reset to default, Copy flag, Reveal in tab (long-press on touch)",
			"Ctrl+1…9 — switch tab",
			"Esc — close the palette, dialog, menu or popover",
			"↑ ↓ / Tab / Shift+Tab — move through palette results",
			"Toggle key — show or hide the window (change it in Interface)",
		},
	})
	about:Tag({
		Title = "Build",
		Desc = "Single-file bundle generated from src/",
		Text = "v" .. tostring(Sable.Version),
	})

	return tab
end
