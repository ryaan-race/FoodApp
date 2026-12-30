"""Writes every Deepu Kitchen logo file from one drawing.
Needs: pip install fonttools, and Playwright for the PNGs (brand/png.js)."""
import json, pathlib
from fontTools.ttLib import TTFont
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen

ROOT = pathlib.Path(__file__).resolve().parent.parent
HERE = ROOT / 'brand'
GREEN, YELLOW, RED, CREAM = '#0f2019', '#f7b91c', '#ef5a2a', '#fffdf4'
# In a 100 x 100 box. The flame has a real hole, so it works on any colour.
FLAME = 'M50 7C62 22 68 31 68 41A18 18 0 0 1 32 41C32 31 38 22 50 7ZM50 28C44 36 41 40 41 45A9 9 0 0 0 59 45C59 40 56 36 50 28Z'
BOWL = 'M8 55C22 60 34 62.5 50 62.5C66 62.5 78 60 92 55C91 72 80 83 64 86H36C20 83 9 72 8 55Z'
FOOT = 'M36.25 88.5H63.75A3.25 3.25 0 0 1 63.75 95H36.25A3.25 3.25 0 0 1 36.25 88.5Z'


def mark(bowl, flame=RED):
    return f'<path fill="{flame}" fill-rule="evenodd" d="{FLAME}"/><path fill="{bowl}" d="{BOWL}{FOOT}"/>'


def words(lines, size, x, top, lead):
    font = TTFont(ROOT / 'app/assets/fonts/AnekLatinCondensed-ExtraBold.ttf')
    glyphs, cmap, k = font.getGlyphSet(), font.getBestCmap(), size / font['head'].unitsPerEm
    pen, right = SVGPathPen(glyphs, ntos=lambda v: f'{v:.1f}'.rstrip('0').rstrip('.')), x
    for i, line in enumerate(lines):
        at = x
        for ch in line:
            glyph = glyphs[cmap[ord(ch)]]
            glyph.draw(TransformPen(pen, (k, 0, 0, -k, at, top + i * lead)))
            at += glyph.width * k
        right = max(right, at)
    return pen.getCommands(), right


def svg(w, h, body, extra=''):
    return f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {w:g} {h:g}"{extra}>{body}</svg>\n'


def icon(ground, bowl, radius):
    return svg(100, 100, f'<rect width="100" height="100" rx="{radius}" fill="{ground}"/><g transform="translate(17 16) scale(.66)">{mark(bowl)}</g>')


text, right = words(['Deepu', 'Kitchen'], 51, 112, 43, 51)
files = {
    HERE / 'icon.svg': icon(GREEN, YELLOW, 23),
    HERE / 'icon-square.svg': icon(GREEN, YELLOW, 0),
    HERE / 'mark.svg': svg(100, 100, mark(YELLOW)),
    HERE / 'logo-on-dark.svg': svg(round(right) + 2, 100, mark(YELLOW) + f'<path fill="{CREAM}" d="{text}"/>'),
    HERE / 'logo-on-light.svg': svg(round(right) + 2, 100, mark(GREEN) + f'<path fill="{GREEN}" d="{text}"/>'),
    ROOT / 'crm/public/icon.svg': icon(GREEN, YELLOW, 23),
    # The CRM tab has the colours the other way round, to tell the two apart.
    ROOT / 'crm/public/admin-icon.svg': icon(YELLOW, GREEN, 23),
    ROOT / 'app/android/app/src/main/res/drawable/launcher_foreground.xml': f'''<?xml version="1.0" encoding="utf-8"?>
<vector xmlns:android="http://schemas.android.com/apk/res/android"
    android:width="108dp" android:height="108dp"
    android:viewportWidth="108" android:viewportHeight="108">
    <group android:translateX="29" android:translateY="28.5" android:scaleX="0.5" android:scaleY="0.5">
        <path android:fillColor="{RED.upper()}" android:fillType="evenOdd" android:pathData="{FLAME}"/>
        <path android:fillColor="{YELLOW.upper()}" android:pathData="{BOWL}{FOOT}"/>
    </group>
</vector>
''',
}
for path, content in files.items():
    path.write_text(content)
