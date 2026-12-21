import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// Modèles de voitures.
@DataClassName('CarModelRow')
class CarModelRows extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// `marque_modele` en minuscules : identifie un modèle de façon stable.
  TextColumn get uniqueKey => text().unique()();

  TextColumn get brand => text()();
  TextColumn get model => text()();
}

/// Photos rattachées à un modèle.
@DataClassName('CarCaptureRow')
class CarCaptureRows extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Suppression en cascade : une capture sans modèle n'a pas de sens.
  IntColumn get carModelId =>
      integer().references(CarModelRows, #id, onDelete: KeyAction.cascade)();

  TextColumn get imagePath => text()();
  DateTimeColumn get date => dateTime()();
  RealColumn get latitude => real().nullable()();
  RealColumn get longitude => real().nullable()();
  TextColumn get locationName => text().nullable()();
  RealColumn get confidence => real()();
  TextColumn get recognitionProvider => text()();
  BoolColumn get manuallyVerified => boolean()();
}

/// Base locale de la collection.
///
/// Remplace Isar, dont le générateur épinglait `analyzer < 6` et bloquait
/// désormais toute autre génération de code dans le projet. SQLite est ici
/// piloté par Drift : requêtes typées, index réels, et une base testable en
/// mémoire sans télécharger de bibliothèque native.
@DriftDatabase(tables: [CarModelRows, CarCaptureRows])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'cardex'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        beforeOpen: (details) async {
          // Sans cela SQLite ignore les cles etrangeres, donc la cascade.
          await customStatement('PRAGMA foreign_keys = ON');
          await customStatement(
              'CREATE TABLE IF NOT EXISTS capture_metadata (capture_id INTEGER PRIMARY KEY REFERENCES car_capture_rows(id) ON DELETE CASCADE, favorite INTEGER NOT NULL DEFAULT 0, tags TEXT NOT NULL DEFAULT "[]", album TEXT NOT NULL DEFAULT "", trashed INTEGER NOT NULL DEFAULT 0)');
          await customStatement(
              'CREATE INDEX IF NOT EXISTS captures_date ON car_capture_rows(date DESC, id DESC)');
          await customStatement(
              'CREATE INDEX IF NOT EXISTS captures_model ON car_capture_rows(car_model_id)');
        },
      );
}
