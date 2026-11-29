"""Cuts a Gemini picture drawn on white into a transparent PNG (Onyxiety came this way, 2026-11-29).
Near-white touching the border goes, and so do big enclosed near-white pockets (a gap between a wing and the
body); small ones (teeth, eye glints) stay. The edge is softened and the white fringe pulled back toward the
ink. Bosses face left (the raid stands on the left), so mirror=True flips one drawn facing right.
Usage: python3 art/tools/white_cut.py art/source/gemini/F7.jpeg art/kit/bosses/F7-onyxiety.png --mirror"""
import sys, numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

def cut(src, dst, mirror=False):
    a = np.asarray(Image.open(src).convert("RGB")).astype(np.float32)
    white = a.min(axis=2) > 232
    lab, n = ndimage.label(white)
    border = set(np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))) - {0}
    sizes = ndimage.sum(white, lab, range(1, n + 1))
    gone = np.zeros_like(white)
    for k in range(1, n + 1):
        if k in border or sizes[k - 1] > 2500: gone |= lab == k
    gone = ndimage.binary_dilation(gone, iterations=1)
    alpha = Image.fromarray(((~gone) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(1.1))
    al = np.asarray(alpha).astype(np.float32) / 255
    # Pull the white fringe toward the colour underneath: where alpha is partial, unmix the white.
    part = (al > 0.02) & (al < 0.98)
    rgb = a.copy()
    for c in range(3):
        ch = rgb[..., c]
        ch[part] = np.clip((ch[part] - 255 * (1 - al[part])) / al[part], 0, 255)
    out = Image.fromarray(np.dstack([rgb, al * 255]).astype(np.uint8), "RGBA")
    out = out.crop(out.getbbox())
    if mirror: out = out.transpose(Image.FLIP_LEFT_RIGHT)
    out.save(dst)
    print(dst, out.size)

if __name__ == "__main__":
    cut(sys.argv[1], sys.argv[2], "--mirror" in sys.argv)
