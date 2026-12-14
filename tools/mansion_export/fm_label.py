"""The label row for the Mansion's three deck screens: "FUNTAZEEYAH FM" and "NOW PLAYING" (Pete, 14 Dec).

The web game drew its own name on those screens ("IMOK FM"), and the export baked that into mansion.glb's pictures.
Nothing a player sees says that name now, so level/mansion_edits.gd paints this strip over the label row of each
screen as the level is built (not into the .glb: a re-export would bring the old name back).

    python tools/mansion_export/fm_label.py        -> collection/level/mansion_fm_label.png

The screens' pictures are 256 x 186, stored upside down (glTF's v runs up), with the label in rows 149-166: pink from
x 17, cyan up to x 238, on (11, 11, 24). The strip covers rows ROW0 to ROW0 + H - 1 and is saved upside down too, so
it is copied straight in. Drawn four times the size and scaled down, in the game's own Barlow Condensed SemiBold.
"""
import os
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
FONT = os.path.join(ROOT, "collection", "ui", "fonts", "barlow_condensed_semibold.ttf")
OUT = os.path.join(ROOT, "collection", "level", "mansion_fm_label.png")

W, H, ROW0 = 256, 36, 140          # the strip: the screen's rows 140-175 (mansion_edits.gd FM_ROW)
BG = (11, 11, 24)
PINK = (255, 79, 163)
CYAN = (127, 231, 255)
X0, X1 = 17, 238                   # the old label's left and right edges
BASE = 186 - 1 - 149 - (186 - ROW0 - H)   # the old label's baseline, counted from the top of the strip the right way up
S = 4                              # drawn this many times the size


def main() -> None:
    im = Image.new("RGB", (W * S, H * S), BG)
    d = ImageDraw.Draw(im)
    name = ImageFont.truetype(FONT, 22 * S)
    small = ImageFont.truetype(FONT, 15 * S)
    d.text((X0 * S, BASE * S), "FUNTAZEEYAH FM", font=name, fill=PINK, anchor="ls")
    d.text((X1 * S, BASE * S), "NOW PLAYING", font=small, fill=CYAN, anchor="rs")
    gap = X1 * S - d.textlength("NOW PLAYING", font=small) - (X0 * S + d.textlength("FUNTAZEEYAH FM", font=name))
    im = im.resize((W, H), Image.LANCZOS).transpose(Image.FLIP_TOP_BOTTOM)
    im.save(OUT)
    print(OUT, im.size, "gap between the two %.0f px" % (gap / S))


if __name__ == "__main__":
    main()
