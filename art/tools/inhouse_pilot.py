"""Art, 2026-11-29: the in-house style pilot (Director: "Let Art draw everything?").
Magmadad drawn in parts (legs, body, mug arm, spatula arm, head) so the stage can move him like Ragnaroast,
one of his magma pups, and the Molten Bore cave as a stage backdrop, all as SVG. The recipe goes past the dungeon
busts: each material has a light-to-dark wash for volume, lava cracks glow, and a paper grain sits over all of it,
so it can stand next to the painted art. Writes art/kit/inhouse/*.svg and *.png (transparent, 2x).
Run: python3 art/tools/inhouse_pilot.py"""
import os
ROOT = os.path.normpath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "art/kit/inhouse")
INK = "#2a1d16"

# Materials: (light, base, dark) washes, lit from the top left.
MAT = {
    "rock": ("#7a706a", "#544b47", "#2e2725"),
    "cardigan": ("#e4e1da", "#bdb9b1", "#7e7a73"),
    "rib": ("#c9c5bd", "#9d9890", "#6b6761"),
    "slipper": ("#f6efe0", "#e3d6bd", "#a89878"),
    "pink": ("#f2b8c6", "#d98ca0", "#a35a6e"),
    "mug": ("#dcc0ea", "#b48ccb", "#7c5a92"),
    "metal": ("#eef0f3", "#c3c8cf", "#7d838c"),
    "handle": ("#5a4a40", "#3a2e27", "#1e1713"),
    "coffee": ("#8a5a3a", "#5e3a22", "#3a2214"),
    "flame": ("#fff1a8", "#ffb03a", "#e2561a"),
}

def defs(seed):
    g = "".join(f'<linearGradient id="{k}" x1="0" y1="0" x2="0.8" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="0.55" stop-color="{b}"/><stop offset="1" stop-color="{c}"/></linearGradient>'
                for k, (a, b, c) in MAT.items())
    return f'''<defs>{g}
    <filter id="ink" x="-5%" y="-5%" width="110%" height="110%"><feTurbulence type="fractalNoise" baseFrequency="0.03" numOctaves="2" seed="{seed}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="3.5"/></filter>
    <filter id="wash" x="-8%" y="-8%" width="116%" height="116%"><feTurbulence type="fractalNoise" baseFrequency="0.045" numOctaves="3" seed="{seed + 5}" result="n"/><feDisplacementMap in="SourceGraphic" in2="n" scale="7" result="d"/><feGaussianBlur in="d" stdDeviation="0.7"/></filter>
    <filter id="glow" x="-30%" y="-30%" width="160%" height="160%"><feGaussianBlur in="SourceGraphic" stdDeviation="3.5" result="b"/><feMerge><feMergeNode in="b"/><feMergeNode in="b"/><feMergeNode in="SourceGraphic"/></feMerge></filter>
    <filter id="paper" x="0" y="0" width="100%" height="100%"><feTurbulence type="fractalNoise" baseFrequency="0.85" numOctaves="2" seed="{seed + 9}" result="t"/>
      <feColorMatrix in="t" type="matrix" values="0 0 0 0 0.18  0 0 0 0 0.12  0 0 0 0 0.08  0 0 0 0.55 -0.12" result="g"/>
      <feComposite in="g" in2="SourceAlpha" operator="in" result="gi"/><feBlend in="gi" in2="SourceGraphic" mode="multiply"/></filter>
  </defs>'''

STYLE = f'''<style>.i{{fill:none;stroke:{INK};stroke-width:4;stroke-linecap:round;stroke-linejoin:round}}
  .t{{fill:none;stroke:{INK};stroke-width:2.2;stroke-linecap:round;stroke-linejoin:round;opacity:.75}}
  .hl{{fill:none;stroke:#fff8ec;stroke-width:3;stroke-linecap:round;opacity:.45}}
  .lava{{fill:none;stroke:#ff8a2a;stroke-width:3.4;stroke-linecap:round;stroke-linejoin:round}}
  .f{{fill:{INK}}}</style>'''

def W(d, mat): return f'<path d="{d}" fill="url(#{mat})"/>'
def I(d, cls="i"): return f'<path class="{cls}" d="{d}"/>'
def part(washes, inks, lava="", extra=""):
    """A part: washes under ink, lava glowing on top, paper grain over the lot."""
    return (f'<g filter="url(#paper)"><g filter="url(#wash)">{washes}</g>'
            f'<g filter="url(#glow)">{lava}</g><g filter="url(#ink)">{inks}</g>{extra}</g>')

