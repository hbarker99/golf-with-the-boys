"use strict";
const $ = id => document.getElementById(id);
const MOST = 12;
const touchy = matchMedia("(pointer: coarse)").matches;
const ROWS = ["pattern", "trail", "hat", "sink"];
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

// Which part of the opening page shows: form, dress, going or trouble. With none of them the
// game shows, which carries on underneath meanwhile.
let part = "form";
function show(now) {
	part = now;
	$("join").hidden = !now;
	$("join").dataset.part = now;
	for (const each of ["form", "dress", "going", "trouble"]) $(each).hidden = each !== now;
	Pads.on = joined && !now;
	drawScene();
}

// Everybody's ball, on the mat in the picture.
function drawScene() {
	const scene = $("scene"), W = scene.clientWidth, H = scene.clientHeight;
	if (!W) return;
	// Where the mat is in island.jpg, which covers the whole scene.
	const wide = 1200, high = 990, mat = 0.775, scale = Math.max(W / wide, H / high), all = high * scale;
	const top = Math.min(0, Math.max(H - all, H * 0.79 - mat * all));
	$("island").style.objectPosition = `50% ${top}px`;
	const n = players.length, room = Math.min(W * 0.94, wide * scale * 0.72);
	const size = Math.min(150, Math.max(64, Math.min(W, H) * 0.24), room / n);
	Object.assign($("balls").style, { top: top + mat * all + "px", maxWidth: room + "px" });
	$("balls").style.setProperty("--ball", size + "px");
	$("balls").style.setProperty("--fall", H - (top + mat * all) - 8 + "px");
	const names = tidy();
	$("balls").replaceChildren(...players.map((player, i) => {
		const ball = document.createElement("button");
		ball.type = "button";
		ball.className = "ball";
		ball.disabled = part !== "form" && part !== "dress";
		ball.setAttribute("aria-label", "Dress up " + names[i].name);
		ball.setAttribute("aria-pressed", part === "dress" && i === dressing);
		ball.style.setProperty("--i", i);
		const canvas = document.createElement("canvas"), name = document.createElement("span");
		drawBall(canvas, player.look, false);
		name.textContent = names[i].name;
		// No room for everybody's.
		name.hidden = size < 76 && n > 1 && !(part === "dress" && i === dressing);
		ball.append(canvas, name);
		ball.onclick = () => dress(i);
		return ball;
	}));
}
addEventListener("resize", drawScene);

function showPlayers() {
	$("count").textContent = players.length;
	$("fewer").disabled = players.length < 2;
	$("more").disabled = players.length >= MOST;
	$("names").textContent = players.length > 1 ? "Your names" : "Your name";
	$("players").replaceChildren(...players.map((player, i) => {
		const line = document.createElement("li"), name = document.createElement("input");
		name.maxLength = 14;
		name.value = player.name;
		name.setAttribute("aria-label", "Name of player " + (i + 1));
		name.oninput = () => { player.name = name.value; savePlayers(); drawScene(); };
		line.append(name);
		return line;
	}));
	drawScene();
}

function savePlayers() {
	keep.set("players", players);
	if (joined) say({ t: "players", players: tidy() });
}
const tidy = () => players.map((each, i) => ({ name: each.name.trim() || "Player " + (i + 1), look: each.look }));

$("more").onclick = () => { players.push(newPlayer(players.length)); savePlayers(); showPlayers(); };
$("fewer").onclick = () => { players.pop(); savePlayers(); showPlayers(); };

// --- Dressing up ----------------------------------------------------------

const KINDS = { color: "Colour", pattern: "Pattern", trail: "Trail", hat: "Hat", sink: "Party" };
let kindNow = "color", coat = "color";
function dress(i) {
	dressing = Math.min(i, players.length - 1);
	show("dress");
	showDress();
}

function choice(words, on, does, className = "") {
	const made = document.createElement("button");
	made.type = "button";
	made.textContent = words;
	made.className = className;
	made.setAttribute("aria-pressed", on);
	made.onclick = does;
	return made;
}

