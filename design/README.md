# SABLE — UI Library · Design v1

Mockup: `design/sable-mockup.html` (open in a browser).

## Concept
Graphite surfaces + one signal accent. WindUI/Fluent/Rayfield all lean on card-boxes and blue/purple accents; Sable goes the other way: a flat element list separated by hairlines, a single warm amber signal color (`#FF8A3D`), and a command palette as the primary navigation.

## Layout
```
┌──────────────────────────────────────────────────────────────┐
│ ◈ Sable · Blox Fruits  v1.0.0   [Search ^K] [Main|Alt]  — ×  │ 52px header
├───────────┬──────────────────────────────────────────────────┤
│ GENERAL   │ AUTO FARM ────────────────────────────────────── │
│ ▸Dashboard│ Auto Farm                          [toggle ●]    │
│  Combat 12│ Kill Aura  Radius 28 studs   ────●─── [28]       │ 176px rail
│  Player   │ Weapon                  [Dark Blade ▾]           │ + scrolling
│  World    │ Auto Sell  every 30s  [F5] [toggle ○]            │   content
│ VISUALS   │ ── SAFETY ─────────────────────────────────────  │
│  ESP      │ Anti AFK                           [toggle ●]    │
│  Interface│ Auto Rejoin              [Configure] [toggle ○]  │
│ (executor)│                                                  │
├───────────┴──────────────────────────────────────────────────┤
│ ● Injected  Blox Fruits    142 fps  62 ms  config: main      │ 28px status
└──────────────────────────────────────────────────────────────┘
```
Default 720×480, min 480×320, mobile collapses the rail to 56px icons.

## Visual system
| Token | Value | Use |
|---|---|---|
| Canvas | `#07080A` | page / overlay backdrop |
| Surface | `#101114` | window body |
| Raised | `#1B1E23` | inputs, segmented control, hover |
| Hairline | `rgba(255,255,255,.065)` | borders, dividers |
| Text / 2 / 3 | `#E9EBEE` / `#9BA1AB` / `#6A7079` | titles / controls / meta |
| Signal | `#FF8A3D` → `#FFB86B` | toggles, slider fill, active nav, focus |
| Good / Bad | `#4ADE9B` / `#FF5C5C` | success / destructive |

- Radii: window 14 · popover 9–12 · controls 6–7 · pills 999.
- Type: Inter / Gotham family. 13 semibold titles · 12 body · 10.5 meta · 9.5 uppercase section labels (`letter-spacing .14em`).
- Motion: 120–180 ms `cubic-bezier(.2,.8,.2,1)`; window open = scale .96→1 + fade.
- 6 accent presets (Signal, Mint, Iris, Rose, Ice, Mono) swap only accent + glow; graphite base never changes.
- Roblox mapping: Frames + UICorner + UIStroke + UIGradient, Lucide-style ImageLabels (`rbxassetid://`), optional acrylic via blur module, `UIScale` for UI scale setting.

## States shown in the mockup
1. **Default window** — flat rows, hairline dividers, section labels.
2. **Command palette** (`^K`) — fuzzy search over every flagged element, tab and action; category tags; ↑↓ / ↵ / ESC.
3. **Popover + toasts** — dropdown anchored to its control, notification stack top-right with progress line.
4. **Component sheet** — buttons, toggles, keybinds, sliders, color picker, palette, type scale.

## Components planned
Window, Tab (with badge), Section (collapsible), Toggle, Slider, Dropdown, Input, Keybind, Colorpicker, Button (primary/ghost/danger), Paragraph, Divider, Tag, Tooltip, Progress, Notify, Dialog, Command palette, Config manager, Status bar.

## Planned API
```lua
local Sable = loadstring(game:HttpGet("..."))()

local win = Sable:Window({
    Title = "Sable",
    Subtitle = "Blox Fruits",
    Version = "v1.0.0",
    Size = UDim2.fromOffset(720, 480),
    Accent = "Signal",                      -- Signal | Mint | Iris | Rose | Ice | Mono
    Acrylic = true,
    ToggleKey = Enum.KeyCode.RightControl,
    Config = { Folder = "sable", AutoLoad = "main" },
})

local combat = win:Tab({ Title = "Combat", Icon = "swords", Badge = 12 })
local farm   = combat:Section("Auto farm")

farm:Toggle({ Title = "Kill Aura", Desc = "Hit mobs in radius", Flag = "KillAura", Keybind = "F5" })
farm:Slider({ Title = "Radius", Min = 1, Max = 100, Default = 28, Suffix = " studs", Flag = "AuraRadius" })
farm:Dropdown({ Title = "Weapon", Options = { "Dark Blade", "Saber", "Fist" }, Flag = "Weapon" })
farm:Colorpicker({ Title = "Box Color", Default = Color3.fromHex("#FF8A3D"), Flag = "BoxColor" })
farm:Button({ Title = "Teleport", Style = "primary", Icon = "zap", Callback = function() end })

win:Notify({ Title = "Config loaded", Content = "main applied · 14 elements", Kind = "info" })
```

Every element with a `Flag` is auto-registered for config save/load and indexed by the command palette.

## Deliberate differences vs. WindUI / Fluent
- Flat divided list instead of stacked card boxes → denser, less visual noise, reads faster at 480px.
- Amber signal accent instead of purple/blue defaults.
- Command palette built in, not just a filter box.
- Persistent status bar (executor, game, fps, ping, active config).
- Sidebar stays fixed-width; content is the only scroll region.
