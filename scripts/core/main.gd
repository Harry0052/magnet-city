extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Drag left and right anywhere on the street to steer your magnet. It rolls up the street by itself.\n\nAnything metal within its pull (the dashed ring) slides in and sticks, and your magnet grows. The heavier it gets, the wider it pulls and the higher its tier: tier 1 pulls paperclips and screws, tier 2 cans and wrenches, tier 3 bikes and carts, tier 4 road signs, lamp posts and toy cars. Something too heavy wobbles and shows the tier it needs.\n\nReach the district's target mass before the 90 seconds run out. More mass earns more stars. Pull five things of the same metal in a row (steel, tin or brass) for a sorting bonus, and quick pickups build a combo.\n\nA retry is the very same street. Reaching a district's target opens the next one. Stars open new magnets, and everything you collect builds sculptures in the museum - even on runs that miss the target."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Nunito-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/Fredoka-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 700), UI.weight(body, 800), UI.weight(display, 600), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"districts": load("res://scenes/districts.tscn"),
			"run": load("res://scenes/run.tscn"),
			"museum": load("res://scenes/museum.tscn"),
		},
		"first": "home",
		"bg": Pal.PALE,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Magnet City %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Magnet City\nGame design, districts, code, art and sound are original to this project.\n\nFonts: Nunito and Fredoka, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


## The pause menu: the clock is frozen. Play on, restart (asks first), settings, or the districts.
static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	var l := UI.label("The clock is stopped.", 17, Pal.INK_SOFT, true)
	m.add(l)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	if App.current != null and App.current.has_method("restart_run"):
		m.add_action("Restart", "secondary", func() -> void:
			m.close("restart")
			App.resume()
			App.current.call("restart_run"), "undo", "PauseRestart")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Districts", "ghost", func() -> void:
		m.close("districts")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_districts"):
			App.current.call("leave_to_districts")
		else:
			App.go("districts", {}), "grid", "PauseDistricts")
	return m
