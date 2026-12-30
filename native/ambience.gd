extends Node

var wind := AudioStreamPlayer.new()
var hoof := AudioStreamPlayer.new()
var height := Vector4.ZERO
var enabled := false

# A looping breeze and short, layered hoof impacts are synthesized once.
func _ready():
	var rng := RandomNumberGenerator.new()
	rng.seed = 5478
	var samples := PackedByteArray()
	samples.resize(2 * 22050 * 5)
	var air := 0.0
	for i in samples.size() / 2:
		var t := i / 22050.0
		air = lerpf(air, rng.randf_range(-1,1), 0.076)
		var gust := (1.0 - cos(TAU*t/5)) * 0.3 + 0.45
		samples.encode_s16(i*2, int(air * gust * 4900))
	wind.stream = sample(samples, true)
	add_child(wind)
	samples = PackedByteArray()
	samples.resize(2 * 4600)
	for i in samples.size() / 2:
		var t := i / 22050.0
		air = lerpf(air, rng.randf_range(-1,1), 0.35)
		var thump := sin(TAU * (148*t - 334*t*t)) * exp(-34*t)
		var crack := air * exp(-96*t) + 0.38 * sin(TAU*520*t)*exp(-67*t)
		samples.encode_s16(i*2, int(12200 * (thump + crack) * minf(1, 1250*t)))
	hoof.stream = sample(samples, false)
	hoof.max_polyphony = 5
	add_child(hoof)

func sample(data: PackedByteArray, loop: bool) -> AudioStreamWAV:
	var clip := AudioStreamWAV.new()
	clip.format = AudioStreamWAV.FORMAT_16_BITS
	clip.mix_rate = 22050
	clip.data = data
	if loop:
		clip.loop_mode = AudioStreamWAV.LOOP_FORWARD
		clip.loop_end = data.size() / 2
	return clip

func toggle():
	enabled = not enabled
	if enabled:
		wind.play()
	else:
		wind.stop()
		hoof.stop()

func update(feet: Array[Vector3], rate: float):
	for i in 4:
		if enabled and rate > 0.1 and feet[i].y < 0.005 and height[i] >= 0.005:
			hoof.pitch_scale = randf_range(0.9,1.12) * (0.93 if i > 1 else 1.03)
			hoof.volume_db = -11.0 + rate * 3
			hoof.play()
		height[i] = feet[i].y
