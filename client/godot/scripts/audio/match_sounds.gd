class_name MatchSounds
extends RefCounted
## Which sound belongs to which match event, and how tense the music should be.

const COMBAT_AFTER := 15.0
const SIMPLE: Dictionary[String, String] = {
	"shot": "arrow_shot", "block": "block", "returned": "returned", "shatter": "shatter", "crate_warning": "crate_warning",
	"crate_land": "crate_land", "crate_open": "crate_open", "crack": "crack", "break": "collapse", "quake": "quake",
	"hazard_warning": "hazard", "meteor": "meteor", "out": "eliminated", "stage": "collapse", "overtime": "hazard", "boom": "explosion",
}


static func play_event(event: Dictionary, at: Vector2) -> void:
	var what: String = event.get("what", "")
	match event["type"]:
		"thud":
			Sound.play("arrow_stone" if what == "stone" else "arrow_wood", at)
		"hit":
			Sound.play("axe_impact" if what == "axe" else "arrow_player", at)
			Sound.play("hurt", at, -4.0, 0.15)
		"pickup":
			Sound.play("arrow_pickup" if what == "arrow" else "weapon_pickup", at)
		"throw":
			Sound.play("throw_%s" % what, at)
		"clang":
			Sound.play("axe_impact" if what == "axe" else "clang", at, -3.0)
		"hazard":
			if what == "wind":
				Sound.play("wind", at)
			elif what == "gravity":
				Sound.play("low_gravity", at)
		_:
			if SIMPLE.has(event["type"]):
				Sound.play(SIMPLE[event["type"]], at)


static func mood_for(state: ArenaState, teams: bool) -> SoundDirector.Mood:
	if state.phase != "playing":
		return SoundDirector.Mood.CALM
	var standing := 0
	for player: ArenaState.PlayerState in state.players.values():
		if player.inMatch and player.alive:
			standing += 1
	var fighters: int = state.players.values().filter(func(p: ArenaState.PlayerState) -> bool: return p.inMatch).size()
	if state.overtime or state.stage == 2 or (standing <= 2 and not teams and fighters > 2):
		return SoundDirector.Mood.DRAMA
	return SoundDirector.Mood.COMBAT if state.elapsed >= COMBAT_AFTER or standing < fighters else SoundDirector.Mood.CALM
