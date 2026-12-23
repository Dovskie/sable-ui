# SABLE — Feature Research & Scope

Riset fitur untuk UI library Roblox exploit. Design v1 sudah di-approve; dokumen ini mengunci **fitur apa saja yang harus ada** di luar MVP.

## 1. Sumber riset

| Library | Sumber yang dibaca | Yang diambil sebagai pembanding |
|---|---|---|
| **WindUI 1.6.66** (Footagesus) | `src/Init.lua`, `src/themes/Init.lua`, `src/config/Init.lua`, `src/components/window/Init.lua`, `search/Init.lua`, `Openbutton.lua`, `Notification.lua`, `Dialog.lua`, tree 122 file | Path paling lengkap: config manager, themes (termasuk gradient), search bar ber-icon, localization, key system, popup, acrylic, tag/user/footer, open button mobile, 200-element perf test |
| **Fluent** (dawid-scripts) | `Example.lua`, `Addons/SaveManager.lua`, `Addons/InterfaceManager.lua` | Keybind modes (Always/Toggle/Hold), multi-dropdown, transparency colorpicker, `SubContent` notif, duration `nil` = sticky, InterfaceManager (settings UI: theme/acrylic/transparency/minimize key) |
| **LinoriaLib** (violin-suzutsuki) | `Library.lua` + `addons/SaveManager.lua`, `ThemeManager.lua` | `SafeCallback` → error jadi notifikasi, `Options`/`Toggles` registry global, rainbow accent, watermark, dependency boxes, tooltip, unload hooks |
| **Rayfield** (Sirius) | Repo tree (`source.lua`, `example.lua`, `scriptsearch.lua`, `reporter.lua`) | Baseline klasik: tab + section + elemen standar, key system, single-file |

Yang jelas terlihat dari riset: **semua library sulit dibedakan di daftar elemen** (toggle, slider, dropdown, colorpicker, keybind, input, button, paragraph). Yang membedakan kualitas adalah **sistem di sekeliling elemen** — config, keybind, error handling, pencarian, tema, performa, dan perilaku saat hal buruk terjadi (executor lemah, elemen banyak, game rejoin). Di situlah Sable harus unggul.

---

## 2. Matriks kompetitor (hanya yang terverifikasi dari source)

| Kapabilitas | WindUI | Fluent | Linoria | Sable v1 |
|---|---|---|---|---|
| Config multi-file + autoload | ✅ | ✅ (addon) | ✅ (addon) | ✅ built-in |
| Config share code / import-export clipboard | ❌ | ❌ | ❌ | ✅ **T1** |
| Command palette (cari + aksi) | ⚠️ search elemen saja | ❌ | ❌ | ✅ **T1** |
| Visibility / dependency deklaratif | ❌ (hanya Locked) | ❌ | ⚠️ dependency boxes | ✅ **T1** |
| Error callback → toast | ? | ? | ✅ | ✅ **T1** |
| Keybind modes | ⚠️ | ✅ | ⚠️ | ✅ **T0** |
| Keybind conflict warning | ❌ | ❌ | ❌ | ✅ **T2** |
| Dropdown searchable + multi-select | ✅ / ✅ | ⚠️ / ✅ | ❌ | ✅ **T0** |
| Slider input nilai eksak | ❌ | ⚠️ | ❌ | ✅ **T1** |
| Colorpicker hex + alpha + swatch | ✅ | ✅ | ✅ | ✅ **T0** |
| Tema preset + custom accent | ✅ | ✅ | ⚠️ | ✅ **T0** |
| Acrylic toggle + fallback | ✅ | ✅ | ❌ | ✅ **T0** |
| UI scale + density | ⚠️ scale | ❌ | ❌ | ✅ **T1** |
| Tooltip | ✅ | ❌ | ✅ | ✅ **T0** |
| Notification actions / sticky / queue | ⚠️ buttons | ✅ sticky | ⚠️ | ✅ **T0** |
| Mobile open-button / touch | ✅ | ⚠️ | ⚠️ | ✅ **T0** |
| Localization | ✅ | ❌ | ❌ | 🔜 T3 |
| Custom icon / custom element registry | ✅ icon | ❌ | ❌ | ✅ **T2** |
| Full teardown (`Destroy`) | ✅ | ✅ | ✅ | ✅ **T0** |
| Element count 200+ | ✅ (ada test) | ⚠️ | ⚠️ | ✅ **T1** |

`✅` ada · `⚠️` terbatas · `❌` tidak ada · `?` tidak terverifikasi dari source.

---

## 3. Tier 0 — Parity wajib (harus ada sebelum rilis)

