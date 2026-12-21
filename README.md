# CARDEX

Application Flutter de collection automobile : capture, reconnaissance IA, galerie, carte et sauvegardes.

## Télécharger Cardex

Les versions Android ARM64 et leurs notes de mise à jour sont disponibles sur [GitHub Releases](https://github.com/RayanBHS/Cardex/releases/latest). Sur ton téléphone, télécharge et ouvre le fichier `.apk` pour installer la nouvelle version. Android accepte la mise à jour sur place si les deux versions ont la même signature.

## Architecture

- `lib/core/` : services, modèles, repositories et base SQLite avec Drift.
- `lib/features/` : écrans et parcours utilisateur, avec Riverpod.
- Isar sert uniquement à reprendre les données des anciennes installations.
- Les clés API sont conservées dans `flutter_secure_storage`.

## Développement

Les projets natifs sont déjà inclus. Avec Flutter installé :

```sh
flutter pub get
dart run build_runner build --delete-conflicting-outputs
flutter analyze
flutter test
flutter run
```

## Sauvegardes

L'export local et Google Drive utilisent une archive ZIP contenant le manifeste et les photos disponibles. Télécharger le ZIP depuis Drive puis utiliser l'import local pour restaurer. Les anciens manifestes JSON restent acceptés, mais ne contiennent pas les photos.

## Signature Android

Créer le fichier privé `android/key.properties` (ignoré par Git) :

```properties
storeFile=C:/chemin/prive/upload.jks
storePassword=VOTRE_MOT_DE_PASSE
keyAlias=upload
keyPassword=VOTRE_MOT_DE_PASSE
```

Ne pas publier ce fichier ni le keystore. Sans cette configuration, la release reste non signée ; elle n'utilise jamais la clé de débogage. L'identifiant actuel `com.example.cardex` doit être choisi définitivement avant une première publication, en cohérence avec la configuration OAuth.

## Évolutions de la collection

Consulter [le guide des nouvelles fonctions](docs/collection-features.md) pour les albums, favoris, imports multiples, objectifs, corbeille, partage et restauration Drive.

## Ressources tierces

- La police Red Hat Display est distribuée sous [SIL Open Font License 1.1](fonts/OFL.txt).
- Une partie des logos provient de [car-logos-dataset](https://github.com/filippofilip95/car-logos-dataset), sous [licence MIT](assets/logos/LICENSE.txt). Les logos restent la propriété de leurs marques respectives.
