class_name CampaignProgress extends RefCounted

## Which campaign missions the player has won (user spec 2026-12-22: the missions of a
## campaign unlock one after the other). Kept in its own file, so the settings and the
## saves stay untouched. Keys are the mission keys of CampaignCatalog ("wolf_1").

const DEFAULT_PATH: String = "user://campaign.cfg"
const SECTION: String = "completed"
## Section prefix of what a won mission hands to the next one (followers, warriors ...).
const CARRY_PREFIX: String = "carry_"
## Section prefix of the player's decisions in a won mission (user spec 2026-12-24).
const CHOICE_PREFIX: String = "choice_"
## DEBUG (user request 2026-12-23): true opens every mission, won or not. For the moment
## only; set it back to false before a release. Progress is still recorded as usual.
const DEBUG_UNLOCK_ALL: bool = true

## Tests point this at a file of their own (call reset_cache() afterwards).
static var path: String = DEFAULT_PATH
## Tests of the locking switch this off.
static var unlock_all: bool = DEBUG_UNLOCK_ALL
static var _loaded: bool = false
static var _done: Dictionary = {}   # mission key -> true
static var _carry: Dictionary = {}  # mission key -> {name: whole number}
static var _choices: Dictionary = {}  # mission key -> {question id: answer id}


static func is_completed(key: StringName) -> bool:
	_ensure_loaded()
	return _done.has(key)


static func mark_completed(key: StringName) -> void:
	_ensure_loaded()
	if key == &"" or _done.has(key):
		return
	_done[key] = true
	_save()


## What the won mission `key` hands on (MissionScript.carry_over), e.g. the followers saved
## in I.2. A replay replaces it.
static func set_carry(key: StringName, values: Dictionary) -> void:
	_ensure_loaded()
	if key == &"" or values.is_empty():
		return
	_carry[key] = values.duplicate()
	_save()


## Empty when the mission handed nothing on.
static func carry(key: StringName) -> Dictionary:
	_ensure_loaded()
	return (_carry.get(key, {}) as Dictionary).duplicate()


## The decisions the player made in the won mission `key` (MissionDirector.choices). A replay
## replaces them.
static func set_choices(key: StringName, values: Dictionary) -> void:
	_ensure_loaded()
	if key == &"" or values.is_empty():
		return
	_choices[key] = values.duplicate()
	_save()


## What the player answered to `question` in mission `key`; &"" when it was never decided (not
## won yet, or won before the question existed), so a later mission needs a default.
static func choice(key: StringName, question: StringName) -> StringName:
	_ensure_loaded()
	return StringName((_choices.get(key, {}) as Dictionary).get(question, &""))


static func _save() -> void:
	var cfg: ConfigFile = ConfigFile.new()
	for k in _done:
		cfg.set_value(SECTION, String(k), true)
	for k in _carry:
		for entry in _carry[k]:
			cfg.set_value(CARRY_PREFIX + String(k), String(entry), int(_carry[k][entry]))
	for k in _choices:
		for question in _choices[k]:
			cfg.set_value(CHOICE_PREFIX + String(k), String(question), String(_choices[k][question]))
	var error: Error = cfg.save(path)
	if error != OK:
		push_warning("CampaignProgress: '%s' nicht geschrieben (%s)" % [path, error_string(error)])


## The first mission of a campaign is open, every other one once the one before it is won.
static func is_unlocked(campaign: StringName, index: int) -> bool:
	if index < 0 or index >= CampaignCatalog.mission_count(campaign):
		return false
	return unlock_all or index == 0 or is_completed(CampaignCatalog.key(campaign, index - 1))


## The mission to show first: the first open one that is not won yet, else the last.
static func current_index(campaign: StringName) -> int:
	var count: int = CampaignCatalog.mission_count(campaign)
	for i in range(count):
		if not is_completed(CampaignCatalog.key(campaign, i)):
			return i
	return maxi(count - 1, 0)


static func reset_cache() -> void:
	_loaded = false
	_done.clear()
	_carry.clear()
	_choices.clear()


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg: ConfigFile = ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for section in cfg.get_sections():
		for k in cfg.get_section_keys(section):
			if section == SECTION:
				if bool(cfg.get_value(section, k, false)):
					_done[StringName(k)] = true
			elif section.begins_with(CARRY_PREFIX):
				var from: StringName = StringName(section.trim_prefix(CARRY_PREFIX))
				if not _carry.has(from):
					_carry[from] = {}
				_carry[from][k] = int(cfg.get_value(section, k, 0))
			elif section.begins_with(CHOICE_PREFIX):
				var made_in: StringName = StringName(section.trim_prefix(CHOICE_PREFIX))
				if not _choices.has(made_in):
					_choices[made_in] = {}
				_choices[made_in][StringName(k)] = StringName(str(cfg.get_value(section, k, "")))
