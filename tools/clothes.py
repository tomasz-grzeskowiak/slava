"""What the people wear: the clothes of every trade, put together from the parts of the SLAVA
motion library and dyed, so that a trade can be told from the height of the map.

One colour and one shape for each trade:

    woodcutters     tan leather over white linen, broad, bare forearms
    archers         green, slim, a cape and a quiver
    warriors        red with a white eagle, light trousers
    spearmen        blue and steel, tall
    shepherds       white wool from head to foot, small
    herbalists      violet and white, a long dress, herbs and a sickle
    priests         white and gold, a long robe and a staff with antlers
    musicians       teal, and an instrument in their arms

A promotion keeps the colour of the trade and adds armour, a hat and some muscle. The bandits need
no colours here: the game draws the clothes of every enemy black and crimson (person_figure.gdshader).
Used by import_motion.py.
"""

from __future__ import annotations

import math
from dataclasses import dataclass, field
from pathlib import Path

import numpy as np
from PIL import Image

import gesle
from heads import HAT_LINE, SIZE, light

# Colours of cloth: the colour itself and how much lighter it gets than the cloth it replaces.
TONES = {
    "tan": ((176, 112, 58), 1.12), "leather": ((120, 74, 42), 1.0), "mustard": ((190, 140, 52), 1.25),
    "linen": ((224, 206, 172), 2.3), "wool": ((236, 224, 198), 1.9), "fleece": ((226, 212, 182), 2.5), 
    "green": ((70, 104, 48), .95), "moss": ((58, 82, 44), 1.05), "leaf": ((84, 124, 52), 1.05),
    "red": ((180, 42, 34), 1.0), "crimson": ((176, 40, 32), .8),
    "violet": ((128, 84, 158), 1.35), "lavender": ((176, 142, 196), 1.9), "plum": ((86, 50, 96), 1.1),
    "gold_cloth": ((222, 162, 44), 1.25), "saffron": ((226, 158, 36), .95), "storm": ((92, 110, 128), 1.3),
    "teal": ((28, 134, 128), 1.3), "sea": ((34, 122, 120), 1.0), "lake": ((30, 118, 116), .82), "honey": ((232, 172, 58), 2.7), "umber": ((104, 72, 48), .9),
    "blue": ((56, 86, 140), .86), "navy": ((44, 62, 104), .95), "sky": ((78, 112, 166), .9),
    # The same for white linen, which is much lighter, and gold thread for the red embroidery on it.
    "forest": ((66, 100, 46), .46), "scarlet": ((176, 42, 34), .44), "cobalt": ((54, 84, 140), .47), "gold": ((222, 184, 112), 1.7),
    "ink_plum": ((92, 54, 104), .42), "lagoon": ((26, 128, 122), .5), "sun": ((230, 170, 52), 1.25), "wheat": ((240, 184, 72), .86), "mist": ((176, 192, 202), .85), "cream": ((236, 222, 192), 2.2),
}


def cloth(rgba: np.ndarray, kind: str) -> np.ndarray:
    """How much each pixel belongs to a kind of cloth, 0..1."""
    r, g, b = (rgba[..., i].astype(float) + 1 for i in range(3))
    ramp = lambda value, low, high: np.clip((value - low) / (high - low), 0, 1)
    if kind == "all":
        return np.ones(r.shape)
    if kind == "green":
        return ramp(g / r, .86, .96) * ramp(g / b, 1.05, 1.25)
    if kind == "olive":  # the darker, browner green of the vests and the dresses
        return ramp(g / r, .64, .74) * ramp(g / b, 1.6, 1.9) * (1 - ramp(r, 170, 215))
    if kind == "red":
        return ramp(r / g, 2.0, 2.5) * ramp(r / b, 1.8, 2.2)
    if kind == "rust":  # red and red-brown
        return ramp(r / g, 1.6, 1.85) * ramp(r / b, 1.8, 2.1)
    if kind == "brown":
        return ramp(r / g, 1.12, 1.22) * (1 - ramp(r / g, 2.0, 2.4)) * ramp(g / b, 1.1, 1.25) * (1 - ramp(r, 205, 235))
    if kind == "navy":
        return ramp(b / r, .7, .85) * (1 - ramp(r, 120, 170))
    if kind == "cream":
        return ramp(g / r, .56, .72)
    raise KeyError(kind)


