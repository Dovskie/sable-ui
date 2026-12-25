<p align="center">
  <img src="docs/assets/hero.png" alt="Sable — Graphite surfaces. One amber signal." width="100%">
</p>

<p align="center">
  <a href="https://github.com/Dovskie/sable-ui/actions/workflows/ci.yml"><img src="https://github.com/Dovskie/sable-ui/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
  <img src="https://img.shields.io/badge/version-1.2.0-FF8A3D?style=flat-square" alt="v1.2.0">
  <img src="https://img.shields.io/badge/Luau-Lua%205.1%20parseable-9BA1AB?style=flat-square" alt="Luau">
  <img src="https://img.shields.io/badge/bundle-31%20modules%20%C2%B7%20341%20KB-9BA1AB?style=flat-square" alt="31 modules · 341 KB">
  <img src="https://img.shields.io/badge/smoke%20tests-175%20passing-4ADE9B?style=flat-square" alt="175 smoke tests passing">
</p>

<p align="center">
  <b>Graphite surfaces. One warm amber signal. Flat hairline-divided rows. A command palette as the primary navigation.</b><br>
  A complete Roblox UI library in a single drop-in Luau file — 10 elements, configs, overlays, touch support.
</p>

<p align="center">
  <a href="#quick-start">Quick start</a> ·
  <a href="#screenshots">Screenshots</a> ·
  <a href="#elements">Elements</a> ·
  <a href="#overlays">Overlays</a> ·
  <a href="#configs-and-persistence">Configs</a> ·
  <a href="#feature-checklist">Features</a>
</p>

---

## Screenshots

<table>
  <tr>
    <td width="50%"><img src="docs/assets/window.png" alt="Sable window — Dashboard tab"><br><sub><b>Window shell</b> — 720×480 default, sidebar rail, status bar, live FPS/ping/config.</sub></td>
    <td width="50%"><img src="docs/assets/palette.png" alt="Sable command palette"><br><sub><b>Command palette</b> (<code>Ctrl+K</code>) — fuzzy search across elements, tabs and actions.</sub></td>
  </tr>
  <tr>
    <td width="50%"><img src="docs/assets/overlays.png" alt="Sable overlays — toasts and dropdown"><br><sub><b>Overlays</b> — stacked toasts with progress, anchored dropdown popover.</sub></td>
    <td width="50%"><img src="docs/assets/components.png" alt="Sable component sheet"><br><sub><b>Components</b> — buttons, toggles, keybinds, sliders, color picker, palette, type scale.</sub></td>
  </tr>
</table>

> Rendered from the design mockup (`design/sable-mockup.html`) with `node design/make-shots.js` — regenerate the images any time the mockup changes.

## Quick start

Host `dist/Sable.lua` (raw URL) and load it:

```lua
local Sable = loadstring(game:HttpGet("https://raw.githubusercontent.com/Dovskie/sable-ui/main/dist/Sable.lua"))()

local win = Sable:Window({
    Title = "My Script",
    Subtitle = game:GetService("Players").LocalPlayer.DisplayName,
    Version = "v" .. Sable.Version,
    Size = UDim2.fromOffset(720, 480),
    Accent = "Signal",              -- Signal | Mint | Iris | Rose | Ice | Mono
    Skin = "Dark",                  -- Dark | Light
    Density = "Comfortable",        -- Comfortable (46px rows) | Compact (38px)
    Scale = 1,                      -- 0.75 – 1.25
    Acrylic = false,                -- optional Lighting BlurEffect when supported
    ToggleKey = Enum.KeyCode.RightControl,
    Config = {
        Folder = "Sable",
        AutoLoad = "main",          -- profile name, or false to disable autoload
        QuickProfiles = { "main", "alt" },
    },
})

local main = win:Tab({ Title = "Main", Icon = "layout-dashboard" })
local farm = main:Section("Auto farm")
farm:Toggle({ Title = "Kill Aura", Desc = "Hit mobs in radius", Flag = "KillAura", Default = true, Keybind = "F5" })
farm:Slider({ Title = "Radius", Min = 1, Max = 100, Default = 28, Suffix = " studs", Flag = "Radius" })
farm:Dropdown({ Title = "Weapon", Options = { "Dark Blade", "Saber", "Fist" }, Flag = "Weapon" })
farm:Button({ Title = "Teleport", Style = "primary", Icon = "zap", Callback = function() end })
```