# ------------------------------------------------------------------ Magmadad, 400 x 480, in five parts
# Pass 2: lumpy boulder silhouettes, a pear-shaped dad in a V-neck cardigan, crack networks instead of zigzags,
# and a shadow wash down the right side of every shape.
def SH(d, op=".38"): return f'<path d="{d}" fill="#1a1210" opacity="{op}"/>'
CRACK = lambda pts: "M" + "L".join(f"{x} {y}" for x, y in pts)

LEGS = part(
    W("M146 344C140 372 138 404 142 436L192 438C196 404 198 372 196 346Z", "rock") + W("M204 346C202 372 204 404 208 438L258 436C262 404 260 372 254 344Z", "rock")
    + SH("M180 350C186 380 186 410 184 436L192 438C196 404 198 372 196 346Z") + SH("M244 348C250 380 252 410 250 436L258 436C262 404 260 372 254 344Z")
    + W("M118 446C114 424 196 420 200 440C204 462 122 470 118 452Z", "slipper") + W("M200 440C204 420 286 424 282 446C282 470 200 462 200 448Z", "slipper")
    + W("M124 436C148 428 178 428 196 432L198 442C174 436 148 436 120 444Z", "pink") + W("M204 432C222 428 252 428 278 436L280 444C252 436 226 436 202 442Z", "pink")
    + SH("M150 458C170 464 190 460 200 448L200 456C186 470 150 470 130 462Z", ".25") + SH("M250 458C268 462 280 456 282 446L282 456C276 468 240 470 222 464Z", ".25"),
    I("M146 344C140 372 138 404 142 436M196 346C198 372 196 404 192 438M204 346C202 372 204 404 208 438M254 344C260 372 262 404 258 436")
    + I("M118 446C114 424 196 420 200 440C204 462 122 470 118 452ZM200 440C204 420 286 424 282 446C282 470 200 462 200 448Z")
    + I("M126 456c20 6 46 6 66-2M208 454c20 8 46 8 66 2", "t") + I("M152 362c-4 20-6 40-4 60", "hl"),
    lava=I(CRACK([(154, 360), (166, 372), (162, 390), (174, 402)]) + CRACK([(166, 372), (182, 368)]) + CRACK([(162, 390), (150, 400)])
           + CRACK([(240, 356), (230, 372), (238, 390), (226, 408)]) + CRACK([(230, 372), (216, 368)]) + CRACK([(238, 390), (250, 398)]), "lava"))

BODY = part(
    W("M146 176C112 182 92 220 88 272C84 320 98 352 132 366C170 378 230 378 268 366C302 352 316 320 312 272C308 220 288 182 254 176C226 168 174 168 146 176Z", "cardigan")
    + W("M164 176L200 286L236 176C222 170 178 170 164 176Z", "rock")
    + SH("M164 176L200 286L206 270L176 182Z", ".3")
    + SH("M256 178C290 186 308 222 312 272C316 320 302 352 268 366C286 340 294 300 290 262C286 222 274 196 256 178Z")
    + W("M92 330C120 356 280 356 308 330L304 360C276 382 124 382 96 360Z", "rib")
    + W("M112 288C130 282 152 282 168 290L166 330C150 336 128 336 112 330Z", "rib") + W("M234 290C250 282 272 282 290 288L290 330C272 336 250 336 236 330Z", "rib")
    + SH("M200 286L206 366L194 366Z", ".22"),
    I("M146 176C112 182 92 220 88 272C84 320 98 352 132 366C170 378 230 378 268 366C302 352 316 320 312 272C308 220 288 182 254 176C226 168 174 168 146 176Z")
    + I("M164 176L200 286L236 176M200 286V368") + I("M150 180L186 296M250 180L214 296", "t")
    + I("M112 288C130 282 152 282 168 290L166 330C150 336 128 336 112 330ZM234 290C250 282 272 282 290 288L290 330C272 336 250 336 236 330Z")
    + I("M96 346c40 18 168 18 208 0", "t") + "".join(I(f"M{x} {350 + abs(x - 200) // 40} v12", "t") for x in range(110, 300, 16))
    + "".join(f'<circle cx="{x}" cy="{y}" r="5.5" fill="#6f5a44" stroke="{INK}" stroke-width="2.4"/>' for x, y in ((193, 302), (193, 326), (193, 350)))
    + I("M104 240c-6 24-8 50-4 74M296 240c6 24 8 50 4 74", "t") + I("M120 206c12-12 26-20 38-24", "hl") + I("M210 300c6 14 8 30 6 50", "t"),
    lava=I(CRACK([(184, 190), (194, 212), (188, 232), (200, 256)]) + CRACK([(194, 212), (214, 206), (220, 190)]) + CRACK([(188, 232), (176, 228)])
           + CRACK([(200, 256), (212, 246)]), "lava"))

