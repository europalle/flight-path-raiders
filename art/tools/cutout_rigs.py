"""Art, 2026-11-29: painted bosses cut into moving parts (after the in-house pilot lost to the painted art).
Each boss keeps its painted picture; the parts that move (a head, a hand with what it holds) are cut out along
a hand-placed outline, and the hole they leave in the body is filled from the paint around it (OpenCV inpaint),
so small moves never show a gap. Writes art/kit/bosses/F<n>b-<boss>-<part>.png, each the full canvas size, so
tools/addon_media.py can find each part's box and place it.
Run: python3 art/tools/cutout_rigs.py"""
import os
import numpy as np
import cv2
from PIL import Image, ImageDraw, ImageFilter
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
BOSSES = os.path.join(ROOT, "art/kit/bosses")

# Outlines in the source picture's pixels. "body" is everything left after the others are cut out.
CUTS = {
    "magmadad": ("F3-magmadad.png", "F3b", {
        "head": [[(372, 40), (470, 0), (600, 0), (700, 60), (745, 140), (748, 230), (690, 300), (620, 336), (520, 344), (430, 332), (375, 282), (362, 200), (365, 110)]],
        "mug": [[(92, 588), (200, 572), (330, 598), (368, 640), (368, 792), (300, 818), (150, 822), (98, 792), (84, 700)]],
        "spatula": [[(878, 828), (1000, 818), (1110, 858), (1170, 878), (1170, 932), (1100, 1012), (1000, 1028), (900, 992), (868, 930)],
                    [(540, 992), (700, 972), (898, 932), (912, 966), (722, 1032), (602, 1112), (538, 1102)]],
    }),
    "baron": ("F4-baron.png", "F4b", {
        "head": [[(500, 300), (520, 170), (560, 100), (700, 90), (780, 60), (860, 0), (930, 30), (950, 180), (905, 330), (800, 385), (720, 425), (680, 472), (600, 485), (560, 445), (515, 412), (495, 360)]],
        "point": [[(30, 40), (110, 25), (205, 150), (255, 250), (245, 325), (160, 345), (88, 302), (38, 200)]],
        "hand": [[(1078, 770), (1180, 778), (1308, 828), (1308, 905), (1252, 955), (1150, 945), (1088, 885)]],
    }),
    "lucifrown": ("F5-lucifrown.png", "F5b", {
        "cloud": [[(300, 0), (770, 0), (770, 160), (300, 160)]],
        "head": [[(330, 330), (340, 240), (362, 188), (430, 172), (500, 236), (600, 228), (640, 178), (702, 184), (738, 250), (722, 330), (742, 382), (732, 462), (692, 522), (622, 562), (540, 568), (460, 542), (420, 502), (400, 442), (360, 412)]],
    }),
    "onyxiety": ("F7-onyxiety.png", "F7b", {
        "wing": [[(1028, 373), (1085, 384), (1130, 520), (1266, 588), (1356, 746), (1446, 1017), (1469, 1356), (1401, 1627), (1266, 1559), (1220, 1401), (1130, 1266), (1062, 1085), (994, 949), (927, 927), (904, 859), (949, 678), (994, 542)]],
        "head": [[(237, 486), (260, 249), (429, 136), (565, 23), (678, 0), (746, 136), (859, 136), (994, 34), (1040, 181), (972, 339), (904, 384), (791, 407), (746, 520), (701, 588), (655, 678), (520, 678), (384, 689), (271, 633)]],
        "ball": [[(0, 841), (90, 829), (199, 859), (249, 931), (240, 1040), (169, 1110), (61, 1110), (9, 1051)]],
        "claw": [[(409, 1110), (520, 1080), (640, 1101), (689, 1180), (660, 1299), (560, 1340), (450, 1290), (420, 1200)]],
    }),
    "majordomo": ("F6-majordomo.png", "F6b", {
        "head": [[(330, 330), (330, 240), (380, 160), (460, 60), (560, 30), (660, 0), (820, 20), (1000, 40), (1130, 70), (1125, 200), (980, 222), (860, 252), (772, 282), (722, 332), (682, 422), (602, 502), (522, 562), (452, 574), (390, 532), (340, 452)]],
        "clipboard": [[(5, 620), (110, 562), (230, 572), (322, 720), (382, 840), (362, 902), (230, 952), (110, 902), (60, 862), (8, 740)]],
        "mug": [[(588, 600), (692, 600), (702, 742), (762, 778), (762, 882), (692, 908), (560, 908), (528, 862), (530, 750), (580, 742)]],
    }),
}

BEHIND = {"onyxiety": ("wing",)}

def mask_for(size, polys, grow=0):
    m = Image.new("L", size, 0)
    d = ImageDraw.Draw(m)
    for p in polys: d.polygon(p, fill=255)
    if grow: m = m.filter(ImageFilter.MaxFilter(grow * 2 + 1))
    return m

def cut(boss):
    src, prefix, parts = CUTS[boss]
    im = Image.open(os.path.join(BOSSES, src)).convert("RGBA")
    out = {}
    for name, polys in parts.items():
        m = mask_for(im.size, polys).filter(ImageFilter.GaussianBlur(1.2))  # a soft edge, no jaggies
        part = im.copy(); a = np.array(part); a[..., 3] = (a[..., 3].astype(np.float32) * np.array(m, dtype=np.float32) / 255).astype(np.uint8)
        out[name] = Image.fromarray(a)
    # The body: the holes filled from the paint around them, the outline kept where it was transparent.
    # Parts drawn behind the body (a wing) leave no paint in the body: they show from behind as themselves.
    behind = BEHIND.get(boss, ())
    hole = np.array(mask_for(im.size, [p for n, ps in parts.items() if n not in behind for p in ps], grow=4))
    a = np.array(im)
    rgb = cv2.inpaint(np.ascontiguousarray(a[..., :3]), hole, 9, cv2.INPAINT_TELEA)
    if behind:
        back = np.array(mask_for(im.size, [p for n in behind for p in parts[n]])) > 0
        a = a.copy(); a[..., 3] = np.where(back, 0, a[..., 3])
    # The body keeps the picture's own outline: the filled paint only ever shows in the thin strip a part
    # uncovers as it moves (the moves are kept small for that reason).
    body = np.dstack([rgb, a[..., 3]])
    out["body"] = Image.fromarray(body.astype(np.uint8))
    for name, p in out.items():
        p.save(os.path.join(BOSSES, f"{prefix}-{boss}-{name}.png"))
    print(boss, ", ".join(out))

if __name__ == "__main__":
    for b in CUTS: cut(b)
