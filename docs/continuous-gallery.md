# Galerie continue et miniatures Android — 1.0.5

Toute la collection est accessible dans une seule galerie, sans limite de 60
photos et sans bouton « Afficher la suite ». La recherche porte aussi sur toute
la collection. Les données sont chargées sans plafond ; les images et cellules
ne sont matérialisées qu'au voisinage de l'écran.

La chronologie utilise un seul SliverVariedExtentList, dates comprises. Les
hauteurs des lignes sont connues avant leur construction, ce qui permet de
calculer les positions lointaines sans créer les cellules intermédiaires. L'index
de dates est reconstruit seulement lorsque la liste change. Les proportions,
espacements, police et effets de verre existants sont conservés.

Android génère désormais les miniatures avec ImageDecoder (Android 9+) et un
décodage échantillonné BitmapFactory sur Android 7/8. Le travail s'exécute sur
deux threads natifs, avec une sortie JPEG de 768 pixels au maximum et correction
de l'orientation. Le décodage natif Android prend en charge les formats pris en
charge par le système, dont HEIF sur les appareils compatibles.

Le planificateur Dart donne priorité aux cellules visibles, mutualise les
demandes identiques et annule les tâches non démarrées lorsque les cellules
sortent de l'écran. Les lectures du cache disque contournent la file de décodage.
Les nouvelles captures préparent leur miniature avant la fin de l'enregistrement.
Les autres plateformes conservent leur décodeur en arrière-plan.

Le cache mémoire de chemins est borné et le cache disque est entretenu au repos
par budget de stockage (256 Mio), plutôt que par un plafond de 400 photos. Cela
ne limite ni le nombre de photos enregistrées ni les photos consultables.

## Vérifications et limites

- Tests de 10 000 captures, sur une journée et sur 10 000 journées : dernière
  capture accessible et ouvrable, nombre de cellules construites borné au
  voisinage de l'écran, absence de bouton de pagination.
- Tests du planificateur : cache indépendant des décodeurs occupés, annulation
  hors écran, priorité au visible et mutualisation d'un décodage.
- Les tests de protocole natif utilisent un canal simulé sur ordinateur. La
  compilation Android vérifie le code Kotlin ; elle ne remplace pas les essais
  de décodage JPEG/HEIF/orientation sur téléphone.
- Aucun téléphone n'était connecté au moment des vérifications. Les images par
  seconde, la mémoire maximale et la chauffe du S24 Ultra restent à mesurer sur
  l'appareil, avec ses vraies photos, cache froid puis cache chaud.

Flutter est conservé : aucune mesure disponible ne démontre une limite du moteur.
Le changement porte sur la galerie, les files de travail et le décodage Android.
