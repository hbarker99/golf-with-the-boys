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
  from house to house (WebRTC). Each device costs about 6 Mbps of upload, and nothing else.
- Phone networks often block the straight way. After 4 seconds the page then asks for the same
  picture through the tunnel (`film.go`, `web/film.js`). If a device falls behind, it skips to a
  newer picture, and everybody's gets lighter until it keeps up.
- The picture is encoded once for everybody, at 1280x720 and 60 a second. If filming the window
  doesn't work, the game sends small pictures of itself, 30 a second. That costs it some speed.
- Only the buttons in `BUTTONS` and `AXES` in broadcast.gd ever reach the game, and only from
  the device whose go it is. They never touch the computer's own mouse, keyboard or controllers.
- What went wrong is in `user://stream.txt`.

`tests/stream.gd` plays a round with four pretend devices (`bot/`).
