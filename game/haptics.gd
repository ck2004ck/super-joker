extends RefCounted

# Duration in ms and motor amplitude. Both scale so older motors that only
# support on/off still give different lengths for taps and big moments.
const PULSES={
	"click":[10,0.22], "select":[12,0.31], "slide":[12,0.34],
	"play":[19,0.48], "raise":[24,0.58], "capture":[30,0.68],
	"turn":[34,0.54], "allin":[45,0.82], "win":[52,0.87], "end":[26,0.48]
}
var level=0
var output=Input.vibrate_handheld if supported() else Callable()

static func supported(platform=OS.get_name()):
	return platform in ["Android","iOS"]

static func setting(value):
	if value is bool:return 2 if value else 0
	return clampi(int(value),0,3)

func label(t):
	return t.tr2("震动 · ","Haptics · ")+t.tr2(["关","轻","标准","强"],["Off","Light","Normal","Strong"])[level]

func cycle(t):
	level=(level+1)%4
	t.cfg.buzz=level
	t.prefs.set_value("options","buzz",level)
	t.prefs.save(t.prefs_path)
	if level:t.sfx.paired("raise","raise")

func pulse(key,strength=1.0):
	if not level or not output.is_valid():return
	# Continuous gestures rate-limit sound and touch together at the source.
	# A UI tap must never consume a subsequent confirmed action's pulse.
	var spec=PULSES[key]
	var scale=[0.0,0.68,1.0,1.34][level]*strength
	output.call(maxi(8,roundi(spec[0]*scale)),clampf(spec[1]*scale,0.1,1.0))
