import 'package:isar/isar.dart';
import 'car_model.dart';

// Code Isar genere, fige : le generateur a ete retire du projet (il epinglait
// analyzer < 6). Ce fichier n'est plus regenere, il sert uniquement a relire
// l'ancienne base lors de la reprise des donnees.
part 'car_capture.isar_gen.dart';

@collection
class CarCapture {
  Id id = Isar.autoIncrement;

  final carModel = IsarLink<CarModel>();

  late String imagePath;
  
  late DateTime date;
  
  double? latitude;
  double? longitude;
  String? locationName;
  
  late double confidence;
  
  late String recognitionProvider; // "gemini", "openai", "mock", etc.
  
  late bool manuallyVerified;      // true si l'utilisateur a validé ou corrigé la détection
}