Or, from an executor workspace with `readfile`: `loadstring(readfile("dist/Sable.lua"))()`.

Every element with a `Flag` is indexed by the command palette and auto-saved/loaded by the config store.

### Repository map

| | |
|---|---|
| **Design spec** | `design/README.md` · mockup: `design/sable-mockup.html` |
| **Roadmap** | `design/FEATURE-RESEARCH.md` |
| **Bundle** | `dist/Sable.lua` (31 source modules, ~341 KB) |
| **Demos** | `examples/Showcase.lua` (full tour) · `examples/Hub.lua` (realistic hub) · `examples/Stress.lua` (240 elements benchmark) |
| **Types** | `Sable.d.luau` |
| **Changelog** | `CHANGELOG.md` (v1.2.0) |

## Window options and methods

`Sable:Window(cfg)` / `Sable:CreateWindow(cfg)`

| Option | Type | Notes |
|---|---|---|
| `Title`, `Subtitle`, `Version` | string | Header text; `Version` chip auto-hides on narrow windows |
| `Size` | `UDim2` | Initial window size (clamped 480×320 … max) |
| `Width`, `Height` | number | Alternative to `Size` |
| `Accent`, `Skin`, `Density`, `Scale` | string / number | First-run theme values (persisted afterwards) |
| `Acrylic` | boolean | Enables the pre-created `BlurEffect` when supported |
| `ToggleKey` | `Enum.KeyCode` \| string | Key that shows/hides the window |
| `Config.Folder` | string | Base folder name (default `"Sable"`) |
| `Config.AutoLoad` | string \| `false` | Profile to load on start, or `false` |
| `Config.QuickProfiles` | string[] | Footer legend entries (default `{ "main", "alt" }`) |

| Method | Purpose |
|---|---|
| `win:Tab({ Title, Icon, Badge })` | Create a tab (sidebar entry + scrolling content) |
| `win:SelectTab(tabOrIndex, silent)` | Switch tabs |
| `win:Set(flag, value)` / `win:Get(flag)` / `win:GetElement(flag)` | Read/write a flagged control |
| `win:OnFlagChanged(flag, fn)` | `fn(value)` on every change of that flag; returns disconnect |
| `win:RefreshDeps()` | Re-evaluate `DependsOn` / `Visible` / `Locked` rules |
| `win:JumpToElement(el, highlight)` | Switch tab, scroll to the row, flash highlight |
| `win:SaveNow()` | Save active profile immediately (Ctrl+S) |
| `win:SwitchProfile(name, { Preview = true })` | Save pending changes, load or create `name`; with `Preview` an existing profile shows a diff dialog first |
| `win:PromptReloadProfile()` | Diff the active profile against current values, confirm, then reload |
| `win:ResetTab(tabOrName)` | Reset every defaultable element in one tab → `changed, reset, total` |
| `win:ResetAll()` | Reset every user tab to defaults (built-in Sable tab kept) → `changed, reset, total` |
| `win:PromptResetTab(target?)` / `:PromptResetAll()` | Confirmation dialogs for the reset actions |
| `win:Configs()` | The `Config` manager (see below) |
| `win:OpenPalette()` / `:ClosePalette()` / `:TogglePalette()` | Command palette (Ctrl+K) |
| `win:Notify(opts)` | Push a toast (see below) |
| `win:OpenNotificationCenter()` / `:ToggleNotificationCenter()` / `:CloseNotificationCenter()` | Bell popover with the 50-entry toast history (Ctrl+Shift+N) |
| `win:NotificationHistory()` / `:ClearNotificationHistory()` | Read the newest-first history entries / clear them |
| `win:ShowContextMenu(el, x?, y?)` / `:CloseContextMenu()` | Element context menu at screen coordinates (defaults to the row) |
| `win:Dialog(opts)` / `win:Confirm(opts)` | Modal dialog with optional input |
| `win:AddCommand({ Title, Category, Icon, Keywords, Run })` | Add an action to the palette; `Run(win)` |
| `win:Bind("Ctrl+Shift+R", fn)` | Extra key combo; returns `{ Disconnect }` |
| `win:SetAccent/NextAccent`, `:SetSkin/:ToggleSkin`, `:SetDensity`, `:SetScale` | Theme controls |
| `win:SetAcrylic(bool)`, `:SetToggleKey(key)`, `:SetAutoload(bool)` | Behaviour controls |
| `win:Minimize()`, `:Restore()`, `:Toggle()`, `:Close()`, `:Destroy()` | Window lifecycle |