def dye(rgba: np.ndarray, *dyes: tuple[str, str]) -> np.ndarray:
    """The same clothes with some kinds of cloth in another tone; folds and highlights stay."""
    out = rgba.astype(float)
    level = light(out[..., :3])[..., None]
    painted = out[..., :3].copy()
    for kind, tone in dyes:
        colour, gain = TONES[tone]
        share = np.array(colour, float) / light(np.array([colour], float))[0]
        shine = np.clip((level * gain - 150) / 105, 0, 1) * .6
        dyed = np.clip(level * gain * (share + (1 - share) * shine), 0, 255)
        out[..., :3] += (dyed - painted) * cloth(rgba, kind)[..., None]
    return np.clip(out, 0, 255).round().astype(np.uint8)


@dataclass
class Outfit:
    """A layer is the name of a part, or a tuple: the part and its dyes (kind of cloth, tone)."""
    gear: str
    chest: object
    back: object
    sleeve: object
    tails: object
    arm: str = "bracer"          # "arm" is a bare forearm
    trousers: str | None = None  # tone
    acc: str | None = None
    bag: str = "pouch"
    trim: str | None = None
    shield: str | None = None
    hat: str | None = None
    # Shape of the body against the library's figure: width of chest, hips, arms and legs, height
    # of the whole person, length of the skirt.
    build: tuple = (1.0, 1.0, 1.0, 1.0, 1.0, 1.0)

    def layers(self) -> dict:
        legs = [("all", self.trousers)] if self.trousers else []
        return {"@chest": self.chest, "@back": self.back, "@upper": self.sleeve, "@lower": self.arm, "@tails": self.tails,
                "@acc": self.acc, "@bag": self.bag, "@trim": self.trim, "@shield": self.shield,
                "trousers": ("trousers", *legs), "farleg": ("farleg", *legs)}


