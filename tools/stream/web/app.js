"use strict";
const $ = id => document.getElementById(id);
const MOST = 12;
const touchy = matchMedia("(pointer: coarse)").matches;
const ROWS = { pattern: "Pattern", trail: "Trail", hat: "Hat", sink: "When it goes in" };
// Until the game says what there is. It has the last word either way.
let stock = {
	colors: { Bone: "fbfaf5", Mustard: "f0b429", Sky: "5aa2e8", Pink: "ee6fa8", Grass: "62c274", Lilac: "a98be0", Orange: "ef7d3c", Teal: "4fd0c5", Red: "dd4b3e", Coal: "2b2f37" },
	names: ["Big Dave", "Shanks", "Gaz", "The Accountant", "Bogey", "Kevin", "Sandy", "Mulligan", "Uncle Rob", "Whoops", "Par Tea", "Divot"],
	pattern: ["Plain", "Band"], trail: ["None", "Smoke"], hat: ["None", "Flat cap"], sink: ["A quiet nod", "One sad popper"]
};
const keep = {
	get: (key, or) => { try { return JSON.parse(localStorage.getItem("golf." + key)) ?? or; } catch { return or; } },
	set: (key, value) => { try { localStorage.setItem("golf." + key, JSON.stringify(value)); } catch { /* A private window. */ } }
};
let me = keep.get("id", "");
if (!/^[a-z0-9]{6,20}$/.test(me)) {
	me = Array.from(crypto.getRandomValues(new Uint8Array(6)), each => each.toString(16).padStart(2, "0")).join("");
	keep.set("id", me);
}
let players = keep.get("players", []).slice(0, MOST);
let socket = null, peer = null, pads = null, joined = false, leaving = false, tries = 0, dressing = 0, seen = false;
let turn = { player: -1, device: "" }, trip = 0, hold = null;

// --- Who is here ----------------------------------------------------------

function newPlayer(i) {
	const colors = Object.values(stock.colors);
	const worn = players.map(each => each.look.color);
	const color = colors.slice(0, 9).find(each => !worn.includes(each)) || colors[i % 9];
	const free = stock.names.filter(name => !players.some(each => each.name === name));
	return { name: free[Math.floor(Math.random() * free.length)] || "Player " + (i + 1),
		look: { color, second: colors[9], pattern: "Band", trail: "None", hat: "None", sink: "A quiet nod" } };
}
if (!players.length) players.push(newPlayer(0));

function showPlayers() {
	$("count").textContent = players.length;
	$("fewer").disabled = players.length < 2;
	$("more").disabled = players.length >= MOST;
	$("players").replaceChildren(...players.map((player, i) => {
		const line = document.createElement("li");
		const ball = document.createElement("button");
		ball.type = "button";
		ball.className = "ball";
		ball.setAttribute("aria-label", "Dress up this ball");
		const canvas = document.createElement("canvas");
		ball.append(canvas);
		drawBall(canvas, player.look);
		ball.onclick = () => dress(i);
		const name = document.createElement("input");
		name.maxLength = 14;
		name.value = player.name;
		name.setAttribute("aria-label", "Name of player " + (i + 1));
		name.oninput = () => { player.name = name.value; savePlayers(); };
		line.append(ball, name);
		return line;
	}));
}

function savePlayers() {
	keep.set("players", players);
	if (joined) say({ t: "players", players: tidy() });
}
const tidy = () => players.map((each, i) => ({ name: each.name.trim() || "Player " + (i + 1), look: each.look }));

$("more").onclick = () => { players.push(newPlayer(players.length)); savePlayers(); showPlayers(); };
$("fewer").onclick = () => { players.pop(); savePlayers(); showPlayers(); };

function dress(i) {
	dressing = i;
	showDress();
	$("dress").showModal();
}

