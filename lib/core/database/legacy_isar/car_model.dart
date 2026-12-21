import 'package:isar/isar.dart';
import 'car_capture.dart';

// Code Isar genere, fige : voir car_capture.dart.
part 'car_model.isar_gen.dart';

@collection
class CarModel {
  Id id = Isar.autoIncrement;

  @Index(unique: true, replace: true)
  late String uniqueKey; // format: "brand_model" en minuscules/sans espaces (ex: "bmw_m3")

  @Index()
  late String brand;

  @Index()
  late String model;

  @Backlink(to: 'carModel')
  final captures = IsarLinks<CarCapture>();
}