function showDress() {
	const look = players[dressing].look;
	const change = (key, value) => { look[key] = value; savePlayers(); showDress(); };
	$("kinds").replaceChildren(...Object.entries(KINDS).map(([kind, words]) =>
		choice(words, kind === kindNow, () => { kindNow = kind; $("choices").scrollTop = 0; showDress(); })));
	const made = [];
	if (kindNow === "color") {
		const coats = document.createElement("div"), dots = document.createElement("div");
		coats.className = "coats";
		dots.className = "dots";
		coats.append(...[["color", "Main"], ["second", "Second"]].map(([key, words]) => {
			const one = choice(words, key === coat, () => { coat = key; showDress(); });
			const dot = document.createElement("i");
			dot.style.background = "#" + look[key];
			one.prepend(dot);
			return one;
		}));
		dots.append(...Object.entries(stock.colors).map(([name, code]) => {
			const one = choice("", look[coat] === code, () => change(coat, code));
			one.style.background = "#" + code;
			one.setAttribute("aria-label", name);
			one.title = name;
			return one;
		}));
		made.push(coats, dots);
		if (look.pattern === "Plain" && coat === "second") made.push(aside("Plain balls don\u2019t show this one. Pick a pattern first."));
	} else {
		const all = document.createElement("div");
		all.className = "chips";
		all.append(...stock[kindNow].map(what => choice(what, look[kindNow] === what, () => change(kindNow, what))));
		made.push(all);
		if (kindNow === "trail") made.push(aside("What follows your ball around."));
		if (kindNow === "sink") made.push(aside("What happens when it finally goes in."));
	}
	$("choices").replaceChildren(...made);
	$("dressed").textContent = joined && mine() ? "Looks good, it\u2019s my go" : "Looks good";
	drawScene();
}
function aside(words) {
	const made = document.createElement("p");
	made.textContent = words;
	return made;
}
$("customise").onclick = () => dress(dressing);
$("dressed").onclick = () => { show(!joined ? "form" : seen ? "" : "going"); showPlayers(); };
$("here").textContent = touchy && Math.min(screen.width, screen.height) < 600 ? "Playing on this phone" : "Playing from here";

// The game's list: what the host's computer owns, everybody there may wear.
function learn(list) {
	if (list.colors) stock.colors = list.colors;
	if (Array.isArray(list.names) && list.names.length) stock.names = list.names;
	for (const kind of ROWS) {
		const all = ((list.stock || {})[kind] || []).filter(each => typeof each === "string" || each.owned).map(each => each.name || each);
		if (all.length) stock[kind] = all;
	}
	for (const player of players) for (const kind of ROWS) if (!stock[kind].includes(player.look[kind])) player.look[kind] = stock[kind][0];
	showPlayers();
	if (part === "dress") showDress();
}

// --- Joining --------------------------------------------------------------

const NO = {
	code: ["", "That code isn\u2019t right. Have another look at the host\u2019s screen."],
	guesses: ["", "Too many wrong codes. Give it five minutes and ask the host properly."],
	full: ["There\u2019s no room left", "Take it up with the host."],
	kicked: ["You\u2019ve been sent home", "The host has taken you out of the game. Nothing personal, probably."],
	elsewhere: ["You\u2019re already in", "This device is playing in another tab. Use that one, or close it and try again."],
	gone: ["The host isn\u2019t answering", "The game may be over, or the link may be an old one. Ask them for a new link, or have another go."]
};

function complain(why) {
	leaving = true;
	joined = false;
	hangUp();
	Film.stop();
	if (socket) socket.close();
	$("play").hidden = true;
	const [title, words] = NO[why] || NO.gone;
	// A wrong code has to be typed again, so that one goes back to the start.
	$("problem").textContent = title ? "" : words;
	$("problem").hidden = !!title;
	$("trouble-title").textContent = title;
	$("trouble-text").textContent = words;
	$("code-part").hidden = !!title && !!$("code").value;
	show(title && $("code").value ? "trouble" : "form");
	if (title && !$("code").value) { $("problem").textContent = words; $("problem").hidden = false; }
	if (hold) hold.release().catch(() => { });
}

