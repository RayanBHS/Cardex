# Carte et fluidité — 1.0.4

Les groupes affichent leur photo la plus récente, sans compteur. Le regroupement
utilise la distance à l'écran, y compris entre cellules voisines. Un appui zoome
et écarte les photos en cercle. Les captures aux coordonnées identiques restent
accessibles au zoom maximal. Au-delà de huit photos, les flèches permettent de
parcourir toutes les captures sans remplir l'écran. Déplacer la carte ou toucher
le fond referme le groupe. Les filtres conservent leur fonctionnement.

Optimisations appliquées :

- Mise à jour des groupes isolée du reste de l'écran, limitée à une fois par
  100 ms pendant les gestes ; les marqueurs existants suivent la carte à chaque
  image. Les photos hors champ ne créent pas de marqueur.
- Tri des captures seulement lorsque les données changent.
- Galerie en véritables grilles défilantes : les cellules hors écran ne sont
  plus toutes construites par une grille imbriquée de hauteur automatique.
- Les petites photos attendent leur miniature au lieu de décoder l'original
  puis la miniature. Leur requête est conservée et les tailles de décodage sont
  regroupées pour éviter de multiplier les entrées du cache pendant l'animation.
- L'animation du dock reconstruit le dock seul.

Validation automatisée : regroupement aux frontières des cellules, exclusion
hors champ, cas de 10 000 photos, photo la plus récente, zoom, séparation sans
chevauchement, accès aux dernières photos et repli après déplacement.

Les durées d'un test sur ordinateur ne mesurent pas les images par seconde sur
le téléphone. Une validation sur le S24 Ultra reste nécessaire, notamment avec
ses vraies photos et une grande collection, cache froid puis cache chaud.

## Mise à jour Android

Le précédent APK ARM64 avait le versionCode 2001. Les versions suivantes doivent
conserver `com.example.cardex`, la même clé et un versionCode supérieur au dernier
APK installé (2003 pour cette version). Le numéro est enregistré dans pubspec.yaml.
La version locale historique était signée avec la clé Android de développement :
la réutiliser pour ces mises à jour locales, sans modifier la configuration de
signature de production. Générer une release pour android-arm64 puis signer le
fichier livré séparément. Vérifier le certificat et le versionCode du résultat.
