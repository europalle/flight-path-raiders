"""Art, 2026-11-28: the nine dungeon bosses as SVG busts, drawn in-house (Director: "can't art just make
something?"). Same recipe as the trait icons: ink lines with a hand-drawn wobble and watercolour washes, here
in a 200 x 200 portrait on a tinted backdrop per dungeon (Deadlines: mine brown, Gnomeregret: flood teal,
Scarlet Monotony: crimson). Writes art/kit/dungeon_bosses/<id>.svg and a 256 px <id>.png."""
import os, re
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art/kit/dungeon_bosses")
INK = "#2b2117"
BACK = {"deadlines": ("#8a6a44", "#3d2c1c"), "gnomeregret": ("#4f8a86", "#1d3534"), "scarlet": ("#a8403a", "#3a1513")}
SKIN = {"goblin": "#7fa35a", "gnome": "#f0c4a0", "human": "#e8b48e", "metal": "#9aa3ad", "pale": "#efd2b8"}

def w(d, fill, extra=""): return f'<path class="w" style="fill:{fill}" d="{d}" {extra}/>'
def i(d): return f'<path class="i" d="{d}"/>'
def ci(cx, cy, r, fill=None):
    return (f'<circle class="w" style="fill:{fill}" cx="{cx}" cy="{cy}" r="{r}"/>' if fill else "") + f'<circle class="i" cx="{cx}" cy="{cy}" r="{r}"/>'
def dot(cx, cy, r=4): return f'<circle class="f" cx="{cx}" cy="{cy}" r="{r}"/>'