const named = (id, words) => { $(id).title = words; $(id).setAttribute("aria-label", words); };
const say = message => { if (socket && socket.readyState === 1) socket.send(JSON.stringify(message)); };

function note(words) {
	$("note").textContent = words;
	$("note").hidden = !words;
	setTimeout(() => $("note").hidden = true, 6000);
}

const link = new URLSearchParams(location.hash.slice(1) || location.search);
// The delay is for whoever is testing: add &test to the link.
$("delay").hidden = !link.has("test");
if (link.get("c")) {
	$("code").value = link.get("c");
	$("code-part").hidden = true;
}

$("form").onsubmit = event => {
	event.preventDefault();
	$("problem").hidden = true;
	seen = false;
	step(0);
	show("going");
	leaving = false;
	tries = 0;
	// Browsers only play sound after a press like this one, and an iPhone only from something
	// that has really played by then. So this plays silence until the game's sound is here.
	if (!$("sound").srcObject) { $("sound").src = "quiet.wav"; $("sound").loop = true; }
	$("sound").play().catch(() => { });
	Film.wake();
	if (touchy) fillScreen();
	connect();
};

$("retry").onclick = () => $("form").requestSubmit();

// How far it has got: finding the game, then waiting for its picture.
function step(at, words = "") {
	[...$("steps").children].forEach((each, i) => each.className = i < at ? "done" : i === at ? "now" : "");
	$("found").textContent = at ? "Found the game" : "Finding the game";
	$("meanwhile").textContent = words || "Put your sound on. You\u2019ll want to hear people miss.";
}
// The first picture is here.
function arrived() {
	seen = true;
	clearTimeout(patience);
	wait("");
	if (part === "going") show("");
	place();
}

function connect() {
	const made = new WebSocket((location.protocol === "https:" ? "wss://" : "ws://") + location.host + "/ws");
	socket = made;
	made.onopen = () => say({ t: "hello", code: $("code").value, small: touchy, id: me, title: tidy()[0].name + "\u2019s", players: tidy() });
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
		$("play").hidden = false;
		wait(seen ? "Ringing the host" : "");
		last = "";
		showTurn();
		Pads.on = !part;
		stayAwake();
		if (!ticking) requestAnimationFrame(tick);
		ticking = true;
		break;
	case "offer": return answer(message);
	case "ice":
		{
			const words = message.candidate.candidate.split(" ");
			if (words[7] === "host" && /^(192\.168|10)\./.test(words[4])) near ||= words[4] + ":" + words[5];
		}
		if (peer && peer.remoteDescription) peer.addIceCandidate(message.candidate).catch(() => { });
		else early.push(message.candidate);
		break;
	case "still":
		if (message.on) wait("The game is minimised over there. Ask the host to bring it back.");
		else if (seen) wait("");
		break;
	case "ping": tripped(message.at); break;
	case "catalogue": learn(message.list); break;
	case "turn": turn = message; showTurn(); break;
	case "stage":
		if (touchy && !message.bar) note("The host\u2019s game is older than this page, so some of the touch controls won\u2019t work. It needs its update.");
		if (stage !== message.now) { stage = message.now; pressed(stage === "aim"); }
		barAt = message.bar || barAt;
		place(); break;
	case "you": note(message.names.length < message.asked ? `There was only room for ${message.names.join(", ")}.` : ""); break;
	// Quiet lines get cut, so answer. The host does the same.
	case "beat": say({ t: "beat" }); break;
	}
}

