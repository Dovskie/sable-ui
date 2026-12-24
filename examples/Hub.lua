-- Sable · examples/Hub.lua
-- A realistic multi-tab hub built on Sable v1.0: live player list, combat,
-- movement (walkspeed/jump power), visuals, profiles, panic key, keybinds,
-- palette commands, toasts, dialogs and the built-in "Sable" tab.
--
-- How to run: execute this file with an executor. It loads dist/Sable.lua from
-- the workspace (`Sable.lua` or `dist/Sable.lua`) when readfile exists, else
-- from SOURCE_URL. Safe to re-run: close the previous window first or call
-- Sable:Unload() in the console.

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
		error("[Hub] could not load Sable: " .. tostring(err))
	end
	return fn()
end

local Sable = loadSable()

local Players = game:GetService("Players")
local LocalPlayer = Players.LocalPlayer or Players:FindFirstChildOfClass("Player")

local win = Sable:Window({
	Title = "Sable Hub",
	Subtitle = "example",
	Version = "v" .. Sable.Version,
	Size = UDim2.fromOffset(760, 500),
	Accent = "Signal",
	Skin = "Dark",
	Density = "Comfortable",
	Scale = 1,
	Acrylic = false,
	ToggleKey = Enum.KeyCode.RightControl,
	Config = {
		Folder = "SableHub",
		AutoLoad = "main",
		QuickProfiles = { "main", "legit", "rage" },
	},
})

local state = {
	panicked = false,
	teleports = 0,
	speedOn = true,
	target = nil,
	startedAt = os.clock(),
}

local refreshPlayers
local resetDefaults

-- ── character helpers (all guarded: the player may have no character yet) ────

local function getCharacter()
	if not LocalPlayer then
		return nil
	end
	local ok, char = pcall(function()
		return LocalPlayer.Character
	end)
	if ok and char then
		return char
	end
	return nil
end

local function getHumanoid()
	local char = getCharacter()
	if not char then
		return nil
	end
	local ok, hum = pcall(function()
		return char:FindFirstChildOfClass("Humanoid")
	end)
	if ok then
		return hum
	end
	return nil
end

local function applyWalkSpeed(value)
	local hum = getHumanoid()
	if hum then
		pcall(function()
			hum.WalkSpeed = tonumber(value) or 16
		end)
	end
end

local function applyJumpPower(value)
	local hum = getHumanoid()
	if hum then
		pcall(function()
			if hum.UseJumpPower == false and hum.JumpHeight ~= nil then
				hum.JumpHeight = math.max(1, (tonumber(value) or 50) / 5)
			else
				hum.JumpPower = tonumber(value) or 50
			end
		end)
	end
end

local function getPlayerRoot(player)
	if not player then
		return nil
	end
	local char = nil
	pcall(function()
		char = player.Character
	end)
	if not char then
		return nil
	end
	local root = nil
	pcall(function()
		root = char:FindFirstChild("HumanoidRootPart")
	end)
	return root
end

-- ── player list ─────────────────────────────────────────────────────────────