SHOULDERS = lambda col: w("M30 200c4-34 30-50 70-50s66 16 70 50z", col) + i("M30 200c4-34 30-50 70-50s66 16 70 50")
B = {
 # The Deadlines
 "foreman_overtime": ("deadlines", SHOULDERS("#c58a3a") + w("M60 110c0-34 18-52 40-52s40 18 40 52-18 40-40 40-40-6-40-40z", SKIN["goblin"])
   + i("M60 110c0-34 18-52 40-52s40 18 40 52-18 40-40 40-40-6-40-40z") + w("M58 98l-30-16 26 30z", SKIN["goblin"]) + i("M58 98l-30-16 26 30") + w("M142 98l30-16-26 30z", SKIN["goblin"]) + i("M142 98l30-16-26 30")
   + w("M54 74c4-30 88-30 92 0z", "#f2c53d") + i("M54 74c4-30 88-30 92 0zM46 76h108M100 44v30") + dot(84, 104) + dot(116, 104) + i("M76 96l14 4M124 96l-14 4M86 132c8-4 20-4 28 0")
   + i("M80 112c2 6 8 6 10 0M110 112c2 6 8 6 10 0") + w("M140 160h26v28h-26z", "#e8e2d4") + i("M140 160h26v28h-26zM166 168h6v12h-6M146 154c2-6 8-6 8 0"), "Foreman Overtime"),
 "captain_greenscreen": ("deadlines", SHOULDERS("#3a5a8a") + w("M62 112c0-32 16-50 38-50s38 18 38 50-16 38-38 38-38-6-38-38z", SKIN["human"])
   + w("M100 62c22 0 38 18 38 50s-16 38-38 38z", "#46c24a") + i("M62 112c0-32 16-50 38-50s38 18 38 50-16 38-38 38-38-6-38-38zM100 62v88")
   + w("M44 74c18-20 94-20 112 0-20-6-92-6-112 0z", "#2b2117") + w("M60 66l40-24 40 24z", "#2b2117") + i("M44 74c18-20 94-20 112 0") + dot(116, 104)
   + w("M74 96h20v14H74z", INK) + i("M64 94l46 6") + i("M84 132c10 4 22 2 30-4") + i("M126 140l10 16 4-8"), "Captain Greenscreen"),
 "van_grief": ("deadlines", SHOULDERS("#2f3440") + w("M88 150l12 40 12-40z", "#b8312b") + i("M88 150l12 40 12-40") + w("M62 110c0-32 16-50 38-50s38 18 38 50-16 40-38 40-38-8-38-40z", SKIN["pale"])
   + i("M62 110c0-32 16-50 38-50s38 18 38 50-16 40-38 40-38-8-38-40z") + w("M60 112c10 6 70 6 80 0v24c-14 12-66 12-80 0z", "#b8312b") + i("M60 112c10 6 70 6 80 0M60 136c14 12 66 12 80 0")
   + i("M74 92l18 8M126 92l-18 8") + dot(86, 104) + dot(114, 104) + w("M64 70c6-20 66-20 72 0-10-8-62-8-72 0z", "#2b2117") + i("M140 66l14-10 4 14M150 80h14"), "Edwin Van Grief"),
 # Gnomeregret
 "grubbish": ("gnomeregret", SHOULDERS("#6e5a8a") + w("M66 114c0-30 14-46 34-46s34 16 34 46-14 36-34 36-34-6-34-36z", SKIN["gnome"]) + i("M66 114c0-30 14-46 34-46s34 16 34 46-14 36-34 36-34-6-34-36z")
   + w("M100 106c10 0 14 10 14 18s-6 10-14 10-14-2-14-10 4-18 14-18z", "#e89a80") + i("M100 106c10 0 14 10 14 18s-6 10-14 10-14-2-14-10 4-18 14-18z")
   + ci(82, 96, 10, "#a8d8e0") + ci(118, 96, 10, "#a8d8e0") + i("M92 96h16M60 92h12M128 92h12") + dot(82, 96, 3) + dot(118, 96, 3)
   + w("M62 82c4-24 72-24 76 0-14-10-62-10-76 0z", "#6ab0d8") + i("M64 66v10M136 66v10M58 120l-4 10M142 120l4 10") + i("M88 140c6 3 18 3 24 0"), "Grubbish"),
 "electro_executioner": ("gnomeregret", SHOULDERS("#7a828c") + w("M58 70h84v80H58z", SKIN["metal"]) + i("M58 70h84v80H58zM58 96h84") + i("M100 70V44") + ci(100, 40, 6, "#f2c53d")
   + w("M72 104h22v16H72zM106 104h22v16h-22z", "#e04a3a") + i("M72 104h22v16H72zM106 104h22v16h-22zM74 136h52M84 130v12M100 130v12M116 130v12")
   + w("M150 52l-10 18h10l-8 18 18-24h-10l8-12z", "#f2c53d") + i("M150 52l-10 18h10l-8 18 18-24h-10l8-12z") + '<text x="100" y="90" class="t">9001</text>', "Electro-Executioner 9001"),
 "thermostatt": ("gnomeregret", SHOULDERS("#a8603a") + ci(100, 176, 16, "#e8e2d4") + i("M100 176l8-8M88 170h4M112 170h4") + w("M66 112c0-30 14-46 34-46s34 16 34 46-14 34-34 34-34-6-34-34z", SKIN["gnome"])
   + i("M66 112c0-30 14-46 34-46s34 16 34 46-14 34-34 34-34-6-34-34z") + w("M70 126c10-10 20-8 30 0 10-8 20-10 30 0-8 8-22 4-30-2-8 6-22 10-30 2z", "#e8e2d4") + i("M70 126c10-10 20-8 30 0 10-8 20-10 30 0")
   + ci(84, 100, 9, "#f2c53d") + ci(116, 100, 9, "#f2c53d") + dot(84, 100, 3) + dot(116, 100, 3) + w("M60 84c10-26 70-26 80 0-6-14-74-14-80 0z", "#e8e2d4") + i("M56 86c-10-4-12-14-6-18M144 86c10-4 12-14 6-18"), "Mekgineer Thermostatt"),
 # Scarlet Monotony
 "lockedin": ("scarlet", SHOULDERS("#b8312b") + w("M64 112c0-32 16-48 36-48s36 16 36 48-16 36-36 36-36-6-36-36z", SKIN["human"]) + i("M64 112c0-32 16-48 36-48s36 16 36 48-16 36-36 36-36-6-36-36z")
   + i("M58 108c0-46 84-46 84 0") + w("M50 100h14v26H50zM136 100h14v26h-14z", "#2b2117") + i("M64 126c0 10 10 16 20 18") + ci(86, 144, 4, "#2b2117")
   + dot(86, 104) + dot(114, 104) + i("M78 96h16M106 96h16M88 128h24") + w("M146 150c6-20 26-24 34-10-4 10-16 14-20 26z", "#8a6a44") + i("M146 150c6-20 26-24 34-10-4 10-16 14-20 26M168 140l8-12"), "Houndmaster Lockedin"),
 "arcanist_donut": ("scarlet", SHOULDERS("#6a3fa0") + w("M64 114c0-30 16-46 36-46s36 16 36 46-16 34-36 34-36-6-36-34z", SKIN["human"]) + i("M64 114c0-30 16-46 36-46s36 16 36 46-16 34-36 34-36-6-36-34z")
   + w("M58 78l42-60 42 60z", "#6a3fa0") + i("M58 78l42-60 42 60zM50 80h100") + dot(88, 106) + dot(112, 106) + i("M88 128c8 6 16 6 24 0") + w("M86 136c4 14 24 14 28 0z", "#e8e2d4")
   + ci(160, 156, 18, "#e8b05a") + ci(160, 156, 7, "#3a1513") + i("M148 146l3 2M168 144l2 3M150 164l3-1M170 162l2 2"), "Arcanist Donut"),
 "moanraine": ("scarlet", SHOULDERS("#d8d8d8") + w("M62 114c0-30 16-46 38-46s38 16 38 46-16 36-38 36-38-6-38-36z", SKIN["human"]) + i("M62 114c0-30 16-46 38-46s38 16 38 46-16 36-38 36-38-6-38-36z")
   + w("M56 92c0-40 88-40 88 0v8H56z", "#b8312b") + i("M56 92c0-40 88-40 88 0v8H56zM100 52v40") + i("M80 112l12-4M120 112l-12-4") + dot(86, 116) + dot(114, 116)
   + w("M88 134c4-6 20-6 24 0 0 8-24 8-24 0z", "#3a1513") + w("M84 122c-2 8-2 14 0 18", "#6ab0d8", 'stroke="#6ab0d8" stroke-width="4" fill="none"') + i("M30 60c10-4 18-2 22 4M148 60c4-6 12-8 22-4"), "Commander Moanraine"),
}