- `Minimize()` (the `—` button) hides the window and leaves a floating pill; the toggle key, pill click, `Ctrl+K` and `Ctrl+1..9` bring it back.
- `Close()` (the `×` button) is a real close, not a hide: it saves pending config changes and destroys the window and everything it owns (GUI, layers, toasts, palette, dialog, connections, keybinds, binds). The toggle key and window shortcuts then do nothing and the instance cannot be restored; create a new one with `Sable:Window(cfg)` if needed. `Destroy()` does the same teardown without the close flag, and `Minimize()` is the hide you can bring back.
- Multi-window: creating a second window cascades it away from visible windows, gives it a higher `DisplayOrder`, and clicking/tapping a window raises it above the others. Each window owns its own ScreenGui, config folder and layers.
- Mobile/touch: on touch-only devices (`UserInputService.TouchEnabled and not KeyboardEnabled`) header buttons, section headers, switches, sliders, inputs, swatches, buttons, keycaps, nav rows, pills and the resize handle are enlarged for fingers. The effective scale shrinks to fit small/rotated viewports while the saved user scale (`win.userScale`) is preserved; bounds re-clamp on viewport changes. Focusing a TextBox shifts the window above the soft keyboard and restores it on blur. Mobile and desktop share the per-game settings/config folder.
- Quality of life: `Ctrl+K` also works while a TextBox is focused; dropdown and colorpicker popovers close when the active tab scrolls; command-palette search caches its entries per open; static rows are skipped during dependency refreshes.

Built-in shortcuts: `Ctrl+K` palette, `Ctrl+1..9` tabs (the built-in **Sable** tab is last), `Ctrl+S` save, `Ctrl+Shift+N` notification center, `Esc` closes the topmost layer (dialog → palette → context menu → popover → tooltip), `Backspace`/`Delete` clears a keybind while capturing. Default palette actions: Save config, Reload active profile, Reset current tab, Reset all to defaults, Notification center, Clear notification history, Toggle skin, Next accent, Minimize window, Copy last error, Copy share code.

**Batch A interactions (v1.1.0):** keybinds that share a key with another live, unlocked element show an amber `!` badge and a "Also bound to …" tooltip; click a slider's value pill to type an exact number (clamped and stepped, `Enter` commits, `Esc` cancels); dragging a slider shows a value bubble that follows the thumb; profile reload / switch and share-code import show how many values change (and a short `Label: old → new` diff) before applying; pending config is flushed before `Players.LocalPlayer.OnTeleport`; **Reset tab** / **Reset all** live in the built-in Configs section and palette.

**Batch B interactions (v1.2.0):** dropdowns accept group headers and nested groups, and `Multi` dropdowns accept `MaxSelected` (or `Max`) to cap selections — the popover shows `count/max`, dims unselected rows at the limit, has a Clear button and a limit-aware Select all; every toast is kept in a 50-entry history behind the status-bar bell (unread badge, click an entry to re-show it, Clear to empty); right-click an element row (or long-press for 0.5 s on touch) for **Reset to default**, **Copy flag** and **Reveal in tab**, with keyboard `↑/↓/Enter/Esc` support.

`Sable` entry points: `Sable.Version`, `Sable:AddIcon(name, assetId)`, `Sable:GetWindows()`, `Sable:Unload()`, `Sable.NotifyOnError`, plus the pure helper modules `Sable.OptionList` and `Sable.NotifyHistory`.

