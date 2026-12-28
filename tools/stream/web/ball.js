// A flat drawing of a ball in its outfit. The game has the real thing in 3D.
"use strict";
function drawBall(canvas, look, shadow = true) {
	const wide = 150, tall = 160, sharp = Math.min(3, window.devicePixelRatio || 1);
	canvas.width = wide * sharp;
	canvas.height = tall * sharp;
	const c = canvas.getContext("2d");
	c.scale(sharp, sharp);
	const x = 75, y = 104, r = 46, one = "#" + look.color, two = "#" + look.second, ink = "#22262d";
	const dot = (dx, dy, size, color) => { c.fillStyle = color; c.beginPath(); c.arc(x + dx, y + dy, size, 0, 7); c.fill(); };
	const shape = (color, points) => { c.fillStyle = color; c.beginPath(); points.forEach((p, i) => c[i ? "lineTo" : "moveTo"](x + p[0], y + p[1])); c.closePath(); c.fill(); };
	if (shadow) { c.fillStyle = "#0004"; c.beginPath(); c.ellipse(x, y + r + 2, r * .8, 6, 0, 0, 7); c.fill(); }
	c.save();
	c.beginPath(); c.arc(x, y, r, 0, 7); c.clip();
	c.fillStyle = one; c.fillRect(0, 0, wide, tall);
	switch (look.pattern) {
	case "Band": c.fillStyle = two; c.fillRect(0, y - 13, wide, 26); break;
	case "Spots": [[0, 0], [30, -14], [-30, -12], [14, 30], [-16, 30], [2, -34], [44, 18], [-44, 20]].forEach(p => dot(p[0], p[1], 8, two)); break;
	case "Beach ball": for (let i = 0; i < 6; i += 2) { c.fillStyle = two; c.beginPath(); c.moveTo(x, y - 10); c.arc(x, y - 10, 90, i * Math.PI / 3, (i + 1) * Math.PI / 3); c.fill(); } break;
	case "Football": [[0, 0], [0, -42], [40, -13], [25, 35], [-25, 35], [-40, -13]].forEach(p => shape(two, [0, 1, 2, 3, 4].map(i => [p[0] + 14 * Math.sin(i * 1.2566), p[1] - 14 * Math.cos(i * 1.2566)]))); break;
	case "Lucky eight": dot(0, 0, 25, two); c.fillStyle = look.second === "2b2f37" ? "#f3f1ea" : ink; c.font = "800 38px Text"; c.textAlign = "center"; c.textBaseline = "middle"; c.fillText("8", x, y + 2); break;
	case "Not amused": dot(-14, -4, 5, two); dot(14, -4, 5, two); c.fillStyle = two; c.fillRect(x - 22, y - 16, 15, 4); c.fillRect(x + 7, y - 16, 15, 4); c.fillRect(x - 11, y + 14, 22, 4); break;
	case "Eyeball": dot(0, 0, 25, two); dot(0, 0, 13, ink); dot(6, -7, 5, "#fff"); break;
	}
	const shine = c.createRadialGradient(x - 16, y - 20, 4, x, y, r);
	shine.addColorStop(0, "#fff6"); shine.addColorStop(.5, "#fff0"); shine.addColorStop(1, "#0004");
	c.fillStyle = shine; c.fillRect(0, 0, wide, tall);
	c.restore();
	const oval = (dy, w, h, color) => { c.fillStyle = color; c.beginPath(); c.ellipse(x, y + dy, w, h, 0, 0, 7); c.fill(); };
	switch (look.hat) {
	case "Flat cap": shape("#8a7a5c", [[-34, -34], [-24, -54], [16, -56], [34, -38], [50, -32], [30, -30]]); break;
	case "Traffic cone": oval(-38, 32, 7, "#d9601f"); shape("#ef7d3c", [[-20, -40], [-5, -92], [5, -92], [20, -40]]); shape("#fff", [[-14, -60], [-10, -74], [10, -74], [14, -60]]); break;
	case "Propeller": shape("#dd4b3e", [[-28, -36], [-18, -54], [0, -60], [18, -54], [28, -36]]); shape("#5aa2e8", [[-9, -40], [-6, -58], [6, -58], [9, -40]]); shape("#f0b429", [[-32, -72], [0, -66], [32, -72], [32, -64], [0, -64], [-32, -64]]); break;
	case "Rubber duck": oval(-54, 24, 13, "#f0c929"); dot(12, -74, 12, "#f0c929"); shape("#ef7d3c", [[22, -78], [36, -73], [22, -69]]); dot(15, -77, 2.5, ink); break;
	case "Viking": shape("#9aa3ad", [[-32, -32], [-24, -54], [0, -64], [24, -54], [32, -32]]); shape("#f3ead2", [[-30, -40], [-52, -52], [-50, -78], [-42, -58], [-28, -52]]); shape("#f3ead2", [[30, -40], [52, -52], [50, -78], [42, -58], [28, -52]]); break;
	case "Smaller ball": dot(0, -64, 20, one); c.fillStyle = two; c.fillRect(x - 19, y - 69, 38, 10); break;
	case "Crown": shape("#f0b429", [[-28, -36], [-32, -72], [-14, -54], [0, -78], [14, -54], [32, -72], [28, -36]]); dot(0, -46, 4, "#dd4b3e"); break;
	}
}