function showDress() {
	const look = players[dressing].look;
	const canvas = document.createElement("canvas");
	drawBall(canvas, look);
	$("dress-ball").replaceChildren(canvas);
	const change = (key, value) => { look[key] = value; savePlayers(); showDress(); };
	const rows = [["color", "Colour"], ["second", "Second colour"]].map(([key, words]) => {
		const row = document.createElement("div");
		row.className = "colors";
		const title = document.createElement("p");
		title.textContent = words;
		row.append(title, ...Object.entries(stock.colors).map(([name, code]) => {
			const made = document.createElement("button");
			made.type = "button";
			made.style.background = "#" + code;
			made.setAttribute("aria-label", name);
			made.setAttribute("aria-pressed", look[key] === code);
			made.onclick = () => change(key, code);
			return made;
		}));
		return row;
	});
	for (const kind in ROWS) {
		const row = document.createElement("div");
		row.className = "pick";
		const title = document.createElement("b"), now = document.createElement("span");
		title.textContent = ROWS[kind];
		now.textContent = look[kind];
		const step = (by, sign, label) => {
			const made = document.createElement("button");
			made.type = "button";
			made.textContent = sign;
			made.setAttribute("aria-label", label + " " + ROWS[kind].toLowerCase());
			made.onclick = () => { const all = stock[kind]; change(kind, all[(all.indexOf(look[kind]) + by + all.length) % all.length]); };
			return made;
		};
		row.append(title, step(-1, "\u2039", "Previous"), now, step(1, "\u203a", "Next"));
		rows.push(row);
	}
	$("dress-rows").replaceChildren(...rows);
}
$("dressed").onclick = () => $("dress").close();
$("dress").onclose = showPlayers;

// The game's list: what the host's computer owns, everybody there may wear.
function learn(list) {
	if (list.colors) stock.colors = list.colors;
	if (Array.isArray(list.names) && list.names.length) stock.names = list.names;
	for (const kind in ROWS) {
		const all = ((list.stock || {})[kind] || []).filter(each => typeof each === "string" || each.owned).map(each => each.name || each);
		if (all.length) stock[kind] = all;
	}
	for (const player of players) for (const kind in ROWS) if (!stock[kind].includes(player.look[kind])) player.look[kind] = stock[kind][0];
	showPlayers();
	if ($("dress").open) showDress();
}

// --- Joining --------------------------------------------------------------

const NO = {
	code: "That code isn\u2019t right. Have another look at the host\u2019s screen.",
	guesses: "Too many wrong codes. Give it five minutes and ask the host properly.",
	full: "There\u2019s no room left. Take it up with the host.",
	kicked: "The host has taken you out of the game. Nothing personal, probably.",
	elsewhere: "This device is already playing in another tab.",
	gone: "The host isn\u2019t answering. The game may be over, or the link may be an old one."
};

function complain(why) {
	leaving = true;
	joined = false;
	hangUp();
	Film.stop();
	if (socket) socket.close();
	$("join").hidden = false;
	$("play").hidden = true;
	$("problem").textContent = NO[why] || NO.gone;
	$("problem").hidden = false;
	$("code-part").hidden = why !== "code" && !!$("code").value;
	$("go").disabled = false;
	$("go").textContent = "Join the game";
	Pads.on = false;
	if (hold) hold.release().catch(() => { });
}

const say = message => { if (socket && socket.readyState === 1) socket.send(JSON.stringify(message)); };

function note(words) {
	$("note").textContent = words;
	$("note").hidden = !words;
	setTimeout(() => $("note").hidden = true, 6000);
}

const link = new URLSearchParams(location.hash.slice(1) || location.search);
if (link.get("c")) {
	$("code").value = link.get("c");
	$("code-part").hidden = true;
}

$("form").onsubmit = event => {
	event.preventDefault();
	$("problem").hidden = true;
	$("go").disabled = true;
	$("go").textContent = "Joining\u2026";
	leaving = false;
	tries = 0;
	// Browsers only play sound after a press like this one.
	$("sound").play().catch(() => { });
	Film.wake();
	if (touchy) fillScreen();
	connect();
};

function connect() {
	const made = new WebSocket((location.protocol === "https:" ? "wss://" : "ws://") + location.host + "/ws");
	socket = made;
	made.onopen = () => say({ t: "hello", code: $("code").value, id: me, title: tidy()[0].name + "\u2019s", players: tidy() });
	made.onmessage = event => { if (socket === made) hear(JSON.parse(event.data)); };
	made.onclose = () => {
		if (leaving || socket !== made) return;
		if (++tries > (joined ? 40 : 2)) return complain("gone");
		Film.stop();
		if (joined) wait("Lost the host. Trying again.");
		setTimeout(connect, Math.min(4000, 400 * tries));
	};
}

