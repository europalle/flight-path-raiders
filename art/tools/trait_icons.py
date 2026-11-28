"""Art, 2026-11-28: the 19 trait icons, drawn in-house as SVG (Director: "can't art just make something?").
Each icon is an ink drawing on a parchment medallion with a watercolour wash: the wobble comes from an SVG
displacement filter, so the line looks hand-drawn like the rest of the kit. Writes art/kit/traits/<id>.svg
(editable in Illustrator; the filter is live) and <id>.png (128 px, rendered by Chromium) for the addon."""
import os, sys
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art/kit/traits")
INK = "#2b2117"
WASH = {"good": "#6aa84f", "bad": "#d0583a", "odd": "#e0a63a"}
# id: (wash, glyph svg drawn in a 100 x 100 box, ink strokes use class "i", washes class "w")
G = {
 "pulls_on_cooldown": ("bad", '<circle class="w" cx="50" cy="55" r="28"/><circle class="i" cx="50" cy="55" r="28"/><path class="i" d="M44 22h12M50 22v5M50 55l10-12"/><path class="i" d="M70 30l6-6"/><path class="f" d="M47 60l8-18-2 12h7l-9 18 2-12z"/>'),
 "needs_on_everything": ("bad", '<path class="w" d="M50 18l28 16v32L50 82 22 66V34z"/><path class="i" d="M50 18l28 16v32L50 82 22 66V34zM22 34l28 16 28-16M50 50v32"/><text x="50" y="44" class="t">N</text>'),
 "stands_in_fire": ("bad", '<path class="w" d="M30 82c-8-14 4-22 6-34 6 8 4 14 10 16 2-14 10-22 8-36 12 12 20 28 18 40 4-4 6-8 6-14 8 12 8 22 4 28z"/><path class="i" d="M30 82c-8-14 4-22 6-34 6 8 4 14 10 16 2-14 10-22 8-36 12 12 20 28 18 40 4-4 6-8 6-14 8 12 8 22 4 28z"/><path class="i" d="M38 84v-16h12v10h10v6z"/>'),
 "never_stands_in_fire": ("good", '<path class="w" d="M36 78c-6-12 4-18 6-28 6 6 4 10 8 12 2-12 8-18 6-30 10 10 16 22 14 32 4-2 4-6 4-10 6 10 6 18 2 24z"/><path class="i" d="M36 78c-6-12 4-18 6-28 6 6 4 10 8 12 2-12 8-18 6-30 10 10 16 22 14 32 4-2 4-6 4-10 6 10 6 18 2 24z"/><circle class="i" cx="50" cy="52" r="34"/><path class="i" d="M26 28l48 48"/>'),
 "afk_on_trash": ("odd", '<path class="w" d="M28 52h34v18a10 10 0 0 1-10 10H38a10 10 0 0 1-10-10z"/><path class="i" d="M28 52h34v18a10 10 0 0 1-10 10H38a10 10 0 0 1-10-10zM62 58h6a6 6 0 0 1 0 12h-6"/><path class="i" d="M52 18h12l-12 12h12M66 30h8l-8 8h8"/>'),
 "main_spec_loot_only": ("odd", '<path class="w" d="M50 16l28 10v22c0 18-12 30-28 36-16-6-28-18-28-36V26z"/><path class="i" d="M50 16l28 10v22c0 18-12 30-28 36-16-6-28-18-28-36V26z"/><path class="i" d="M50 34l5 10 11 2-8 8 2 11-10-5-10 5 2-11-8-8 11-2z"/>'),
 "raid_leaders_favourite": ("good", '<path class="w" d="M50 82C24 64 18 50 22 40c4-10 18-12 28 0 10-12 24-10 28 0 4 10-2 24-28 42z"/><path class="i" d="M50 82C24 64 18 50 22 40c4-10 18-12 28 0 10-12 24-10 28 0 4 10-2 24-28 42z"/><path class="i" d="M36 26l6-10 8 8 8-8 6 10z"/>'),
 "parse_goblin": ("odd", '<path class="w" d="M24 80h12V56H24zM44 80h12V44H44zM64 80h12V28H64z"/><path class="i" d="M24 80h12V56H24zM44 80h12V44H44zM64 80h12V28H64zM18 84h64"/><path class="i" d="M22 46l22-16 12 8 20-18M68 20h8v8"/>'),
 "alt_tabbed": ("bad", '<rect class="w" x="34" y="34" width="44" height="34" rx="3"/><rect class="i" x="22" y="22" width="44" height="34" rx="3"/><rect class="i" x="34" y="34" width="44" height="34" rx="3"/><path class="i" d="M34 42h44M24 74h12M30 68v12"/>'),
 "partner_aggro": ("bad", '<path class="w" d="M22 50l28-24 28 24v30H22z"/><path class="i" d="M22 50l28-24 28 24M28 46v34h44V46"/><path class="i" d="M50 72c-10-7-12-11-10-15 2-3 7-3 10 1 3-4 8-4 10-1 2 4 0 8-10 15z"/>'),
 "discord_lawyer": ("odd", '<path class="w" d="M18 24h64v40H44l-14 12V64H18z"/><path class="i" d="M18 24h64v40H44l-14 12V64H18z"/><path class="i" d="M50 32v24M40 56h20M34 38h32M34 38l-6 12h12zM66 38l-6 12h12z"/>'),
 "rage_quitter": ("bad", '<path class="w" d="M26 18h30v66H26z"/><path class="i" d="M26 18h30v66H26zM48 52h2"/><path class="i" d="M60 52h24M76 44l8 8-8 8"/>'),
 "hardcore_andy": ("odd", '<path class="w" d="M50 18c18 0 28 12 28 28 0 10-6 16-10 18v12H32V64c-4-2-10-8-10-18 0-16 10-28 28-28z"/><path class="i" d="M50 18c18 0 28 12 28 28 0 10-6 16-10 18v12H32V64c-4-2-10-8-10-18 0-16 10-28 28-28zM42 76v-8M50 76v-8M58 76v-8"/><circle class="f" cx="39" cy="46" r="7"/><circle class="f" cx="61" cy="46" r="7"/><path class="f" d="M50 54l-4 7h8z"/>'),
 "backseat_raid_leader": ("odd", '<path class="w" d="M24 42h12l30-16v48L36 58H24z"/><path class="i" d="M24 42h12l30-16v48L36 58H24zM30 58l6 18h8l-4-18"/><path class="i" d="M74 40c4 6 4 14 0 20M80 34c8 10 8 22 0 32"/>'),
 "keyboard_turner": ("bad", '<rect class="w" x="16" y="34" width="68" height="34" rx="4"/><rect class="i" x="16" y="34" width="68" height="34" rx="4"/><path class="i" d="M24 44h6M36 44h6M48 44h6M60 44h6M72 44h4M24 54h6M36 54h6M48 54h6M60 54h6M72 54h4M30 62h40"/><path class="i" d="M30 26c8-8 32-8 40 0M64 20l6 6-8 2"/>'),
 "main_character": ("odd", '<path class="w" d="M34 16h32L80 84H20z" opacity=".55"/><path class="i" d="M34 16h32M34 16L20 84M66 16l14 68"/><circle class="i" cx="50" cy="52" r="8"/><path class="i" d="M36 84c0-12 6-20 14-20s14 8 14 20"/><path class="f" d="M50 24l3 6 7 1-5 5 1 7-6-3-6 3 1-7-5-5 7-1z"/>'),
 "gear_score_elitist": ("bad", '<circle class="w" cx="44" cy="44" r="20"/><circle class="i" cx="44" cy="44" r="20"/><path class="i" d="M58 58l20 20"/><text x="44" y="52" class="t">60</text>'),
 "pug_hero": ("good", '<path class="w" d="M30 26h40l-6 50-14 8-14-8z"/><path class="i" d="M30 26h40l-6 50-14 8-14-8z"/><path class="f" d="M54 34L40 56h10l-6 20 16-26H50z"/>'),
 "pet_on_aggressive": ("bad", '<ellipse class="w" cx="50" cy="62" rx="16" ry="13"/><ellipse class="i" cx="50" cy="62" rx="16" ry="13"/><ellipse class="i" cx="30" cy="44" rx="7" ry="9"/><ellipse class="i" cx="44" cy="32" rx="7" ry="9"/><ellipse class="i" cx="60" cy="32" rx="7" ry="9"/><ellipse class="i" cx="72" cy="44" rx="7" ry="9"/><path class="f" d="M80 14h6l-1 16h-4zM81 34h4v4h-4z"/>'),
}

