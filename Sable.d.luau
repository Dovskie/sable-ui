--!strict
-- Sable v1.2.0 public API type definitions (Luau).
--
-- Usage:
--   local Sable = loadstring(game:HttpGet(url))() :: Sable
-- or require the definitions in a typed Luau project:
--   local Sable: Sable = require(path.to.Sable)
--   local win = Sable:Window({ Title = "My Hub" })
--
-- Shapes mirror dist/Sable.lua for v1.2.0. All option tables are optional
-- unless noted; unknown keys are ignored at runtime.

export type AccentName = "Signal" | "Mint" | "Iris" | "Rose" | "Ice" | "Mono" | string
export type SkinName = "Dark" | "Light" | string
export type DensityName = "Comfortable" | "Compact" | string
export type NotifyKind = "info" | "success" | "warn" | "error" | "good" | "warning" | "bad" | "danger" | string
export type ButtonStyle = "primary" | "ghost" | "danger" | string
export type KeybindMode = "Toggle" | "Hold" | "Always" | string
export type Flags = { [string]: any }

export type Connection = {
	Disconnect: (self: Connection) -> (),
	Connected: boolean?,
}

export type BindHandle = {
	Disconnect: (self: BindHandle) -> (),
}

-- ── elements ────────────────────────────────────────────────────────────────

export type ElementBase = {
	alive: boolean,
	visible: boolean,
	locked: boolean,
	value: any,
	cfg: { [string]: any },
	Get: (self: ElementBase) -> any,
	Set: (self: ElementBase, value: any, silent: boolean?) -> (),
	SetVisible: (self: ElementBase, visible: boolean) -> (),
	SetLocked: (self: ElementBase, locked: boolean, reason: string?) -> (),
	SetTitle: (self: ElementBase, text: string) -> (),
	SetDesc: (self: ElementBase, text: string?) -> (),
	SetTooltip: (self: ElementBase, text: string?) -> (),
	OnChanged: (self: ElementBase, fn: (value: any) -> ()) -> Connection,
	OnLockChanged: (self: ElementBase, fn: (locked: boolean) -> ()) -> (),
	Describe: (self: ElementBase) -> string,
	Reset: (self: ElementBase, silent: boolean?, force: boolean?) -> boolean,
	CaptureDefault: (self: ElementBase) -> (),
	ClickBlocked: (self: ElementBase) -> boolean,
	ShowContextMenu: (self: ElementBase, x: number?, y: number?) -> any,
	Destroy: (self: ElementBase) -> (),
}

export type ToggleElement = ElementBase & {
	Toggle: (self: ToggleElement) -> (),
}

export type SliderElement = ElementBase & {
	Step: (self: SliderElement, delta: number) -> (),
	Describe: (self: SliderElement) -> string,
}

export type DropdownOption = {
	Label: string?,
	Value: string?,
	Disabled: boolean?,
	Group: string?,
	header: string?,
	group: string?,
	options: DropdownOptions?,
	Options: DropdownOptions?,
	label: string?,
	value: string?,
	disabled: boolean?,
}

export type DropdownOptions = { string | DropdownOption }

export type DropdownValueItem = {
	label: string,
	value: string,
	disabled: boolean,
	group: string?,
}

export type DropdownElement = ElementBase & {
	Open: (self: DropdownElement) -> (),
	SetOptions: (self: DropdownElement, options: DropdownOptions) -> (),
	GetOptions: (self: DropdownElement) -> { DropdownValueItem },
	GetGroups: (self: DropdownElement) -> { string },
	GetMaxSelected: (self: DropdownElement) -> number?,
	SetMaxSelected: (self: DropdownElement, value: number?) -> number?,
}

export type InputElement = ElementBase & {
	Focus: (self: InputElement) -> (),
}

export type KeybindElement = ElementBase & {
	StartCapture: (self: KeybindElement) -> (),
	GetState: (self: KeybindElement) -> boolean,
	SetMode: (self: KeybindElement, mode: KeybindMode) -> (),
}

export type ColorpickerElement = ElementBase & {
	Open: (self: ColorpickerElement) -> (),
	SetTransparency: (self: ColorpickerElement, alpha: number, silent: boolean?) -> (),
	GetTransparency: (self: ColorpickerElement) -> number,
}

export type ButtonElement = ElementBase & {
	Invoke: (self: ButtonElement) -> (),
	SetText: (self: ButtonElement, text: string) -> (),
	SetLoading: (self: ButtonElement, loading: boolean) -> (),
}

export type ParagraphElement = ElementBase & {
	SetContent: (self: ParagraphElement, content: string | { string }) -> (),
}

export type DividerElement = ElementBase

export type TagElement = ElementBase & {
	Set: (self: TagElement, text: string, silent: boolean?) -> (),
}

