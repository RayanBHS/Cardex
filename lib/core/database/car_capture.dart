import 'car_model.dart';

/// Photo de voiture prise ou importée par l'utilisateur.
///
/// Objet de domaine simple, sans dépendance à la base. Le modèle associé est un
/// [CarModel] directement porté par la capture : là où la version précédente
/// exposait un lien à charger explicitement, la valeur est ici toujours
/// présente dès que le repository l'a résolue.
class CarCapture {
  /// Identifiant en base. `0` pour une capture pas encore enregistrée.
  int id;
  bool favorite = false;
  List<String> tags = [];
  String album = '';
  bool trashed = false;

  /// Modèle reconnu, résolu par le repository.
  CarModel? carModel;

  /// Chemin local du fichier, ou URL pour une illustration du simulateur.
  late String imagePath;

  late DateTime date;

  double? latitude;
  double? longitude;
  String? locationName;

  late double confidence;

  /// Fournisseur ayant produit l'identification (`gemini`, `openai`, `mock`…).
  late String recognitionProvider;

  /// Vrai si l'utilisateur a validé ou corrigé la détection.
  late bool manuallyVerified;

  CarCapture({this.id = 0, this.carModel});
}
