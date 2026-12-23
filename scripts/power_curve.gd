class_name PowerCurve
## Turns the power slider (0 to 1) into a launch speed.
##
## The slider is smooth and looks like four even sections. Each section covers
## a bigger share of the total power than the last, so the same nudge is worth
## more and more. Power is a share of distance: 50% flies half as far.

const SECTIONS := 4


static func power(slider: float) -> float:
	var tops: Array[float] = [
		0.0,
		Tuning.value("section_1") / 100.0,
		Tuning.value("section_2") / 100.0,
		Tuning.value("section_3") / 100.0,
		1.0,
	]
	for i in range(1, tops.size()):
		tops[i] = maxf(tops[i], tops[i - 1])
	var place := clampf(slider, 0.0, 1.0) * SECTIONS
	var section := mini(floori(place), SECTIONS - 1)
	return lerpf(tops[section], tops[section + 1], place - section)


static func speed(slider: float, full_speed: float) -> float:
	return full_speed * sqrt(power(slider))
