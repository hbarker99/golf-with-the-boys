// Turns whatever is plugged in, typed or touched on this device into one controller:
// {b: buttons, a: [left x, left y, right x, right y, left trigger, right trigger], y: aim, p: power,
// v: looking up, z: zoom}.
"use strict";
const Pads = (() => {
	// The bits, in the order the game knows them.
	const BIT = { a: 0, slow: 9, up: 11, down: 12, left: 13, right: 14 };
	// Where a browser's standard pad keeps the same buttons.
	const FROM = { a: 0, slow: 4, up: 12, down: 13, left: 14, right: 15 };
	const KEYS = { Space: "a", Enter: "a", ShiftLeft: "slow", ShiftRight: "slow", KeyT: "up", KeyG: "down", KeyQ: "left", KeyE: "right" };
	const AXES = { KeyA: [0, -1], KeyD: [0, 1], ArrowLeft: [2, -1], ArrowRight: [2, 1], ArrowUp: [3, -1], ArrowDown: [3, 1], PageUp: [5, 1], PageDown: [4, 1] };
	const down = new Set();
	const touch = { a: false, tapped: false };
	let kind = "keys";
	let on = false;

	const typing = () => /^(INPUT|TEXTAREA)$/.test((document.activeElement || {}).tagName) || document.querySelector("dialog[open]");
	addEventListener("keydown", event => {
		if (!on || typing() || !(event.code in KEYS || event.code in AXES) || event.ctrlKey || event.metaKey) return;
		event.preventDefault();
		down.add(event.code);
		kind = "keys";
	});
	addEventListener("keyup", event => down.delete(event.code));
	const drop = () => { down.clear(); touch.a = touch.tapped = false; };
	addEventListener("blur", drop);
	document.addEventListener("visibilitychange", drop);

	// On a touch screen this device decides the aim and the power, and shows them at once.
	// The power is wherever your finger is along the bar. The ends are easy to reach.
	let turned = 0, tilted = 0, zoomed = 0, power = 0, changed = () => { };
	const round = (value, by) => Math.round(value * by) / by;
	function slide(box, levels) {
		let finger = null;
		const set = event => {
			const all = levels.getBoundingClientRect();
			power = Math.max(0, Math.min(1, (event.clientX - all.left) / all.width));
			changed();
		};
		box.addEventListener("pointerdown", event => {
			if (finger !== null) return;
			finger = event.pointerId;
			box.setPointerCapture(finger);
			box.classList.add("held");
			kind = "touch";
			set(event);
		});
		box.addEventListener("pointermove", event => { if (event.pointerId === finger) set(event); });
		for (const end of ["pointerup", "pointercancel", "lostpointercapture"]) box.addEventListener(end, event => {
			if (event.pointerId !== finger) return;
			finger = null;
			box.classList.remove("held");
		});
	}

	function button(box) {
		box.addEventListener("pointerdown", event => { box.setPointerCapture(event.pointerId); touch.a = touch.tapped = true; kind = "touch"; });
		for (const end of ["pointerup", "pointercancel"]) box.addEventListener(end, () => touch.a = false);
	}

	// One finger on the picture aims to the sides, slowly for the last bit and faster for turning
	// round, and looks up and down at the same time. Two fingers only zoom.
	function look(box) {
		const fingers = new Map();
		let began = null, apart = 0;
		const spread = () => { const [one, two] = [...fingers.values()]; return Math.max(20, Math.hypot(one.x - two.x, one.y - two.y)); };
		box.addEventListener("pointerdown", event => {
			if (event.pointerType === "mouse" || fingers.size > 1) return;
			fingers.set(event.pointerId, { x: event.clientX, y: event.clientY, at: event.timeStamp });
			box.setPointerCapture(event.pointerId);
			kind = "touch";
			if (fingers.size === 1) { began = { turned, tilted, at: event.timeStamp }; return; }
			apart = spread();
			// The first finger of a pinch comes down a little early. That wasn't aiming.
			if (began && event.timeStamp - began.at < 300) ({ turned, tilted } = began);
			began = null;
			changed();
		});
		box.addEventListener("pointermove", event => {
			const was = fingers.get(event.pointerId);
			if (!was) return;
			const across = event.clientX - was.x, speed = Math.abs(across) / Math.max(4, event.timeStamp - was.at);
			fingers.set(event.pointerId, { x: event.clientX, y: event.clientY, at: event.timeStamp });
			if (fingers.size === 2) {
				const now = spread();
				zoomed += Math.log2(now / apart);
				apart = now;
			} else if (began) {
				turned += across * Math.min(0.3, 0.05 + speed * 0.12);
				tilted += (was.y - event.clientY) * 0.2;
				changed();
			}
		});
		// What is left of a pinch does nothing until it is lifted too.
		for (const end of ["pointerup", "pointercancel", "lostpointercapture"]) box.addEventListener(end, event => { fingers.delete(event.pointerId); began = null; });
	}

	function read() {
		let bits = 0;
		const axes = [0, 0, 0, 0, 0, 0];
		const push = (i, value) => { if (Math.abs(value) > Math.abs(axes[i])) axes[i] = value; };
		for (const pad of navigator.getGamepads ? navigator.getGamepads() : []) {
			if (!pad || !pad.connected || pad.axes.length < 4 || pad.buttons.length < 16) continue;
			let used = false;
			for (const name in FROM) if (pad.buttons[FROM[name]].pressed) { bits |= 1 << BIT[name]; used = true; }
			for (let i = 0; i < 4; i++) if (Math.abs(pad.axes[i]) > 0.12) { push(i, pad.axes[i]); used = true; }
			push(4, pad.buttons[6].value);
			push(5, pad.buttons[7].value);
			if (used) kind = "pad";
		}
		for (const code of down) {
			if (code in KEYS) bits |= 1 << BIT[KEYS[code]];
			else push(AXES[code][0], AXES[code][1]);
		}
		// Also a tap that came and went since the last look.
		if (touch.a || touch.tapped) bits |= 1;
		touch.tapped = false;
		// In all: degrees to the right and up, and how often twice as close. The game looks at what changed.
		return { b: bits, a: axes.map(each => round(each, 1000)), y: round(turned, 100), p: round(power, 1000), v: round(tilted, 100), z: round(zoomed, 1000) };
	}

	return { read, fresh() { power = 0; changed(); }, aim: () => ({ turned, power }), onchange(what) { changed = what; }, slide, button, look, drop, kind: () => kind, set on(value) { on = value; if (!value) drop(); } };
})();
