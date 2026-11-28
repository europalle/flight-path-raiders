"""Art, 2026-11-28: Broodmother Onyxiety for the playback stage, drawn in-house as SVG (same ink and wash recipe
as the trait icons and dungeon bosses). A nervous cave dragon: big worried eyes, a stress ball in one claw,
wings half open. Writes art/kit/bosses/F7-onyxiety.svg and F7-onyxiety.png (transparent), which
tools/addon_media.py turns into her stage art like the other bosses."""
import os
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
INK = "#2b2117"
W = lambda d, c: f'<path class="w" style="fill:{c}" d="{d}"/>'
I = lambda d: f'<path class="i" d="{d}"/>'
SCALE, BELLY, WING, EYE = "#3d3a52", "#c9a46a", "#6b4d7a", "#f6f0c8"
# Layers back to front, each a wash under its own ink, so nothing behind shows through what's in front.
L = [
  ([W("M70 210c-40-60-30-150 40-170 30 40 60 70 70 120 20-30 70-40 110-20-60 20-80 60-90 100z", WING),
    W("M330 210c40-60 30-150-40-170-30 40-60 70-70 120-20-30-70-40-110-20 60 20 80 60 90 100z", WING)],
   [I("M70 210c-40-60-30-150 40-170 30 40 60 70 70 120 20-30 70-40 110-20-60 20-80 60-90 100M110 40l10 120M70 120l70 50"),
    I("M330 210c40-60 30-150-40-170-30 40-60 70-70 120-20-30-70-40-110-20 60 20 80 60 90 100M290 40l-10 120M330 120l-70 50")]),
  ([W("M262 380c40 0 70-20 80-50 4-14 18-16 22-4l-10 30c-20 30-50 40-92 40z", SCALE)], [I("M262 380c40 0 70-20 80-50 4-14 18-16 22-4")]),
  ([W("M140 370c-20-80 0-170 60-200 60 30 80 120 60 200z", SCALE), W("M170 360c-8-50 2-110 30-140 28 30 38 90 30 140z", BELLY),
    W("M150 380c-10 20 10 20 20 8M230 380c10 20-10 20-20 8", SCALE)],
   [I("M140 370c-20-80 0-170 60-200 60 30 80 120 60 200"), I("M170 360c-8-50 2-110 30-140 28 30 38 90 30 140M176 250h48M172 280h56M172 310h56M176 340h48"),
    I("M150 380c-10 20 10 20 20 8M230 380c10 20-10 20-20 8")]),
  ([W("M120 300c-30 10-40 40-20 50 20 6 30-20 40-30z", SCALE), W("M286 296c26 6 40 30 28 44-14 12-30-10-40-22z", SCALE), W("M300 330a16 16 0 1 0 0.1 0z", "#d0583a")],
   [I("M120 300c-30 10-40 40-20 50 20 6 30-20 40-30"), I("M286 296c26 6 40 30 28 44-14 12-30-10-40-22"), I("M300 330a16 16 0 1 0 0.1 0z")]),
  ([W("M200 60c50 0 78 34 78 76 0 34-18 60-40 72-12 8-26 10-38 10s-26-2-38-10c-22-12-40-38-40-72 0-42 28-76 78-76z", SCALE),
    W("M150 70l-20-40 34 26zM250 70l20-40-34 26z", SCALE), W("M168 112a20 24 0 1 0 0.1 0zM232 112a20 24 0 1 0 0.1 0z", EYE)],
   [I("M200 60c50 0 78 34 78 76 0 34-18 60-40 72-12 8-26 10-38 10s-26-2-38-10c-22-12-40-38-40-72 0-42 28-76 78-76z"),
    I("M150 70l-20-40 34 26M250 70l20-40-34 26"), I("M168 112a20 24 0 1 0 0.1 0zM232 112a20 24 0 1 0 0.1 0z"),
    '<circle class="f" cx="172" cy="118" r="7"/><circle class="f" cx="228" cy="118" r="7"/>',
    I("M150 86c10-8 24-10 36-4M250 86c-10-8-24-10-36-4"), I("M176 176c10-8 38-8 48 0M184 180l4 8 4-8 4 8 4-8 4 8 4-8"),
    I("M188 150a4 3 0 1 0 0.1 0zM212 150a4 3 0 1 0 0.1 0z"), I("M290 60c6-10 14-12 20-6M306 44c4-6 10-6 14-2")]),
]
layers = "".join(f'<g filter="url(#wc)">{"".join(w)}</g><g filter="url(#ink)">{"".join(i)}</g>' for w, i in L)
svg = f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 400 400" width="800" height="800">
  <defs>
    <filter id="ink" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency="0.02" numOctaves="2" seed="7" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="4"/></filter>
    <filter id="wc" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="3" seed="19" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="12" result="d"/><feGaussianBlur in="d" stdDeviation="1.2"/></filter>
  </defs>
  <style>.i{{fill:none;stroke:{INK};stroke-width:4.5;stroke-linecap:round;stroke-linejoin:round}} .w{{opacity:1;stroke:none}} .f{{fill:{INK}}}</style>
  {layers}
</svg>'''
out = os.path.join(ROOT, "art/kit/bosses/F7-onyxiety")
open(out + ".svg", "w").write(svg)
from playwright.sync_api import sync_playwright
with sync_playwright() as pw:
    b = pw.chromium.launch(); pg = b.new_page(viewport={"width": 800, "height": 800})
    pg.set_content(f'<html><body style="margin:0;background:transparent">{svg}</body></html>')
    pg.locator("svg").screenshot(path=out + ".png", omit_background=True); b.close()
print("wrote", out + ".png")
