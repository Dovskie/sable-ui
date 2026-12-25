# Changelog

All notable changes to Sable are documented here. The format follows
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/) and the project uses
[Semantic Versioning](https://semver.org/).

## [1.2.0] - 2026-12-25

Tier 2, Batch B: grouped / limited dropdowns, the notification center and the
element context menu.

### Added

- **Dropdown grouping + max selected (F-13)** — `Options` now accepts group
  headers and nested groups in any of these shapes: `{ header = "Combat" }`,
  `{ Group = "Combat" }`, `{ Label = "Aim", Group = "Combat" }`,
  `{ group = "Combat", options = { ... } }` or `{ Group = "Combat", Options = { ... } }`,
  alongside the existing strings and `{ Label, Value, Disabled }` items. Group
  headers stick out with a muted caption; search matches either the option or its
  group name (showing the whole group). New `MaxSelected` / `Max` option limits
  multi-select: unselected rows dim at the limit, `Select all` fills only up to
  the limit, the summary shows `N/M selected`, and the footer displays `count/max`.
  Footer also gained a Clear button for multi-select. New
  `Dropdown:GetMaxSelected()`, `:SetMaxSelected(n)`, `:GetGroups()`; `GetOptions()`
  items include `disabled` and `group`. `Set`, `SetOptions` and `Deserialize`
  enforce the limit by trimming overflow in option order. Pure helpers live in
  `Sable.OptionList`
  (`normalize`, `visible`, `find`, `count`, `applyLimit`, `selectedMap`, `toggle`,
  `selectAll`, `isFull`).
- **Notification center (F-14)** — every toast is recorded in a 50-entry,
  newest-first history (`Notify` option `History = false` opts out). A bell
  button in the status bar shows an unread badge (capped at `9+`); clicking it (or
  `Ctrl+Shift+N`, or the palette command **Notification center**) opens a popover
  listing kind icon, title, time and content. Clicking an entry re-shows that
  toast and closes the center; **Clear** empties the history; opening marks
  everything read. New window API: `win:OpenNotificationCenter()`,
  `win:ToggleNotificationCenter()`, `win:CloseNotificationCenter()`,
  `win:NotificationHistory()`, `win:ClearNotificationHistory()`. Pure bounded ring
  lives in `Sable.NotifyHistory` (`new`, `Add`, `All`, `Count`, `Unread`,
  `MarkAllRead`, `Find`, `Clear`).
- **Element context menu (F-15)** — right-click an element row (or long-press it
  for 0.5 s on touch) to open a compact menu with **Reset to default** (enabled
  when the element has a captured default and is unlocked), **Copy flag** (copies
  `el.flag` to the clipboard) and **Reveal in tab** (switches tab, expands the
  section, scrolls and highlights; reports when the row is hidden). Up/Down +
  Enter/Space/Esc work from the keyboard; hover highlights rows. The menu opens at
  the pointer, flips near viewport edges and is rendered through the shared
  popover layer (`Popover.showAt`). Touch long-press cancels when the finger
  moves 12 px and suppresses the release click so the control underneath does not
  toggle. New `win:ShowContextMenu(el, x?, y?)`, `win:CloseContextMenu()`,
  `win:ClickBlocked()`, `el:ClickBlocked()`, `el:ShowContextMenu(x?, y?)`.

### Changed

- `Popover` refactored around a shared `present` helper; `Popover.showAt(win, x, y, w, h, onClose)`
  added for pointer-positioned panels. Popovers now flip left/up near the
  viewport edge and clamp to an 8 px margin.
- `Window:ShowPopoverAt` and the "Notification center" / "Clear notification
  history" palette commands added; built-in shortcuts list mentions the bell,
  `Ctrl+Shift+N` and the element right-click menu.
- Mobile/touch: the bell button uses the larger touch target, history rows use
  taller rows, context-menu rows are 36 px tall and long-press opens the menu
  without needing a right-click. All new click paths are guarded by
  `ClickBlocked` for the release after a long-press.
- `Util` smoke tests extended: 175 assertions passing (added `OptionList` and
  `NotifyHistory` coverage); 35/35 files pass the Lua 5.1 parser (31 source
  modules, bundle, 3 examples).

## [1.1.0] - 2026-12-25

Tier 2, Batch A: keybind conflicts, slider exact input and drag bubble, reset to
defaults, config diff previews and teleport flushing.

### Added

- **Keybind conflict detection (F-11)** — when two live, unlocked keybinds share a
  key, both keycaps show an amber `!` badge and a tooltip naming the other
  element ("Also bound to Kill Aura"). Conflicts refresh when a key is captured,
  an element is locked/unlocked, renamed or destroyed. Covers `Toggle.Keybind`
  and standalone `Keybind` elements.
- **Slider exact input (F-12)** — the slider value pill is now clickable/tappable;
  it swaps to an inline `TextBox` where an exact number can be typed. Values are
  clamped to `Min`/`Max` and rounded to `Step` (optional suffix accepted); Enter
  or blur commits, Esc cancels, invalid text reverts.
- **Slider drag value bubble (F-16)** — while dragging, a value bubble follows
  the thumb in the tooltip layer, scaled with the window and clamped on-screen.
- **Reset to defaults (F-20)** — `Element:Reset(silent, force)` restores any value
  element to its construction-time default (captured via `Element:CaptureDefault`)
  through the normal `Deserialize` path. New `win:ResetTab(target)` and
  `win:ResetAll()`, plus **Reset tab** / **Reset all** buttons in the built-in
  Configs section and palette commands with count preview and confirm dialogs.
  Built-in appearance settings are preserved by Reset all.
- **Config preview / diff (F-23)** — `Config:DiffFlags(flags)`,
  `Config:DiffProfile(name)` and `Config.FormatChanges(items, limit)`; `cfg:Preview`
  now includes `changed` and `changes` (label/from/to). Reload, profile switch
  (with `{ Preview = true }`) and share-code import show how many values change
  plus a short diff before applying; `win:PromptReloadProfile()` confirms reloads.
- **Flush before teleport (F-25)** — pending dirty config and settings are saved
  when `Players.LocalPlayer.OnTeleport` fires, cancelling the autosave debounce.

### Changed

- `Window:SwitchProfile(name, opts)` accepts `{ Preview = true }` to diff an
  existing profile before switching; programmatic calls remain immediate.
- `Util.deepEqual(a, b)` added for value diffing.
- Mobile/touch: the slider value pill and inline editor use the larger touch
  height, and reset/diff flows use the existing touch-friendly dialogs/buttons.

## [1.0.1] - 2026-12-24

### Fixed

- Toast action buttons no longer throw `Activated is not a valid member of TextButton`
  when a notification with `Actions` is shown (removed the invalid property
  assignment in `Notify._build`). Toasts with actions, including benchmark and
  error toasts, now render and click correctly.

## [1.0.0] - 2026-12-24

First public release of the single-file Roblox UI library.

### Added

- Window shell with graphite surfaces, amber signal accent, flat hairline-divided
  rows, 720×480 default size, drag/resize, floating minimize pill, status bar
  (executor, game, FPS, ping, profile, save state) and responsive sidebar rail.
- Ten interactive elements: Toggle, Slider, Dropdown (single/multi/searchable),
  Input (numeric/pattern/finished), Keybind (Toggle/Hold/Always with capture),
  Colorpicker (HSV + alpha popover), Button (primary/ghost/danger, loading,
  confirm dialogs), Paragraph, Divider and Tag.
- Declarative rules: `DependsOn`, `Visible` / `Locked` booleans or predicates,
  plus imperative `SetVisible`, `SetLocked`, `RefreshDeps` and `JumpToElement`.
- Command palette (`Ctrl+K`) with fuzzy search over flagged elements, tabs and
  custom `AddCommand` actions; keyboard navigation, slider stepping and live values.
- Toast notification stack (info/success/warn/error, progress, hover-pause,
  sticky, actions, queue) and in-window dialogs with optional text input.
- Per-game config store with autosave, profiles (`Save`, `Load`, `Delete`,
  `Rename`, `Duplicate`, `SwitchTo`), share codes (`sable://…` export/preview/apply)
  and settings persistence (accent, skin, density, scale, toggle key, bounds,
  last tab, autoload, acrylic).
- Six accents, Dark/Light skins, Comfortable/Compact densities, UI scale
  0.75×–1.25×, optional acrylic `BlurEffect`.
- Error handling: wrapped callbacks, 20-entry error log and error toasts with Copy.
- Built-in **Sable** tab (interface, configs, errors, about).
- Mobile/touch pass: larger header buttons, section headers, switches, sliders,
  buttons, inputs, color swatches, keycaps, nav rows and resize handle; effective
  scale fits small viewports while preserving the saved user scale; window
  re-clamps on viewport/rotation changes; focused TextBoxes shift the window above
  the soft keyboard and restore on blur.
- Multiple windows: new windows cascade away from visible windows, get increasing
  `DisplayOrder`, and raise to the front when clicked/tapped.
- New examples: `examples/Hub.lua` (realistic multi-tab hub) and
  `examples/Stress.lua` (240 generated elements with live benchmark timings).
- API type definitions in `Sable.d.luau`.
- Tooling: `tools/` validation suite (`check.js`, `smoke.js`, `smoke.lua`) and
  GitHub Actions CI workflow running syntax checks, smoke tests and bundle verification.

### Changed

- `Window:SetScale` now stores the user preference separately from the effective
  scale so fitting small screens never overwrites the saved zoom.
- `Window:Minimize()` hides the window and keeps it reachable from the pill,
  toggle key, `Ctrl+K` and `Ctrl+1..9`; `Window:Close()` performs full teardown
  and cannot be restored.
- Dependency refreshes skip static rows; palette search collects entries once per
  open, keeping 200+ element hubs responsive.
- Palette and dialog layers open below the header so window controls stay usable.
- Toast placement automatically picks a free screen corner or tucks below the header.

### Fixed

- Command palette (`Ctrl+K`) now also works while a TextBox is focused.
- Dropdown and colorpicker popovers close when the active tab scrolls, instead of
  floating detached over other rows.
- Slider dragging no longer feeds UI scale changes back into the dragged value.
- Window resizing and clamping stay correct after viewport size changes and rotation.
- Closing a window fully releases GUI, layers, elements, connections, keybinds and binds.
- Tooltip availability check and `UIPadding` clipping across tabs, nav, palette,
  dropdowns and paragraphs.
