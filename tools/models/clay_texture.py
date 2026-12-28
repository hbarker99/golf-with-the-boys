"""Makes courses/textures/clay.png: thumbprints and soft dents that repeat without a seam.
Red and green are the slope, blue is how deep it is, and alpha is a large soft pattern
for mixing colours. Run: python3 tools/models/clay_texture.py"""
import numpy as np
from PIL import Image
N = 1024
dice = np.random.default_rng(7)
fx, fy = np.meshgrid(np.fft.fftfreq(N) * N, np.fft.fftfreq(N) * N)
far = np.hypot(fx, fy)


def soft(low, high):
    """Seamless noise with only the sizes between two frequencies."""
    keep = np.exp(-((far - (low + high) / 2) / ((high - low) / 2)) ** 2)
    made = np.fft.ifft2(np.fft.fft2(dice.normal(size=(N, N))) * keep).real
    return made / made.std()


height = 5.0 * soft(1, 6) + 1.6 * soft(8, 20) + 0.25 * soft(40, 110)
y, x = np.mgrid[0:N, 0:N].astype(float)
bend = soft(2, 7)
for _ in range(24):
    cx, cy, turn, size = dice.uniform(0, N), dice.uniform(0, N), dice.uniform(0, np.pi), dice.uniform(55, 95)
    dx, dy = (x - cx + N / 2) % N - N / 2, (y - cy + N / 2) % N - N / 2
    u, v = dx * np.cos(turn) + dy * np.sin(turn), -dx * np.sin(turn) + dy * np.cos(turn)
    r = np.hypot(u / 0.72, v)
    inside = np.clip((size - r) / (size * 0.35), 0, 1)
    ridges = np.sin(np.hypot(u / 0.8, v + size * 0.3) / size * 34 + bend * 1.1)
    height += inside * (ridges * 1.15 - 5.0)
slope_x = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / 2
slope_y = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / 2
one = lambda a, s: np.clip(127.5 + a * s, 0, 255)
deep = height - np.fft.ifft2(np.fft.fft2(height) * np.exp(-(far / 14) ** 2)).real
large = soft(1, 5) + 0.45 * soft(6, 18) + 0.2 * soft(20, 60)
made = np.dstack([one(slope_x, 150), one(slope_y, 150), one(deep, 26), one(large, 48)]).astype(np.uint8)
Image.fromarray(made, "RGBA").save("courses/textures/clay.png")
