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
  from house to house (WebRTC). Each device costs 1 to 9 Mbps of upload, and nothing else.
- Phone networks often block the straight way, so while hosting the helper asks the router to let
  one UDP port through (`door.go`, UPnP; `-router=false` turns it off). It is closed when hosting
  stops. The router is only ever asked for 3 minutes at a time, renewed every minute, so after a
  crash or when the laptop sleeps it closes by itself. A router that only opens ports for good
  is turned down, and the next start closes anything of ours still open.
- `-round` sends the picture through the tunnel when the straight way fails (`film.go`,
  `web/film.js`). Leave it off with a Cloudflare quick tunnel: their rules don't allow video there.
- The link is only shown once Cloudflare's name servers know it and the page loads through it
  (`reach.go`), since a phone that asks too early remembers that it doesn't exist.
- The picture is made at up to four sizes, 960x540 to 1920x1080 (`ladder.go`). Every device starts
  at 1280x720, goes up while nothing gets lost and down when it does. Sizes nobody watches aren't
  made. A device changes size where the new picture stands on its own, so there is no gap.
- If filming the window doesn't work, the game sends small pictures of itself, 30 a second. That
  costs it some speed.
- On a phone the picture fills the screen (`place()` in `web/app.js`): the bottom goes, and the
  power bar is put back from a second copy. It knows where `scripts/hud.gd` draws the bar.
- Only the buttons in `BUTTONS` and `AXES` in broadcast.gd ever reach the game, and only from
  the device whose go it is. They never touch the computer's own mouse, keyboard or controllers.
- What went wrong is in `user://stream.txt`.

`tests/stream.gd` plays a round with four pretend devices (`bot/`).