ARM_MUG = part(
    W("M150 184C116 192 98 230 92 272C88 296 88 312 92 320C104 330 128 330 140 320C140 300 142 276 150 252C158 230 166 210 172 196Z", "cardigan")
    + SH("M150 252C142 276 140 300 140 320C132 326 120 328 112 326C122 300 132 270 150 240Z", ".28")
    + W("M88 312C90 300 140 300 142 314L142 330C128 338 102 338 88 330Z", "rib")
    + W("M54 300h50v44c0 12-8 18-18 18h-14c-10 0-18-6-18-18z", "mug") + SH("M90 300h14v44c0 12-8 18-18 18h-4c8-6 8-14 8-22z", ".25") + W("M58 304h42v6H58z", "coffee")
    + W("M86 330C82 314 108 304 128 310C144 316 144 340 130 350C114 360 90 352 86 330Z", "rock") + SH("M128 310C144 316 144 340 130 350C122 354 114 354 108 352C126 344 132 326 128 310Z", ".35"),
    I("M150 184C116 192 98 230 92 272C88 296 88 312 92 320M140 320C140 300 142 276 150 252C158 230 166 210 172 196") + I("M88 312C90 300 140 300 142 314L142 330")
    + I("M54 300h50v44c0 12-8 18-18 18h-14c-10 0-18-6-18-18zM104 312c18 0 20 28 0 30") + I("M86 330C82 314 108 304 128 310C144 316 144 340 130 350C114 360 90 352 86 330Z")
    + I("M100 320c4 8 4 16 0 24M112 316c4 10 4 22 0 30", "t") + I("M70 290c-8-12 8-18-2-32M86 288c-8-12 8-18-2-32", "t")
    + I("M114 228c-6 20-10 44-12 66", "hl") + I("M60 314v24", "hl") + I("M118 262c10 4 20 4 28 0M110 288c12 4 22 4 30 0", "t"),
    lava=I(CRACK([(96, 336), (108, 334), (116, 344)]) + CRACK([(108, 334), (114, 322)]), "lava"))

ARM_SPATULA = part(
    W("M250 184C284 192 302 230 308 272C312 296 312 312 308 320C296 330 272 330 260 320C260 300 258 276 250 252C242 230 234 210 228 196Z", "cardigan")
    + SH("M284 196C300 216 306 244 308 272C312 296 312 312 308 320C302 324 296 326 288 326C298 296 298 252 284 196Z", ".32")
    + W("M258 314C260 300 310 300 312 312L312 330C298 338 272 338 258 330Z", "rib")
    + W("M322 392L360 384L372 440L334 448Z", "metal") + SH("M354 386L360 384L372 440L364 442Z", ".28")
    + W("M258 330C256 312 284 304 302 310C318 316 318 342 304 352C288 362 262 354 258 330Z", "rock") + SH("M302 310C318 316 318 342 304 352C298 354 292 356 286 354C302 344 306 326 302 310Z", ".35"),
    I("M250 184C284 192 302 230 308 272C312 296 312 312 308 320M260 320C260 300 258 276 250 252C242 230 234 210 228 196") + I("M258 314C260 300 310 300 312 312L312 330")
    + f'<path d="M296 336L330 396" stroke="url(#handle)" stroke-width="12" stroke-linecap="round"/>' + I("M296 336L330 396")
    + I("M322 392L360 384L372 440L334 448ZM338 402l6 32M350 400l6 32M362 398l4 26") + I("M258 330C256 312 284 304 302 310C318 316 318 342 304 352C288 362 262 354 258 330Z")
    + I("M270 318c4 8 4 18 0 26M284 314c4 10 4 22 0 32", "t") + I("M282 228c8 20 12 44 14 66", "hl") + I("M328 400l8 36", "hl")
    + I("M254 262c10 4 20 4 28 0M260 288c12 4 22 4 30 0", "t"),
    lava=I(CRACK([(272, 340), (286, 336), (292, 346)]) + CRACK([(286, 336), (290, 324)]), "lava"))