GREEN_SLEEVE = ("upper4", ("cream", "forest"), ("red", "gold"))
RED_SLEEVE = ("upper4", ("cream", "scarlet"), ("red", "gold"))
BLUE_SLEEVE = ("upper4", ("cream", "cobalt"), ("red", "gold"))
RED_BACK, BLUE_BACK = ("back7_-1", ("rust", "crimson")), ("back5_8", ("navy", "blue"))
OUTFITS = {
    "drwal_m": Outfit("axe", ("chest4_-1", ("brown", "tan")), ("back4_-1", ("brown", "tan")), "upper0", ("tails4", ("brown", "tan")), "arm",
                      trousers="leather", build=(1.22, 1.12, 1.32, 1.14, 1.0, 1.0)),
    "drwal_k": Outfit("axe", ("chest3_-1", ("navy", "tan")), ("back4_-1", ("brown", "tan")), "upper0", ("tails4", ("brown", "tan")), "arm",
                      trousers="leather", build=(1.08, 1.16, 1.12, 1.06, .97, 1.75)),
    "ciesla_m": Outfit("hammer", ("chest0_-1_true", ("green", "mustard")), ("back4_-1", ("brown", "mustard")), "upper0", ("tails4", ("brown", "mustard")), "arm",
                       trousers="leather", bag="satchel", trim="drop", hat="kerchief", build=(1.16, 1.2, 1.24, 1.12, .98, 1.0)),
    "ciesla_k": Outfit("hammer", ("chest0_-1_true", ("green", "mustard")), ("back4_-1", ("brown", "mustard")), "upper0", ("tails0", ("rust", "mustard")), "arm",
                       trousers="leather", bag="satchel", trim="drop", hat="kerchief", build=(1.06, 1.18, 1.1, 1.05, .96, 1.75)),
    "topornik_m": Outfit("axes", ("chest11_7", ("brown", "tan")), ("back4_-1", ("brown", "tan")), "upper0", ("tails4", ("brown", "tan")),
                         trousers="leather", build=(1.3, 1.2, 1.42, 1.22, 1.06, 1.0)),
    "topornik_k": Outfit("axes", ("chest11_7", ("brown", "tan")), ("back4_-1", ("brown", "tan")), "upper0", ("tails4", ("brown", "tan")),
                         trousers="leather", build=(1.16, 1.18, 1.22, 1.12, 1.02, 1.5)),

    "lucznik_m": Outfit("bow", ("chest9_-1", ("brown", "moss"), ("green", "green")), ("back1_-1", ("brown", "green"), ("green", "green")), GREEN_SLEEVE, ("tails1", ("brown", "moss")),
                        trousers="moss", acc="quiver", build=(.92, .86, .88, .86, 1.04, 1.0)),
    "lucznik_k": Outfit("bow", ("chest9_-1", ("brown", "moss"), ("green", "green")), ("back1_-1", ("brown", "green"), ("green", "green")), GREEN_SLEEVE, ("tails6", ("brown", "moss"), ("green", "leaf")),
                        trousers="moss", acc="quiver", build=(.86, .9, .8, .82, 1.0, 1.5)),
    "strzelec_m": Outfit("bow", ("chest9_1", ("green", "leaf"), ("brown", "moss")), ("back9_1", ("green", "leaf")), GREEN_SLEEVE, ("tails1", ("brown", "moss")),
                         trousers="moss", acc="quiver", hat="green_cap", build=(1.02, .9, .94, .9, 1.05, 1.0)),
    "strzelec_k": Outfit("bow", ("chest9_1", ("green", "leaf"), ("brown", "moss")), ("back9_1", ("green", "leaf")), GREEN_SLEEVE, ("tails6", ("brown", "moss"), ("green", "leaf")),
                         trousers="moss", acc="quiver", hat="green_cap", build=(.94, .92, .86, .86, 1.01, 1.5)),
    "lowca_m": Outfit("bow", ("chest11_7", ("brown", "moss")), ("back1_-1", ("brown", "green")), GREEN_SLEEVE, ("tails9", ("brown", "moss")),
                      trousers="moss", acc="quiver", bag="satchel", hat="hood", build=(1.06, 1.0, 1.02, .96, 1.03, 1.0)),
    "lowca_k": Outfit("bow", ("chest11_7", ("brown", "moss")), ("back1_-1", ("brown", "green")), GREEN_SLEEVE, ("tails9", ("brown", "moss")),
                      trousers="moss", acc="quiver", bag="satchel", hat="hood", build=(.96, .98, .92, .9, 1.0, 1.5)),

    "woj_m": Outfit("blade", ("eagle", ("red", "red")), RED_BACK, RED_SLEEVE, ("tails8", ("red", "red")),
                    trousers="linen", build=(1.12, 1.0, 1.15, 1.04, 1.03, 1.0)),
    "woj_k": Outfit("blade", ("eagle", ("red", "red")), RED_BACK, RED_SLEEVE, ("tails8", ("red", "red")),
                    trousers="linen", build=(1.0, 1.04, 1.0, .98, 1.0, 1.6)),
    "miecznik_m": Outfit("greatsword", "chest8_3", "back8_3", RED_SLEEVE, ("tails8", ("red", "red")),
                         trousers="linen", hat="mail_helmet", build=(1.22, 1.08, 1.2, 1.1, 1.06, 1.1)),
    "miecznik_k": Outfit("greatsword", "chest8_3", "back8_3", RED_SLEEVE, ("tails8", ("red", "red")),
                         trousers="linen", hat="mail_helmet", build=(1.08, 1.08, 1.06, 1.02, 1.03, 1.6)),
    "tarczownik_m": Outfit("guard", "chest8_9", "back8_9", RED_SLEEVE, ("tails8", ("red", "red")),
                           trousers="linen", shield="shield7", hat="winged_helmet", build=(1.28, 1.16, 1.22, 1.16, 1.0, 1.0)),
    "tarczownik_k": Outfit("guard", "chest8_9", "back8_9", RED_SLEEVE, ("tails8", ("red", "red")),
                           trousers="linen", shield="shield7", hat="winged_helmet", build=(1.14, 1.14, 1.08, 1.08, .98, 1.55)),

    "wlocznik_m": Outfit("spear", ("chest5_8", ("navy", "blue"), ("rust", "navy")), BLUE_BACK, BLUE_SLEEVE, ("tails11", ("navy", "blue")),
                         trousers="navy", build=(1.06, .96, 1.06, 1.0, 1.07, 1.0)),
    "wlocznik_k": Outfit("spear", ("chest5_8", ("navy", "blue"), ("rust", "navy")), BLUE_BACK, BLUE_SLEEVE, ("tails3", ("navy", "blue")),
                         trousers="navy", build=(.96, .98, .92, .94, 1.03, 1.6)),
    "oszczepnik_m": Outfit("javelin", ("chest11_-1", ("navy", "sky")), ("back5_8", ("navy", "sky")), BLUE_SLEEVE, ("tails11", ("navy", "sky")),
                           trousers="navy", acc="quiver", build=(1.08, .94, 1.1, .98, 1.06, 1.0)),
    "oszczepnik_k": Outfit("javelin", ("chest11_-1", ("navy", "sky")), ("back5_8", ("navy", "sky")), BLUE_SLEEVE, ("tails3", ("navy", "sky")),
                           trousers="navy", acc="quiver", build=(.98, .98, .96, .94, 1.02, 1.6)),
    "straznik_m": Outfit("lance", ("chest11_4", ("rust", "blue")), ("back11_4", ("rust", "blue")), BLUE_SLEEVE, ("tails11", ("navy", "blue")),
                         trousers="navy", shield="shield2", hat="helmet", build=(1.24, 1.12, 1.16, 1.12, 1.06, 1.0)),
    "straznik_k": Outfit("lance", ("chest11_4", ("rust", "blue")), ("back11_4", ("rust", "blue")), BLUE_SLEEVE, ("tails11", ("navy", "blue")),
                         trousers="navy", shield="shield2", hat="helmet", build=(1.1, 1.1, 1.02, 1.04, 1.02, 1.55)),

    "pasterz_m": Outfit("crook", ("chest5_-1", ("rust", "fleece")), ("back3_-1", ("all", "wool")), "upper0", ("tails5", ("rust", "fleece")), "arm",
                        trousers="linen", trim="drop", build=(1.02, 1.0, .9, .9, .94, 1.0)),
    "pasterz_k": Outfit("crook", ("chest5_-1", ("rust", "fleece")), ("back3_-1", ("all", "wool")), "upper0", ("tails5", ("rust", "fleece")), "arm",
                        trousers="linen", trim="drop", build=(.94, 1.04, .82, .86, .91, 1.8)),

    "baca_m": Outfit("crook", ("chest5_-1", ("rust", "fleece")), ("back3_-1", ("all", "wool")), "upper0", ("tails4", ("brown", "leather")), "arm",
                     trousers="linen", trim="drop", hat="wool_cap", build=(1.28, 1.16, 1.12, 1.04, 1.03, 1.0)),
    "baca_k": Outfit("crook", ("chest5_-1", ("rust", "fleece")), ("back3_-1", ("all", "wool")), "upper0", ("tails4", ("brown", "leather")), "arm",
                     trousers="linen", trim="drop", hat="wool_cap", build=(1.14, 1.16, 1.0, 1.0, 1.0, 1.6)),
    "bartnik_m": Outfit("bucket", ("chest0_-1_true", ("olive", "honey")), ("back3_-1", ("all", "honey")), "upper0", ("tails5", ("rust", "fleece")), "arm",
                        trousers="linen", hat="straw_hat", build=(1.04, 1.04, .94, .92, .97, 1.35)),
    "bartnik_k": Outfit("bucket", ("chest0_-1_true", ("olive", "honey")), ("back3_-1", ("all", "honey")), "upper0", ("tails5", ("rust", "fleece")), "arm",
                        trousers="linen", hat="straw_hat", build=(.96, 1.06, .86, .88, .94, 1.8)),

    "zielarka_k": Outfit("herbs", ("chest6_-1", ("olive", "violet")), ("back6_-1", ("green", "violet")), "upper6", ("tails6", ("olive", "violet")), "arm",
                         trousers="linen", bag="satchel", build=(.92, 1.06, .84, .88, .95, 1.85)),
    "uzdrowicielka_k": Outfit("herbs", ("chest6_-1", ("olive", "lavender")), ("back6_-1", ("green", "lavender")), "upper6", ("tails6", ("olive", "lavender")), "arm",
                              trousers="linen", bag="satchel", hat="wreath", build=(.98, 1.18, .92, .9, 1.0, 1.95)),
    "wiedzma_k": Outfit("crook", ("chest11_-1", ("navy", "plum"), ("brown", "plum")), ("back5_8", ("navy", "plum"), ("rust", "plum")), ("upper4", ("cream", "ink_plum")), ("tails2", ("rust", "plum")),
                        trousers="plum", trim="herb", hat="plum_hood", build=(1.06, 1.24, 1.0, .92, 1.03, 1.9)),

    "zerca_m": Outfit("staff", ("chest7_-1", ("cream", "wheat"), ("red", "saffron")), ("back7_-1", ("rust", "gold_cloth")), ("upper6", ("red", "sun")), ("tails7", ("cream", "wheat"), ("red", "saffron")), "arm",
                      trousers="linen", build=(1.02, 1.14, .98, .94, 1.04, 1.9)),
    "zerca_k": Outfit("staff", ("chest7_-1", ("cream", "wheat"), ("red", "saffron")), ("back7_-1", ("rust", "gold_cloth")), ("upper6", ("red", "sun")), ("tails7", ("cream", "wheat"), ("red", "saffron")), "arm",
                      trousers="linen", build=(.94, 1.14, .88, .9, 1.0, 1.95)),
    "wolchw_m": Outfit("staff", ("chest5_-1", ("rust", "saffron")), ("back4_-1", ("brown", "umber")), ("upper4", ("cream", "sun"), ("red", "cream")), ("tails7", ("cream", "wheat"), ("red", "saffron")),
                       trousers="umber", trim="gem", hat="circlet", build=(1.26, 1.24, 1.14, 1.02, 1.07, 1.9)),
    "wolchw_k": Outfit("staff", ("chest5_-1", ("rust", "saffron")), ("back4_-1", ("brown", "umber")), ("upper4", ("cream", "sun"), ("red", "cream")), ("tails7", ("cream", "wheat"), ("red", "saffron")),
                       trousers="umber", trim="gem", hat="circlet", build=(1.12, 1.22, 1.0, .98, 1.03, 1.95)),
    "planetnik_m": Outfit("staff", ("chest9_-1", ("olive", "storm"), ("brown", "gold_cloth")), ("back1_-1", ("brown", "storm"), ("green", "storm")), ("upper4", ("cream", "sun"), ("red", "cream")), ("tails7", ("cream", "mist"), ("red", "storm")),
                          trousers="linen", hat="storm_hood", build=(1.08, 1.16, 1.0, .94, 1.1, 1.9)),
    "planetnik_k": Outfit("staff", ("chest9_-1", ("olive", "storm"), ("brown", "gold_cloth")), ("back1_-1", ("brown", "storm"), ("green", "storm")), ("upper4", ("cream", "sun"), ("red", "cream")), ("tails7", ("cream", "mist"), ("red", "storm")),
                          trousers="linen", hat="storm_hood", build=(.98, 1.16, .9, .9, 1.06, 1.95)),

    "geslarz_m": Outfit("gesle", ("chest0_-1_true", ("olive", "teal")), ("back1_-1", ("brown", "lake"), ("green", "lake")), "upper0", "tails0",
                        trousers="sea", build=(1.04, 1.0, 1.0, .96, 1.02, 1.0)),
    "geslarz_k": Outfit("gesle", ("chest0_-1_true", ("olive", "teal")), ("back1_-1", ("brown", "lake"), ("green", "lake")), "upper0", ("tails6", ("olive", "teal")),
                        trousers="sea", build=(.94, 1.04, .88, .9, .98, 1.8)),
    "bajarz_m": Outfit("gesle", ("chest9_-1", ("brown", "lake"), ("olive", "lake")), ("back1_-1", ("brown", "lake"), ("green", "lake")), ("upper4", ("cream", "lagoon"), ("red", "gold")), ("tails1", ("brown", "lake"), ("olive", "lake")),
                       trousers="linen", hat="headband", build=(1.16, 1.2, 1.06, .98, 1.05, 1.85)),
    "bajarz_k": Outfit("gesle", ("chest9_-1", ("brown", "lake"), ("olive", "lake")), ("back1_-1", ("brown", "lake"), ("green", "lake")), ("upper4", ("cream", "lagoon"), ("red", "gold")), ("tails1", ("brown", "lake"), ("olive", "lake")),
                       trousers="linen", hat="headband", build=(1.04, 1.2, .94, .94, 1.01, 1.95)),
    "skomoroch_m": Outfit("gesle", ("chest2_-1", ("rust", "teal")), ("back2_-1", ("rust", "teal")), ("upper4", ("cream", "sun"), ("red", "scarlet")), ("tails2", ("rust", "gold_cloth")),
                          trousers="red", hat="red_cap", build=(1.08, 1.12, 1.08, 1.04, 1.03, .85)),
    "skomoroch_k": Outfit("gesle", ("chest2_-1", ("rust", "teal")), ("back2_-1", ("rust", "teal")), ("upper4", ("cream", "sun"), ("red", "scarlet")), ("tails2", ("rust", "gold_cloth")),
                          trousers="red", hat="red_cap", build=(.98, 1.12, .94, .98, .99, 1.25)),

    "zboj_m": Outfit("axe", "chest5_5", "back5_5", "upper9", "tails9", hat="fur_cap", build=(1.16, 1.08, 1.2, 1.08, 1.0, 1.0)),
    "zboj_k": Outfit("axe", "chest5_5", "back5_5", "upper9", "tails9", hat="fur_cap", build=(1.04, 1.06, 1.06, 1.0, .97, 1.4)),
    "rozbojnik_m": Outfit("bow", "chest9_5", "back9_5", "upper9", "tails9", acc="quiver", hat="hood", build=(1.0, .96, .98, .94, 1.0, 1.0)),
    "rozbojnik_k": Outfit("bow", "chest9_5", "back9_5", "upper9", "tails9", acc="quiver", hat="hood", build=(.92, .96, .88, .88, .97, 1.4)),
}

