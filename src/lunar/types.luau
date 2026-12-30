--!strict

export type ThemePalette = { [string]: Color3 }

export type StorageAdapter = {
	isfile: (path: string) -> boolean,
	readfile: (path: string) -> string,
	writefile: (path: string, content: string) -> (),
	isfolder: (path: string) -> boolean,
	makefolder: (path: string) -> (),
	delfile: (path: string) -> (),
	listfiles: ((path: string) -> { string })?,
}

export type ConfigurationOptions = {
	fileName: string?,
	folderName: string?,
	customFolder: string?,
	autoSave: boolean?,
	autoLoad: boolean?,
	storage: StorageAdapter?,
}

export type WindowConfig = {
	title: string?,
	subtitle: string?,
	theme: (string | ThemePalette)?,
	themes: { [string]: ThemePalette }?,
	gameName: string?,
	locale: string?,
	localeNames: { [string]: string }?,
	translations: { [string]: { [string]: string } }?,
	translator: ((source: string, localeId: string) -> string?)?,
	anonymous: boolean?,
	configuration: ConfigurationOptions?,
}

export type TabConfig = {
	name: string,
	icon: (number | string)?,
}

export type GroupConfig = {
	parent: Instance,
	title: string,
	icon: (number | string)?,
}

export type ToggleConfig = {
	parent: Instance,
	text: string,
	default: boolean,
	callback: ((enabled: boolean) -> ())?,
	description: string?,
	tag: string?,
	options: ((parent: Instance) -> ())?,
	colorpicker: { [string]: any }?,
	flag: string?,
	persist: boolean?,
}

export type SliderConfig = {
	parent: Instance,
	text: string,
	min: number,
	max: number,
	default: number,
	step: number?,
	tag: string?,
	suffix: string?,
	valueLabels: { [number]: string }?,
	callback: ((value: number) -> ())?,
	flag: string?,
	persist: boolean?,
}

export type DropdownConfig = {
	parent: Instance,
	text: string,
	options: { string },
	multiple: boolean?,
	default: (string | { string })?,
	optionColors: { [string]: Color3 }?,
	callback: ((value: any) -> ())?,
	flag: string?,
	persist: boolean?,
}

export type InputConfig = {
	parent: Instance,
	text: string,
	placeholder: string?,
	default: string?,
	maxLength: number?,
	callback: ((value: string) -> ())?,
	flag: string?,
	persist: boolean?,
}

export type ButtonConfig = {
	parent: Instance,
	text: string,
	icon: (number | string)?,
	description: string?,
	callback: (() -> ())?,
}

export type ColorpickerConfig = {
	parent: Instance,
	text: string,
	default: Color3?,
	transparency: number?,
	colors: { { id: string, default: Color3, text: string?, transparency: number? } }?,
	callback: ((color: Color3, transparency: number, id: string?) -> ())?,
	flag: string?,
	persist: boolean?,
}

export type StatConfig = {
	parent: Instance,
	text: string,
	default: number,
	prefix: string?,
	suffix: string?,
	display: string?,
	compact: boolean?,
}

export type NotifyConfig = {
	icon: (number | string)?,
	title: string?,
	message: string,
	duration: number?,
}

export type PopupConfig = {
	icon: (number | string)?,
	title: string,
	message: string,
	confirmCallback: (() -> ())?,
	cancelCallback: (() -> ())?,
}

return {}