def svg(tid, wash, glyph, uid):
    w = WASH[wash]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 128 128" width="128" height="128">
  <defs>
    <filter id="ink{uid}" x="-10%" y="-10%" width="120%" height="120%">
      <feTurbulence type="fractalNoise" baseFrequency="0.045" numOctaves="2" seed="{uid}" result="n"/>
      <feDisplacementMap in="SourceGraphic" in2="n" scale="2.6"/>
    </filter>
    <filter id="wc{uid}" x="-20%" y="-20%" width="140%" height="140%">
      <feTurbulence type="fractalNoise" baseFrequency="0.09" numOctaves="3" seed="{uid + 7}" result="n"/>
      <feDisplacementMap in="SourceGraphic" in2="n" scale="7" result="d"/>
      <feGaussianBlur in="d" stdDeviation="0.8"/>
    </filter>
    <radialGradient id="pa{uid}" cx="45%" cy="40%" r="65%"><stop offset="0" stop-color="#fbf3df"/><stop offset="1" stop-color="#e8d6ae"/></radialGradient>
  </defs>
  <style>.i{{fill:none;stroke:{INK};stroke-width:4.2;stroke-linecap:round;stroke-linejoin:round}}
    .w{{fill:{w};opacity:.55;stroke:none}} .f{{fill:{INK};stroke:none}}
    .t{{font:700 22px Georgia,serif;fill:{INK};text-anchor:middle}}</style>
  <circle cx="64" cy="64" r="58" fill="url(#pa{uid})" filter="url(#wc{uid})"/>
  <circle cx="64" cy="64" r="57" fill="none" stroke="{INK}" stroke-width="5" filter="url(#ink{uid})"/>
  <circle cx="64" cy="64" r="50" fill="none" stroke="{INK}" stroke-width="1.5" opacity=".5" filter="url(#ink{uid})"/>
  <g transform="translate(14 14)">
    <g filter="url(#wc{uid})">{"".join(p for p in [glyph] )}</g>
  </g>
