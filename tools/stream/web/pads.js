// Turns whatever is plugged in, typed or touched on this device into one controller:
// {b: buttons, a: [left x, left y, right x, right y, left trigger, right trigger]}.
"use strict";
const Pads = (() => {
	// The bits, in the order the game knows them.
	const BIT = { a: 0, slow: 9, up: 11, down: 12, left: 13, right: 14 };
	// Where a browser's standard pad keeps the same buttons.
	const FROM = { a: 0, slow: 4, up: 12, down: 13, left: 14, right: 15 };
	const KEYS = { Space: "a", Enter: "a", ShiftLeft: "slow", ShiftRight: "slow", KeyT: "up", KeyG: "down", KeyQ: "left", KeyE: "right" };
	const AXES = { KeyA: [0, -1], KeyD: [0, 1], ArrowLeft: [2, -1], ArrowRight: [2, 1], ArrowUp: [3, -1], ArrowDown: [3, 1], PageUp: [5, 1], PageDown: [4, 1] };
	const down = new Set();
	const touch = { a: false, x: [0, 0, 0], look: 0 };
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
	const drop = () => { down.clear(); touch.a = false; touch.x = [0, 0, 0]; touch.look = 0; };
	addEventListener("blur", drop);
	document.addEventListener("visibilitychange", drop);

	// The further you pull from where you put your finger, the faster it goes.
	function slide(box, axis) {
		const knob = box.querySelector("i");
		let finger = null, from = 0;
		box.addEventListener("pointerdown", event => {
			finger = event.pointerId;
			from = event.clientX;
			box.setPointerCapture(finger);
			kind = "touch";
		});
		const move = event => {
			if (event.pointerId !== finger) return;
			const most = Math.min(110, box.clientWidth / 2 - 20);
			const at = Math.max(-1, Math.min(1, (event.clientX - from) / most));
			touch.x[axis] = at;
			knob.style.transform = `translateX(${at * most}px)`;
		};
		box.addEventListener("pointermove", move);
		for (const end of ["pointerup", "pointercancel", "lostpointercapture"]) box.addEventListener(end, event => {
			if (event.pointerId !== finger) return;
			finger = null;
			touch.x[axis] = 0;
			knob.style.transform = "";
		});
	}

	function button(box) {
		box.addEventListener("pointerdown", event => { box.setPointerCapture(event.pointerId); touch.a = true; kind = "touch"; });
		for (const end of ["pointerup", "pointercancel"]) box.addEventListener(end, () => touch.a = false);
	}

	// Swiping the picture turns the view, like dragging it, for as long as you hold.
	function look(box) {
		let finger = null, x = 0, y = 0;
		box.addEventListener("pointerdown", event => {
			if (event.pointerType === "mouse") return;
			finger = event.pointerId;
			x = event.clientX;
			y = event.clientY;
			box.setPointerCapture(finger);
			kind = "touch";
		});
		box.addEventListener("pointermove", event => {
			if (event.pointerId !== finger) return;
			const across = event.clientX - x, up = y - event.clientY;
			touch.look = (across > 25 ? 1 << BIT.left : across < -25 ? 1 << BIT.right : 0) | (up > 25 ? 1 << BIT.down : up < -25 ? 1 << BIT.up : 0);
		});
		for (const end of ["pointerup", "pointercancel", "lostpointercapture"]) box.addEventListener(end, event => {
			if (event.pointerId === finger) { finger = null; touch.look = 0; }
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
		push(0, touch.x[0]);
		push(2, touch.x[2]);
		return { b: bits, a: axes.map(each => Math.round(each * 1000) / 1000) };
	}

	return { read, slide, button, look, drop, kind: () => kind, set on(value) { on = value; if (!value) drop(); } };
})();
