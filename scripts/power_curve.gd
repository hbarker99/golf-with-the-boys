class_name PowerCurve
## Turns the power slider into a launch speed.
##
## The slider is four even sections of ten steps. Each section covers a bigger
## share of the total power than the last, so the same step is worth more and
## more. Power is a share of distance, not speed: 50% flies half as far.

const STEPS_PER_SECTION := 10
const SECTIONS := 4
const MAX_STEP := STEPS_PER_SECTION * SECTIONS


static func power(step: int) -> float:
	var tops: Array[float] = [
		0.0,
		Tuning.value("section_1") / 100.0,
		Tuning.value("section_2") / 100.0,
		Tuning.value("section_3") / 100.0,
		1.0,
	]
	for i in range(1, tops.size()):
		tops[i] = maxf(tops[i], tops[i - 1])
	step = clampi(step, 0, MAX_STEP)
	var section := mini(floori(float(step) / STEPS_PER_SECTION), SECTIONS - 1)
	var along := float(step - section * STEPS_PER_SECTION) / STEPS_PER_SECTION
	return lerpf(tops[section], tops[section + 1], along)


static func speed(step: int, full_speed: float) -> float:
	return full_speed * sqrt(power(step))
