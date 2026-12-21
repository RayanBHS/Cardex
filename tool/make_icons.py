"""Marque Cardex : la silhouette de shooting brake dessinee par Rayan, d'un seul
trait d'epaisseur constante aux angles arrondis.

Les sommets reprennent le dessin d'origine (repere 1080 x 1080, avant a
gauche) ; chaque angle est adouci par un conge. Meme geometrie que CardexMark
en Dart (lib/core/theme/cardex_logo.dart) : toute modification se fait des
deux cotes.

Usage, depuis la racine du projet :
    python tool/make_icons.py . icons      -> icones Android
    python tool/make_icons.py <dossier>    -> apercu logo_preview.png
"""
import math
import os
import sys

from PIL import Image, ImageDraw

# Sommets du dessin, de l'avant bas vers l'arriere bas.
VERTICES = [
    (166, 688), (70, 684), (64, 680),          # bas de caisse avant
    (80, 650), (72, 598), (78, 590),           # bouclier avant
    (150, 548),                                # nez
    (366, 515),                                # capot
    (530, 451), (565, 444), (597, 441), (612, 440),  # pare-brise
    (766, 446), (961, 469),                    # pavillon jusqu'au becquet
    (912, 490), (918, 497),                    # sous le becquet
    (960, 508), (978, 515), (1022, 545),       # lunette
    (1012, 578), (1016, 586), (1041, 603),     # hayon
    (1039, 650), (1030, 658), (968, 684),      # bouclier arriere
    (920, 684),                                # bas de caisse arriere
]
X0, Y0, X1, Y1 = 40.0, 420.0, 1070.0, 710.0   # cadre utile du dessin
W, H = X1 - X0, Y1 - Y0
STROKE = 18.0
FILLET = 26.0                  # rayon d'arrondi maximal des angles


def outline(steps=12):
    """Polyligne aux angles arrondis : chaque sommet interieur est remplace
    par une courbe de Bezier quadratique tangente aux deux segments."""
    pts = [VERTICES[0]]
    for i in range(1, len(VERTICES) - 1):
        p, v, n = VERTICES[i - 1], VERTICES[i], VERTICES[i + 1]
        d1, d2 = math.dist(p, v), math.dist(v, n)
        r = min(FILLET, d1 / 2, d2 / 2)
        a = (v[0] + (p[0] - v[0]) * r / d1, v[1] + (p[1] - v[1]) * r / d1)
        b = (v[0] + (n[0] - v[0]) * r / d2, v[1] + (n[1] - v[1]) * r / d2)
        pts.append(a)
        for s in range(1, steps + 1):
            t = s / steps
            m = 1 - t
            pts.append((m * m * a[0] + 2 * m * t * v[0] + t * t * b[0],
                        m * m * a[1] + 2 * m * t * v[1] + t * t * b[1]))
    pts.append(VERTICES[-1])
    return pts


def render(size, mark_width, fg=(255, 255, 255, 255), bg=(0, 0, 0, 255), ss=4, weight=1.0):
    """`weight` epaissit le trait pour les petites tailles."""
    big = size * ss
    img = Image.new('RGBA', (big, big), bg)
    d = ImageDraw.Draw(img)
    k = mark_width * big / W
    ox, oy = (big - W * k) / 2, (big - H * k) / 2
    T = lambda p: (ox + (p[0] - X0) * k, oy + (p[1] - Y0) * k)
    r = STROKE * weight * k / 2
    # Trait d'epaisseur constante : disques jointifs le long du contour.
    pts = [T(p) for p in outline()]
    for (x1, y1), (x2, y2) in zip(pts, pts[1:]):
        n = max(1, int(math.dist((x1, y1), (x2, y2)) / (r * 0.15)))
        for i in range(n + 1):
            x, y = x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n
            d.ellipse([x - r, y - r, x + r, y + r], fill=fg)
    return img.resize((size, size), Image.LANCZOS)


if __name__ == '__main__':
    out = sys.argv[1]
    mode = sys.argv[2] if len(sys.argv) > 2 else 'preview'
    if mode == 'preview':
        render(512, 0.84).save(os.path.join(out, 'logo_preview.png'))
    else:
        res = os.path.join(out, 'android', 'app', 'src', 'main', 'res')
        for folder, px in {'mdpi': 48, 'hdpi': 72, 'xhdpi': 96, 'xxhdpi': 144, 'xxxhdpi': 192}.items():
            render(px, 0.72, weight=2.3).save(os.path.join(res, f'mipmap-{folder}', 'ic_launcher.png'))
        clear = (0, 0, 0, 0)
        # Icone adaptative (Android 8+) : premier plan sur une toile de 108 dp
        # dont seuls les 66 dp centraux sont surs ; le fond noir est une couleur.
        for folder, px in {'mdpi': 108, 'hdpi': 162, 'xhdpi': 216, 'xxhdpi': 324, 'xxxhdpi': 432}.items():
            render(px, 0.52, bg=clear, weight=2.3).save(os.path.join(res, f'mipmap-{folder}', 'ic_launcher_foreground.png'))
        os.makedirs(os.path.join(res, 'mipmap-anydpi-v26'), exist_ok=True)
        with open(os.path.join(res, 'mipmap-anydpi-v26', 'ic_launcher.xml'), 'w', encoding='utf-8') as f:
            f.write('''<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@android:color/black" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
    <monochrome android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
''')
        # Android 12+ : l'icone de splash est rognee en cercle aux 2/3.
        render(432, 0.58, bg=clear, weight=1.3).save(os.path.join(res, 'drawable-nodpi', 'splash_mark.png'))
        render(288, 0.86, bg=clear, weight=1.3).save(os.path.join(res, 'drawable-nodpi', 'launch_mark.png'))
        print('icones ecrites')