export type AnyElement =
	ToggleElement
	| SliderElement
	| DropdownElement
	| InputElement
	| KeybindElement
	| ColorpickerElement
	| ButtonElement
	| ParagraphElement
	| DividerElement
	| TagElement

export type BaseElementConfig = {
	Title: string?,
	Desc: string?,
	Flag: string?,
	Default: any?,
	Callback: ((value: any) -> ())?,
	Tooltip: string?,
	DependsOn: { [string]: any }?,
	Visible: (boolean | ((flags: Flags) -> boolean))?,
	Locked: (boolean | ((flags: Flags) -> boolean))?,
	LockedTitle: string?,
	Save: boolean?,
	Ignore: boolean?,
}

export type ToggleConfig = BaseElementConfig & {
	Keybind: (EnumItem | string)?,
}

export type SliderConfig = BaseElementConfig & {
	Min: number?,
	Max: number?,
	Step: number?,
	Rounding: number?,
	Suffix: string?,
	Width: number?,
}

export type DropdownConfig = BaseElementConfig & {
	Options: DropdownOptions,
	Multi: boolean?,
	Searchable: boolean?,
	MaxSelected: number?,
	Max: number?,
}

export type InputConfig = BaseElementConfig & {
	Placeholder: string?,
	Numeric: boolean?,
	Pattern: string?,
	Finished: boolean?,
	Width: number?,
}

export type KeybindConfig = BaseElementConfig & {
	Mode: KeybindMode?,
	OnState: ((down: boolean) -> ())?,
}

export type ColorpickerConfig = BaseElementConfig & {
	Transparency: boolean?,
}

export type DialogInputConfig = {
	Default: string?,
	Placeholder: string?,
	Pattern: string?,
}

export type DialogOptions = {
	Title: string?,
	Content: string?,
	Input: (boolean | DialogInputConfig)?,
	ConfirmText: (string | false)?,
	CancelText: (string | false)?,
	Danger: boolean?,
	Dismissable: boolean?,
	OnConfirm: ((value: string?) -> ())?,
	OnCancel: (() -> ())?,
}

export type ButtonConfig = BaseElementConfig & {
	ButtonText: string?,
	Style: ButtonStyle?,
	Icon: string?,
	LoadingText: string?,
	Confirm: (boolean | DialogOptions)?,
}

export type ParagraphConfig = BaseElementConfig & {
	Content: (string | { string })?,
}

export type DividerConfig = BaseElementConfig & {
	Title: string?,
}

export type TagConfig = BaseElementConfig & {
	Text: string?,
}

export type ElementConfig = { [string]: any }

-- ── section / tab ───────────────────────────────────────────────────────────

export type SectionOptions = {
	Collapsed: boolean?,
}

export type Section = {
	title: string,
	collapsed: boolean,
	elements: { AnyElement },
	SetCollapsed: (self: Section, collapsed: boolean) -> (),
	-- Calling with no config collapses/expands the section; with a config it creates a Toggle row.
	Toggle: ((self: Section, cfg: nil) -> ()) & ((self: Section, cfg: ToggleConfig) -> ToggleElement),
	Slider: (self: Section, cfg: SliderConfig) -> SliderElement,
	Dropdown: (self: Section, cfg: DropdownConfig) -> DropdownElement,
	Input: (self: Section, cfg: InputConfig) -> InputElement,
	Keybind: (self: Section, cfg: KeybindConfig) -> KeybindElement,
	Colorpicker: (self: Section, cfg: ColorpickerConfig) -> ColorpickerElement,
	Button: (self: Section, cfg: ButtonConfig) -> ButtonElement,
	Paragraph: (self: Section, cfg: ParagraphConfig) -> ParagraphElement,
	Divider: (self: Section, cfg: DividerConfig?) -> DividerElement,
	Tag: (self: Section, cfg: TagConfig) -> TagElement,
	AddElement: (self: Section, typeName: string, cfg: ElementConfig?) -> AnyElement?,
	Add: (self: Section, element: AnyElement) -> (),
	Remove: (self: Section, element: AnyElement) -> (),
	SetTitle: (self: Section, text: string) -> (),
	VisibleCount: (self: Section) -> number,
	UpdateVisibility: (self: Section) -> (),
	Destroy: (self: Section) -> (),
}

export type TabConfig = {
	Title: string?,
	Icon: string?,
	Badge: string?,
}

export type Tab = {
	title: string,
	iconName: string,
	badge: string?,
	sections: { Section },
	elements: { AnyElement },
	Section: (self: Tab, title: string, opts: SectionOptions?) -> Section,
	Select: (self: Tab) -> Tab,
	SetBadge: (self: Tab, badge: string?) -> (),
	Destroy: (self: Tab) -> (),
}