# Hats: number in the pack (None = drawn here), dyes, and whether it covers the hair on top of the head.
HATS = {
    "fur_cap": (0, [], True), "green_cap": (1, [("red", "green")], True), "helmet": (2, [], True),
    "winged_helmet": (4, [], True), "circlet": (5, [], False), "wreath": (6, [], False), "hood": (7, [], True),
    "kerchief": (8, [], True), "headband": (9, [], False), "mail_helmet": (10, [], True),
    "wool_cap": (0, [("all", "fleece")], True), "red_cap": (1, [], True), "straw_hat": (None, [], True),
    "plum_hood": (7, [("green", "plum"), ("rust", "gold")], True), "storm_hood": (7, [("green", "storm"), ("rust", "gold")], True),
}


@dataclass
class Wardrobe:
    parts: Image.Image     # parts.png of the motion library
    rects: dict            # name -> x, y, w, h
    pack: Path             # the pack of faces, which also has whole coats and hats
    _done: dict = field(default_factory=dict)

    def picture(self, recipe: object) -> tuple[tuple, Image.Image]:
        """A key and the picture of a part, dyed."""
        name, *dyes = recipe if isinstance(recipe, tuple) else (recipe,)
        key = (name, *dyes)
        if key not in self._done:
            image = {"eagle": self._eagle, "gesle": gesle.picture}.get(name, lambda: self._part(name))()
            if dyes:
                image = Image.fromarray(dye(np.asarray(image), *dyes), "RGBA")
            self._done[key] = image
        return key, self._done[key]

    def _part(self, name: str) -> Image.Image:
        x, y, w, h = self.rects.get(name) or self.rects[name + "_false"]
        return self.parts.crop((x, y, x + w, y + h))

    def _eagle(self) -> Image.Image:
        """The tunic with the white eagle, which the library itself does not use: cut from the
        whole coat in the same way as the plain green tunic was."""
        coats = Image.open(self.pack / "Warstwy" / "Stroje.png").convert("RGBA")
        width, height = SIZE
        coat = coats.crop((0, 2 * height, width, 3 * height))
        plain = self._part("chest1_-1")
        cut = coat.transform((plain.width * 4, plain.height * 4), Image.AFFINE,
                             (1 / .424 / 4, 0, -4.5 / .424, 0, 1 / .496 / 4, 99.2 / .496), Image.BICUBIC).reduce(4)
        out = np.asarray(cut).copy()
        out[..., 3] = np.minimum(out[..., 3], np.asarray(plain)[..., 3])
        return Image.fromarray(out, "RGBA")

    def hats(self, full: bool = False) -> dict[str, dict]:
        """Every hat on the canvas of the heads, from the front and from behind; half as large as in the
        pack, unless the `full` size is wanted."""
        sheet = Image.open(self.pack / "Warstwy" / "Nakrycia.png").convert("RGBA")
        out = {}
        for name, (number, dyes, covers) in HATS.items():
            if number is None:
                front = straw_hat()
            else:
                x, y = number % 4 * SIZE[0], number // 4 * 400
                front = Image.new("RGBA", SIZE)
                front.paste(sheet.crop((x, y, x + SIZE[0], y + 400)), (0, 0))
            rear = closed(front) if name.endswith("hood") else front
            if dyes:
                front, rear = (Image.fromarray(dye(np.asarray(side), *dyes), "RGBA") for side in (front, rear))
            if not full:
                front, rear = (side.resize((SIZE[0] // 2, SIZE[1] // 2), Image.LANCZOS) for side in (front, rear))
            out[name] = {"covers": covers, "front": front, "rear": rear}
        return out


def straw_hat() -> Image.Image:
    """A beekeeper's hat of plaited straw with a wide brim and a red ribbon."""
    grow = 4
    ys, xs = (np.mgrid[0:300 * grow, 0:SIZE[0] * grow] + .5) / grow
    tilt = math.radians(-8)  # like the other hats: the head looks a little up
    x, y = xs - 168, ys - 122
    along, up = x * math.cos(tilt) + y * math.sin(tilt), -x * math.sin(tilt) + y * math.cos(tilt)
    brim = (along / 122) ** 2 + (up / 27) ** 2 <= 1
    crown = ((np.abs(along) / 62) ** 2.6 + (np.abs(up) / 92) ** 2.6 <= 1) & (up < 0) | ((along / 62) ** 2 + (up / 14) ** 2 <= 1)
    ribbon = crown & (up > -22 + 14 * (along / 62) ** 2 - 4) & (up < 14 * np.sqrt(np.maximum(0, 1 - (along / 62) ** 2)))
    rings = np.sin(np.hypot(along / 122, up / 27) * 34)
    plaits = np.sin(np.arctan2(up / 27, along / 122) * 60 + rings * 2)
    level = np.where(crown, 1.02 - .0036 * along + .05 * np.sin(up * .75) + .05 * np.sin(along * .55 + up * .4), .92 + .06 * rings + .04 * plaits - .0016 * along)
    level = np.where(brim & ~crown & (up < -2), level * .84, level)
    colour = np.where(ribbon[..., None], np.array([176., 48, 36]), np.array([226., 182, 98])) * level[..., None]
    rgba = np.dstack([np.clip(colour, 0, 255), (brim | crown) * 255.]).astype(np.uint8)
    out = Image.new("RGBA", SIZE)
    out.paste(Image.fromarray(rgba, "RGBA").reduce(grow), (0, 0))
    return out


def closed(hood: Image.Image) -> Image.Image:
    """The hood from behind: the cloth of its side goes on over the opening for the face."""
    rgba = np.asarray(hood).copy()
    solid = rgba[..., 3] > 128
    green = cloth(rgba, "green") > .5
    for y in np.nonzero(solid.any(1))[0]:
        row = np.nonzero(solid[y])[0]
        left, right = row[0], row[-1] + 1
        plain = green[y, left:right]
        width = max(12, int(np.argmax(~plain[8:])) + 8 if not plain[8:].all() else right - left)
        steps = np.arange(right - left)
        fold = np.abs((steps + width) % (2 * width) - width)  # there and back
        source = rgba[y, left:left + width][np.clip(width - 1 - fold, 0, width - 1)][::-1] if width >= right - left else rgba[y, left:left + width][np.clip(np.where(steps < width, steps, fold), 0, width - 1)]
        shade = 1 - .35 * np.clip((steps / (right - left) - .55) / .45, 0, 1)
        rgba[y, left:right, :3] = np.clip(source[:, :3] * shade[:, None], 0, 255)
        rgba[y, left:right, 3] = 255
    return Image.fromarray(rgba, "RGBA")


__all__ = ["HAT_LINE", "HATS", "OUTFITS", "Wardrobe"]