// What is up with the picture. Before there has been one, the opening page says so.
function wait(words) {
	$("wait").hidden = !words || !seen;
	$("wait-text").textContent = words || "";
	if (!seen && joined) step(1, words);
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
	Film.start(pass, me, arrived);
}
// Newer browsers only let a page talk to something on the same WiFi after asking, and some ask
// only when a page loads something from there. The host's computer has nothing to load, but
// that comes after the question.
let nudge = 0, asked = false, near = "";
async function askForLan() {
	try {
		const now = await navigator.permissions.query({ name: "local-network" });
		say({ t: "lan", state: now.state });
		if (now.state === "denied") wait("If you\u2019re on the host\u2019s WiFi, this browser has to be allowed to use the local network. It\u2019s in the settings for this page.");
		if (now.state !== "prompt" || asked || !near) return;
		asked = true;
		wait("If your browser asks about the local network, say yes. That\u2019s the host\u2019s computer.");
		await fetch("http://" + near + "/", { mode: "no-cors", targetAddressSpace: "local" }).catch(() => { });
		if (peer && peer.connectionState !== "connected") say({ t: "again" });
	} catch { /* It doesn't ask, or doesn't say. */ }
}
async function answer(message) {
	hangUp();
	early = [];
	quick = [];
	const made = peer = new RTCPeerConnection({ iceServers: message.ice });
	made.ontrack = event => {
		const heard = event.track.kind === "audio";
		// The picture as soon as it is here, rather than smoothly a bit later. Sound that is
		// played too soon crackles, so the browser picks the time for that itself.
		if (heard) { /* Its own choice. */ }
		else if ("jitterBufferTarget" in event.receiver) event.receiver.jitterBufferTarget = 0;
		if (!heard && "playoutDelayHint" in event.receiver) event.receiver.playoutDelayHint = 0;
		const box = event.track.kind === "video" ? $("picture") : $("sound");
		box.srcObject = new MediaStream([event.track]);
		box.play().then(showSound, showSound);
	};
	made.onicecandidate = event => { if (event.candidate) say({ t: "ice", candidate: event.candidate.toJSON() }); };
	made.ondatachannel = event => {
		pads = event.channel;
		pads.onmessage = reply => {
			const said = JSON.parse(reply.data);
			if (said.t === "ping") {
				tripped(said.at);
			}
		};
	};
	clearTimeout(nudge);
	nudge = setTimeout(() => { if (peer === made && made.connectionState !== "connected") askForLan(); }, 5000);
	clearTimeout(patience);
	const again = words => { if (Film.on()) return; wait(words); say({ t: "again" }); };
	if (!Film.on()) detour = setTimeout(goRound, 4000);
	patience = setTimeout(() => { if (peer === made && made.connectionState !== "connected") again(HARD); }, 25000);
	made.onconnectionstatechange = () => {
		if (peer !== made) return;
		if (made.connectionState === "connected") { clearTimeout(patience); clearTimeout(detour); Film.stop(); wait(""); }
		if (made.connectionState === "disconnected" && !Film.on()) { wait("The line\u2019s gone quiet"); detour = setTimeout(goRound, 2000); }
		if (made.connectionState === "failed" || made.connectionState === "closed") clearTimeout(nudge);
		if (made.connectionState === "failed") setTimeout(() => { if (peer === made) again(seen ? "Ringing the host again" : HARD); }, 1000);
	};
	await made.setRemoteDescription({ type: "offer", sdp: message.sdp });
	for (const each of early.splice(0)) made.addIceCandidate(each).catch(() => { });
	await made.setLocalDescription();
	say({ t: "answer", sdp: made.localDescription.sdp });
}
const HARD = "This network is being difficult about the picture. Still trying. If it never comes, try another network, such as your phone\u2019s.";
$("picture").onplaying = arrived;

// A phone is wider than the host's screen. The whole picture shows, with the controls in the
// empty strips beside it. Or it fills the screen while playing, if they like: the top stays,
// with the scores, and the bottom goes.
let full = keep.get("filling", false), bars = 0;
const mostTrim = 0.27;

// The picture comes one of two ways, see goRound.
function shown() {
	const film = $("film");
	return !film.hidden ? { box: film, wide: film.width, high: film.height } : { box: $("picture"), wide: $("picture").videoWidth, high: $("picture").videoHeight };
}

