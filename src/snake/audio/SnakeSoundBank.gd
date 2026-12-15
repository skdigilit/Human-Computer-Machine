class_name SnakeSoundBank
extends RefCounted

## Builds the Snake sound commands' sounds in code, so the game ships no audio
## files. Each sound is a short mono 16-bit AudioStreamWAV, synthesised once and
## cached: CHIME is two bright rising notes, BOOM a low falling rumble.

const MIX_RATE := 22050
const PEAK_AMPLITUDE := 0.45

## CHIME: two notes, the second a fifth above the first.
const CHIME_NOTES_HZ: Array[float] = [880.0, 1318.5]
const CHIME_NOTE_SECONDS := 0.12
const CHIME_DECAY := 18.0

## BOOM: a square wave sliding down in pitch with a soft noise layer.
const BOOM_START_HZ := 140.0
const BOOM_END_HZ := 45.0
const BOOM_SECONDS := 0.35
const BOOM_DECAY := 7.0
const BOOM_NOISE_MIX := 0.35

static var _cache: Dictionary = {}

## The cached stream for a sound command op, or null for any other op.
static func stream_for(op: int) -> AudioStreamWAV:
	if _cache.has(op):
		return _cache[op]
	var samples := PackedFloat32Array()
	match op:
		InstructionDef.Op.CHIME:
			samples = _chime_samples()
		InstructionDef.Op.BOOM:
			samples = _boom_samples()
		_:
			return null
	var stream := _to_stream(samples)
	_cache[op] = stream
	return stream

## Each chime note is a sine with a fast exponential decay, played back to back.
static func _chime_samples() -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	var note_length := int(CHIME_NOTE_SECONDS * MIX_RATE)
	for frequency in CHIME_NOTES_HZ:
		for i in note_length:
			var t := float(i) / MIX_RATE
			samples.append(sin(TAU * frequency * t) * exp(-CHIME_DECAY * t))
	return samples

## A falling square wave mixed with seeded noise, so the boom sounds the same
## every time it plays.
static func _boom_samples() -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var length := int(BOOM_SECONDS * MIX_RATE)
	var phase := 0.0
	for i in length:
		var t := float(i) / MIX_RATE
		var frequency := lerpf(BOOM_START_HZ, BOOM_END_HZ, t / BOOM_SECONDS)
		phase = fmod(phase + frequency / MIX_RATE, 1.0)
		var square := 1.0 if phase < 0.5 else -1.0
		var noise := rng.randf_range(-1.0, 1.0)
		var mixed := square * (1.0 - BOOM_NOISE_MIX) + noise * BOOM_NOISE_MIX
		samples.append(mixed * exp(-BOOM_DECAY * t))
	return samples

## Pack -1..1 samples into a 16-bit little-endian mono WAV stream.
static func _to_stream(samples: PackedFloat32Array) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var value := int(clampf(samples[i] * PEAK_AMPLITUDE, -1.0, 1.0) * 32767.0)
		data.encode_s16(i * 2, value)
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = MIX_RATE
	stream.stereo = false
	stream.data = data
	return stream
