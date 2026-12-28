class_name Leveller
extends RefCounted
## Brings a voice to the same loudness whatever microphone it comes from: quiet ones up, loud ones down.
## What would still stick out is bent over softly instead of being cut off.

const AIM := 0.20                      # how loud speech comes out (RMS; about -14 dB)
const MOST := 50.0                     # a very quiet microphone gets this much louder and no more
const LEAST := 0.4
const KNEE := 0.62                     # from here on peaks are bent over
const PIECE := 0.04                    # so many seconds are looked at together
const UP := 18.0                       # how fast it may get louder, dB a second

var gain := 6.0                        # where an ordinary headset begins
var says := PackedFloat32Array()       # how loud each piece of the last lot came out, 0..1 (for the mouth)
var _speech := 0.0                     # how loudly they speak, as it comes in

## `most`: louder than this many times it is not made (a noisy room would be heard).
func run(pcm: PackedFloat32Array, rate: int, most := MOST) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(pcm.size())
	says.clear()
	var piece := maxi(1, int(rate * PIECE))
	var at := 0
	while at < pcm.size():
		var to := mini(at + piece, pcm.size())
		var rms := loud(pcm, at, to)
		var secs := float(to - at) / rate
		# up at once, down slowly, and hardly at all in the gaps between words
		if rms > _speech:
			_speech = lerpf(_speech, rms, 1.0 - exp(-secs / 0.07))
		elif rms > _speech * 0.16:
			_speech = lerpf(_speech, rms, 1.0 - exp(-secs / 1.6))
		else:
			_speech *= pow(10.0, -secs * 1.5 / 20.0)
		var want := clampf(AIM / maxf(_speech, 0.0001), LEAST, most)
		var next := want if want < gain else minf(want, gain * pow(10.0, secs * UP / 20.0))
		var step := (next - gain) / (to - at)
		var g := gain
		for i in range(at, to):
			g += step
			var y := pcm[i] * g
			if y > KNEE:
				y = KNEE + (1.0 - KNEE) * tanh((y - KNEE) / (1.0 - KNEE))
			elif y < -KNEE:
				y = -KNEE - (1.0 - KNEE) * tanh((-y - KNEE) / (1.0 - KNEE))
			out[i] = y
		gain = next
		says.push_back(open(rms * next))
		at = to
	return out

## RMS of part of it.
static func loud(pcm: PackedFloat32Array, from: int, to: int) -> float:
	var sum := 0.0
	for i in range(from, to):
		sum += pcm[i] * pcm[i]
	return sqrt(sum / maxi(1, to - from))

## How far a mouth is open that speaks this loudly (0..1).
static func open(rms: float) -> float:
	return pow(clampf((rms - 0.025) / 0.22, 0.0, 1.0), 0.75)