</svg>'''

def build():
    os.makedirs(OUT, exist_ok=True)
    files = []
    for k, (tid, (wash, glyph)) in enumerate(G.items()):
        # the wash layer gets the watercolour filter, the ink a lighter wobble: split by class
        import re
        washes = "".join(re.findall(r'<[^>]*class="w"[^>]*/>', glyph))
        s = svg(tid, wash, glyph, k + 1)
        # ink lines with the ink filter, washes with the watercolour filter
        s = s.replace(f'<g filter="url(#wc{k + 1})">{glyph}</g>', f'<g filter="url(#wc{k + 1})">{washes}</g><g filter="url(#ink{k + 1})">{glyph.replace(chr(34) + "w" + chr(34), chr(34) + "w0" + chr(34))}</g>')
        s = s.replace("</style>", " .w0{display:none}</style>")
        p = os.path.join(OUT, tid + ".svg"); open(p, "w").write(s); files.append(p)
    from playwright.sync_api import sync_playwright
    with sync_playwright() as pw:
        b = pw.chromium.launch(); pg = b.new_page(viewport={"width": 128, "height": 128}, device_scale_factor=1)
        for p in files:
            pg.set_content(f'<html><body style="margin:0;background:transparent">{open(p).read()}</body></html>')
            pg.locator("svg").screenshot(path=p[:-4] + ".png", omit_background=True)
        b.close()
    # a contact sheet for review
    from PIL import Image
    sheet = Image.new("RGBA", (5 * 136, 4 * 136), (60, 56, 50, 255))
    for i, p in enumerate(files):
        sheet.alpha_composite(Image.open(p[:-4] + ".png"), ((i % 5) * 136 + 4, (i // 5) * 136 + 4))
    sheet.save(os.path.join(OUT, "_sheet.png"))
    print(len(files), "trait icons")

if __name__ == "__main__":
    build()