// The host's window has another shape than the film, so there are black bars in it. Finds them.
function findBars() {
	const film = shown(), wide = 192, high = 24;
	if (!film.wide) return;
	const small = findBars.canvas ||= Object.assign(document.createElement("canvas"), { width: wide, height: high });
	const pen = small.getContext("2d", { willReadFrequently: true });
	pen.drawImage(film.box, 0, 0, wide, high);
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
	const now = shown(), film = now.box, W = innerWidth, H = innerHeight;
	const shape = now.wide * (1 - 2 * bars) / now.high;
	const could = touchy && shape > 0 && W / H > shape * 1.02;
	$("view").hidden = !could;
	named("view", full ? "Show the whole picture" : "Fill the screen");
	const doing = could && full && stage && stage !== "wait";
	film.classList.toggle("placed", !!doing);
	const beside = shape > 0 ? (W - Math.min(W, H * shape)) / 2 : 0;
	// Room for the small buttons beside the picture, clear of the clock.
	$("play").classList.toggle("beside", !doing && beside >= 48);
	if (!doing) {
		film.removeAttribute("style");
		if (!(shape > 0)) return;
		// As style.css puts it: whole, and in the middle or a bit higher.
		const all = Math.min(W * now.high / now.wide, H);
		return placeBar((H - all) * (W < H ? 0.22 : 0.5), all * shape, all);
	}
	const high = Math.min(W / shape, H / (1 - mostTrim)), wide = high * shape;
	const all = wide / (1 - 2 * bars);
	put(film, (W - all) / 2, 0, all, high);
	placeBar(0, wide, high);
}

// Where the game draws its power bar, as parts of its window: left, top, right, bottom. Ours
// goes right on top of it, since that one is late. Big enough for a finger, and always on the screen.
let barAt = [0.1625, 0.8667, 0.8375, 0.9689];
function placeBar(top, wide, high) {
	const [left, over, right, under] = barAt, W = innerWidth, H = innerHeight;
	const hit = W >= 900 && H > 520 ? 108 : 80;
	// The bar with Hit at its right end, as the game has it.
	const w = Math.min(W - 16, Math.max(340, wide * (right - left))), h = Math.max(44, high * (under - over));
	const middle = W / 2 + wide * ((left + right) / 2 - 0.5);
	const x = Math.max(8, Math.min(W - 8 - w, middle - w / 2)), y = Math.min(H - h - 6, top + high * over);
	put($("power"), x, y, w - hit - 8, h);
	if (isReady) return put($("hit"), x + w - hit, Math.min(H - hit - 6, y + (h - hit) / 2), hit, hit);
	// Ready goes in the middle, or under the picture on a phone held upright.
	const big = hit * 1.2;
	put($("hit"), (W - big) / 2, W < H ? top + high + 14 : Math.min(H - big - 6, top + high * 0.8 - big / 2), big, big);
}
addEventListener("resize", place);
$("picture").addEventListener("resize", place);
$("view").onclick = () => { full = !full; keep.set("filling", full); place(); };

// How much longer pictures take to get here than they need to. A line that gets more than it
// can take doesn't always lose something: often it just gets later and later. The host's clock
// isn't ours, so this counts from the quickest picture lately.
let quick = [], queued = Infinity, toldLate = 0;
function watchFrames(now, about) {
	$("picture").requestVideoFrameCallback(watchFrames);
	if (about.rtpTimestamp === undefined) return;
	const took = (about.receiveTime ?? now) - about.rtpTimestamp / 90;
	// The numbers start again after four billion, or with a new call.
	if (quick.length && Math.abs(took - quick[0].took) > 60000) quick = [];
	// The quickest of every second, for half a minute.
	const second = Math.floor(now / 1000);
	if (!quick.length || quick.at(-1).second !== second) quick.push({ second, took });
	else quick.at(-1).took = Math.min(quick.at(-1).took, took);
	if (quick.length > 30) quick.shift();
	// One picture may wait for a lost piece. When even the quickest one is late, there is a queue.
	queued = Math.min(queued, took - Math.min(...quick.map(each => each.took)));
	if (now - toldLate > 250 && pads && pads.readyState === "open") {
		toldLate = now;
		pads.send(JSON.stringify({ t: "late", q: Math.round(queued), trip: Math.round(trip) }));
		queued = Infinity;
	}
}
if ("requestVideoFrameCallback" in HTMLVideoElement.prototype) $("picture").requestVideoFrameCallback(watchFrames);

