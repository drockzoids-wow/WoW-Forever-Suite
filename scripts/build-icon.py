"""Build the Suite's WoW textures and native-size previews with Pillow."""

import argparse
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
ART = ROOT / "artwork"
SOURCE = ART / "curseforge-showcase"
LANCZOS = Image.Resampling.LANCZOS


def save(name, artwork, size):
    path = ROOT / "src" / "WoWForeverSuite" / "Media" / f"{name}.tga"
    texture = artwork.convert("RGBA").resize(size, LANCZOS)
    texture.save(path)
    with Image.open(path) as check:
        assert check.size == size and check.mode == "RGBA"
        assert check.tobytes() == texture.tobytes()
    header = path.read_bytes()[:18]
    assert header[2] == 2 and header[16] == 32
    return texture


def banner(crest):
    # Draw at 3x in header units. The native frame stretches the power-of-two
    # texture back to this aspect ratio, leaving two units for its border.
    w, h = 1116, 72
    sky = Image.new("RGB", (3*w, 3*h))
    draw = ImageDraw.Draw(sky)
    for y in range(3*h):
        t = y / (3*h)
        draw.line((0, y, 3*w, y), (9, 14 + int(17*t), 20 + int(18*t)))
    rng = Random(48)
    for _ in range(95):
        x, y = rng.randrange(3*w), rng.randrange(3*h)
        if 75*3 < x < 395*3 or x > 1060*3:
            continue
        draw.ellipse((x, y, x+2, y+2), rng.choice(("#346065", "#668785", "#d4b880")))

    # Keep a quiet area under the live profile caption and the close button.
    def ridge(color, points):
        draw.polygon([(3*x, 3*y) for x,y in
                      [(points[0][0], h), *points, (points[-1][0], h)]], color)

    ridge("#183741", [(0,32),(17,44),(29,37),(78,72)])
    ridge("#183741", [(382,72),(422,58),(448,60),(479,45),(493,48),(528,27),
                      (548,39),(573,13),(597,34),(608,29),(638,52),(668,33),
                      (683,42),(709,24),(763,65),(783,72)])
    ridge("#105051", [(456,72),(492,54),(509,56),(528,27),(523,48),(539,42),
                      (573,13),(564,37),(586,53),(608,29),(601,47),(635,65),(654,72)])
    ridge("#0c303b", [(0,48),(12,51),(24,44),(65,72)])
    ridge("#0c303b", [(406,72),(468,60),(495,65),(516,54),(549,64),(563,52),
                      (578,59),(588,54),(613,61),(654,42),(666,52),(709,24),
                      (702,45),(729,36),(795,72)])
    ridge("#091a24", [(498,72),(553,64),(575,68),(619,53),(646,65),(672,52),
                      (693,60),(715,47),(757,65),(777,72)])
    ridge("#12343c", [(970,72),(1009,48),(1030,56),(1051,44),(1076,60),(1116,39)])
    ridge("#0b252f", [(988,72),(1041,57),(1059,63),(1080,54),(1091,59),(1116,49)])

    mask = Image.new("L", crest.size)
    ImageDraw.Draw(mask).polygon([(256,15),(462,92),(446,312),(392,400),
                                  (256,496),(120,400),(66,312),(50,92)], 255)
    sky.paste(crest.resize((186,186), LANCZOS), (57,15), mask.resize((186,186), LANCZOS))

    # Extract the exact two-color CurseForge lettering without its tagline.
    with Image.open(SOURCE / "Banner.png") as original:
        letters = original.crop((440, 62, 1186, 128)).convert("RGB")
    alpha = letters.getchannel("G").point(lambda g: max(0, min(255, (g-27)*255/202)))
    ink = Image.new("RGB", letters.size, "#ffe5ad")
    ink.paste("#68d6bf", (455, 0, letters.width, letters.height))
    sky.paste(ink, (277, 46), alpha)
    return sky


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("target", choices=("icon", "gui", "all"), nargs="?", default="all")
    target = parser.parse_args().target
    with Image.open(SOURCE / "Crest.png") as source:
        crest = source.convert("RGB")
    if target in ("icon", "all"):
        icon = save("ForeverSuiteIcon", crest, (128, 128))
        icon.save(ART / "ForeverSuiteIcon-preview.png")
    if target in ("gui", "all"):
        texture = save("ForeverSuiteLogo", banner(crest), (2048, 128))
        texture.resize((1116, 72), LANCZOS).save(ART / "ForeverSuiteLogo-preview.png")