Ini bukan "fitur keren", ini alasan orang mau mencoba. Kalau salah satu hilang, library langsung terasa "belum jadi".

### 3.1 Shell & window
- **Drag header** mouse + touch, tetap di dalam viewport, tanpa goyang.
- **Resize handle** pojok kanan-bawah, min 480×320, max 1100×720, double-click = reset.
- **Minimize → floating pill** (judul/ikon bisa diatur), draggable, auto-hilang saat window terbuka; klik pill = buka lagi.
- **Toggle key** global (default `RightCtrl`), rebindable; tidak trigger saat user sedang mengetik di TextBox.
- **Acrylic opsional** dengan fallback mulus ke solid surface kalau executor tidak punya blur / grafis rendah. Catatan Fluent: blur bisa terdeteksi — jadi default `Acrylic = false` atau toggle yang diingat.
- **Position, size, tab terakhir, state minimize** disimpan per game (PlaceId) di file settings.
- **ZIndex stack**: dropdown, tooltip, notif, dialog hidup di layer terpisah di atas window, tidak pernah ketutup konten.
- **`win:Destroy()`** bersih: semua koneksi diputus, ScreenGui dihancurkan, aman dipanggil dua kali.

### 3.2 Elemen inti
- **Toggle/checkbox**, **Slider** (min/max/step/rounding/suffix/prefix), **Dropdown** (single + multi + searchable, chips "3 selected", select-all, disabled option), **Input** (placeholder, numeric/pattern, on-change vs on-enter), **Keybind**, **Colorpicker** (hex, alpha, swatch), **Button** (primary/ghost/danger, icon, loading/disabled), **Paragraph**, **Divider**, **Section** (collapsible), **Tag**.
- **Locked state** + alasan (`Locked = true, LockedTitle = "..."`) — parity WindUI.
- **Disabled state** dengan tooltip alasan.
- **Tooltip** hover (clamped ke layar) untuk semua kontrol ber-ikon.
- **Highlight** (`element:Highlight()`) untuk menarik perhatian ke elemen tertentu.

### 3.3 Keybind
- Mode **Toggle / Hold / Always** (parity Fluent).
- Support **mouse button** (MB1/MB2) selain keyboard.
- Capture UI: tekan tombol apa saja, `ESC` batal, `Backspace` clear.
- Listener global menghormati `GameProcessed` dan fokus TextBox milik Sable.

### 3.4 Config
- **Multi-profile** per folder: create / rename / duplicate / delete / set aktif.
- **Autoload** profil terakhir saat inject (opsional per profil).
- **Save on change** (debounce ~0.4s) + indikator status di status bar (`Saved`, `Unsaved`).
- **Versioned schema** + migrasi otomatis file lama (WindUI pakai `__version`, Fluent `IgnoreThemeSettings`).
- **Ignore list** untuk elemen/interface settings yang tidak boleh ikut tersimpan.
- **Folder per game**: `Sable/<GameName>_<PlaceId>/configs/*.json`; di Studio tanpa `writefile` tetap jalan in-memory tanpa error (WindUI: config tidak jalan di Studio).
- **Built-in "Configs" panel**: UI siap pakai untuk kelola profil, bukan cuma API.

### 3.5 Feedback
- **Notify**: tipe info/success/warn/error, title/body/icon, duration `nil` = sticky, close button, progress line, max 4 tampil (sisanya "+N"), tombol aksi opsional.
- **Dialog**: confirm/prompt, tombol custom, `ESC` = cancel, fokus otomatis ke tombol utama, return via callback.
- **pcall wrap** untuk semua callback user + opsi `NotifyOnError` → error muncul sebagai toast, UI tidak pernah crash.

### 3.6 Platform & kompatibilitas
- **Executor shims**: `cloneref`, `protectgui`/`gethui`, `writefile/isfile/readfile/makefolder/listfiles/delfile`, `setclipboard` (dengan fallback), `getgenv`.
- **Mobile/touch**: target sentuh ≥ 40px, drag via touch, rail jadi 56px ikon, input keyboard tidak menutupi field aktif.
- **Tema**: 6 accent preset + graphite base, light skin ("Paper") opsional, simpan preferensi tampilan terpisah dari config script.
- **Teardown aman** + `Sable.Unloaded` flag (pola Fluent/Linoria).

---

## 4. Tier 1 — Differentiator (yang bikin orang pindah dari WindUI/Fluent)

Ini alasan Sable layak dipilih, bukan cuma "WindUI versi lain".