// How it is going over here, for the host's log.
// How long a picture lies here before it is shown, and how long a message takes there and back.
let lies = 60;
const trips = [];
function tripped(at) {
	trip = performance.now() - at;
	trips.push(trip);
	if (trips.length > 5) trips.shift();
}
// One slow message says nothing, so the middle one of the last few.
const behind = () => trips.length ? Math.round([...trips].sort((a, b) => a - b)[trips.length >> 1] + lies) : null;
let was = null;
setInterval(async () => {
	if (!peer || peer.connectionState !== "connected") return;
	let now = null;
	let heard = null;
	(await peer.getStats()).forEach(each => { if (each.type === "inbound-rtp") { if (each.kind === "video") now = each; else heard = each; } });
	hearing(heard);
	if (now && was && now.framesDecoded > was.framesDecoded) {
		const per = key => (now[key] - was[key]) * 1000 / (now.framesDecoded - was.framesDecoded) || 0;
		// And half a frame or so for the screen itself.
		lies = Math.min(500, per("jitterBufferDelay") + per("totalDecodeTime") + 12);
		say({ t: "report", fps: (now.framesDecoded - was.framesDecoded) / 5, width: now.frameWidth || 0, late: per("jitterBufferDelay"), decode: per("totalDecodeTime"),
			lost: now.packetsLost - was.packetsLost, freezes: (now.freezeCount - was.freezeCount) || 0, trip });
	}
	was = now;
}, 5000);

// The same for the sound, so that a silent phone shows in the host's log.
let heardWas = null;
function hearing(now) {
	const box = $("sound"), was = heardWas;
	heardWas = now;
	if (!now || !was || now.totalSamplesReceived < was.totalSamplesReceived) return;
	const all = now.totalSamplesReceived - was.totalSamplesReceived;
	say({ t: "heard", playing: !box.paused, muted: box.muted, came: now.packetsReceived - was.packetsReceived,
		patched: all ? (now.concealedSamples - was.concealedSamples) / all * 100 : 0 });
}

async function stayAwake() {
	try { hold = await navigator.wakeLock.request("screen"); } catch { /* Then it may dim. */ }
}
document.addEventListener("visibilitychange", () => {
	if (!joined) return;
	if (!document.hidden) { stayAwake(); hearAgain(); }
	// No pictures get shown meanwhile. That isn't the line's fault.
	say({ t: "away", on: document.hidden });
});

// --- Playing --------------------------------------------------------------

let goes = 0, isReady = false;
// What the game is doing: wait, ready, aim or roll. Older games don't say.
let stage = "";
// The first press of a go only says that you're there.
function pressed(yes) {
	isReady = yes;
	$("hit").textContent = yes ? "Hit" : "Ready";
	$("hit").className = yes ? "" : "ready";
	if (yes) Pads.fresh();
	place();
	showHelp();
}
const mine = () => turn.device === me;

function showTurn() {
	const box = $("turn");
	box.className = mine() ? "yours" : turn.name ? "" : "watching";
	// Nobody's go: the host is in a menu, or it is between holes.
	box.textContent = mine() ? `${turn.name}, you\u2019re up` : turn.name ? `${turn.name}\u2019s go` : "You\u2019re in. The host is driving.";
	if (mine()) goes++;
	// So that the game shows the right hints from the start.
	if (mine()) last = "";
	if (part === "dress") showDress();
	pressed(false);
	showHelp();
	if (mine() && navigator.vibrate) navigator.vibrate(60);
}

