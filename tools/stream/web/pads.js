// Turns whatever is plugged in, typed or touched on this device into one controller:
// {b: buttons, a: [left x, left y, right x, right y, left trigger, right trigger], y: aim, p: power}.
"use strict";
const Pads = (() => {
	// The bits, in the order the game knows them.
	const BIT = { a: 0, slow: 9, up: 11, down: 12, left: 13, right: 14 };
	// Where a browser's standard pad keeps the same buttons.
	const FROM = { a: 0, slow: 4, up: 12, down: 13, left: 14, right: 15 };
	const KEYS = { Space: "a", Enter: "a", ShiftLeft: "slow", ShiftRight: "slow", KeyT: "up", KeyG: "down", KeyQ: "left", KeyE: "right" };
	const AXES = { KeyA: [0, -1], KeyD: [0, 1], ArrowLeft: [2, -1], ArrowRight: [2, 1], ArrowUp: [3, -1], ArrowDown: [3, 1], PageUp: [5, 1], PageDown: [4, 1] };
	const down = new Set();
	const touch = { a: false, look: 0 };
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
	const drop = () => { down.clear(); touch.a = false; touch.look = 0; };
	addEventListener("blur", drop);
	document.addEventListener("visibilitychange", drop);

	// Power on a touch screen: this device decides it, and shows it at once. Up is more, from
	// where it was, so it doesn't jump to your finger.
	let turned = 0, power = 0, changed = () => { };
	const round = (value, by) => Math.round(value * by) / by;
	function slide(box) {
		let finger = null, last = 0;
		box.addEventListener("pointerdown", event => {
			finger = event.pointerId;
			last = event.clientY;
			box.setPointerCapture(finger);
			kind = "touch";
		});
		box.addEventListener("pointermove", event => {
			if (event.pointerId !== finger) return;
			power = Math.max(0, Math.min(1, power + (last - event.clientY) / (box.clientHeight * 0.8)));
			last = event.clientY;
			changed();
		});
		for (const end of ["pointerup", "pointercancel", "lostpointercapture"]) box.addEventListener(end, event => {
			if (event.pointerId === finger) finger = null;
		});
	}

	function button(box) {
		box.addEventListener("pointerdown", event => { box.setPointerCapture(event.pointerId); touch.a = true; kind = "touch"; });
		for (const end of ["pointerup", "pointercancel"]) box.addEventListener(end, () => touch.a = false);
	}

	// One finger on the picture aims: slowly for the last bit, faster for turning round. Two
	// fingers look about, for as long as you hold them away from where they started.
	function look(box) {
		const fingers = new Map();
		let start = null;
		const middle = () => { const all = [...fingers.values()]; return { x: all.reduce((sum, each) => sum + each.x, 0) / all.length, y: all.reduce((sum, each) => sum + each.y, 0) / all.length }; };
		box.addEventListener("pointerdown", event => {
			if (event.pointerType === "mouse") return;
			fingers.set(event.pointerId, { x: event.clientX, y: event.clientY, at: event.timeStamp });
			box.setPointerCapture(event.pointerId);
			start = middle();
			kind = "touch";
		});
		box.addEventListener("pointermove", event => {
			const was = fingers.get(event.pointerId);
			if (!was) return;
			const across = event.clientX - was.x, speed = Math.abs(across) / Math.max(4, event.timeStamp - was.at);
			fingers.set(event.pointerId, { x: event.clientX, y: event.clientY, at: event.timeStamp });
			if (fingers.size === 1) {
				turned += across * Math.min(0.3, 0.05 + speed * 0.12);
				changed();
				return;
			}
			const now = middle(), right = now.x - start.x, up = start.y - now.y;
			touch.look = (right > 25 ? 1 << BIT.left : right < -25 ? 1 << BIT.right : 0) | (up > 25 ? 1 << BIT.down : up < -25 ? 1 << BIT.up : 0);
		});
		for (const end of ["pointerup", "pointercancel", "lostpointercapture"]) box.addEventListener(end, event => {
			if (!fingers.delete(event.pointerId)) return;
			touch.look = 0;
			if (fingers.size) start = middle();
		});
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
		if (touch.a) bits |= 1;
		bits |= touch.look;
		// Degrees to the right in all, and the power. The game looks at what changed.
		return { b: bits, a: axes.map(each => round(each, 1000)), y: round(turned, 100), p: round(power, 1000) };
	}

	return { read, fresh() { power = 0; changed(); }, aim: () => ({ turned, power }), onchange(what) { changed = what; }, slide, button, look, drop, kind: () => kind, set on(value) { on = value; if (!value) drop(); } };
})();