function hear(message) {
	switch (message.t) {
	case "no": return complain(message.why);
	case "welcome":
		tries = 0;
		joined = true;
		pass = message.pass || "";
		$("join").hidden = true;
		$("play").hidden = false;
		wait("Ringing the host");
		Pads.on = true;
		stayAwake();
		if (!ticking) requestAnimationFrame(tick);
		ticking = true;
		break;
	case "offer": return answer(message);
	case "ice":
		if (peer && peer.remoteDescription) peer.addIceCandidate(message.candidate).catch(() => { });
		else early.push(message.candidate);
		break;
	case "still":
		if (message.on) wait("The game is minimised over there. Ask the host to bring it back.");
		else if (seen) wait("");
		break;
	case "ping": trip = performance.now() - message.at; break;
	case "catalogue": learn(message.list); break;
	case "turn": turn = message; showTurn(); break;
	case "stage": stage = message.now; pressed(stage === "aim"); place(); break;
	case "you": note(message.names.length < message.asked ? `There was only room for ${message.names.join(", ")}.` : ""); break;
	// Quiet lines get cut, so answer. The host does the same.
	case "beat": say({ t: "beat" }); break;
	}
}

function wait(words) {
	$("wait").hidden = !words;
	$("wait-text").textContent = words || "";
}

// --- The picture ----------------------------------------------------------

function hangUp() {
	clearTimeout(detour);
	if (peer) peer.close();
	peer = null;
	pads = null;
}

let early = [], patience = 0, detour = 0, pass = "";
// Some networks, phone ones above all, don't let the picture come straight here. Then it
// comes the way this page did, a little later.
function goRound() {
	if (!joined || !pass || !Film.able()) return;
	Film.start(pass, me, () => { seen = true; clearTimeout(patience); wait(""); });
}
async function answer(message) {
	hangUp();
	early = [];
	const made = peer = new RTCPeerConnection({ iceServers: message.ice });
	made.ontrack = event => {
		// As soon as it is here, rather than smoothly a bit later.
		if ("jitterBufferTarget" in event.receiver) event.receiver.jitterBufferTarget = 0;
		if ("playoutDelayHint" in event.receiver) event.receiver.playoutDelayHint = 0;
		const box = event.track.kind === "video" ? $("picture") : $("sound");
		box.srcObject = new MediaStream([event.track]);
		box.play().catch(() => { });
		if (box === $("picture")) { $("bar").srcObject = box.srcObject; $("bar").play().catch(() => { }); }
	};
	made.onicecandidate = event => { if (event.candidate) say({ t: "ice", candidate: event.candidate.toJSON() }); };
	made.ondatachannel = event => {
		pads = event.channel;
		pads.onmessage = reply => {
			const said = JSON.parse(reply.data);
			if (said.t === "ping") {
				trip = performance.now() - said.at;
			}
		};
	};
	clearTimeout(patience);
	const again = words => { if (Film.on()) return; wait(words); say({ t: "again" }); };
	if (!Film.on()) detour = setTimeout(goRound, 4000);
	patience = setTimeout(() => { if (peer === made && made.connectionState !== "connected") again(HARD); }, 25000);
	made.onconnectionstatechange = () => {
		if (peer !== made) return;
		if (made.connectionState === "connected") { clearTimeout(patience); clearTimeout(detour); Film.stop(); wait(seen ? "" : "Waiting for the picture"); }
		if (made.connectionState === "disconnected" && !Film.on()) { wait("The line\u2019s gone quiet"); detour = setTimeout(goRound, 2000); }
		if (made.connectionState === "failed") setTimeout(() => { if (peer === made) again(seen ? "Ringing the host again" : HARD); }, 1000);
	};
	await made.setRemoteDescription({ type: "offer", sdp: message.sdp });
	for (const each of early.splice(0)) made.addIceCandidate(each).catch(() => { });
	await made.setLocalDescription();
	say({ t: "answer", sdp: made.localDescription.sdp });
}
const HARD = "This network is being difficult about the picture. Still trying. If it never comes, try another network, such as your phone\u2019s.";
$("picture").onplaying = () => { seen = true; wait(""); place(); };