| ID | Fitur | Perilaku | Kenapa menang |
|---|---|---|---|
| **F-01** | **Command palette** (`Ctrl+K`) | Fuzzy search seluruh elemen, tab, dan **aksi** (Save config, Reload UI, Toggle theme, Panic). Tampilkan nilai sekarang di kanan. `Enter` = eksekusi/toggle, `←/→` = geser slider, `Esc` = tutup. | WindUI cuma filter elemen; tidak ada library yang bisa *mengubah* nilai dari palette. |
| **F-02** | **Dependency deklaratif** | `DependsOn = { Aimbot = true }` atau `Visible = function() ... end`, `Locked = function() ... end`. Baris yang tersembunyi tidak menyisakan ruang kosong; saat muncul ada animasi 120ms. | Bikin hub terasa pintar; sekarang ditulis manual pakai callback `Changed` di semua library. |
| **F-03** | **Share code config** | Export profil jadi string pendek `sable://<base64 zlib>`, tombol "Copy share code" / "Import from clipboard", validasi + preview jumlah elemen sebelum apply. | Berbagi config antar user/preset jadi 1 klik; belum ada di kompetitor. |
| **F-04** | **Error toast + error history** | Callback error ditangkap, traceback dipotong 3 baris, toast error dengan tombol "Copy". Riwayat 20 error terakhir di panel Interface. | Debugging script di executor buta tanpa ini (Linoria punya versi minimal tanpa history). |
| **F-05** | **Live save + dirty indicator** | Auto-save debounce, status bar menunjukkan `● Saved` / `○ Unsaved`, `Ctrl+S` = save sekarang. | User tidak kehilangan setting saat game crash/rejoin. |
| **F-06** | **Keyboard-first penuh** | `Ctrl+K` palette, `Ctrl+1..9` pindah tab, `Ctrl+S` save, `Esc` tutup layer teratas, Tab/Shift+Tab fokus, arrow keys di slider/dropdown, focus ring aksen. | Aksesibilitas + power user; kompetitor hampir nol di sini. |
| **F-07** | **Density + UI scale** | `Compact` (row 38px) / `Comfortable` (46px), UI scale 0.75–1.25, tersimpan di settings. | Layar laptop kecil & mobile beda kebutuhan. |
| **F-08** | **Search → jump & flash** | Hasil search menampilkan `Tab › Section` + ikon tipe elemen; klik = pindah tab, scroll ke elemen, highlight aksen 900ms. | WindUI search tidak mengubah nilai; navigasi hasil search di library lain umumnya terbatas. |
| **F-09** | **Per-game config namespace** | Folder otomatis per `PlaceId` + nama game; config tidak tertukar antar game. | WindUI pakai folder manual, rawan tabrakan. |
| **F-10** | **Status bar hidup** | `Injected · Game · FPS · Ping · config · saved`. FPS dihitung dari delta RenderStepped yang sudah ada (tanpa loop tambahan). | Info penting tanpa buka tab stats. |

---

## 5. Tier 2 — Power features (setelah stabil)

- **F-11 Keybind conflict detection** — dua elemen pakai kombinasi sama → badge kuning + tooltip "also bound to Kill Aura".
- **F-12 Slider exact-input** — klik nilai → ketik angka → Enter; validasi clamp.
- **F-13 Dropdown grouping + "max selected"** — header grup, limit multi-select, tombol Clear.
- **F-14 Notification center** — ikon lonceng di status bar, riwayat 50 notif, klik untuk buka lagi.
- **F-15 Element context menu** (klik kanan): Reset to default, Copy flag, Reveal in tab.
- **F-16 Value tooltips on drag** — bubble nilai mengikuti thumb slider (bukan cuma angka statis).
- **F-17 Composite elements** — `Table` (kolom, sortable), `PlayerPicker` (list pemain + search + multi-select), `KeyValue` (baris stat), `ProgressBar` (determinate/indeterminate), `Code` (mono + copy), `Banner` (gambar rounded).
- **F-18 Rich text** — markup ringan `**bold**`, `` `code` ``, `[link](url)` di Paragraph/Label.
- **F-19 Virtualisasi list** — tab dengan 200+ elemen hanya membuat instance untuk baris yang terlihat; recycle saat scroll. (WindUI punya `tests/200Elements.lua`; kita jadikan jaminan performa.)
- **F-20 Reset-all / factory reset** — "Reset tab ini", "Reset semua ke default", dengan konfirmasi dialog.
- **F-21 Custom element API** — `Sable:RegisterElement("MyWidget", factory)` + registry ikon custom (`Sable:AddIcon`).
- **F-22 Theme registry** — `Sable:AddTheme{...}`, `Sable:AddAccent{...}`; hub bisa bawa tema sendiri.
- **F-23 Config preview / diff** — sebelum load, tampilkan berapa elemen berubah.
- **F-24 HUD widgets** — watermark, keybind list (toggle pakai `Tab`), server info, dengan visibilitas diatur dari tab Interface.
- **F-25 Autosave on `game:GetService("Players").LocalPlayer.OnTeleport`** — flush config sebelum teleport/rejoin.