function showHelp() {
	const kind = Pads.kind();
	$("touch").hidden = !(mine() && touchy && kind !== "pad") || stage === "wait" || stage === "roll";
	// Twice is enough.
	$("help").textContent = !mine() || goes > 2 ? "" : touchy && kind !== "pad"
		? (isReady ? "Drag to aim. Pinch to zoom. Set the power, then tap Hit." : "")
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
	state.k = Pads.kind() === "pad" ? "pad" : touchy ? "touch" : "keys";
	if (Pads.kind() !== kindWas) { kindWas = Pads.kind(); showHelp(); }
	const words = JSON.stringify(state);
	const busy = state.b || state.a.some(each => each);
	// While something is held it is said again now and then, so the game knows we're still here.
	if (words !== last || (busy && now - sent > 200)) {
		last = words;
		sent = now;
		const message = JSON.stringify({ t: "pad", l: behind(), ...state });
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

Pads.slide($("power"), $("levels"));
let dialled = 0;
Pads.onchange(() => {
	const now = Pads.aim();
	[...$("levels").children].forEach((each, i) => each.style.setProperty("--full", Math.max(0, Math.min(1, now.power * 4 - i))));
	$("hit").classList.toggle("empty", isReady && !now.power);
	if (now.turned !== dialled) {
		dialled = now.turned;
		$("dial").style.backgroundPositionX = `calc(50% - ${now.turned * 6}px)`;
		$("dial").classList.add("on");
		clearTimeout($("dial").rest);
		$("dial").rest = setTimeout(() => $("dial").classList.remove("on"), 900);
	}
});
Pads.button($("hit"));
$("hit").addEventListener("pointerup", () => { if (!stage) pressed(true); });
Pads.look($("picture"));
Pads.look($("film"));
// An iPhone zooms the whole page otherwise.
addEventListener("gesturestart", event => { if (joined) event.preventDefault(); }, { passive: false });

$("mute").onclick = () => {
	const sound = $("sound");
	// If the browser was what kept it quiet, this press turns it on.
	if (sound.muted || $("unhear").hidden) sound.muted = !sound.muted;
	Film.mute(sound.muted);
	sound.play().then(showSound, showSound);
	showSound();
};
// Says what is so: a browser that won't play the sound yet gets a button that can't be missed.
function showSound() {
	const sound = $("sound"), blocked = joined && !Film.on() && !!sound.srcObject && sound.paused && !sound.muted;
	const silent = sound.muted || blocked;
	$("mute").classList.toggle("silent", silent);
	named("mute", silent ? "Turn the sound on" : "Turn the sound off");
	$("unhear").hidden = !blocked;
}
const hearAgain = () => { if (joined && $("sound").srcObject && $("sound").paused) $("sound").play().then(showSound, showSound); };
// A phone call, or another app, stops it.
for (const each of ["play", "playing", "pause"]) $("sound").addEventListener(each, showSound);
async function fillScreen() {
	try {
		await document.documentElement.requestFullscreen({ navigationUI: "hide" });
		await screen.orientation.lock("landscape");
	} catch { /* Not every phone can. */ }
}
$("full").onclick = () => document.fullscreenElement ? document.exitFullscreen() : fillScreen();
// If it still wasn't allowed, any tap at all will do.
for (const each of ["touchend", "click", "keydown"]) addEventListener(each, hearAgain);
if (!document.documentElement.requestFullscreen) $("full").hidden = true;
$("edit").onclick = () => dress(Math.max(0, players.findIndex(each => mine() && each.name === turn.name)));

// Pressing a picture you can only watch says so.
for (const box of [$("picture"), $("film")]) box.addEventListener("pointerdown", () => {
	if (mine() || !$("turn").animate) return;
	$("turn").animate([0, -8, 8, -5, 5, 0].map(x => ({ transform: `translateX(${x}px)` })), 350);
});

let calm = 0;
const stir = event => {
	// Not while playing with your thumbs, or the buttons would come and go all the time.
	if (event.target.closest && event.target.closest("#touch")) return;
	 $("play").classList.remove("quiet"); clearTimeout(calm); calm = setTimeout(() => $("play").classList.add("quiet"), 4000); };
for (const each of ["pointermove", "pointerdown", "keydown"]) addEventListener(each, stir);
for (const each of $("tools").children) each.addEventListener("click", () => each.blur());

// What the host's computer owns, before joining. Without it there is only the plain stuff.
fetch("stock").then(reply => reply.status === 200 ? reply.json() : null).then(news => { if (news && !joined) learn(news.list); }).catch(() => { });
show("form");
showPlayers();