HEAD = part(
    W("M196 34C222 30 246 40 258 58C272 74 276 96 272 118C270 140 262 158 246 170C228 184 196 188 170 180C146 172 130 152 128 126C126 100 132 76 148 58C160 44 176 36 196 34Z", "rock")
    + W("M170 44c10-10 26-14 40-10-14 4-28 8-40 10z", "rock")
    + SH("M258 58C272 74 276 96 272 118C270 140 262 158 246 170C232 180 214 186 196 186C232 170 254 140 256 106C258 86 256 70 258 58Z")
    + W("M160 98C164 88 182 86 192 96C186 102 166 104 160 98ZM210 96C220 86 238 88 242 98C236 104 216 102 210 96Z", "slipper")
    + SH("M150 150C170 170 230 172 254 150C240 176 168 180 150 150Z", ".3"),
    I("M196 34C222 30 246 40 258 58C272 74 276 96 272 118C270 140 262 158 246 170C228 184 196 188 170 180C146 172 130 152 128 126C126 100 132 76 148 58C160 44 176 36 196 34Z")
    + '<circle cx="178" cy="98" r="4.5" fill="#2a1d16"/><circle cx="226" cy="98" r="4.5" fill="#2a1d16"/>'
    + I("M158 96C166 84 184 84 194 94M208 94C218 84 236 84 244 96") + I("M160 100C168 106 186 106 192 98M210 98C216 106 234 106 242 100", "t")
    + I("M156 80c10-6 26-6 34 0M212 80c8-6 24-6 34 0", "t") + I("M198 108c10 6 12 18 2 24") + I("M170 142C184 156 222 156 236 140") + I("M178 148c10 8 40 8 50 0", "t")
    + I("M146 72c12-20 34-30 56-30", "hl") + I("M138 118c0 18 8 34 20 44", "hl"),
    lava=I(CRACK([(140, 88), (154, 94), (156, 110), (146, 122)]) + CRACK([(154, 94), (166, 84)]) + CRACK([(250, 66), (240, 80), (246, 96)]) + CRACK([(240, 80), (226, 72)])
           + CRACK([(234, 168), (240, 156), (254, 154)]) + CRACK([(180, 46), (188, 58), (202, 56)]), "lava")
    + '<ellipse cx="160" cy="132" rx="9" ry="6" fill="#ff7a3a" opacity=".35"/><ellipse cx="246" cy="132" rx="9" ry="6" fill="#ff7a3a" opacity=".35"/>')

PARTS = {"legs": LEGS, "body": BODY, "arm-mug": ARM_MUG, "arm-spatula": ARM_SPATULA, "head": HEAD}

# ------------------------------------------------------------------ a magma pup, 200 x 170
PUP = part(
    W("M150 70C160 48 186 40 180 18C196 34 192 56 176 72C188 62 194 70 190 82C180 92 160 90 150 70Z", "flame")
    + W("M44 112C40 74 82 56 120 62C158 68 170 100 164 126C158 146 122 152 88 150C60 148 46 134 44 112Z", "rock")
    + W("M62 140l-4 22h20l2-18ZM132 142l2 20h20l-2-22Z", "rock")
    + W("M24 96C20 70 46 54 70 60C94 66 96 94 86 110C76 124 36 124 24 106Z", "rock")
    + W("M30 74C20 72 12 86 18 100C26 96 32 86 30 74ZM78 62C90 56 102 66 98 82C92 80 84 72 78 62Z", "rock"),
    I("M44 112C40 74 82 56 120 62C158 68 170 100 164 126C158 146 122 152 88 150C60 148 46 134 44 112Z")
    + I("M62 140l-4 22h20l2-18M132 142l2 20h20l-2-22") + I("M24 96C20 70 46 54 70 60C94 66 96 94 86 110C76 124 36 124 24 106Z")
    + I("M30 74C20 72 12 86 18 100C26 96 32 86 30 74ZM78 62C90 56 102 66 98 82C92 80 84 72 78 62Z")
    + I("M150 70C160 48 186 40 180 18C196 34 192 56 176 72C188 62 194 70 190 82C180 92 160 90 150 70Z", "t")
    + '<circle cx="44" cy="90" r="5" fill="#2a1d16"/><circle cx="66" cy="90" r="5" fill="#2a1d16"/><circle cx="45" cy="88" r="1.6" fill="#fff"/><circle cx="67" cy="88" r="1.6" fill="#fff"/>'
    + I("M48 106q8 6 16 0") + '<path d="M54 108c0 10 8 10 8 0z" fill="#e8708a" stroke="#2a1d16" stroke-width="2"/>' + I("M58 76c10-10 30-14 50-6", "hl"),
    lava=I("M96 80l10 14-6 14 12 10M130 96l12 4 6 14M70 130l12-6M40 74l6 6", "lava"))

