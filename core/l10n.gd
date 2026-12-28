class_name L10n
extends RefCounted
## Translate presentation strings before formatting. Never translate user names, IDs or save keys.
const LANGUAGES := ["en", "es"]
static var locale := "en"


static func use(code: String) -> void:
	locale = code if code in LANGUAGES else "en"
	TranslationServer.set_locale(locale)


static func choices(values: Array) -> Array[String]:
	var translated: Array[String] = []
	for value: String in values:
		translated.append(t(value))
	return translated


static func t(source: String) -> String:
	if locale == "en":
		return source
	return Spanish.TEXT.get(source, source)
