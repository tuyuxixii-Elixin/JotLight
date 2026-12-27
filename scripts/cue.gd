extends AudioStreamPlayer

func chime(hz := 740.0, duration := 1.25):
	var wav := AudioStreamWAV.new()
	wav.mix_rate = 22050
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var samples := PackedByteArray()
	samples.resize(int(duration*wav.mix_rate)*2)
	for i in samples.size() >> 1:
		var t := float(i)/wav.mix_rate
		var a := TAU*hz*t
		var amp := minf(1.0,t*200.0)*exp(-7.0*t/duration)
		samples.encode_s16(i*2,int(4100.0*amp*(sin(a)+0.4*sin(a*2.71))))
	wav.data = samples
	stream = wav
	play()

func _exit_tree() -> void:
	stop()
	stream = null