-- ── overlays ────────────────────────────────────────────────────────────────

export type NotifyAction = {
	Title: string,
	Callback: (() -> ())?,
	Copy: string?,
}

export type NotifyOptions = {
	Kind: NotifyKind?,
	Title: string?,
	Content: string?,
	Duration: number?,
	Sticky: boolean?,
	Actions: { NotifyAction }?,
	History: boolean?, -- false keeps this toast out of the notification center history
	[key: string]: any,
}

export type NotifyHistoryEntry = {
	id: number,
	kind: string,
	title: string,
	content: string?,
	time: string,
	read: boolean,
	opts: NotifyOptions,
}

export type PaletteCommand = {
	Title: string,
	Category: string?,
	Icon: string?,
	Keywords: { string }?,
	Run: (win: Window) -> (),
}

export type Palette = {
	IsOpen: (self: Palette) -> boolean,
	Open: (self: Palette) -> (),
	Close: (self: Palette) -> (),
	Toggle: (self: Palette) -> (),
	Rebuild: (self: Palette, query: string) -> (),
	HandleInput: (self: Palette, input: InputObject) -> boolean,
}

-- ── config manager ──────────────────────────────────────────────────────────

export type SaveOptions = {
	Silent: boolean?,
}

export type ApplyOptions = {
	Save: boolean?,
	Name: string?,
}

export type ChangeItem = {
	flag: string,
	label: string,
	tab: string?,
	section: string?,
	from: string,
	to: string,
}

export type ConfigDiff = {
	changed: number,
	matched: number,
	unmapped: number,
	total: number?,
	name: string?,
	items: { ChangeItem },
}

export type SharePreview = {
	name: string,
	count: number,
	total: number,
	changed: number,
	changes: { ChangeItem },
	payload: { [string]: any },
}

export type ConfigManager = {
	active: string,
	dirty: boolean,
	ready: boolean,
	autosave: boolean,
	Save: (self: ConfigManager, name: string?, opts: SaveOptions?) -> (boolean, number | string),
	Load: (self: ConfigManager, name: string, opts: { [string]: any }?) -> (boolean, number | string | nil, string?),
	Reload: (self: ConfigManager) -> (boolean, number | string | nil, string?),
	Delete: (self: ConfigManager, name: string?) -> (boolean, string?),
	Rename: (self: ConfigManager, oldName: string?, newName: string) -> (boolean, string?),
	Duplicate: (self: ConfigManager, oldName: string?, newName: string) -> (boolean, string?),
	SwitchTo: (self: ConfigManager, name: string) -> (boolean, number | string | nil, string?),
	Exists: (self: ConfigManager, name: string) -> boolean,
	List: (self: ConfigManager) -> { string },
	Flush: (self: ConfigManager) -> (boolean, number | string),
	SetActive: (self: ConfigManager, name: string) -> (),
	SetAutosave: (self: ConfigManager, enabled: boolean) -> (),
	MarkDirty: (self: ConfigManager) -> (),
	Snapshot: (self: ConfigManager) -> (Flags, number),
	CountMatches: (self: ConfigManager, flags: Flags) -> number,
	DiffFlags: (self: ConfigManager, flags: Flags) -> ConfigDiff,
	DiffProfile: (self: ConfigManager, name: string?) -> (ConfigDiff?, string?),
	-- Dot call: win.config.FormatChanges(items, limit) or Sable.Config.FormatChanges(items, limit)
	FormatChanges: (items: { ChangeItem }, limit: number?) -> string,
	Export: (self: ConfigManager, name: string?) -> (string?, string?),
	Preview: (self: ConfigManager, code: string) -> (SharePreview?, string?),
	Apply: (self: ConfigManager, code: string, opts: ApplyOptions?) -> (boolean, number | string, number?),
	Decode: (code: string) -> ({ [string]: any }?, string?),
}

-- ── window ──────────────────────────────────────────────────────────────────

export type WindowConfig = {
	Title: string?,
	Subtitle: string?,
	Version: string?,
	Size: UDim2?,
	Width: number?,
	Height: number?,
	Accent: AccentName?,
	Skin: SkinName?,
	Density: DensityName?,
	Scale: number?,
	Acrylic: boolean?,
	ToggleKey: (EnumItem | string)?,
	Config: {
		Folder: string?,
		AutoLoad: (string | false)?,
		QuickProfiles: { string }?,
	}?,
}

