"""The last touch on every picture of the game: fuller colours and a contour of ink.

People, animals, houses and trees come from different art packs, painted in one style. Every import
tool sends its pictures through this file at the end:

  paint    the painting stays as it is, a little sharper and fuller, because it is made smaller
  contour  a thin dark line around the whole thing sets it off from the ground

`density` is always how many pixels of the picture make one pixel of the map, so a line has the
same width on a cow and on a hut.
"""

from __future__ import annotations

import math

import numpy as np
from PIL import Image

INK = np.array([0.17, 0.11, 0.10], np.float32)
MARGIN = 2.5        # room for the contour, pixels of the map
CONTOUR = 1.1       # its width


def light(c):
    return c @ np.array([0.30, 0.55, 0.15], np.float32)


def smooth(a, low, high):
    t = np.clip((a - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


def saturate(c, by):
    grey = light(c)[..., None]
    return np.clip(grey + (c - grey) * by, 0, 1)


def _gauss(a, radius):
    n = max(1, int(math.ceil(radius * 3)))
    k = np.exp(-0.5 * (np.arange(-n, n + 1) / radius) ** 2)
    k = (k / k.sum()).astype(np.float32)
    p = np.pad(a.astype(np.float32), n, "edge")
    h = sum(k[i] * p[:, i:p.shape[1] - 2 * n + i] for i in range(2 * n + 1))
    return sum(k[i] * h[i:h.shape[0] - 2 * n + i] for i in range(2 * n + 1))


def _moved(a, dx, dy):
    """Shifted without wrapping around."""
    h, w = a.shape[:2]
    ys, xs = np.clip(np.arange(h) - dy, 0, h - 1), np.clip(np.arange(w) - dx, 0, w - 1)
    return a[ys][:, xs]


def fat(alpha, density, width=CONTOUR):
    """The silhouette, wider by the contour."""
    r = width * density
    n = int(math.ceil(r))
    out = alpha.copy()
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            d = math.hypot(dx, dy)
            if 0 < d <= r + 0.5:
                out = np.maximum(out, _moved(alpha, dx, dy) * min(1.0, r + 0.5 - d))
    return out


def with_contour(a, density):
    wide = fat(a[..., 3], density)
    m = a[..., 3:]
    c = a[..., :3] * m + INK * (1 - m)
    return np.dstack([c, np.maximum(wide, a[..., 3])])


def pad(a, by):
    return np.pad(a, ((by, by), (by, by), (0, 0)))


def paint(a, density):
    """The colours of a painting as they are, only a little sharper, for it is made smaller, and a
    little fuller. `a` has an alpha: nothing from outside the picture may shine into its edge."""
    c, alpha = a[..., :3], a[..., 3]
    near = np.maximum(_gauss(alpha, 0.7 * density), 1e-3)
    soft = np.dstack([_gauss(c[..., k] * alpha, 0.7 * density) / near for k in range(3)])
    return np.clip(saturate(np.clip(c + (c - soft) * 0.55, 0, 1), 1.10) * 1.04, 0, 1)


def draw(image, density, contour=True):
    """The whole treatment. With a contour the picture gets larger by `margin(density)` on every side."""
    by = margin(density) if contour else 0
    a = pad(np.asarray(image.convert("RGBA"), np.float32) / 255, by)
    b = a.copy()
    b[..., :3] = paint(a, density)
    if contour:
        b = with_contour(b, density)
    return Image.fromarray(np.clip(b * 255 + 0.5, 0, 255).astype("uint8"))


def part(image, density):
    """One part of a figure that the game puts together from many. The contour must go around the
    whole figure and not around every sleeve, so it is not drawn here: the alpha tells the game
    where it belongs. From 1 to 0.5 it is the edge of the picture itself, from 0.5 to 0 it falls
    evenly over the width of the contour (person_figure.gdshader reads it). Inside, a thin shade
    along the edge keeps an arm apart from the body behind it. Larger by `margin(density)`."""
    by = margin(density)
    a = pad(np.asarray(image.convert("RGBA"), np.float32) / 255, by)
    b = a.copy()
    b[..., :3] = paint(a, density)
    core = b[..., 3]
    inside = 1 - fat(1 - core, density, 0.45)  # smaller by a thin line
    b[..., :3] *= 1 - 0.5 * np.clip(core - inside, 0, 1)[..., None]
    reach = CONTOUR * density
    rim = np.zeros_like(core)
    n = int(math.ceil(reach)) + 1
    for dy in range(-n, n + 1):
        for dx in range(-n, n + 1):
            near = 1 - max(0.0, math.hypot(dx, dy) - 0.5) / (reach + 1)
            if near > 0:
                rim = np.maximum(rim, (_moved(core, dx, dy) > 0.5) * near)
    b[..., 3] = 0.5 * rim + 0.5 * core * (core > 0.02)
    return Image.fromarray(np.clip(b * 255 + 0.5, 0, 255).astype("uint8"))


def margin(density):
    return int(math.ceil(MARGIN * density))