def svg(bid, back, body, uid):
    a, b = BACK[back]
    return f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 200 200" width="256" height="256">
  <defs>
    <filter id="ink{uid}" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency="0.035" numOctaves="2" seed="{uid}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="3"/></filter>
    <filter id="wc{uid}" x="-10%" y="-10%" width="120%" height="120%"><feTurbulence type="fractalNoise" baseFrequency="0.06" numOctaves="3" seed="{uid + 11}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="8" result="d"/><feGaussianBlur in="d" stdDeviation="0.9"/></filter>
    <radialGradient id="bg{uid}" cx="50%" cy="40%" r="75%"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></radialGradient>
    <clipPath id="cl{uid}"><rect x="4" y="4" width="192" height="192" rx="10"/></clipPath>
  </defs>
  <style>.i{{fill:none;stroke:{INK};stroke-width:3.6;stroke-linecap:round;stroke-linejoin:round}} .w{{opacity:.88;stroke:none}} .f{{fill:{INK}}}
    .t{{font:700 13px Georgia,serif;fill:{INK};text-anchor:middle}}</style>
  <g clip-path="url(#cl{uid})">
    <rect x="0" y="0" width="200" height="200" fill="url(#bg{uid})" filter="url(#wc{uid})"/>
    <g filter="url(#wc{uid})">{"".join(re.findall(r'<(?:path|circle)[^>]*class="w"[^>]*/>', body))}</g>
    <g filter="url(#ink{uid})">{re.sub(r'<(?:path|circle)[^>]*class="w"[^>]*/>', "", body)}</g>
  </g>
  <rect x="4" y="4" width="192" height="192" rx="10" fill="none" stroke="{INK}" stroke-width="5" filter="url(#ink{uid})"/>
</svg>'''

def build():
    os.makedirs(OUT, exist_ok=True)
    files = []
    for k, (bid, (back, body, name)) in enumerate(B.items()):
        p = os.path.join(OUT, bid + ".svg"); open(p, "w").write(svg(bid, back, body, k + 1)); files.append(p)
    from playwright.sync_api import sync_playwright
    with sync_playwright() as pw:
        br = pw.chromium.launch(); pg = br.new_page(viewport={"width": 256, "height": 256})
        for p in files:
            pg.set_content(f'<html><body style="margin:0;background:transparent">{open(p).read()}</body></html>')
            pg.locator("svg").screenshot(path=p[:-4] + ".png", omit_background=True)
        br.close()
    from PIL import Image
    sheet = Image.new("RGBA", (3 * 264, 3 * 264), (60, 56, 50, 255))
    for n, p in enumerate(files): sheet.alpha_composite(Image.open(p[:-4] + ".png"), ((n % 3) * 264 + 4, (n // 3) * 264 + 4))
    sheet.save(os.path.join(OUT, "_sheet.png")); print(len(files), "dungeon bosses")

if __name__ == "__main__":
    build()