# ------------------------------------------------------------------ the Molten Bore, 1220 x 680
def cave():
    import random
    rnd = random.Random(7)
    stal = ""
    x = -20
    while x < 1240:
        w = rnd.randint(40, 90); h = rnd.randint(50, 170)
        stal += f"M{x} 0L{x + w * 0.45:.0f} {h}L{x + w * 0.6:.0f} {h - 12}L{x + w} 0Z"
        x += w - rnd.randint(0, 20)
    embers = "".join(f'<circle cx="{rnd.randint(500, 1200)}" cy="{rnd.randint(80, 600)}" r="{rnd.choice((1.5, 2, 2.5, 3))}" fill="#ffcf6a" opacity="{rnd.choice((.5, .7, .9))}"/>' for _ in range(46))
    return f'''
  <defs>
    <linearGradient id="sky" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#1c1210"/><stop offset=".55" stop-color="#3e2016"/><stop offset="1" stop-color="#6a2c12"/></linearGradient>
    <linearGradient id="wallA" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#5a3c30"/><stop offset=".6" stop-color="#3a261e"/><stop offset="1" stop-color="#20140f"/></linearGradient>
    <linearGradient id="wallB" x1="1" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6e4634"/><stop offset=".6" stop-color="#432a20"/><stop offset="1" stop-color="#24160f"/></linearGradient>
    <linearGradient id="fall" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#fff0a0"/><stop offset=".35" stop-color="#ffb43a"/><stop offset="1" stop-color="#d8461a"/></linearGradient>
    <linearGradient id="river" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#ffd36a"/><stop offset=".5" stop-color="#ff8a2a"/><stop offset="1" stop-color="#b8380e"/></linearGradient>
    <linearGradient id="floor" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="#6a4a3a"/><stop offset=".25" stop-color="#4a3228"/><stop offset="1" stop-color="#241812"/></linearGradient>
    <radialGradient id="heat" cx="62%" cy="62%" r="60%"><stop offset="0" stop-color="#ff9a3a" stop-opacity=".55"/><stop offset="1" stop-color="#ff9a3a" stop-opacity="0"/></radialGradient>
  </defs>
  <rect width="1220" height="680" fill="url(#sky)"/>
  <g filter="url(#wash)">
    <path d="M0 0H1220V120C1100 170 1000 120 900 160S700 130 600 170 380 120 260 170 80 130 0 170Z" fill="url(#wallA)"/>
    <path d="{stal}" fill="#4a3026"/>
    <path d="{stal}" fill="none" stroke="#7a5442" stroke-width="3" opacity=".5"/>
    <path d="M0 150C60 170 120 230 150 330S170 520 110 680H0Z" fill="url(#wallB)"/>
    <path d="M1220 140C1150 170 1090 240 1080 330S1110 540 1180 680H1220Z" fill="url(#wallA)"/>
    <path d="M300 250C380 220 470 236 520 280S600 360 640 330 760 250 840 280 960 380 1010 340V470H300Z" fill="#3a241c" opacity=".9"/>
    <path d="M150 330C260 300 340 330 420 320S560 290 640 330V500H150Z" fill="#2c1c16" opacity=".85"/>
  </g>
  <rect width="1220" height="680" fill="url(#heat)"/>
  <g filter="url(#glow)">
    <path d="M690 236C700 226 740 224 754 236C760 250 748 262 752 290C756 330 746 360 760 400C770 430 750 452 758 474L700 474C708 440 690 420 698 380C704 340 690 300 698 270C702 254 686 248 690 236Z" fill="url(#fall)"/>
    <path d="M870 266C880 258 914 258 922 268C926 290 916 316 922 350C928 390 914 420 924 474L874 474C882 430 868 400 874 360C880 320 864 296 870 266Z" fill="url(#fall)"/>
    <path d="M436 296C444 290 462 290 470 298C472 330 462 360 470 400C476 430 464 450 472 474L438 474C444 440 432 420 438 380C442 350 430 320 436 296Z" fill="url(#fall)" opacity=".8"/>
    <path d="M700 300c10 20 8 60 0 90M890 320c8 20 6 50 0 80" stroke="#fff4b8" stroke-width="5" fill="none" opacity=".6"/>
    <path d="M300 470C420 452 520 488 640 470S860 448 980 468 1150 500 1220 480V540C1100 556 980 520 860 538S620 560 500 540 340 520 300 530Z" fill="url(#river)"/>
  </g>
  <g filter="url(#ink)" fill="none" stroke="#ffe08a" stroke-width="3" opacity=".55" stroke-linecap="round">
    <path d="M340 492c40-8 80-6 110 2M560 500c50-10 100-10 150 0M800 488c40-8 90-8 130 2M1000 498c40-6 80-4 120 4"/>
  </g>
  <g filter="url(#wash)">
    <path d="M520 260C560 200 620 190 640 240S630 360 610 420 560 480 520 470 500 330 520 260Z" fill="#2c1b14" opacity=".8"/>
    <path d="M980 250C1010 210 1060 220 1066 270S1050 400 1030 450 990 480 970 450 960 300 980 250Z" fill="#2c1b14" opacity=".8"/>
    <path d="M0 560C140 520 300 540 420 548S700 600 820 590 1060 560 1220 580V680H0Z" fill="url(#floor)"/>
    <path d="M40 600c60-14 140-16 220-6M520 610c80-10 160-10 240 0M300 640c60-10 120-10 180 0M860 620c60-8 120-8 200 4" stroke="#8a6450" stroke-width="5" fill="none" opacity=".6"/>
    <path d="M200 560c20-10 50-10 70 0M640 584c24-8 56-8 80 2M960 572c20-8 50-8 70 2" stroke="#ff9a4a" stroke-width="4" fill="none" opacity=".5"/>
  </g>
  <g filter="url(#ink)" fill="none" stroke="{INK}" stroke-width="3.2" stroke-linecap="round" opacity=".55">
    <path d="M0 170C80 130 260 170 380 120S600 170 700 130 900 160 1000 120 1220 120 1220 120"/>
    <path d="M150 330C170 420 160 540 110 680M1080 330C1080 440 1110 560 1180 680"/>
    <path d="M0 560C140 520 300 540 420 548S700 600 820 590 1060 560 1220 580"/>
  </g>
  {embers}
  <g filter="url(#glow)"><path d="M1080 520c10-20 30-20 34 0-8 10-26 10-34 0z" fill="url(#flame)"/><path d="M1060 540h76" stroke="{INK}" stroke-width="6"/></g>'''