export type Window = {
	Flags: Flags,
	flags: { [string]: AnyElement },
	touch: boolean,
	scale: number,
	userScale: number,
	designW: number,
	designH: number,
	minimized: boolean,
	closed: boolean,
	acrylic: boolean,
	acrylicSupported: boolean,
	toggleKey: string,
	activeTab: Tab?,
	tabs: { Tab },
	elements: { AnyElement },
	palette: Palette,
	config: ConfigManager,
	settings: { [string]: any },

	Tab: (self: Window, cfg: TabConfig) -> Tab,
	SelectTab: (self: Window, tabOrIndex: (Tab | number), silent: boolean?) -> (),

	Set: (self: Window, flag: string, value: any) -> boolean,
	Get: (self: Window, flag: string) -> any,
	GetElement: (self: Window, flag: string) -> AnyElement?,
	OnFlagChanged: (self: Window, flag: string, fn: (value: any) -> ()) -> () -> (),
	RefreshDeps: (self: Window) -> (),
	RefreshSections: (self: Window) -> (),
	JumpToElement: (self: Window, element: AnyElement, highlight: boolean?) -> boolean,

	SaveNow: (self: Window) -> boolean,
	SwitchProfile: (self: Window, name: string, opts: { Preview: boolean? }?) -> boolean,
	PromptReloadProfile: (self: Window) -> boolean,
	Configs: (self: Window) -> ConfigManager,
	ResetTab: (self: Window, target: (Tab | number | string)) -> (number, number, number),
	ResetAll: (self: Window) -> (number, number, number),
	PromptResetTab: (self: Window, target: (Tab | number | string)?) -> boolean,
	PromptResetAll: (self: Window) -> boolean,
	RefreshKeybindConflicts: (self: Window) -> (),

	OpenPalette: (self: Window) -> (),
	ClosePalette: (self: Window) -> (),
	TogglePalette: (self: Window) -> (),
	AddCommand: (self: Window, command: PaletteCommand) -> any,
	Bind: (self: Window, combo: string, fn: (input: InputObject?) -> ()) -> BindHandle?,

	Notify: (self: Window, opts: (NotifyOptions | string)) -> any,
	OpenNotificationCenter: (self: Window) -> boolean,
	ToggleNotificationCenter: (self: Window) -> boolean,
	CloseNotificationCenter: (self: Window) -> (),
	NotificationHistory: (self: Window) -> { NotifyHistoryEntry },
	ClearNotificationHistory: (self: Window) -> number,
	Dialog: (self: Window, opts: DialogOptions) -> any,
	Confirm: (self: Window, opts: DialogOptions) -> any,
	ShowPopover: (self: Window, anchor: GuiObject, width: number, height: number, onClose: (() -> ())?) -> Frame?,
	ShowPopoverAt: (self: Window, x: number, y: number, width: number, height: number, onClose: (() -> ())?) -> Frame?,
	ClosePopover: (self: Window) -> (),
	ShowContextMenu: (self: Window, element: AnyElement, x: number?, y: number?) -> any,
	CloseContextMenu: (self: Window) -> (),
	ClickBlocked: (self: Window) -> boolean,

	SetAccent: (self: Window, name: AccentName) -> boolean,
	NextAccent: (self: Window) -> boolean,
	SetSkin: (self: Window, name: SkinName) -> boolean,
	ToggleSkin: (self: Window) -> boolean,
	SetDensity: (self: Window, name: DensityName) -> boolean,
	SetScale: (self: Window, value: number) -> number,
	SetAcrylic: (self: Window, enabled: boolean) -> boolean,
	SetToggleKey: (self: Window, key: EnumItem | string) -> (),
	SetAutoload: (self: Window, enabled: boolean) -> boolean,

	Minimize: (self: Window) -> (),
	Restore: (self: Window) -> (),
	Toggle: (self: Window) -> (),
	Close: (self: Window) -> (),
	Destroy: (self: Window) -> (),
	ResetSize: (self: Window) -> (),
}

-- ── library entry points ────────────────────────────────────────────────────

export type UtilApi = {
	setClipboard: (text: string) -> boolean,
	fmtNum: (value: number) -> string,
	keyLabel: (key: string) -> string,
	isMobile: () -> boolean,
	[string]: any,
}

export type SableModule = {
	Version: string,
	NotifyOnError: boolean,
	Unloaded: boolean,
	Windows: { Window },
	Util: UtilApi,
	Theme: { [string]: any },
	ErrorLog: { [string]: any },
	OptionList: { [string]: any },
	NotifyHistory: { [string]: any },
	ContextMenu: { [string]: any },

	Window: (self: SableModule, cfg: WindowConfig?) -> Window,
	CreateWindow: (self: SableModule, cfg: WindowConfig?) -> Window,
	AddIcon: (self: SableModule, name: string, assetId: string) -> (),
	GetWindows: (self: SableModule) -> { Window },
	Unload: (self: SableModule) -> (),
}

-- Convenience alias: `local Sable: Sable = loadstring(...)()`.
export type Sable = SableModule

local exports: SableModule = {} :: any
return exports