local function otherPlayers()
	local out = {}
	local ok, list = pcall(function()
		return Players:GetPlayers()
	end)
	if ok and type(list) == "table" then
		for _, plr in ipairs(list) do
			if plr ~= LocalPlayer then
				out[#out + 1] = plr
			end
		end
	end
	return out
end

local function displayOf(plr)
	local name = tostring(plr.Name)
	local shown = name
	pcall(function()
		if type(plr.DisplayName) == "string" and plr.DisplayName ~= "" and plr.DisplayName ~= plr.Name then
			shown = plr.DisplayName .. " (@" .. name .. ")"
		end
	end)
	return shown
end

local function playerOptions()
	local opts = {}
	for _, plr in ipairs(otherPlayers()) do
		opts[#opts + 1] = { Label = displayOf(plr), Value = plr.Name }
	end
	if #opts == 0 then
		opts[1] = { Label = "No other players yet", Value = "none", Disabled = true }
	end
	return opts
end

-- ── tabs ────────────────────────────────────────────────────────────────────

local home = win:Tab({ Title = "Home", Icon = "layout-dashboard" })
local playersTab = win:Tab({ Title = "Players", Icon = "users" })
local combatTab = win:Tab({ Title = "Combat", Icon = "crosshair" })
local movementTab = win:Tab({ Title = "Movement", Icon = "zap" })
local visualsTab = win:Tab({ Title = "Visuals", Icon = "eye" })
local miscTab = win:Tab({ Title = "Misc", Icon = "sliders-horizontal" })

-- ── Home ────────────────────────────────────────────────────────────────────

local homeIntro = home:Section("Welcome")
homeIntro:Paragraph({
	Title = "Sable Hub example",
	Content = {
		"Every tab here is real Sable API: flags, dependencies, locks, keybinds and configs.",
		"Press Ctrl+K to search all tabs and rows; Ctrl+1..9 switches tabs.",
		"The last tab is the built-in Sable panel (theme, configs, errors, about).",
	},
})
homeIntro:Tag({ Title = "Build", Text = Sable.Version })
homeIntro:Tag({ Title = "Profile", Text = win:Configs().active or "main" })

local liveStatus = home:Section("Live status"):Paragraph({
	Title = "Status",
	Content = { "Booting hub…" },
})

local homeQuick = home:Section("Quick actions")
homeQuick:Button({
	Title = "Refresh player list",
	Desc = "Re-reads Players:GetPlayers() into the target dropdown",
	Style = "ghost",
	Icon = "refresh-cw",
	Callback = function()
		refreshPlayers()
		win:Notify({
			Kind = "info",
			Title = "Players refreshed",
			Content = #otherPlayers() .. " other player(s) in this server",
			Duration = 1.8,
			Sticky = false,
		})
	end,
})
homeQuick:Button({
	Title = "Copy active profile share code",
	Desc = "sable://<base64 JSON> · paste into another server",
	Style = "ghost",
	Icon = "copy",
	Callback = function()
		local ok, code = pcall(function()
			return win:Configs():Export()
		end)
		if ok and type(code) == "string" and code ~= "" then
			if Sable.Util.setClipboard(code) then
				win:Notify({ Kind = "success", Title = "Share code copied", Content = #code .. " characters", Duration = 2.2, Sticky = false })
			else
				win:Notify({ Kind = "warn", Title = "Clipboard unavailable", Content = "setclipboard is missing", Duration = 2.4, Sticky = false })
			end
		else
			win:Notify({ Kind = "error", Title = "Export failed", Content = "no active profile to export", Duration = 2.6, Sticky = false })
		end
	end,
})
homeQuick:Button({
	Title = "Open command palette",
	Desc = "Same as Ctrl+K",
	Style = "primary",
	Icon = "search",
	Callback = function()
		win:OpenPalette()
	end,
})

-- ── Players ─────────────────────────────────────────────────────────────────

local playersSection = playersTab:Section("Target")
playersSection:Paragraph({
	Content = {
		"The player dropdown refreshes on join/leave. Teleport uses the target's HumanoidRootPart.",
		"On touch devices, tap the dropdown and rows are larger for fingers.",
	},
})

local targetDropdown = playersSection:Dropdown({
	Title = "Target player",
	Desc = "Excludes you · disabled when empty",
	Options = playerOptions(),
	Searchable = true,
	Default = nil,
	Callback = function(value)
		state.target = value
		if value and value ~= "none" then
			liveStatus:SetContent("Target set to " .. tostring(value) .. ".")
		end
	end,
})

local teleportToggle = playersSection:Toggle({
	Title = "Allow teleport",
	Desc = "Must be on for the teleport buttons",
	Flag = "AllowTeleport",
	Default = true,
	Keybind = "T",
})

local teleportButton = playersSection:Button({
	Title = "Teleport to target",
	Desc = "Moves your HumanoidRootPart beside the target",
	Style = "primary",
	Icon = "compass",
	Callback = function()
		if state.panicked then
			liveStatus:SetContent("Panic is held — teleport blocked.")
			return
		end
		local name = state.target or targetDropdown:Get()
		if not name or name == "none" then
			win:Notify({ Kind = "warn", Title = "No target", Content = "Pick a player first", Duration = 2.2, Sticky = false })
			return
		end
		local plr = Players:FindFirstChild(tostring(name))
		if not plr then
			win:Notify({ Kind = "warn", Title = "Target left", Content = tostring(name) .. " is no longer here", Duration = 2.4, Sticky = false })
			refreshPlayers()
			return
		end
		local myRoot = getPlayerRoot(LocalPlayer)
		local theirRoot = getPlayerRoot(plr)
		if not myRoot or not theirRoot then
			win:Notify({ Kind = "warn", Title = "Missing character", Content = "Respawn and try again", Duration = 2.4, Sticky = false })
			return
		end
		local ok, err = pcall(function()
			myRoot.CFrame = theirRoot.CFrame * CFrame.new(0, 1, 4)
		end)
		if ok then
			state.teleports = state.teleports + 1
			win:Notify({
				Kind = "success",
				Title = "Teleported",
				Content = tostring(plr.Name) .. " · " .. state.teleports .. " total",
				Duration = 2,
				Sticky = false,
			})
		else
			win:Notify({ Kind = "error", Title = "Teleport failed", Content = tostring(err), Duration = 2.8, Sticky = false })
		end
	end,
})
teleportButton:SetLocked(false)

local playersActions = playersTab:Section("Player actions")
playersActions:Button({
	Title = "Copy target name",
	Desc = "Copies the Player.UserId instead of the display name",
	Style = "ghost",
	Icon = "copy",
	Callback = function()
		local name = state.target or targetDropdown:Get()
		local plr = name and Players:FindFirstChild(tostring(name))
		if not plr then
			win:Notify({ Kind = "warn", Title = "No target", Content = "Pick a player first", Duration = 2.2, Sticky = false })
			return
		end
		local uid = tostring(plr.UserId)
		if Sable.Util.setClipboard(uid) then
			win:Notify({ Kind = "success", Title = "User ID copied", Content = tostring(plr.Name) .. " · " .. uid, Duration = 2, Sticky = false })
		else
			win:Notify({ Kind = "warn", Title = "Clipboard unavailable", Content = uid, Duration = 2.2, Sticky = false })
		end
	end,
})
playersActions:Button({
	Title = "Copy target profile URL",
	Desc = "roblox.com/users/<id>/profile copied to your clipboard",
	Style = "ghost",
	Icon = "globe",
	Callback = function()
		local name = state.target or targetDropdown:Get()
		local plr = name and Players:FindFirstChild(tostring(name))
		if not plr then
			win:Notify({ Kind = "warn", Title = "No target", Content = "Pick a player first", Duration = 2.2, Sticky = false })
			return
		end
		local url = "https://www.roblox.com/users/" .. tostring(plr.UserId) .. "/profile"
		Sable.Util.setClipboard(url)
		win:Notify({ Kind = "info", Title = "Profile URL copied", Content = tostring(plr.Name) .. " · paste in a browser", Duration = 2.6, Sticky = false })
	end,
})

-- ── Combat ──────────────────────────────────────────────────────────────────

local aimSection = combatTab:Section("Aimbot")
local aimEnabledEl = aimSection:Toggle({
	Title = "Enabled",
	Desc = "Master switch · bound to RightShift",
	Flag = "AimEnabled",
	Default = false,
	Keybind = "RightShift",
	Callback = function(value)
		if not value then
			liveStatus:SetContent("Aimbot disabled.")
		else
			liveStatus:SetContent("Aimbot enabled — tune FOV and smoothness.")
		end
	end,
})
aimSection:Slider({
	Title = "FOV",
	Desc = "Field of view in degrees",
	Flag = "AimFov",
	Min = 10,
	Max = 360,
	Default = 120,
	Step = 5,
	Suffix = " deg",
	DependsOn = { AimEnabled = true },
	Locked = function(flags)
		return flags.SafeMode == true or state.panicked
	end,
	LockedTitle = "Safe mode or panic blocks aim changes",
})
aimSection:Dropdown({
	Title = "Hit part",
	Desc = "Where the aim target is resolved",
	Flag = "AimPart",
	Options = { "Head", "UpperTorso", "Torso", "Random" },
	Default = "Head",
	DependsOn = { AimEnabled = true },
})
aimSection:Slider({
	Title = "Smoothness",
	Desc = "Lower is snappier, higher is smoother",
	Flag = "AimSmooth",
	Min = 0.05,
	Max = 1,
	Default = 0.25,
	Step = 0.05,
	Suffix = "×",
	DependsOn = { AimEnabled = true },
})
aimSection:Toggle({
	Title = "Wall check",
	Desc = "Skip targets behind cover",
	Flag = "AimWallCheck",
	Default = true,
	DependsOn = { AimEnabled = true },
})
aimSection:Toggle({
	Title = "Silent aim",
	Desc = "Hidden while aimbot is off (Visible predicate)",
	Flag = "AimSilent",
	Default = false,
	Visible = function(flags)
		return flags.AimEnabled == true
	end,
})

local triggerSection = combatTab:Section("Triggerbot")
triggerSection:Toggle({
	Title = "Enabled",
	Desc = "Auto-fire when the crosshair is on a target",
	Flag = "TriggerOn",
	Default = false,
	Keybind = "E",
})
triggerSection:Slider({
	Title = "Delay",
	Desc = "Reaction delay in milliseconds",
	Flag = "TriggerDelay",
	Min = 0,
	Max = 500,
	Default = 80,
	Step = 10,
	Suffix = " ms",
	DependsOn = { TriggerOn = true },
})
triggerSection:Dropdown({
	Title = "Mode",
	Flag = "TriggerMode",
	Options = { "Hold", "Tap", "Burst" },
	Default = "Tap",
	DependsOn = { TriggerOn = true },
})

-- ── Movement ────────────────────────────────────────────────────────────────

local speedSection = movementTab:Section("Speed")
local speedEnabledEl = speedSection:Toggle({
	Title = "Speed override",
	Desc = "Applies WalkSpeed whenever this is on",
	Flag = "SpeedOn",
	Default = true,
	Callback = function(value)
		state.speedOn = value and true or false
		if state.speedOn then
			applyWalkSpeed(win:Get("WalkSpeed"))
		else
			applyWalkSpeed(16)
		end
	end,
})
local speedSlider = speedSection:Slider({
	Title = "Walk speed",
	Desc = "Studs per second",
	Flag = "WalkSpeed",
	Min = 8,
	Max = 250,
	Default = 32,
	Step = 1,
	Suffix = " studs/s",
	DependsOn = { SpeedOn = true },
	Locked = function(flags)
		return flags.SafeMode == true or state.panicked
	end,
	LockedTitle = "Turn Safe mode / panic off to change speed",
	Callback = function(value)
		if state.speedOn and not state.panicked and win:Get("SafeMode") ~= true then
			applyWalkSpeed(value)
		end
	end,
})

local jumpSection = movementTab:Section("Jump")
jumpSection:Toggle({
	Title = "Jump override",
	Desc = "Applies jump power while on",
	Flag = "JumpOn",
	Default = false,
})
jumpSection:Slider({
	Title = "Jump power",
	Flag = "JumpPower",
	Min = 50,
	Max = 300,
	Default = 50,
	Step = 5,
	Suffix = " power",
	DependsOn = { JumpOn = true },
	Callback = function(value)
		if win:Get("JumpOn") then
			applyJumpPower(value)
		end
	end,
})

local movementUtil = movementTab:Section("Recovery")
movementUtil:Button({
	Title = "Reset character",
	Desc = "Respawns your avatar after confirmation",
	Style = "danger",
	Icon = "rotate-ccw",
	Confirm = {
		Title = "Reset character?",
		Content = "Your character will respawn at the spawn point.",
		Danger = true,
		ConfirmText = "Reset",
	},
	Callback = function()
		local hum = getHumanoid()
		if hum then
			pcall(function()
				hum.Health = 0
			end)
			win:Notify({ Kind = "success", Title = "Character reset", Content = "Respawning…", Duration = 1.8, Sticky = false })
		else
			win:Notify({ Kind = "warn", Title = "No humanoid", Content = "Character is not loaded", Duration = 2, Sticky = false })
		end
	end,
})
movementUtil:Button({
	Title = "Resync speed now",
	Desc = "Re-applies WalkSpeed from the current flag",
	Style = "ghost",
	Icon = "refresh-cw",
	Callback = function()
		if state.speedOn then
			applyWalkSpeed(win:Get("WalkSpeed"))
			win:Notify({ Kind = "info", Title = "Speed applied", Content = tostring(win:Get("WalkSpeed")) .. " studs/s", Duration = 1.8, Sticky = false })
		else
			win:Notify({ Kind = "info", Title = "Speed override is off", Content = "Enabled it first", Duration = 1.8, Sticky = false })
		end
	end,
})

-- ── Visuals ─────────────────────────────────────────────────────────────────

local espSection = visualsTab:Section("ESP")
local espEnabledEl = espSection:Toggle({
	Title = "Enabled",
	Desc = "Draw target overlays",
	Flag = "EspOn",
	Default = true,
	Keybind = "F2",
})
espSection:Dropdown({
	Title = "Box style",
	Flag = "EspStyle",
	Options = { "Corner", "Full", "Brackets" },
	Default = "Corner",
	DependsOn = { EspOn = true },
})
espSection:Colorpicker({
	Title = "Box color",
	Desc = "Alpha enabled for glow",
	Flag = "EspColor",
	Default = Color3.fromHex("#FF8A3D"),
	Transparency = true,
	DependsOn = { EspOn = true },
})
espSection:Slider({
	Title = "Refresh rate",
	Desc = "Lower this if frames drop",
	Flag = "EspRate",
	Min = 1,
	Max = 30,
	Default = 12,
	Step = 1,
	Suffix = " hz",
	DependsOn = { EspOn = true },
})
espSection:Toggle({
	Title = "Show names",
	Flag = "EspNames",
	Default = true,
	DependsOn = { EspOn = true },
})
espSection:Toggle({
	Title = "Show health",
	Flag = "EspHealth",
	Default = true,
	DependsOn = { EspOn = true },
})
espSection:Toggle({
	Title = "Tracers",
	Flag = "EspTracers",
	Default = false,
	DependsOn = { EspOn = true },
})

local visualsCards = visualsTab:Section("Cards")
visualsCards:Colorpicker({
	Title = "Accent preview",
	Desc = "Standalone picker · saves with the profile",
	Flag = "CardColor",
	Default = Color3.fromHex("#7C6CFF"),
	Transparency = false,
})
visualsCards:Toggle({
	Title = "Compact labels",
	Desc = "Shorter text under each card",
	Flag = "CardCompact",
	Default = false,
})

-- ── Misc ────────────────────────────────────────────────────────────────────

local profilesSection = miscTab:Section("Profiles")
profilesSection:Paragraph({
	Title = "Saved per game",
	Content = {
		"The active profile autosaves 0.4 s after the last change and on close.",
		"Ctrl+S forces an immediate save; the built-in Sable tab manages profiles.",
	},
})
profilesSection:Button({
	Title = "Save now",
	Style = "primary",
	Icon = "save",
	Callback = function()
		win:SaveNow()
		win:Notify({ Kind = "success", Title = "Saved", Content = win:Configs().active or "main", Duration = 1.8, Sticky = false })
	end,
})
profilesSection:Button({
	Title = "Reset hub defaults",
	Desc = "Resets the demo flags with a confirm dialog",
	Style = "danger",
	Icon = "rotate-ccw",
	Confirm = {
		Title = "Reset all demo flags?",
		Content = "Every flag on this hub returns to its default value.",
		Danger = true,
		ConfirmText = "Reset",
	},
	Callback = function()
		resetDefaults()
		win:Notify({ Kind = "success", Title = "Defaults restored", Content = "Hub flags reset", Duration = 2, Sticky = false })
	end,
})

local safetySection = miscTab:Section("Safety")
local safetyToggle = safetySection:Toggle({
	Title = "Safe mode",
	Desc = "Locks speed, aim FOV and teleport actions",
	Flag = "SafeMode",
	Default = false,
})
safetySection:Keybind({
	Title = "Panic key",
	Desc = "Hold mode · locks movement/aim · Esc cancels capture",
	Flag = "PanicKey",
	Default = "F8",
	Mode = "Hold",
	OnState = function(down)
		state.panicked = down and true or false
		win:RefreshDeps()
		liveStatus:SetContent(state.panicked and "Panic key held — actions blocked." or "Panic released.")
		if not state.panicked and state.speedOn then
			applyWalkSpeed(win:Get("WalkSpeed"))
		end
	end,
})

local windowSection = miscTab:Section("Window")
windowSection:Toggle({
	Title = "Autoload last profile",
	Desc = "Loads the last profile when a window is created",
	Flag = "__hub_autoload",
	Default = win.settings:Get("autoload") ~= false,
	Callback = function(value)
		win:SetAutoload(value)
	end,
})
windowSection:Button({
	Title = "Minimize to pill",
	Desc = "Restore with the pill, toggle key or Ctrl+K",
	Style = "ghost",
	Icon = "minus",
	Callback = function()
		win:Minimize()
	end,
})
windowSection:Button({
	Title = "Copy diagnostics",
	Desc = "Window size, scale and touch layout mode",
	Style = "ghost",
	Icon = "clipboard-copy",
	Callback = function()
		local text = string.format(
			"Sable %s · %dx%d @%.2f · touch=%s · players=%d",
			Sable.Version,
			win.designW,
			win.designH,
			win.scale or 1,
			tostring(win.touch == true),
			#otherPlayers()
		)
		if Sable.Util.setClipboard(text) then
			win:Notify({ Kind = "success", Title = "Diagnostics copied", Content = text, Duration = 2.4, Sticky = false })
		else
			win:Notify({ Kind = "info", Title = "Diagnostics", Content = text, Duration = 3, Sticky = false })
		end
	end,
})

-- ── player list refresh wiring ──────────────────────────────────────────────

refreshPlayers = function()
	-- SetOptions keeps the current pick when it still exists and selects the first
	-- valid option otherwise; it does not dirty the config because the row has no Flag.
	targetDropdown:SetOptions(playerOptions())
	local chosen = targetDropdown:Get()
	if chosen == "none" or chosen == nil then
		state.target = nil
	else
		state.target = chosen
	end
end

pcall(function()
	Players.PlayerAdded:Connect(function(plr)
		if plr ~= LocalPlayer then
			refreshPlayers()
			liveStatus:SetContent(tostring(plr.Name) .. " joined the server.")
		end
	end)
	Players.PlayerRemoving:Connect(function(plr)
		if plr ~= LocalPlayer then
			refreshPlayers()
			liveStatus:SetContent(tostring(plr.Name) .. " left the server.")
		end
	end)
end)

refreshPlayers()

-- ── palette commands ────────────────────────────────────────────────────────

resetDefaults = function()
	local defaults = {
		AllowTeleport = true,
		AimEnabled = false,
		AimFov = 120,
		AimPart = "Head",
		AimSmooth = 0.25,
		AimWallCheck = true,
		AimSilent = false,
		TriggerOn = false,
		TriggerDelay = 80,
		TriggerMode = "Tap",
		SpeedOn = true,
		WalkSpeed = 32,
		JumpOn = false,
		JumpPower = 50,
		EspOn = true,
		EspStyle = "Corner",
		EspRate = 12,
		EspNames = true,
		EspHealth = true,
		EspTracers = false,
		CardColor = Color3.fromHex("#7C6CFF"),
		CardCompact = false,
		SafeMode = false,
	}
	for flag, value in pairs(defaults) do
		win:Set(flag, value)
	end
	win:GetElement("EspColor"):Set(Color3.fromHex("#FF8A3D"), true, 0)
	refreshPlayers()
end

win:AddCommand({
	Title = "Hub: Refresh player list",
	Category = "Hub",
	Icon = "refresh-cw",
	Keywords = { "players", "refresh", "list" },
	Run = function()
		refreshPlayers()
	end,
})
win:AddCommand({
	Title = "Hub: Teleport to target",
	Category = "Hub",
	Icon = "compass",
	Keywords = { "tp", "teleport", "target" },
	Run = function()
		teleportButton:Invoke()
	end,
})
win:AddCommand({
	Title = "Hub: Reset demo defaults",
	Category = "Hub",
	Icon = "rotate-ccw",
	Keywords = { "reset", "defaults" },
	Run = function()
		resetDefaults()
	end,
})
win:AddCommand({
	Title = "Hub: Show status",
	Category = "Hub",
	Icon = "clock",
	Keywords = { "info", "uptime", "status" },
	Run = function(w)
		w:Notify({
			Kind = "info",
			Title = "Hub status",
			Content = string.format(
				"%.0f s uptime · %d teleports · %d other players",
				os.clock() - state.startedAt,
				state.teleports,
				#otherPlayers()
			),
			Duration = 2.4,
			Sticky = false,
		})
	end,
})
win:AddCommand({
	Title = "Hub: Copy active share code",
	Category = "Hub",
	Icon = "copy",
	Keywords = { "share", "export", "profile" },
	Run = function()
		local code = win:Configs():Export()
		if code and Sable.Util.setClipboard(code) then
			win:Notify({ Kind = "success", Title = "Share code copied", Content = #code .. " characters", Duration = 2, Sticky = false })
		end
	end,
})

-- ── keybinds ────────────────────────────────────────────────────────────────

win:Bind("Ctrl+Shift+T", function()
	teleportButton:Invoke()
end)
win:Bind("Ctrl+Shift+M", function()
	win:Minimize()
end)

-- ── flag listeners ──────────────────────────────────────────────────────────

win:OnFlagChanged("AimEnabled", function(value)
	combatTab:SetBadge(value and "on" or nil)
	liveStatus:SetContent(value and "Aimbot enabled." or "Aimbot disabled.")
end)
win:OnFlagChanged("EspOn", function(value)
	visualsTab:SetBadge(value and "on" or nil)
end)
win:OnFlagChanged("SpeedOn", function(value)
	movementTab:SetBadge(value and "on" or nil)
end)
win:OnFlagChanged("SafeMode", function(value)
	liveStatus:SetContent(value and "Safe mode is ON — speed and aim are locked." or "Safe mode is OFF.")
end)
win:OnFlagChanged("WalkSpeed", function(value)
	if state.speedOn and not state.panicked and win:Get("SafeMode") ~= true then
		applyWalkSpeed(value)
	end
end)

-- Lock the teleport button while safe mode / panic is active.
win:OnFlagChanged("SafeMode", function(value)
	if value then
		teleportButton:SetLocked(true, "Safe mode is ON")
	elseif not state.panicked then
		teleportButton:SetLocked(false)
	end
end)

-- Apply initial flags once the window finished its deferred load.
task.defer(function()
	if state.speedOn and not state.panicked then
		applyWalkSpeed(win:Get("WalkSpeed"))
	end
	if win:Get("JumpOn") then
		applyJumpPower(win:Get("JumpPower"))
	end
	if win:Get("SafeMode") == true then
		teleportButton:SetLocked(true, "Safe mode is ON")
	end
	liveStatus:SetContent({
		"Sable Hub is ready.",
		"Players online: " .. #otherPlayers() .. " (excluding you).",
		"Ctrl+K opens the palette · Ctrl+S saves · F8 is panic.",
	})
	win:Notify({
		Kind = "success",
		Title = "Sable Hub loaded",
		Content = "Ctrl+K palette · Ctrl+1..9 tabs · F8 panic",
		Duration = 3.2,
		Sticky = false,
	})
end)

-- Expose the hub for the executor console (inspect or drive it):
--   SableHub.win:Set("WalkSpeed", 64)
--   SableHub.win:Configs():Export()
_G.SableHub = {
	win = win,
	Sable = Sable,
	state = state,
	refreshPlayers = refreshPlayers,
	applyWalkSpeed = applyWalkSpeed,
	applyJumpPower = applyJumpPower,
	resetDefaults = resetDefaults,
	playersTab = playersTab,
	combatTab = combatTab,
	movementTab = movementTab,
	visualsTab = visualsTab,
	miscTab = miscTab,
	teleportButton = teleportButton,
	speedSlider = speedSlider,
	safetyToggle = safetyToggle,
	aimEnabledEl = aimEnabledEl,
	espEnabledEl = espEnabledEl,
	speedEnabledEl = speedEnabledEl,
	targetDropdown = targetDropdown,
}