## Elements

Create via section constructors: `section:Toggle(cfg)`, `:Slider(cfg)`, `:Dropdown(cfg)`, `:Input(cfg)`, `:Keybind(cfg)`, `:Colorpicker(cfg)`, `:Button(cfg)`, `:Paragraph(cfg)`, `:Divider(cfg)`, `:Tag(cfg)`, or generically `section:AddElement("Toggle", cfg)`. `section:Toggle()` with no argument collapses/expands the section.

Common to every element:

| Field | Meaning |
|---|---|
| `Title`, `Desc` | Row label and optional second line |
| `Flag` | Enables config save/load, `win:Set/Get`, flag listeners and the palette |
| `Default` | Initial value (silent, no callback) |
| `Callback` | `function(value)` run through the error-handling wrapper |
| `Tooltip` | Hover text on the title |
| `DependsOn` | `{ Flag = value, ... }` — row hides unless all match |
| `Visible` | `boolean` or `function(flags) -> boolean` |
| `Locked` | `boolean` or `function(flags) -> boolean` — dims row, disables input, shows lock icon |
| `LockedTitle` | Tooltip text on the lock icon |
| `Save`, `Ignore` | `Save = false` or `Ignore = true` excludes the element from configs |

Methods on elements: `el:Get()`, `el:Set(value, silent)`, `el:Reset(silent, force)`, `el:CaptureDefault()`, `el:SetVisible(bool)`, `el:SetLocked(bool, reason)`, `el:SetTitle(text)`, `el:SetDesc(text)`, `el:SetTooltip(text)`, `el:OnChanged(fn)`, `el:Destroy()`. `Paragraph` adds `SetContent(textOrLines)`. Each value element stores its construction-time default (`CaptureDefault`), so `Reset()` restores it through the normal `Deserialize` path and fires callbacks like a manual edit; batch resets pass `force = true` to reset rows whose `Locked` predicate depends on another flag.

| Element | Specific options |
|---|---|
| `Toggle` | `Keybind = "F5"` attaches a keycap that flips the toggle |
| `Slider` | `Min`, `Max`, `Default`, `Step` (or `Rounding` decimals), `Suffix`; methods `Step(delta)`, `Describe()`. Click the value pill to type an exact number; dragging shows a value bubble |
| `Dropdown` | `Options` (strings, `{ Label, Value, Disabled }`, `{ header = "Group" }` / `{ Group = "Group" }` markers, `{ Label, Group }`, or `{ group, options }` groups), `Default`, `Multi`, `Searchable`, `MaxSelected` / `Max`; methods `SetOptions(source)`, `GetOptions()` (items include `disabled`, `group`), `GetGroups()`, `GetMaxSelected()`, `SetMaxSelected(n)`, `Open()` |
| `Input` | `Default`, `Placeholder`, `Numeric`, `Pattern`, `Finished` (commit on focus loss), `Width`; `Focus()` |
| `Keybind` | `Default` key name, `Mode` (`"Toggle"`, `"Hold"`, `"Always"`), `OnState(state)`; `StartCapture()`, `SetMode(mode)`, `GetState()`, `Set({ key, mode })` |
| `Colorpicker` | `Default` `Color3`, `Transparency = true` adds alpha; `Open()`, `Set(color, silent, alpha)`, `GetTransparency()` |
| `Button` | `ButtonText` (or `Title`), `Style` = `"primary"` / `"ghost"` / `"danger"`, `Icon`, `LoadingText`, `Confirm` (boolean or dialog options); `Invoke()`, `SetText()`, `SetLoading(bool)` |
| `Paragraph` | `Title` (heading) and `Content` (string or list of lines) |
| `Divider` | `Title` — optional centered caption |
| `Tag` | `Title` row label, `Text` pill caption; `Set(text)` |

### Keybind modes

| Mode | Press | Release |
|---|---|---|
| `Toggle` (default) | flips state | — |
| `Hold` | sets state `true` | sets state `false` |
| `Always` | sets state `true` | stays `true` (only `Hold` clears on release) |

