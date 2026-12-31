class_name Sound
extends Node
## Bruitages et musique. Les fichiers de assets/sons sont fabriqués par art/sons/composer.py.
## Rien ici ne touche aux règles : couper le son ne change pas le match.

const FOLDER := "res://assets/sons/"
const MUSIC := "Musique"
const EFFECTS := "Effets"
const EFFECT_NAMES: Array[String] = ["clic", "choix", "retrait", "achat", "tampon", "vol", "pose", "bonus", "malus", "capacite",
	"destruction", "passe", "chrono", "a_vous", "manche_gagnee", "manche_perdue", "victoire", "defaite"]
const MUSIC_NAMES: Array[String] = ["menu", CardDB.ALLIANCE, CardDB.SHADOW]
const STEPS := 10          ## le volume va de 0 à 10
const VOICES := 10         ## bruitages qui peuvent se superposer
const FADE := 1.2          ## fondu entre deux musiques
const DUCK_DB := -14.0     ## la musique s'efface sous les fanfares

var playing := ""          ## musique en cours
var last_effect := ""
var _effects := {}
var _music := {}           ## nom : AudioStreamPlayer
var _fades := {}           ## nom : Tween
var _voices: Array[AudioStreamPlayer] = []
var _next := 0
var _duck: Tween


func _init() -> void:
	for bus: String in [MUSIC, EFFECTS]:
		if AudioServer.get_bus_index(bus) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, bus)
	# Gain de la fanfare, séparé du volume choisi par le joueur.
	if AudioServer.get_bus_effect_count(AudioServer.get_bus_index(MUSIC)) == 0:
		AudioServer.add_bus_effect(AudioServer.get_bus_index(MUSIC), AudioEffectAmplify.new())


func _ready() -> void:
	for id in EFFECT_NAMES:
		_effects[id] = load(FOLDER + id + ".wav")
	for i in VOICES:
		_voices.append(_player(EFFECTS))
	for id in MUSIC_NAMES:
		var stream: AudioStreamOggVorbis = load(FOLDER + "musique_" + id + ".ogg")
		stream.loop = true
		_music[id] = _player(MUSIC)
		_music[id].stream = stream


func _player(bus: String) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.bus = bus
	add_child(p)
	return p


## Volumes de 0 à 10. « muted » coupe tout sans perdre le réglage.
func set_volumes(music: int, effects: int, muted: bool) -> void:
	_set_bus(MUSIC, 0 if muted else music)
	_set_bus(EFFECTS, 0 if muted else effects)


func _set_bus(bus: String, volume: int) -> void:
	var index := AudioServer.get_bus_index(bus)
	AudioServer.set_bus_mute(index, volume <= 0)
	AudioServer.set_bus_volume_db(index, linear_to_db(pow(maxi(1, volume) / float(STEPS), 1.6)))


func play(id: String, pitch_spread := 0.0) -> void:
	last_effect = id
	var voice := _voices[_next]
	_next = (_next + 1) % VOICES
	voice.stream = _effects[id]
	voice.pitch_scale = 1 + randf_range(-pitch_spread, pitch_spread)
	voice.play()


## Fanfare de fin de manche ou de match : la musique baisse, puis revient.
func fanfare(id: String) -> void:
	play(id)
	var gain: AudioEffectAmplify = AudioServer.get_bus_effect(AudioServer.get_bus_index(MUSIC), 0)
	if _duck:
		_duck.kill()
	_duck = create_tween()
	_duck.tween_property(gain, "volume_db", DUCK_DB, 0.12)
	_duck.tween_interval(_effects[id].get_length() * 0.7)
	_duck.tween_property(gain, "volume_db", 0.0, 1.0)


## Passe à une autre musique en fondu. Sans effet si elle joue déjà.
func music(id: String) -> void:
	if id == playing:
		return
	if playing != "":
		var old: AudioStreamPlayer = _music[playing]
		_fade(playing, -50.0).tween_callback(old.stop)
	playing = id
	var next: AudioStreamPlayer = _music[id]
	if not next.playing:
		next.volume_db = -50.0
		next.play()
	_fade(id, 0.0)


func _fade(id: String, volume: float) -> Tween:
	if _fades.has(id):
		_fades[id].kill()
	var t := create_tween()
	_fades[id] = t
	t.tween_property(_music[id], "volume_db", volume, FADE).set_ease(Tween.EASE_OUT if volume == 0 else Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	return t