def page(viewbox, w, h, body, seed=3):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{viewbox}" width="{w}" height="{h}">{defs(seed)}{STYLE}{body}</svg>'

def build():
    os.makedirs(OUT, exist_ok=True)
    jobs = []
    for name, body in PARTS.items(): jobs.append((f"magmadad-{name}", page("0 0 400 480", 800, 960, body), 800, 960))
    jobs.append(("magmadad-whole", page("0 0 400 480", 800, 960, "".join(PARTS[n] for n in ("legs", "body", "arm-mug", "arm-spatula", "head"))), 800, 960))
    jobs.append(("pup", page("0 0 200 170", 400, 340, PUP, seed=11), 400, 340))
    jobs.append(("molten-bore", page("0 0 1220 680", 1220, 680, cave(), seed=21), 1220, 680))
    from playwright.sync_api import sync_playwright
    with sync_playwright() as pw:
        br = pw.chromium.launch()
        for name, svg, w, h in jobs:
            p = os.path.join(OUT, name + ".svg"); open(p, "w").write(svg)
            pg = br.new_page(viewport={"width": w, "height": h})
            pg.set_content(f'<html><body style="margin:0;background:transparent">{svg}</body></html>')
            pg.locator("svg").screenshot(path=p[:-4] + ".png", omit_background=True)
            pg.close()
        br.close()
    print(len(jobs), "pilot pieces in", os.path.relpath(OUT, ROOT))

if __name__ == "__main__":
    build()