Capture: click the keycap (or `StartCapture()`), press a key or mouse button; `Esc` cancels, `Backspace`/`Delete` clears to `None`. Combos use names like `F5`, `RightControl`, `MB1`. Two live, unlocked elements bound to the same key both show an amber `!` badge and a tooltip naming the other element; the badge clears as soon as either binding changes, an element is locked/destroyed, or its title is updated.

## Overlays

```lua
win:Notify({
    Kind = "success",           -- info | success | warn | error
    Title = "Config loaded",
    Content = "main applied · 14 elements",
    Duration = 3,               -- seconds; nil = sticky until dismissed
    Sticky = false,             -- with nil Duration: false → 4 s, default true
    Actions = {
        { Title = "Speed slider", Callback = function() win:JumpToElement(win:GetElement("Speed"), true) end },
        { Title = "Copy", Copy = "text to clipboard" },
    },
})

win:Dialog({
    Title = "Rename profile",
    Content = "Spaces become dashes.",
    Input = { Default = "main", Placeholder = "profile name", Pattern = "^[%w_%- ]+$" },
    ConfirmText = "Rename",
    CancelText = false,         -- single-button dialog (defaults to "OK")
    Danger = false,             -- red confirm button
    Dismissable = true,         -- false disables Esc / scrim cancel
    OnConfirm = function(value) end,
    OnCancel = function() end,
})
```

- Toasts stack top-right (max 4 visible, rest queued behind a "+N more" pill), pause on hover, and show a progress line for timed toasts. If the window would cover the stack, it moves to another free corner, or tucks just below the window header when the window fills the screen, so header controls are never blocked. Windows always start visible; hiding or minimizing is session-only.
- Notification center: each toast is also recorded in a bounded 50-entry history (newest first; pass `History = false` to `Notify` to keep a transient toast out of it). The bell in the status bar shows an unread count (`9+` cap). Opening the popover marks everything read; click an entry to re-show that toast, **Clear** to empty the history.
- The palette (`Ctrl+K`) fuzzily searches flagged elements, tabs and `AddCommand` actions. `↑/↓` or `Tab/Shift+Tab` navigate, `Enter` activates (toggle / jump / run), `←/→` step sliders (Shift ×10), `Esc` closes.
- Dropdowns and the color picker open anchored popovers; `Esc` or an outside click closes them. Free-positioned panels such as the context menu open at the pointer and flip left/up near viewport edges.
- Element context menu: right-click a row (or long-press 0.5 s on touch, cancelling if the finger moves 12 px). Actions: **Reset to default** (enabled when a default was captured and the row is unlocked), **Copy flag** (clipboard) and **Reveal in tab** (switch tab, expand section, scroll + highlight). Keyboard: `↑/↓` move, `Enter`/`Space` run, `Esc` closes. The release after a touch long-press is swallowed so the control underneath does not also activate.

## Configs and persistence

Layout (per game, e.g. game `Blox Fruits`, PlaceId `2753915549`, folder `Sable`):

```
Sable/
  BloxFruits_2753915549/
    settings.json            -- accent, skin, density, scale, toggle key, bounds, last tab, autoload, acrylic, last profile
    configs/
      main.json
      alt.json
```

- JSON schema v2: `{ __version, __meta = { name, savedAt, elements, place }, flags = { Flag = { __type, ... } } }`; v1 payloads migrate on read.
- Only `Toggle`, `Slider`, `Dropdown`, `Input`, `Keybind`, `Colorpicker` are saved; `Button`/`Paragraph`/`Divider`/`Tag`, flags starting with `__`, and `Save = false` elements are skipped.
- Live save: edits mark the status bar `○ Unsaved` and autosave 0.4 s later; `Ctrl+S` / `SaveNow()` saves immediately. Before a teleport (`Players.LocalPlayer.OnTeleport`) any pending config is flushed and settings are saved (F-25).
- Shared storage is namespaced per game/place; profile names are sanitized (alphanumeric, `_`, `-`, max 28 chars).
- No filesystem (some executors/Studio): storage falls back to an in-memory map for the session.
- Share codes (F-03): `sable://<base64 of JSON { v, n, f }>`.

