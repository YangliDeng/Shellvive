extends AudioStreamPlayer

@export var melody: AudioStreamWAV = preload("res://assets/Prototype2/music/current.wav")
@export var drums: AudioStreamWAV = preload("res://assets/Prototype2/music/rhythm.wav")
@export var distorted_bass: AudioStreamWAV = preload("res://assets/Prototype2/music/pressure.wav")

var layers := AudioStreamSynchronized.new()


func _ready() -> void:
	if process_mode == Node.PROCESS_MODE_DISABLED:
		return
	var stems: Array[AudioStreamWAV] = [melody, drums, distorted_bass]
	layers.stream_count = stems.size()
	for index in range(stems.size()):
		var loop := stems[index].duplicate() as AudioStreamWAV
		loop.loop_mode = AudioStreamWAV.LOOP_FORWARD
		loop.loop_begin = 0
		loop.loop_end = roundi(loop.get_length() * loop.mix_rate)
		layers.set_sync_stream(index, loop)
	stream = layers
	playback_type = AudioServer.PLAYBACK_TYPE_STREAM
	set_pace(0.0)
	play()


func set_pace(pace: float) -> void:
	pitch_scale = lerpf(1.0, 1.48, pace)
	layers.set_sync_stream_volume(0, -3.0 * smoothstep(0.45, 1.0, pace))
	layers.set_sync_stream_volume(1, linear_to_db(maxf(0.0001, smoothstep(0.10, 0.73, pace))))
	layers.set_sync_stream_volume(2, linear_to_db(maxf(0.0001, smoothstep(0.31, 0.94, pace))))
