# Playing from a browser

One computer runs and draws the game. `golfstream` films its window, sends the picture
to every device, and hands back what they press. The game starts it from
`scripts/stream/broadcast.gd` when somebody picks "Host a game", and it stops with the game.

Next to the game, in `stream/`:

- `golfstream.exe`, from here: `GOOS=windows go build -trimpath -ldflags "-s -w -H windowsgui" -o golfstream.exe .`
- `cloudflared.exe`, for a link that works from anywhere (github.com/cloudflare/cloudflared).
  Without it, the link only works on this computer.
- `ffmpeg.exe`, version 8.1 or later, unless it is on the PATH already.
- `ice.json`, only if some house can't get the picture: `[{"urls": ["turn:…"], "username": "…", "credential": "…"}]`.
  It has a password in it, so keep it out of git.

How it goes together:

- The web page (`web/`) and the first hello go through the tunnel. The picture goes straight
  from house to house (WebRTC). Each device costs up to 9 Mbps of upload, and nothing else.
- Phone networks often block the straight way, so while hosting the helper asks the router to let
  one UDP port through (`door.go`, UPnP; `-router=false` turns it off). It is closed when hosting
  stops. The router is only ever asked for 3 minutes at a time, renewed every minute, so after a
  crash or when the laptop sleeps it closes by itself. A router that only opens ports for good
  is turned down, and the next start closes anything of ours still open.
- `-round` sends the picture through the tunnel when the straight way fails (`film.go`,
  `web/film.js`). Leave it off with a Cloudflare quick tunnel: their rules don't allow video there.
- The link is only shown once Cloudflare's name servers know it and the page loads through it
  (`reach.go`), since a phone that asks too early remembers that it doesn't exist.
  Mostly that takes seconds, on some days ten or twenty minutes. Then `tunnel.go` opens up to two
  more, the first that works becomes the link, and the rest are closed.
- The picture is made at up to six sizes, 640x360 to 1920x1080 (`ladder.go`). Every device starts
  at 960x540, goes up while all is well and down as soon as pictures pile up on the way or get
  lost. Phones stop at 1600x900. Sizes nobody watches aren't made. A device changes size where
  the new picture stands on its own. On the way down it gets nothing until then, so that the line
  clears.
- Packets go out spread over time, and a lost one at most twice more, however often the browser
  asks. Answering everything choked slow lines for half a minute.
- `relay.txt` next to the helper, with the ID and the secret of a Cloudflare TURN key on a line
  each, gives devices that can't get here a way through (`relay.go`). Players only get logins that
  end after 6 hours. `-try-relay` says whether the key works. To change the key, change the file.
- If filming the window doesn't work, the game sends small pictures of itself, 30 a second. That
  costs it some speed.
- On a phone the whole picture shows, with the controls beside it, or it fills the screen
  (`place()` in `web/app.js`). The phone decides the aim and the power and sends those
  (`Sandbox.decide`), so nothing springs back. One finger aims to the sides and looks up and
  down, two only zoom (`Sandbox.look_about`). Controllers and keys send what they do.
- The phone's power bar lies on top of the game's. The game says where that is (`bar` in
  `_tell_stage`), so it can move freely, but keep it one wide box.
- Devices say how late they see things. A shot counts as made when they saw it, up to 0.35 s
  earlier (`Course.rewind`).
- Every five seconds the game says how fast it went, and the log puts that next to how fast the
  filming went, if one of them was slow. So all phones freezing at once can be explained.
- `health.go` tells the host when the link can go to people. It opens the public link itself, joins
  as a guest that the game never hears of, and waits for the picture and the sound to come out of the
  relay. Nothing waits for it. The menu puts it in words in `Guests.verdict`.
- `-near -bad "2200,60,3000,0.3"` pretends a bad line, to try all this: see `bad.go`.
- Only the buttons in `BUTTONS` and `AXES` in broadcast.gd ever reach the game, and only from
  the device whose go it is. They never touch the computer's own mouse, keyboard or controllers.
- What went wrong is in `user://stream.txt`.

`tests/stream.gd` plays a round with four pretend devices (`bot/`).