`Config` manager methods (`local cfg = win:Configs()`):

| Method | Result |
|---|---|
| `cfg:Save(name, opts)` | `ok, count \| err` |
| `cfg:Load(name)` / `:Reload()` | `ok, applied, skipped \| false, err` |
| `cfg:Delete(name)` | `true \| false, err` |
| `cfg:Rename(old, new)`, `:Duplicate(old, new)` | `true, target \| false, err` |
| `cfg:SwitchTo(name)` | `ok, applied, extra` (`extra == "created"` when new) |
| `cfg:List()` | sorted profile names |
| `cfg:Flush()`, `:MarkDirty()`, `:SetActive(name)`, `:SetAutosave(bool)` | housekeeping |
| `cfg:Export(name?)` | `"sable://…"` or nil, err |
| `cfg:Preview(code)` | `{ name, count, total, changed, changes, payload }` or nil, err |
| `cfg:DiffFlags(flags)` / `cfg:DiffProfile(name?)` | `{ changed, matched, unmapped, total?, name?, items = { { flag, label, tab, section, from, to }, … } }` |
| `cfg:FormatChanges(items, limit?)` | short `• Label: old → new` lines for dialogs |
| `cfg:Apply(code, { Save = bool, Name = str })` | `ok, applied, skipped, name \| false, err` |
| `cfg:Snapshot()`, `cfg:CountMatches(flags)` | raw flag table + count |
| `Config.Decode(code)`, `Config.dirFor(folder)`, `Config.FormatChanges(items, limit?)` | static helpers |

Diff items compare the payload against the live window values (normalized, wrong-typed flags counted as unmapped), which powers the reload/switch/share-code preview dialogs (F-23).

Invalid or wrong-typed payload values are skipped, never executed.

## Error handling (F-04)

`win:RunCallback` wraps every user callback in `xpcall`. Errors are pushed to `Sable.ErrorLog` (last 20, with timestamp, message, stack) and shown as an error toast with a **Copy** action (suppressed when `Sable.NotifyOnError = false`). The built-in **Sable** tab lists them under **Errors**.

## Built-in "Sable" tab

Mounted as the last tab on every window (unless no window):

- **Interface** — accent, skin, density, UI scale, acrylic, toggle key
- **Configs** — active profile, quick-profile buttons, save, reload (diff preview), new (dialog), duplicate, rename, delete, export/copy share code, import share code (diff preview), reset tab, reset all, autoload and live-save toggles
- **Errors** — recent callback errors with Copy
- **About** — version, window count, unload button

## Visual system

| Token | Dark | Use |
|---|---|---|
| Canvas | `#07080A` | page / scrim |
| Surface | `#101114` | window body |
| Raised / Input | `#1B1E23` / `#0B0C0F` | chips, hover / text boxes, wells |
| Text / 2 / 3 | `#E9EBEE` / `#9BA1AB` / `#6A7079` | titles / controls / meta |
| Signal | `#FF8A3D` → `#FFB86B` | toggles, slider fill, active nav, focus |
| Good / Bad | `#4ADE9B` / `#FF5C5C` | success / destructive |

- Accents: Signal, Mint, Iris, Rose, Ice, Mono (they swap only accent + glow; graphite base never changes). `Light` skin available.
- Radii: window 14 · popover 9–12 · controls 6–7 · pills 999.
- Fonts: `Gotham` / `GothamMedium` / `GothamSemibold`, `Code` for keycaps · 13 titles · 11 descriptions · 9.5–10.5 meta.
- Motion: 120–180 ms `Quad`/`Out` tweens; window open scales `.96 → 1` + fade.
- Responsive: sidebar collapses to a 56 px icon rail below 560 px design width; header search collapses to an icon below 600 px; min size 480×320.
- Roblox mapping: Frames + `UICorner` + `UIStroke` + `UIGradient`, `UIListLayout`/`UIPadding`, `UIScale` for the scale setting and child overlays.
- Acrylic: one `BlurEffect` (`Size = 16`) is created parented to `Lighting` and toggled; `win.acrylicSupported` reports whether creation succeeded.
- Icons: Lucide-style glyphs as `rbxassetid://` ImageLabels (asset ids from the Footagesus/Icons pack). Add or override with `Sable:AddIcon("my-icon", "rbxassetid://123")`; unknown names fall back to a placeholder square. Icon set: `layout-dashboard, swords, sword, eye, terminal, zap, save, layers, palette, …` (full table in `src/core/Icons.lua`).

