extends Node
## Separate voices keep the slot mechanism and payout melody audible during battle.
const LEVER := preload("res://audio/slot_lever.wav")
const TEETH := preload("res://audio/slot_teeth.wav")
const STOP := preload("res://audio/slot_stop.wav")
const HORN := preload("res://audio/slot_horn.wav")
const SWARM := preload("res://audio/slot_swarm.wav")
const RETURN := preload("res://audio/pay_return.wav")
const WIN := preload("res://audio/pay_win.wav")
const JACKPOT := preload("res://audio/pay_jackpot.wav")
const COIN := preload("res://audio/coin.wav")

var enabled := true
var lever: AudioStreamPlayer
var ratchet: AudioStreamPlayer
var latch: AudioStreamPlayer
var award: AudioStreamPlayer
var wallet: AudioStreamPlayer
var horn: AudioStreamPlayer
var swarm: AudioStreamPlayer

func _ready() -> void:
	lever = _voice(LEVER, -3)
	ratchet = _voice(TEETH, -15)
	latch = _voice(STOP, -5)
	award = _voice(WIN, -4)
	wallet = _voice(COIN, -15)
	horn = _voice(HORN, -8)
	swarm = _voice(SWARM, -11)

func _voice(stream: AudioStream, level: float) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = stream
	player.volume_db = level
	add_child(player)
	return player

func silence() -> void:
	for player: AudioStreamPlayer in get_children():
		player.stop()

func pull(from_second := 0.0) -> void:
	if enabled:
		lever.play(from_second)

func reels(machine, before: float, tooth_before: int) -> void:
	if not enabled:
		return
	for i in machine.SIZE:
		var stop_time := float(machine.stop_time(i))
		if before < stop_time and machine.elapsed >= stop_time:
			latch.pitch_scale = lerpf(0.83,1.32,float(i)/(machine.SIZE-1))
			latch.play()
	if machine.active and machine.elapsed > 0.105 and floori(machine.reel_position(machine.SIZE-1)*2.0) != tooth_before:
		ratchet.pitch_scale = lerpf(1.12,0.81,machine.elapsed/machine.DURATION)
		ratchet.play()

func payout(profit: float, jackpot: bool) -> void:
	if enabled:
		award.stream = JACKPOT if jackpot else WIN if profit > 0 else RETURN
		award.volume_db = -4.0 if profit > 0 else -12.0
		award.pitch_scale = 0.90 if profit < 0 else 1.0
		award.play()

func bank(last: bool) -> void:
	if enabled:
		wallet.pitch_scale = 1.22 if last else 1.04
		wallet.play()


func hazards(summoned_scouts: bool, triggered_frenzy: bool) -> void:
	if not enabled:
		return
	if summoned_scouts:
		horn.play()
	if triggered_frenzy:
		swarm.play()
