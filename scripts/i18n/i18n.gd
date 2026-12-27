extends Node
## Loads the bundled translations and applies the saved locale.

signal locale_changed(locale: String)

const LOCALE_KEY := "locale"
const DEFAULT_LOCALE := "en"
const AVAILABLE_LOCALES: Array[String] = ["en", "zh_CN"]
const LOCALE_NAMES := {"en": "English", "zh_CN": "中文"}
const TRANSLATION_CSV := "res://resources/i18n/ui_zh_CN.zh_CN.translation"


func _ready() -> void:
	var csv := ResourceLoader.load(TRANSLATION_CSV)
	if csv != null:
		TranslationServer.add_translation(csv)
	var locale := _load_locale()
	TranslationServer.set_locale(locale)


func _load_locale() -> String:
	var config := ConfigFile.new()
	if config.load("user://settings.cfg") != OK:
		return DEFAULT_LOCALE
	var stored: Variant = config.get_value("settings", LOCALE_KEY, DEFAULT_LOCALE)
	if not (stored is String):
		return DEFAULT_LOCALE
	return stored


func set_locale(locale: String) -> void:
	TranslationServer.set_locale(locale)
	var config := ConfigFile.new()
	config.load("user://settings.cfg")
	config.set_value("settings", LOCALE_KEY, locale)
	config.save("user://settings.cfg")
	locale_changed.emit(locale)


func get_available_locales() -> Array[String]:
	return AVAILABLE_LOCALES


func get_locale_name(locale: String) -> String:
	return LOCALE_NAMES.get(locale, locale)