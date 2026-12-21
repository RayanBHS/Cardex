"""Telecharge les logos du jeu car-logos-dataset pour les marques connues de
Cardex, les reencode (PNG 128 px, fond transparent conserve) et ecrit la
table Dart des logos embarques.

Usage, depuis la racine du projet (data.json du jeu de logos dans <dossier>) :
    python tool/fetch_logos.py . <dossier>
"""
import io
import json
import os
import re
import sys
import urllib.request

from PIL import Image

root, work = sys.argv[1], sys.argv[2]
data = json.load(open(os.path.join(work, 'data.json'), encoding='utf-8'))

src = open(os.path.join(root, 'lib/core/database/brands_database.dart'), encoding='utf-8').read()
names = re.findall(r"BrandInfo\(name: '((?:[^'\\]|\\.)*)'", src)
names = [n.replace("\\'", "'") for n in names]


def key(s):
    s = s.lower().replace('&', 'and')
    return re.sub(r'[^a-z0-9]', '', s)


by_key = {key(d['name']): d for d in data}
by_key.update({key(d['slug']): d for d in data})
# Noms differents entre Cardex et le jeu de logos.
ALIASES = {'mercedes': 'mercedesbenz'}
for a, target in ALIASES.items():
    if target in by_key:
        by_key[a] = by_key[target]

out_dir = os.path.join(root, 'assets', 'logos')
os.makedirs(out_dir, exist_ok=True)
mapping = {}
for n in names:
    d = by_key.get(key(n))
    if not d:
        continue
    slug = re.sub(r'[^a-z0-9\-]', '', d['slug'].lower())
    dest = os.path.join(out_dir, slug + '.png')
    if not os.path.exists(dest):
        try:
            raw = urllib.request.urlopen(d['image']['thumb'], timeout=30).read()
            img = Image.open(io.BytesIO(raw)).convert('RGBA')
            img.thumbnail((128, 128), Image.LANCZOS)
            img.save(dest, optimize=True)
        except Exception as e:  # logo absent ou illisible : la marque garde le repli
            print('skip', n, e)
            continue
    mapping[n] = slug

lines = ',\n'.join(f"  '{k.replace(chr(39), chr(92) + chr(39))}': '{v}'" for k, v in sorted(mapping.items()))
dart = f"""// GENERE par tool/fetch_logos.py : ne pas modifier a la main.
//
// Logos embarques, tires de car-logos-dataset (collection sous licence MIT ;
// chaque logo reste la propriete de sa marque). Les marques absentes gardent
// leur logo en ligne, mis en cache, puis leur initiale.

/// Nom de marque -> fichier assets/logos/<slug>.png.
const Map<String, String> kBundledLogos = {{
{lines},
}};
"""
open(os.path.join(root, 'lib/core/database/bundled_logos.dart'), 'w', encoding='utf-8', newline='').write(dart)
print(len(names), 'marques,', len(mapping), 'logos embarques')
