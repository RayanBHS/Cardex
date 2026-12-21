# Caméra photo Android — 1.0.7

L'interface Flutter conserve ses commandes et sa direction artistique. Sur
Android, un pilote Camera2 dédié remplace le choix d'une résolution à partir
des profils vidéo du composant précédent. Les autres plateformes conservent
le composant caméra existant.

## Objectifs

Le catalogue interroge les caméras accessibles et les identifiants physiques
des groupes logiques. Le rapport optique est estimé à partir de la focale et de
la largeur du capteur, relativement au grand-angle. Les valeurs proches de
0,5/0,6/1/2/3/5/10 sont normalisées pour l'affichage. Aucun identifiant de capteur
Samsung n'est codé en dur.

Au changement de palier optique disponible, la caméra correspondante est
ouverte et le zoom numérique est relatif à cet objectif : une demande 5× sur
un objectif optique 5× utilise un zoom numérique 1×. Les caméras physiques qui
ne sont pas directement ouvrables sont ciblées via les OutputConfiguration du
groupe logique. Les combinaisons refusées sont signalées, puis la configuration
précédente est rétablie.

## Résolutions

Le menu propose les dimensions JPEG réellement annoncées par l'objectif,
y compris les sorties haute résolution et, à partir d'Android 12, la carte
de configuration maximale lorsqu'elle existe. Les sorties de ce dernier mode
utilisent SENSOR_PIXEL_MODE_MAXIMUM_RESOLUTION pour le JPEG.

Le mode 200 Mpx n'est ni inventé ni obtenu par agrandissement : il est proposé
si le système l'annonce à cette application. Les capacités exposées ne suffisent
pas à garantir toutes les combinaisons de session ; les refus sont gérés.
Sans test sur le téléphone, la présence effective de 200 Mpx ou de chaque
objectif sur un S24 Ultra donné reste à confirmer.

Depuis 1.0.8, le choix présente au maximum trois paliers photo utiles : autour
de 12 Mpx, un palier intermédiaire et la résolution maximale disponible. Les
variantes JPEG voisines et les petites définitions ne remplissent plus le menu.
Si aucun mode 12 Mpx n'est disponible, seule la meilleure résolution native
inférieure est conservée, sans agrandissement artificiel. Un recadrage
carré ou 16:9 réduit les pixels de la photo finale. Sur Android 9+, le recadrage
utilise le décodeur natif ; si le fichier a déjà le bon format après orientation
EXIF, il est conservé sans décodage complet ni réencodage.

## Interface et orientation

Flash, cadrage, résolution et choix de l'objectif ouvrent des menus. Le choix
n'est appliqué qu'à la sélection d'une ligne. Le format et l'orientation sont
figés au déclenchement pour le traitement de cette photo.

La caméra autorise portrait et les deux paysages. Le viseur et les proportions
s'adaptent, les commandes passent sur le côté en paysage. La texture Android
applique déjà la rotation du capteur et le miroir de la caméra avant ; le viseur
ne compense que la rotation de l'écran. Un seul ajustement proportionnel recadre
l'aperçu sans l'étirer. Le
JPEG reçoit sa propre orientation de capture. Les écrans d'import/validation
et le reste de l'application retrouvent le portrait.

## Vérification sur appareil

Les tests sur ordinateur simulent les capacités et le canal Android : sélection
3×/5×, dimensions/mode maximal, absence d'un faux mode 200 Mpx, menus, échec de
configuration avec restauration, cadrage paysage et absence de débordement.
La compilation contrôle le Kotlin, sans valider les capteurs du téléphone.

Un test d'intégration a également réussi sur l'émulateur Android Pixel configuré
avec une caméra simulée : aperçu Camera2, capture d'un JPEG aux dimensions
demandées, réduction native pour l'IA sans modifier l'original, dimensions lues
sans décodage complet, recadrage carré et rotation/miroir comparés au traitement
de référence, fermeture et réouverture de la caméra. Journal :
`build/qa/photo-camera-native.log`. Les 173 tests de régression passent,
y compris le verrouillage du déclencheur pendant l'ouverture d'un objectif.

Les aperçus de validation et du studio lisent les en-têtes pour déterminer les
dimensions. Sur Android 9+, la préparation pour l'IA et l'édition d'image passent
par le décodeur natif ; le studio limite aussi le décodage de son aperçu. Cela
évite de charger une image de 200 Mpx en mémoire Dart uniquement pour l'afficher
ou préparer une petite copie pour l'IA. Le fichier conservé dans la collection
garde sa résolution, sous réserve du cadrage choisi.

Pour le prochain essai sur le S24 Ultra : vérifier en bonne lumière 0,6×, 1×,
3× et 5× en masquant successivement chaque objectif ; consulter les dimensions
des JPEG pour chaque résolution proposée en 3:4, puis tester 1:1 et 16:9 ;
tourner dans les deux paysages ; refuser puis autoriser la permission ; faire
un aller-retour en arrière-plan. Vérifier aussi mise au point et flash.

Sources de conception :

- [Android, multi-caméra](https://developer.android.com/media/camera/camera2/multi-camera)
- [CameraCharacteristics](https://developer.android.com/reference/android/hardware/camera2/CameraCharacteristics)
- [ImageDecoder](https://developer.android.com/reference/android/graphics/ImageDecoder)
