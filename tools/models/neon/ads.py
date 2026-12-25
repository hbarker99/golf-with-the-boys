"""Draws the adverts on the city's screens into a folder. Usage: python3 ads.py ~/art/ads"""
import math, os, random, sys
from PIL import Image, ImageDraw, ImageFont, ImageFilter
OUT = os.path.expanduser(sys.argv[1]); os.makedirs(OUT, exist_ok=True); HERE = os.path.dirname(os.path.abspath(__file__))
F = {k: f"{HERE}/fonts/{v}-Regular.ttf" for k, v in dict(b="Bungee", s="BungeeShade", m="Monoton", p="Pacifico", x="PressStart2P").items()}; F["j"] = "/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf"
rgb = lambda h: tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))
class Ad:
    def __init__(self, name, w, h, top, low):
        self.name, self.w, self.h = name, w, h; g = Image.new("RGB", (1, 256)); a, b = rgb(top), rgb(low); g.putdata([tuple(int(a[k] + (b[k] - a[k]) * i / 255) for k in range(3)) for i in range(256)]); self.im = g.resize((w, h)); self.d = ImageDraw.Draw(self.im)
    def say(self, t, x, y, size, col, f="b", wide=None, stroke=0, edge=None, turn=0):
        """Middle of the words at x, y. Shrinks to fit `wide`."""
        font = ImageFont.truetype(F[f], size); wide = wide or self.w * .92
        while self.d.textlength(t, font=font) > wide: size = int(size * .95); font = ImageFont.truetype(F[f], size)
        self.d.text((x, y), t, font=font, fill=rgb(col), anchor="mm", stroke_width=stroke, stroke_fill=rgb(edge or col)); return self
    def disc(self, x, y, r, col, r2=None): r2 = r2 or r; self.d.ellipse((x - r, y - r2, x + r, y + r2), fill=rgb(col)); return self
    def hoop(self, x, y, r, col, w=8, r2=None): r2 = r2 or r; self.d.ellipse((x - r, y - r2, x + r, y + r2), outline=rgb(col), width=w); return self
    def poly(self, pts, col): self.d.polygon(pts, fill=rgb(col)); return self
    def rect(self, x0, y0, x1, y1, col, r=0): self.d.rounded_rectangle((x0, y0, x1, y1), r, fill=rgb(col)); return self
    def line(self, pts, col, w=8): self.d.line(pts, fill=rgb(col), width=w, joint="curve"); return self
    def rays(self, x, y, n, col):
        for i in range(n): a, b = i * math.tau / n, (i + .5) * math.tau / n; self.poly([(x, y), (x + 3000 * math.cos(a), y + 3000 * math.sin(a)), (x + 3000 * math.cos(b), y + 3000 * math.sin(b))], col)
        return self
    def save(self):
        # Faint dots, as on a big outdoor screen.
        for y in range(0, self.h, 6): self.d.line((0, y, self.w, y), fill=None) if False else None
        lines = Image.new("L", (1, self.h)); lines.putdata([225 if y % 6 < 2 else 255 for y in range(self.h)]); self.im = Image.composite(self.im, Image.new("RGB", (self.w, self.h)), lines.resize((self.w, self.h))); self.im.save(f"{OUT}/{self.name}.png")
def face(a, x, y, s, skin="f0a878"):
    """Kevin, from the office. He was available."""
    a.poly([(x - 1.7 * s, y + 2.4 * s), (x - 1.2 * s, y + 1.0 * s), (x + 1.2 * s, y + 1.0 * s), (x + 1.7 * s, y + 2.4 * s)], "8fc4f4").poly([(x - .5 * s, y + 1.0 * s), (x, y + 1.5 * s), (x + .5 * s, y + 1.0 * s)], "ffffff").poly([(x - .13 * s, y + 1.3 * s), (x + .13 * s, y + 1.3 * s), (x + .24 * s, y + 2.4 * s), (x - .24 * s, y + 2.4 * s)], "1c3c7c")
    for i in range(11): t = math.pi * (1.02 + .96 * i / 10); a.disc(x + 1.0 * s * math.cos(t), y - .2 * s + .98 * s * math.sin(t), .34 * s, "6a3418")
    for k in (-1, 1): a.disc(x + k * .98 * s, y + .1 * s, .22 * s, skin, .28 * s)
    a.disc(x, y, .96 * s, skin, 1.08 * s)
    for i in range(7): a.disc(x + (i - 3) * .28 * s, y - .92 * s + .05 * s * abs(i - 3), .2 * s, "6a3418")
    for k in (-1, 1):
        a.disc(x + k * .56 * s, y + .32 * s, .3 * s, "f28a66"); [a.disc(x + k * .56 * s + q * .11 * s, y + .3 * s + r * .1 * s, .03 * s, "a8482c") for q, r in ((-1, 0), (1, 0), (0, 1), (0, -1))]
        a.disc(x + k * .34 * s, y - .2 * s, .2 * s, "ffffff", .23 * s).disc(x + k * .3 * s, y - .16 * s, .085 * s, "101018"); a.line([(x + k * .1 * s, y - .56 * s), (x + k * .58 * s, y - .5 * s)], "5a2a12", int(.13 * s))
    a.disc(x, y + .12 * s, .2 * s, "f28a66"); a.disc(x, y + .62 * s, .34 * s, "d84a3a", .24 * s).disc(x, y + .62 * s, .25 * s, "3a0a14", .16 * s); [a.rect(x + k * .1 * s - .085 * s, y + .44 * s, x + k * .1 * s + .085 * s, y + .62 * s, "fff4d8", 4) for k in (-1, 1)]