// A phone is wider than the host's screen. While playing, the picture fills it: the top stays,
// with the scores, and the bottom goes, with the power bar put back over it from a second copy.
// Menus and results are shown whole.
let full = keep.get("fill", true), bars = 0;
const mostTrim = 0.27;

// The host's window has another shape than the film, so there are black bars in it. Finds them.
function findBars() {
	const film = $("picture"), wide = 192, high = 24;
	if (!film.videoWidth) return;
	const small = findBars.canvas ||= Object.assign(document.createElement("canvas"), { width: wide, height: high });
	const pen = small.getContext("2d", { willReadFrequently: true });
	pen.drawImage(film, 0, 0, wide, high);
	const dots = pen.getImageData(0, 0, wide, high).data;
	const black = x => { for (let y = 0; y < high; y++) { const at = (y * wide + x) * 4; if (dots[at] + dots[at + 1] + dots[at + 2] > 24) return false; } return true; };
	let left = 0, right = 0;
	while (left < wide / 4 && black(left)) left++;
	while (right < wide / 4 && black(wide - 1 - right)) right++;
	// A dark picture isn't a bar. Those are the same on both sides.
	if (left === wide / 4 || Math.abs(left - right) > 1) return;
	const found = Math.min(left, right) ? (Math.min(left, right) + 0.5) / wide : 0;
	if (Math.abs(found - bars) > 0.004) { bars = found; place(); }
}
setInterval(() => { if (joined && !document.hidden) findBars(); }, 3000);

function put(box, left, top, wide, high) {
	Object.assign(box.style, { left: left + "px", top: top + "px", width: wide + "px", height: high + "px" });
}

function place() {
	const film = $("picture"), bar = $("bar"), W = innerWidth, H = innerHeight;
	const shape = film.videoWidth * (1 - 2 * bars) / film.videoHeight;
	const could = touchy && shape > 0 && W / H > shape * 1.02;
	$("view").hidden = !could;
	$("view").textContent = full ? "Show all" : "Fill";
	const doing = could && full && stage && stage !== "wait";
	film.classList.toggle("placed", !!doing);
	bar.hidden = !(doing && stage === "aim");
	if (!doing) { film.removeAttribute("style"); return; }
	const high = Math.min(W / shape, H / (1 - mostTrim)), wide = high * shape;
	const all = wide / (1 - 2 * bars);
	put(film, (W - all) / 2, 0, all, high);
	const small = H * shape / (1 - 2 * bars);
	put(bar, (W - small) / 2, 0, small, H);
	// Where hud.gd draws it, on a screen that counts as 1600 by at least 900.
	const unit = shape < 16 / 9 ? H * shape / 1600 : H / 900;
	bar.style.clipPath = `inset(${H - 120 * unit}px ${small / 2 - 540 * unit}px ${28 * unit}px ${small / 2 - 540 * unit}px round ${22 * unit}px)`;
}
addEventListener("resize", place);
$("picture").addEventListener("resize", place);
$("view").onclick = () => { full = !full; keep.set("fill", full); place(); };

// How it is going over here, for the host's log.
let was = null;
setInterval(async () => {
	if (!peer || peer.connectionState !== "connected") return;
	let now = null;
	(await peer.getStats()).forEach(each => { if (each.type === "inbound-rtp" && each.kind === "video") now = each; });
	if (now && was && now.framesDecoded > was.framesDecoded) {
		const per = key => (now[key] - was[key]) * 1000 / (now.framesDecoded - was.framesDecoded) || 0;
		say({ t: "report", fps: (now.framesDecoded - was.framesDecoded) / 5, width: now.frameWidth || 0, late: per("jitterBufferDelay"), decode: per("totalDecodeTime"),
			lost: now.packetsLost - was.packetsLost, freezes: (now.freezeCount - was.freezeCount) || 0, trip });
	}
	was = now;
}, 5000);

async function stayAwake() {
	try { hold = await navigator.wakeLock.request("screen"); } catch { /* Then it may dim. */ }
}
document.addEventListener("visibilitychange", () => { if (joined && !document.hidden) stayAwake(); });

// --- Playing --------------------------------------------------------------