## Feature checklist

**v1.2 = Tier 0 + F-01…F-10 + Batch A (F-11, F-12, F-16, F-20, F-23, F-25) + Batch B (F-13, F-14, F-15)**

| ID | Feature | Where |
|---|---|---|
| — | Window shell, 720×480 default, drag/resize, minimize, responsive rail, status bar, tooltips, popovers | `src/Window.lua`, `src/overlay/*` |
| — | 10 elements + collapsible sections + tabs with badges | `src/elements/*`, `src/ui/*` |
| — | Theme system: 6 accents, 2 skins, 2 densities, scale, token binding | `src/core/Theme.lua` |
| F-01 | Command palette: fuzzy elements/tabs/actions, Enter to run, ←/→ slider adjust, live value | `src/overlay/Palette.lua` |
| F-02 | `DependsOn`, `Visible`, `Locked` declarative rules + imperative setters | `src/core/Element.lua`, `Window:RefreshDeps` |
| F-03 | Share codes `sable://<base64 JSON>` with preview + apply | `src/systems/Config.lua` |
| F-04 | Error toast with Copy + 20-entry error history | `src/overlay/Notify.lua`, `src/systems/ErrorLog.lua`, `src/Init.lua` |
| F-05 | Live save: dirty indicator, 0.4 s autosave, Ctrl+S | `src/systems/Config.lua`, `src/Window.lua` |
| F-06 | Keyboard-first: Ctrl+K, Ctrl+1..9, Esc layers, palette arrows, binds | `src/Window.lua`, `src/overlay/Palette.lua` |
| F-07 | Density Compact/Comfortable + scale 0.75–1.25 | `src/core/Theme.lua`, `Window:SetDensity/SetScale` |
| F-08 | Search → jump to element + flash highlight | `Window:JumpToElement`, `Element:Highlight` |
| F-09 | Per-game namespace `Sable/<Game>_<PlaceId>/configs/*.json` | `src/systems/Config.lua`, `Settings.lua` |
| F-10 | Live status bar: executor, game, FPS, ping, active config, save state | `src/Window.lua` sampler |
| Mobile | Touch targets, fit-to-viewport scale, keyboard shift, rotation clamp, shared settings | `src/Window.lua`, `src/elements/*` |
| QoL | Ctrl+K in TextBox, scroll closes popovers, multi-window cascade/raise, static-row refresh skip | `src/Window.lua`, `src/overlay/Popover.lua` |
| F-11 | Keybind conflict badge (`!`) + "Also bound to …" tooltip; live refresh on key/title/lock/destroy | `Keybind.attach`, `Window:RefreshKeybindConflicts` |
| F-12 | Slider exact input: click value pill, type number (clamped/stepped), Enter commits, Esc cancels | `src/elements/Slider.lua` |
| F-16 | Slider drag value bubble follows the thumb in the tooltip layer | `src/elements/Slider.lua` |
| F-20 | Reset tab / Reset all with count preview and confirm dialog; `Element:Reset()` API | `Element:Reset`, `Window:ResetTab/ResetAll/PromptReset*`, `src/Init.lua` |
| F-23 | Config preview/diff before reload, profile switch and share-code import | `Config:DiffFlags/DiffProfile/FormatChanges/Preview`, `Window:PromptReloadProfile` |
| F-25 | Flush pending config + settings on `Players.LocalPlayer.OnTeleport` | `Window:_HookTeleport/_FlushBeforeTeleport` |
| F-13 | Dropdown group headers / nested groups + `MaxSelected` limit, limit-aware Select all, Clear, `count/max` | `src/lib/OptionList.lua`, `src/elements/Dropdown.lua` |
| F-14 | Notification center: 50-entry history, unread bell badge, reopen entry, Clear, Ctrl+Shift+N, palette commands | `src/overlay/NotifyHistory.lua`, `src/overlay/Notify.lua`, `src/Window.lua` |
| F-15 | Element context menu: right-click / touch long-press → Reset to default, Copy flag, Reveal in tab; keyboard nav | `src/overlay/ContextMenu.lua`, `src/overlay/Popover.lua`, `src/Window.lua` |