---

## 6. Tier 3 — Ekosistem & DX

- **F-26 Type definitions** (`Sable.d.luau`) untuk autocomplete Luau LSP + docs API per elemen.
- **F-27 Version + update check** — `Sable.Version`, cek raw GitHub sekali saat load (non-blocking), chip "Update available" di header.
- **F-28 Localization** — tabel string internal, `Sable:SetLanguage("id")` (WindUI punya modulnya; kita ikut supaya hub ID bisa pakai).
- **F-29 Plugin pages** — hub bisa daftar halaman sidebar sendiri (mis. Dashboard statistik) dengan kontrak `{ Title, Icon, Render }`.
- **F-30 Dev mode / HMR** — reload library tanpa reinject di Studio.
- **F-31 Multi-window** — window kedua (mis. "Stats") yang independen dari window utama.
- **F-32 Sound/haptic feedback** opsional (toggle on/off, default off).

---

## 7. API yang direncanakan untuk fitur kunci

```lua
-- F-01 Command palette: aksi custom dari hub
win:AddCommand({
    Title = "Rejoin server",
    Category = "Action",
    Icon = "refresh",
    Keywords = { "rejoin", "reconnect" },
    Run = function() game:GetService("TeleportService"):Teleport(game.PlaceId) end,
})

-- F-02 Dependency deklaratif
farm:Toggle({ Title = "Kill Aura", Flag = "KillAura" })
farm:Slider({
    Title = "Radius", Min = 1, Max = 100, Default = 28, Suffix = " studs",
    Flag = "KillAuraRadius",
    DependsOn = { KillAura = true },            -- atau Visible = function() ... end
})

-- F-03 / F-04 config + error handling
local cfg = win:Configs()
cfg:Save("farm-utama")
local code = cfg:Export("farm-utama")           -- "sable://..."
win:Notify({ Title = "Config loaded", Content = "farm-utama · 14 elements", Kind = "success" })
Sable.NotifyOnError = true                      -- callback error -> toast + tercatat

-- F-06 keyboard shortcuts
win:Bind("Ctrl+S", function() cfg:Save() end)

-- F-15 / F-02 programmatic control + flags
win:Set("KillAura", true)
print(win:Get("KillAura"))                      -- true
win:OnFlagChanged("KillAura", function(v) print("aura:", v) end)
```

---

## 8. Catatan teknis & risiko

1. **Acrylic terdeteksi / berat** → blur harus opt-in, fallback otomatis; Fluent sendiri memberi catatan ini.
2. **Executor minim** → semua fungsi filesystem dicek keberadaannya sekali di awal (`_G` shim table), jangan `pcall` berulang di hot path; Studio = in-memory config.
3. **Performa** → target 60fps dengan 250 elemen: tidak ada loop per frame selain satu updater FPS; scroll pakai `AutomaticCanvasSize`; tab lazy-build; virtualisasi untuk list panjang.
4. **Fokus input** → keybind global wajib cek `UserInputService:GetFocusedTextBox()` agar tidak mencuri tombol saat user mengetik (termasuk TextBox milik Sable sendiri).
5. **ZIndex** → semua layer overlay (`dropdown`, `tooltip`, `notif`, `dialog`, `palette`) di ScreenGui terpisah seperti WindUI, supaya tidak terpotong `ClipsDescendants` konten.
6. **Ukuran build** → satu file `dist/Sable.lua` versi bundle untuk `loadstring`, sumber tetap modular untuk development.
7. **Keamanan** → tidak ada eksekusi kode dari config/share-code; import hanya memetakan flag → nilai dengan tipe yang sudah terdaftar di elemen.

---

## 9. Rekomendasi scope build

| Tahap | Isi | Estimasi porsi |
|---|---|---|
| **v1.0 — Rilis** | Semua **Tier 0** + **F-01 s/d F-10** (Tier 1) | ~70% effort |
| **v1.1** | F-11 s/d F-18 (power features, composite elements) | ~20% |
| **v1.2** | F-19 s/d F-25 (virtualisasi, plugin, HUD, teleport flush) | ~7% |
| **v1.3+** | Tier 3 (types, localization, multi-window) | ~3% |

Urutan pengerjaan v1.0: core (`Creator`, theme tokens, `ScreenGui` layers) → window & shell → elemen dasar → keybind → config & settings → notifications/dialog/tooltip → palette & search → dependency system → polish mobile + error handling.
