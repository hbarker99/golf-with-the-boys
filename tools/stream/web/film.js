// The picture and the sound through the same line as the page, for networks that don't
// allow the direct way. See film.go for what comes in.
"use strict";
const Film = (() => {
	let line = null, decoder = null, voice = null, gain = null, rate = 22050, next = 0, codec = "", waiting = true, quiet = false;
	const box = document.getElementById("film");

	// Browsers only let sound start from a press.
	function wake() {
		const Kind = window.AudioContext || window.webkitAudioContext;
		if (!voice && Kind) {
			voice = new Kind();
			gain = voice.createGain();
			gain.gain.value = quiet ? 0 : 1;
			gain.connect(voice.destination);
		}
		if (voice && voice.state !== "running") voice.resume().catch(() => { });
	}
	for (const each of ["touchend", "click", "keydown"]) addEventListener(each, () => { if (line) wake(); });

	// The picture says itself what it takes to read it.
	function kindOf(data) {
		for (let i = 0; i + 6 < data.length; i++) if (!data[i] && !data[i + 1] && data[i + 2] === 1 && (data[i + 3] & 31) === 7)
			return "avc1." + Array.from(data.subarray(i + 4, i + 7), each => each.toString(16).padStart(2, "0")).join("");
		return codec;
	}

	function start(pass, id, begun) {
		if (line) return;
		const made = line = new WebSocket((location.protocol === "https:" ? "wss://" : "ws://") + location.host + "/film");
		made.binaryType = "arraybuffer";
		let first = true;
		const fresh = () => {
			codec = "";
			waiting = true;
			decoder = new VideoDecoder({
				output: picture => {
					if (line === made) {
						if (box.width !== picture.displayWidth || box.height !== picture.displayHeight) { box.width = picture.displayWidth; box.height = picture.displayHeight; }
						box.getContext("2d", { alpha: false }).drawImage(picture, 0, 0);
						if (first) { first = false; box.hidden = false; begun(); }
					}
					picture.close();
				},
				error: () => { if (line === made) fresh(); }
			});
		};
		fresh();
		made.onopen = () => made.send(JSON.stringify({ code: pass, id }));
		made.onmessage = event => {
			if (typeof event.data === "string") { rate = JSON.parse(event.data).rate; return; }
			const kind = String.fromCharCode(new Uint8Array(event.data, 0, 1)[0]);
			if (kind === "A") return play(event.data);
			made.send(event.data.slice(1, 5));
			const data = new Uint8Array(event.data, 5);
			if (kind === "K") {
				const now = kindOf(data);
				if (now !== codec) decoder.configure({ codec: codec = now, optimizeForLatency: true });
				waiting = false;
			}
			if (waiting || decoder.state !== "configured") return;
			decoder.decode(new EncodedVideoChunk({ type: kind === "K" ? "key" : "delta", timestamp: performance.now() * 1000, data }));
		};
		made.onclose = () => {
			if (line !== made) return;
			line = null;
			setTimeout(() => { if (!line && !box.hidden) start(pass, id, begun); }, 1000);
		};
	}

	function play(data) {
		if (!voice || voice.state !== "running") return;
		const from = new Int16Array(data.slice(5));
		// Too far ahead means it piled up on the way. Leave a bit out.
		if (next > voice.currentTime + 0.35) return;
		if (next < voice.currentTime + 0.01) next = voice.currentTime + 0.1;
		const sound = voice.createBuffer(1, from.length, rate), to = sound.getChannelData(0);
		for (let i = 0; i < from.length; i++) to[i] = from[i] / 32768;
		const made = voice.createBufferSource();
		made.buffer = sound;
		made.connect(gain);
		made.start(next);
		next += sound.duration;
	}

	function stop() {
		const old = line;
		line = null;
		box.hidden = true;
		if (old) old.close();
		if (decoder && decoder.state !== "closed") decoder.close();
		decoder = null;
	}

	return { wake, start, stop, able: () => "VideoDecoder" in window, on: () => !!line, mute: value => { quiet = value; if (gain) gain.gain.value = value ? 0 : 1; } };
})();