## Project layout

```
src/
  core/       Util, Icons, Theme, Creator, Element
  lib/        Json, OptionList
  elements/   Keybind, Toggle, Slider, Dropdown, Input, Colorpicker, Button, Paragraph, Divider, Tag
  overlay/    Popover, ContextMenu, Tooltip, NotifyHistory, Notify, Dialog, Palette
  systems/    ErrorLog, Settings, Config
  ui/         Section, Tab
  Window.lua  window shell, navigation, input routing, status bar, sampler
  Init.lua    public entry points, built-in Sable tab
build/build.js      concatenates modules in load order → dist/Sable.lua
dist/Sable.lua      single-file bundle for loadstring(game:HttpGet(...))()
examples/           Showcase.lua, Hub.lua, Stress.lua
tools/              check.js (Lua 5.1 parser), smoke.js + smoke.lua (fengari tests)
Sable.d.luau        public API type definitions (Luau)
CHANGELOG.md        release notes
.github/workflows/  ci.yml (syntax + smoke + bundle drift check)
design/             README.md, FEATURE-RESEARCH.md, sable-mockup.html, make-shots.js
docs/assets/        README screenshots rendered from the mockup
```

Each source module is a chunk that assumes `local Sable = {}` and finishes with `Sable.<Name> = <Module>`; `build/build.js` wraps them in one scope and appends `return Sable`. Code is written to the Lua 5.1 grammar subset (no `continue`, `+=`, type annotations, interpolated strings or bitwise operators) so both Lua 5.1 parsers and Luau accept it.

## Build and checks

```sh
node build/build.js                           # → dist/Sable.lua
cd tools && npm ci                            # once, installs luaparse + fengari
node tools/check.js src dist/Sable.lua examples   # Lua 5.1 syntax check
node tools/smoke.js                           # pure-Lua unit smoke tests
node design/make-shots.js                     # re-render docs/assets/*.png (needs Chrome/Edge)
```

The same steps run in GitHub Actions (`.github/workflows/ci.yml`) on every push and pull request, plus a bundle-drift check (`node build/build.js` must leave `dist/Sable.lua` unchanged).

Validation performed during development:

- `luaparse` (Lua 5.1 mode) parsed all 31 source modules, `dist/Sable.lua`, `examples/Showcase.lua`, `examples/Hub.lua` and `examples/Stress.lua` without errors (35/35 files).
- Pure-Lua modules (`Util`, `Json`, `OptionList`, `NotifyHistory`, `Config`) ran under `fengari` with Roblox API stubs: base64 round-trips (binary 0–255), fuzzy ranking, combo parsing/matching, JSON encode/decode (escapes, surrogate pairs, exponents, malformed input, depth guard), option list grouping/filtering/limits, notification history ring/unread/clear, config save/load/flush, share-code export/decode/preview/apply, wrong-type skipping, legacy v1 migration, profile path sanitization, deep equality, effect-based diffing of legacy payload shapes, diff counts/items, profile diffs and diff formatting — 175 assertions passing.

Not verified: live rendering inside the Roblox client (Instance tree, fonts, image asset ids, `BlurEffect` availability) and touch-device interaction have not been exercised here; the unit smoke tests do not cover UI construction. Run `examples/Stress.lua` in an executor to see live timings for 240 elements on your device.

## Credits

- Icons: [Lucide](https://lucide.dev) (ISC) via the Footagesus/Icons Roblox asset pack.