let goes = 0, isReady = false;
// What the game is doing: wait, ready, aim or roll. Older games don't say.
let stage = "";
// The first press of a go only says that you're there.
function pressed(yes) {
	isReady = yes;
	$("hit").textContent = yes ? "Hit" : "Ready";
	$("hit").className = yes ? "" : "ready";
	showHelp();
}
const mine = () => turn.device === me;

function showTurn() {
	const box = $("turn");
	box.hidden = !turn.name;
	box.className = mine() ? "yours" : "";
	box.textContent = mine() ? `${turn.name}, you\u2019re up` : `${turn.name}\u2019s go`;
	if (mine()) goes++;
	pressed(false);
	showHelp();
	if (mine() && navigator.vibrate) navigator.vibrate(60);
}

function showHelp() {
	const kind = Pads.kind();
	$("touch").hidden = !(mine() && touchy && kind !== "pad") || stage === "wait" || stage === "roll";
	// Twice is enough.
	$("help").textContent = !mine() || goes > 2 ? "" : touchy && kind !== "pad"
		? (isReady ? "Slide Power and Aim, then tap Hit. Swipe the picture to look about." : "")
		: kind === "pad"
		? "Left stick  power     Right stick  aim     A  hit     LB  slow, careful aim"
		: "A / D  power     Arrows  aim     Space  hit     Shift  slow, careful aim";
	$("help").style.whiteSpace = "pre-wrap";
}

let ticking = false, last = "", sent = 0, kindWas = "", pinged = 0;
function tick(now) {
	ticking = joined;
	if (!joined) return;
	requestAnimationFrame(tick);
	const state = Pads.read();
	if (Pads.kind() !== kindWas) { kindWas = Pads.kind(); showHelp(); }
	const words = JSON.stringify(state);
	const busy = state.b || state.a.some(each => each);
	// While something is held it is said again now and then, so the game knows we're still here.
	if (words !== last || (busy && now - sent > 200)) {
		last = words;
		sent = now;
		const message = JSON.stringify({ t: "pad", ...state });
		if (pads && pads.readyState === "open") pads.send(message);
		else if (socket && socket.readyState === 1) socket.send(message);
	}
	if (now - pinged > 1000) {
		pinged = now;
		const ping = { t: "ping", at: performance.now() };
		if (pads && pads.readyState === "open") pads.send(JSON.stringify(ping));
		else say(ping);
		$("delay").textContent = trip ? Math.round(trip) + " ms" : "\u2013 ms";
	}
}

Pads.slide($("power"), 0);
Pads.slide($("aim"), 2);
Pads.button($("hit"));
$("hit").addEventListener("pointerup", () => { if (!stage) pressed(true); });
Pads.look($("picture"));
Pads.look($("film"));

$("mute").onclick = () => {
	const sound = $("sound");
	sound.muted = !sound.muted;
	Film.mute(sound.muted);
	sound.play().catch(() => { });
	$("mute").textContent = sound.muted ? "Sound off" : "Sound on";
};
async function fillScreen() {
	try {
		await document.documentElement.requestFullscreen({ navigationUI: "hide" });
		await screen.orientation.lock("landscape");
	} catch { /* Not every phone can. */ }
}
$("full").onclick = () => document.fullscreenElement ? document.exitFullscreen() : fillScreen();
// An iPhone only starts the sound straight after a tap, and the first one came too soon.
for (const each of ["touchend", "click", "keydown"]) addEventListener(each, () => {
	if (joined && $("sound").srcObject && $("sound").paused) $("sound").play().catch(() => { });
});
if (!document.documentElement.requestFullscreen) $("full").hidden = true;
$("edit").onclick = () => dress(Math.max(0, players.findIndex(each => mine() && each.name === turn.name)));

let calm = 0;
const stir = event => {
	// Not while playing with your thumbs, or the buttons would come and go all the time.
	if (event.target.closest && event.target.closest("#touch")) return;
	 $("play").classList.remove("quiet"); clearTimeout(calm); calm = setTimeout(() => $("play").classList.add("quiet"), 4000); };
for (const each of ["pointermove", "pointerdown", "keydown"]) addEventListener(each, stir);
for (const each of $("tools").children) each.addEventListener("click", () => each.blur());

showPlayers();
