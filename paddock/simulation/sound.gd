extends Node
## Filtered wind and independently varied toe/heel pulses at each hoof strike.
var air:=AudioStreamPlayer.new()
var hoof:=AudioStreamPlayer.new()
var muted:=false
var rng:=RandomNumberGenerator.new()
var loudness:float=0.
func _ready():
	rng.seed=981763
	air.stream=render_sound(true)
	air.volume_db=-29.
	add_child(air)
	air.play()
	hoof.max_polyphony=7
	hoof.stream=render_sound(false)
	add_child(hoof)

func render_sound(breeze:bool)->AudioStreamWAV:
	var stream:=AudioStreamWAV.new()
	var sample_rate:=24000
	stream.mix_rate=sample_rate
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	var duration:=7.0 if breeze else .228
	var pcm:=PackedByteArray()
	pcm.resize(roundi(2*duration*sample_rate))
	var low:=0.
	var high:=0.
	for i in pcm.size()/2:
		var t:=float(i)/sample_rate
		var sample:=rng.randf_range(-1.,1.)
		low=lerpf(low,sample,.052)
		high=lerpf(high,sample,.357)
		var value:=low*(.73-.351*cos(t*TAU/7.)-.23*cos(t*TAU/3.5))+.032*high
		if not breeze:
			value=0.
			for offset:float in [0.,.029]:
				var u:=t-offset
				if u<0.: continue
				var pulse:=(.48*sin(TAU*(121.-140.*u)*u)+.125*sin(1918.*u)+.32*high)*exp(-39.*u)
				value+=(pulse+.117*high*exp(-19.*u))*minf(1.,802.*u)*(.52 if offset>0. else 1.)
		pcm.encode_s16(i*2,clampi(int(31800.*value),-32767,32767))
	stream.data=pcm
	if breeze:
		stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
		stream.loop_end=pcm.size()/2
	return stream

func step(force:float):
	if muted: return
	hoof.pitch_scale=rng.randf_range(.827,1.084)-.086*force
	hoof.volume_db=-14.+force*10.
	hoof.play()

func mix_air(v:float,dt:float):
	loudness=lerpf(loudness,v,1.-exp(-dt*2.35))
	air.volume_db=-80 if muted else -22.+loudness*1.02
	air.pitch_scale=.884+.037*loudness

func stop():
	air.stop()
	hoof.stop()