W, H = 1024, 576
a = Ad("kevin", W, H, "1a3aa8", "0a1448").rays(280, 300, 14, "2348c0"); face(a, 232, 280, 138); a.say("KEVIN", 710, 170, 170, "ffffff", wide=560).say("FOR MAYOR", 710, 300, 90, "ffd21f", wide=560).say("he was available", 710, 430, 64, "ff9ac8", "p", 560).save()
a = Ad("soup", W, H, "ff5a1a", "8a1040"); a.hoop(790, 300, 170, "ffd9a0", 26, 60).poly([(600, 300), (980, 300), (900, 480), (680, 480)], "ffffff").disc(790, 300, 176, "ffb040", 52)
[a.line([(720 + k * 70 + 16 * math.sin(j * .8), 230 - j * 18) for j in range(9)], "ffe8d0", 12) for k in range(3)]; a.say("SOUP 2.0", 330, 210, 130, "ffffff", wide=580).say("NOW WITH SOUP", 330, 360, 70, "ffe14a", wide=560).say("拉麺", 330, 480, 80, "ffc0a0", "j", stroke=3).save()
a = Ad("eyes", W, H, "06303a", "0a0a30").disc(750, 290, 230, "eaffff", 140).disc(750, 290, 120, "19d8e8").disc(750, 290, 58, "04060c").disc(790, 245, 24, "ffffff").hoop(750, 290, 176, "ff2ad0", 6); a.say("NEW EYES", 290, 190, 120, "6affff", wide=500).say("SEE ADVERTS", 290, 330, 70, "ffffff", wide=480).say("BETTER", 290, 420, 70, "ff4fd0", wide=480).save()
a = Ad("sleep", W, H, "2a1060", "080420"); a.disc(790, 230, 130, "ffe9b0").disc(845, 195, 120, "24104f"); a.say("SLEEP", 330, 150, 130, "ffffff").say("IS FREE", 330, 290, 130, "ffffff", wide=560).say("for now", 330, 420, 100, "ff7ac8", "p").say("a message from MegaBed", W // 2, 530, 32, "a090ff", "x").save()
a = Ad("nan", W, H, "e8108a", "4a0a6a").rays(770, 290, 16, "f22a9a").disc(770, 300, 150, "f6c0a0", 170).disc(770, 150, 130, "e8e8f4", 80).disc(660, 200, 60, "e8e8f4").disc(880, 200, 60, "e8e8f4").hoop(710, 290, 52, "2ff0ff", 12).hoop(830, 290, 52, "2ff0ff", 12).line([(762, 290), (778, 290)], "2ff0ff", 12).disc(710, 290, 16, "ff2a3c").disc(830, 290, 16, "101020").line([(715, 390), (770, 410), (825, 390)], "8a2030", 10); a.say("NAN 2.0", 300, 200, 150, "ffffff", wide=520).say("SAME OPINIONS", 300, 340, 60, "ffe14a", wide=520).say("FASTER", 300, 420, 74, "ffe14a").save()
a = Ad("insure", W, H, "f6c81a", "ff7a1a").disc(200, 300, 120, "ffffff"); [a.disc(200 + 62 * math.cos(k * 1.05), 300 + 62 * math.sin(k * 1.05), 13, "d8d0d8") for k in range(6)]; a.line([(140, 190), (200, 250), (170, 300), (240, 380)], "2a1030", 9); a.say("BALL INSURANCE", 660, 220, 90, "2a1030", wide=640).say("does not cover golf", 660, 360, 70, "a01050", "p", 600).save()
a = Ad("buy", W, H, "ff2a5a", "ff2a5a"); a.say("BUY IT", W // 2, 220, 220, "ffffff").say("YOU'LL FIND OUT WHAT IT IS", W // 2, 430, 60, "ffe14a").save()
a = Ad("watch", W, H, "080c10", "10281c"); a.hoop(W // 2, 190, 120, "3aff8a", 10, 74).disc(W // 2, 190, 40, "3aff8a"); a.say("THIS ADVERT", W // 2, 370, 90, "3aff8a").say("IS ENJOYING YOU TOO", W // 2, 480, 60, "ffffff").save()
a = Ad("bank", W, H, "b01030", "3a0420").rays(240, 300, 18, "c41c3c").disc(240, 320, 150, "fff4ea", 140).poly([(120, 260), (130, 120), (215, 200)], "fff4ea").poly([(360, 260), (350, 120), (265, 200)], "fff4ea"); [a.d.arc((240 + k * 70 - 34, 280, 240 + k * 70 + 34, 340), 180, 360, fill=rgb("1a0c20"), width=12) for k in (-1, 1)]; a.disc(240, 350, 14, "ff7ab0"); a.say("LUCKY BANK", 690, 210, 120, "ffd24a", wide=560).say("we wave at your money", 690, 340, 60, "ffffff", "p", 560).say("goodbye", 690, 450, 60, "ff9ab0", "p").save()
a = Ad("caddy", W, H, "0a2a6a", "1a0a4a").rect(700, 130, 900, 330, "c8d4e8", 40).rect(730, 180, 870, 250, "0a1020", 20).disc(765, 215, 14, "ff3a4a").disc(835, 215, 14, "ff3a4a").rect(740, 340, 860, 500, "8a9ac0", 20).line([(800, 130), (800, 80)], "c8d4e8", 10).disc(800, 72, 18, "ff3a4a"); a.say("ROBO CADDY", 340, 220, 110, "8adcff", wide=600).say("judges you in silence", 340, 370, 66, "ffffff", "p", 580).save()
# Tall ones
w, h = 512, 1024
a = Ad("dentist", w, h, "08d0d8", "0a3a8a").poly([(130, 240), (190, 190), (256, 220), (322, 190), (382, 240), (372, 380), (330, 540), (290, 420), (256, 390), (222, 420), (182, 540), (140, 380)], "ffffff").disc(205, 310, 16, "101020").disc(307, 310, 16, "101020").line([(215, 355), (256, 372), (297, 355)], "101020", 9); a.say("24HR", 256, 100, 130, "ffffff").say("DENTIST", 256, 660, 100, "ffe14a").say("some teeth", 256, 780, 74, "ffffff", "p").say("歯", 256, 910, 150, "ff4fa0", "j", stroke=5).save()
a = Ad("oxygen", w, h, "20e88a", "044a4a"); [a.hoop(x, y, r, "e8fff4", 9) for x, y, r in ((160, 260, 80), (330, 180, 110), (300, 400, 60), (150, 440, 44))]; a.say("AIR", 256, 590, 200, "ffffff").say("FIRST BREATH FREE", 256, 740, 46, "043a3a").say("空気", 256, 890, 130, "ffffff", "j", stroke=4).save()
a = Ad("mum", w, h, "ff9a1a", "c01050"); a.say("MUM'S", 256, 130, 130, "ffffff").say("NOODLES", 256, 260, 100, "ffffff").disc(256, 510, 170, "ffe9c8", 60).poly([(90, 510), (422, 510), (350, 690), (162, 690)], "2a1a6a"); [a.hoop(180 + k * 38, 500, 30, "ffb030", 9, 20) for k in range(5)]; a.line([(300, 480), (460, 330)], "7a2a10", 14).line([(330, 490), (480, 360)], "7a2a10", 14).say("call her", 256, 800, 100, "fff0a0", "p").say("麺", 256, 930, 120, "ffffff", "j", stroke=5).save()
a = Ad("triangle", w, h, "7a2aff", "1a0a5a").poly([(256, 170), (450, 500), (62, 500)], "ffd24a").poly([(256, 260), (376, 460), (136, 460)], "7a2aff").disc(256, 390, 40, "ffd24a"); a.say("NOT A", 256, 610, 90, "ffffff").say("PYRAMID", 256, 710, 100, "ffffff").say("a new triangle", 256, 840, 62, "ffb0f0", "p").say("join 9 friends", 256, 930, 40, "c0a0ff", "x").save()
a = Ad("cheer", w, h, "ff4fc0", "3a1ab8").disc(256, 320, 150, "ffe14a").disc(200, 280, 20, "2a1030").disc(312, 280, 20, "2a1030").line([(190, 390), (322, 390)], "2a1030", 14); a.say("CHEER UP", 256, 590, 100, "ffffff").say("it's the law", 256, 720, 80, "ffe9ff", "p").say("笑", 256, 880, 150, "ffe14a", "j", stroke=5).save()
