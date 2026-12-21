import 'car_capture.dart';

/// Modèle de voiture de la collection.
///
/// Objet de domaine simple, sans dépendance à la base : la persistance est
/// assurée par Drift ([AppDatabase]) et traduite par `CollectionRepository`.
class CarModel {
  /// Identifiant en base. `0` pour un modèle pas encore enregistré.
  int id;

  /// Format `marque_modele` en minuscules, espaces remplacés (ex. `bmw_m3`).
  late String uniqueKey;

  late String brand;

  late String model;

  /// Captures rattachées, quand l'appelant les a demandées.
  List<CarCapture> captures;

  CarModel({this.id = 0, List<CarCapture>? captures})
      : captures = captures ?? <CarCapture>[];
}
