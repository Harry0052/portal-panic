extends Node
## Boot: load content and the save file, configure the UI kit, start the flow.

const HOW_TO_PLAY := "Get the glowing ball into the green goal.\n\nThe ball always launches the same way, so you change where it goes with a pair of portals. Tap a glowing strip on a wall to put the cyan portal there, and another strip for the amber one. Tap a portal again to pick it up. Anything that goes into one portal comes out of the other, at the same speed, turned to face out of that wall.\n\nPress LAUNCH and watch. If it misses, its path stays on the board as a faint trail, so you can see what happened; move a portal and launch again. Some chambers have a wall you can tap to slide to another place.\n\nStars: one for solving the chamber, one for solving it within two launches, and one for a flight with no more than one bounce over par. Every solved flight is drawn in your notebook."


func _ready() -> void:
	GameData.load_all()
	Save.setup(Progress.DEFAULTS, Progress.SAVE_VERSION, Callable(), Progress.sanitize)
	var body: FontFile = load("res://assets/fonts/Outfit-Variable.ttf")
	var display: FontFile = load("res://assets/fonts/SpaceGrotesk-Variable.ttf")
	UI.configure(Pal.ui(), UI.weight(body, 500), UI.weight(body, 600), UI.weight(display, 700), 18.0)
	UI.text_scale = 1.15 if bool(Save.setting("large_text", false)) else 1.0
	App.start(self, {
		"screens": {
			"home": load("res://scenes/home.tscn"),
			"map": load("res://scenes/map.tscn"),
			"chamber": load("res://scenes/chamber.tscn"),
			"notebook": load("res://scenes/notebook.tscn"),
		},
		"first": "home",
		"bg": Pal.BLUE,
		"pause_modal": _pause_modal,
		"how_to_play": _how_to_play,
		"version": "Portal Panic %s" % str(ProjectSettings.get_setting("application/config/version", "1.0.0")),
		"credits": "Portal Panic\nGame design, chambers, code, art and sound are original to this project.\n\nFonts: Outfit and Space Grotesk, used under the SIL Open Font License 1.1.",
	})


func _how_to_play() -> void:
	App.push_modal(Panels.text_modal("How to play", HOW_TO_PLAY))


static func _pause_modal() -> KitModal:
	var m := KitModal.new("Paused", true, 340.0)
	m.add_button("Resume", "primary", "resume", Callable(), "play")
	m.add_action("Settings", "secondary", func() -> void: Panels.open_settings(), "gear")
	m.add_action("Chambers", "ghost", func() -> void:
		m.close("map")
		App.resume()
		if App.current != null and App.current.has_method("leave_to_map"):
			App.current.call("leave_to_map")
		else:
			App.go("map", {}), "grid", "PauseMap")
	return m
