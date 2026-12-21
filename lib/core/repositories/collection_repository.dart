import 'dart:io';
import 'dart:convert';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';

import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../database/app_database.dart';
import '../database/brands_database.dart';
import '../database/car_capture.dart';
import '../database/car_model.dart';
import '../database/database_provider.dart';
import '../services/car_specs_service.dart';
import '../services/card_collector_cache.dart';
import '../services/thumbnail_service.dart';

/// Normalise le nom de la marque pour regrouper les sous-marques sous le nom principal
String normalizeBrand(String brand) {
  final clean = brand.trim();
  final lower = clean.toLowerCase();

  if (lower == 'mercedes' ||
      lower == 'mercedes-benz' ||
      lower == 'mercedes benz' ||
      lower == 'mercedes-amg' ||
      lower == 'mercedes amg' ||
      lower == 'mercedes-maybach' ||
      lower == 'mercedes maybach' ||
      lower == 'amg') {
    return 'Mercedes';
  }

  return clean;
}

/// Clé stable d'un modèle, à partir de sa marque et de son nom.
String buildModelUniqueKey(String brand, String model) =>
    '${normalizeBrand(brand)}_${model.trim()}'
        .toLowerCase()
        .replaceAll(' ', '_');

class CollectionRepository {
  final AppDatabase _db;

  CollectionRepository(this._db);

  // --- Conversions ---

  CarModel _toModel(CarModelRow row, {List<CarCapture>? captures}) {
    return CarModel(id: row.id, captures: captures)
      ..uniqueKey = row.uniqueKey
      ..brand = row.brand
      ..model = row.model;
  }

  CarCapture _toCapture(CarCaptureRow row, CarModel? model) {
    return CarCapture(id: row.id, carModel: model)
      ..imagePath = row.imagePath
      ..date = row.date
      ..latitude = row.latitude
      ..longitude = row.longitude
      ..locationName = row.locationName
      ..confidence = row.confidence
      ..recognitionProvider = row.recognitionProvider
      ..manuallyVerified = row.manuallyVerified;
  }

  /// Captures triées par date, chacune avec son modèle.
  ///
  /// Une seule jointure : la version précédente lisait les captures puis
  /// résolvait le lien de chacune, soit une requête par capture.
  Future<List<CarCapture>> _capturesWithModels({
    Expression<bool> Function(CarCaptureRows c, CarModelRows m)? where,
    bool includeTrash = false,
    int? limit,
    int offset = 0,
  }) async {
    final query = _db.select(_db.carCaptureRows).join([
      innerJoin(
        _db.carModelRows,
        _db.carModelRows.id.equalsExp(_db.carCaptureRows.carModelId),
      ),
    ]);
    if (where != null) {
      query.where(where(_db.carCaptureRows, _db.carModelRows));
    }
    if (!includeTrash) {
      query.where(const CustomExpression<bool>(
          'car_capture_rows.id NOT IN (SELECT capture_id FROM capture_metadata WHERE trashed = 1)'));
    }
    query.orderBy([
      OrderingTerm.desc(_db.carCaptureRows.date),
      OrderingTerm.desc(_db.carCaptureRows.id)
    ]);
    if (limit != null) query.limit(limit, offset: offset);

    final rows = await query.get();
    final captures = rows
        .map((row) => _toCapture(
              row.readTable(_db.carCaptureRows),
              _toModel(row.readTable(_db.carModelRows)),
            ))
        .toList();
    if (captures.isNotEmpty) {
      final ids = captures.map((c) => c.id).join(',');
      final metadata = await _db
          .customSelect(
              'SELECT * FROM capture_metadata WHERE capture_id IN ($ids)')
          .get();
      final byId = {for (final c in captures) c.id: c};
      for (final row in metadata) {
        final c = byId[row.read<int>('capture_id')]!;
        c.favorite = row.read<int>('favorite') == 1;
        c.tags = (jsonDecode(row.read<String>('tags')) as List<dynamic>)
            .cast<String>();
        c.album = row.read<String>('album');
        c.trashed = row.read<int>('trashed') == 1;
      }
    }
    return captures;
  }

  Future<List<CarCapture>> getLibrary() =>
      _capturesWithModels(includeTrash: true);

  Future<void> saveOrganization(CarCapture capture) async {
    await _db.customStatement(
        'INSERT OR REPLACE INTO capture_metadata (capture_id, favorite, tags, album, trashed) VALUES (?, ?, ?, ?, ?)',
        [
          capture.id,
          capture.favorite ? 1 : 0,
          jsonEncode(capture.tags),
          capture.album,
          capture.trashed ? 1 : 0
        ]);
  }

  Future<void> moveToTrash(CarCapture capture) async {
    capture.trashed = true;
    await saveOrganization(capture);
  }

  // --- CAPTURES ---

  /// Récupère toutes les captures triées par date (les plus récentes en premier),
  /// avec leur modèle.
  Future<List<CarCapture>> getAllCaptures() => _capturesWithModels();

  /// Récupère une capture par son ID
  Future<CarCapture?> getCaptureById(int id) async {
    final captures =
        await _capturesWithModels(where: (c, m) => c.id.equals(id));
    return captures.isEmpty ? null : captures.first;
  }

  /// Recherche des captures par marque, modèle ou localisation.
  ///
  /// Le filtrage est fait par SQLite, au lieu de charger toute la collection en
  /// mémoire pour la parcourir.
  Future<List<CarCapture>> searchCaptures(String query,
      {int? limit, int offset = 0}) async {
    final normalized = query.toLowerCase().trim();
    if (normalized.isEmpty) {
      return _capturesWithModels(limit: limit, offset: offset);
    }

    final pattern = '%$normalized%';
    return _capturesWithModels(
      limit: limit,
      offset: offset,
      where: (c, m) =>
          m.brand.lower().like(pattern) |
          m.model.lower().like(pattern) |
          c.locationName.lower().like(pattern),
    );
  }

  /// Trouve ou crée le modèle correspondant, et renvoie son identifiant.
  Future<int> _ensureModel(String brand, String model) async {
    final cleanBrand = normalizeBrand(brand);
    final cleanModel = model.trim();
    final uniqueKey = buildModelUniqueKey(brand, model);

    final existing = await (_db.select(_db.carModelRows)
          ..where((m) => m.uniqueKey.equals(uniqueKey)))
        .getSingleOrNull();
    if (existing != null) return existing.id;

    return _db.into(_db.carModelRows).insert(
          CarModelRowsCompanion.insert(
            uniqueKey: uniqueKey,
            brand: cleanBrand,
            model: cleanModel,
          ),
        );
  }

  /// Supprime un modèle devenu orphelin, ainsi que sa fiche technique en cache.
  Future<void> _deleteModelIfUnused(int modelId) async {
    final remaining = await (_db.select(_db.carCaptureRows)
          ..where((c) => c.carModelId.equals(modelId))
          ..limit(1))
        .getSingleOrNull();
    if (remaining != null) return;

    final model = await (_db.select(_db.carModelRows)
          ..where((m) => m.id.equals(modelId)))
        .getSingleOrNull();
    if (model == null) return;

    await (_db.delete(_db.carModelRows)..where((m) => m.id.equals(modelId)))
        .go();
    await CarSpecsService.clearCachedSpecs(
        brand: model.brand, model: model.model);
  }

  /// Ajoute une capture en l'associant à un modèle existant ou nouvellement créé
  Future<CarCapture> addCapture({
    required String brand,
    required String model,
    required String imagePath,
    required double confidence,
    required String recognitionProvider,
    required bool manuallyVerified,
    double? latitude,
    double? longitude,
    String? locationName,
  }) async {
    final date = DateTime.now();

    final id = await _db.transaction(() async {
      final modelId = await _ensureModel(brand, model);
      return _db.into(_db.carCaptureRows).insert(
            CarCaptureRowsCompanion.insert(
              carModelId: modelId,
              imagePath: imagePath,
              date: date,
              latitude: Value(latitude),
              longitude: Value(longitude),
              locationName: Value(locationName),
              confidence: confidence,
              recognitionProvider: recognitionProvider,
              manuallyVerified: manuallyVerified,
            ),
          );
    });

    return (await getCaptureById(id))!;
  }

  /// Supprime une capture, son fichier image, sa carte collector en cache,
  /// et le modèle s'il devient orphelin.
  Future<void> deleteCapture(int captureId) async {
    await CardCollectorCache.deleteCachedCard(captureId);

    final capture = await (_db.select(_db.carCaptureRows)
          ..where((c) => c.id.equals(captureId)))
        .getSingleOrNull();
    if (capture == null) return;

    if (!capture.imagePath.startsWith('http')) {
      await ThumbnailService.deleteForImage(capture.imagePath);
    }
    // Libère l'espace disque : le fichier n'appartient qu'à cette capture.
    try {
      final file = File(capture.imagePath);
      if (await file.exists()) {
        final root = await getApplicationDocumentsDirectory();
        final resolved = await file.resolveSymbolicLinks();
        if (path.isWithin(await root.resolveSymbolicLinks(), resolved)) {
          await file.delete();
        }
      }
    } catch (_) {}

    await (_db.delete(_db.carCaptureRows)..where((c) => c.id.equals(captureId)))
        .go();
    await _deleteModelIfUnused(capture.carModelId);
  }

  /// Modifie la marque et le modèle d'une capture.
  ///
  /// [markManuallyVerified] permet de restaurer l'état exact d'une capture lors
  /// d'une annulation : sans lui, défaire un renommage laisserait la capture
  /// marquée comme validée par l'utilisateur alors qu'elle ne l'était pas.
  Future<void> updateCaptureModel(
    int captureId,
    String brand,
    String model, {
    bool markManuallyVerified = true,
  }) async {
    int? orphanCandidate;

    await _db.transaction(() async {
      final capture = await (_db.select(_db.carCaptureRows)
            ..where((c) => c.id.equals(captureId)))
          .getSingleOrNull();
      if (capture == null) return;

      final newModelId = await _ensureModel(brand, model);
      await (_db.update(_db.carCaptureRows)
            ..where((c) => c.id.equals(captureId)))
          .write(CarCaptureRowsCompanion(
        carModelId: Value(newModelId),
        manuallyVerified: Value(markManuallyVerified),
      ));

      if (capture.carModelId != newModelId) {
        orphanCandidate = capture.carModelId;
      }
    });

    final orphan = orphanCandidate;
    if (orphan != null) await _deleteModelIfUnused(orphan);
  }

  // --- BRANDS & MODELS ---

  /// Récupère tous les modèles triés par marque, avec leurs captures.
  Future<List<CarModel>> getAllModels() async {
    await _normalizeStoredBrands();

    final modelRows = await (_db.select(_db.carModelRows)
          ..orderBy([(m) => OrderingTerm.asc(m.brand)]))
        .get();
    final captures = await getAllCaptures();

    final byModelId = <int, List<CarCapture>>{};
    for (final capture in captures) {
      byModelId
          .putIfAbsent(capture.carModel!.id, () => <CarCapture>[])
          .add(capture);
    }

    return modelRows
        .where((row) => byModelId.containsKey(row.id))
        .map((row) =>
            _toModel(row, captures: byModelId[row.id] ?? <CarCapture>[]))
        .toList();
  }

  /// Ré-unifie les marques stockées sous une variante (ex. Mercedes-AMG).
  ///
  /// Deux modèles peuvent converger vers la même clé : leurs captures sont
  /// alors regroupées et le doublon supprimé.
  Future<void> _normalizeStoredBrands() async {
    final rows = await _db.select(_db.carModelRows).get();
    final needsWork =
        rows.where((r) => normalizeBrand(r.brand) != r.brand).toList();
    if (needsWork.isEmpty) return;

    await _db.transaction(() async {
      for (final row in needsWork) {
        final normalized = normalizeBrand(row.brand);
        final key = buildModelUniqueKey(normalized, row.model);

        final target = await (_db.select(_db.carModelRows)
              ..where((m) => m.uniqueKey.equals(key) & m.id.isNotValue(row.id)))
            .getSingleOrNull();

        if (target == null) {
          await (_db.update(_db.carModelRows)
                ..where((m) => m.id.equals(row.id)))
              .write(CarModelRowsCompanion(
            brand: Value(normalized),
            uniqueKey: Value(key),
          ));
        } else {
          await (_db.update(_db.carCaptureRows)
                ..where((c) => c.carModelId.equals(row.id)))
              .write(CarCaptureRowsCompanion(carModelId: Value(target.id)));
          await (_db.delete(_db.carModelRows)
                ..where((m) => m.id.equals(row.id)))
              .go();
        }
      }
    });
  }

  /// Récupère la liste des marques avec le nombre total de captures et de modèles distincts
  Future<List<BrandSummary>> getBrandsSummary() async {
    final models = await getAllModels();
    final summaries = <String, BrandSummary>{};

    final knownBrandNames =
        kAllBrands.map((b) => normalizeBrand(b.name).toLowerCase()).toSet();

    for (final model in models) {
      final normBrand = normalizeBrand(model.brand);
      final isKnown = knownBrandNames.contains(normBrand.toLowerCase());
      final brand = isKnown ? normBrand : 'Autre';
      final captureCount = model.captures.length;

      final existing = summaries[brand];
      summaries[brand] = existing == null
          ? BrandSummary(
              brandName: brand, modelCount: 1, captureCount: captureCount)
          : BrandSummary(
              brandName: brand,
              modelCount: existing.modelCount + 1,
              captureCount: existing.captureCount + captureCount,
            );
    }

    final list = summaries.values.toList();
    list.sort((a, b) => a.brandName.compareTo(b.brandName));
    return list;
  }

  /// Récupère tous les modèles associés à une marque spécifique
  Future<List<CarModel>> getModelsForBrand(String brand) async {
    final targetBrand = normalizeBrand(brand);
    final allModels = await getAllModels();

    if (targetBrand.toLowerCase() == 'autre') {
      final knownBrandNames =
          kAllBrands.map((b) => normalizeBrand(b.name).toLowerCase()).toSet();
      return allModels
          .where((m) =>
              !knownBrandNames.contains(normalizeBrand(m.brand).toLowerCase()))
          .toList();
    }

    return allModels
        .where((m) =>
            normalizeBrand(m.brand).toLowerCase() == targetBrand.toLowerCase())
        .toList();
  }

  /// Récupère toutes les captures pour une marque spécifique
  Future<List<CarCapture>> getCapturesForBrand(String brand) async {
    await _normalizeStoredBrands();
    final target = normalizeBrand(brand).toLowerCase();
    final known =
        kAllBrands.map((b) => normalizeBrand(b.name).toLowerCase()).toSet();
    return _capturesWithModels(
        where: (c, m) => target == 'autre'
            ? m.brand.lower().isNotIn(known)
            : m.brand.lower().equals(target));
  }

  /// Supprime toute la base de données et le cache des cartes collector
  Future<void> clearAll() async {
    await ThumbnailService.clear();
    final captures = await getLibrary();
    for (final imagePath in captures.map((c) => c.imagePath).toSet()) {
      if (imagePath.startsWith('http')) continue;
      final file = File(imagePath);
      if (await file.exists()) {
        final root = await getApplicationDocumentsDirectory();
        final resolved = await file.resolveSymbolicLinks();
        if (path.isWithin(await root.resolveSymbolicLinks(), resolved)) {
          await file.delete();
        }
      }
    }
    await _db.transaction(() async {
      await _db.delete(_db.carCaptureRows).go();
      await _db.delete(_db.carModelRows).go();
    });
    await CardCollectorCache.clearAllCache();
  }

  /// Remplace intégralement la collection par le contenu d'une sauvegarde.
  ///
  /// L'effacement et la réinsertion se font dans une seule transaction : si
  /// l'écriture échoue, la collection existante reste intacte. Les données
  /// passées ici doivent déjà avoir été désérialisées et validées par
  /// l'appelant — c'est ce qui garantit qu'un JSON corrompu ne peut jamais
  /// détruire une collection existante.
  ///
  /// Renvoie le nombre de captures effectivement restaurées.
  Future<int> replaceAllFromBackup({
    required List<CarModel> models,
    required List<BackupCapture> captures,
  }) async {
    var restored = 0;
    validateBackup(models: models, captures: captures);

    await _db.transaction(() async {
      await _db.delete(_db.carCaptureRows).go();
      await _db.delete(_db.carModelRows).go();

      final idsByKey = <String, int>{};
      for (final model in models) {
        idsByKey[model.uniqueKey] = await _db.into(_db.carModelRows).insert(
              CarModelRowsCompanion.insert(
                uniqueKey: model.uniqueKey,
                brand: model.brand,
                model: model.model,
              ),
            );
      }

      for (final entry in captures) {
        final modelId = idsByKey[entry.modelUniqueKey];
        if (modelId == null) throw const FormatException('Modèle absent');

        final capture = entry.capture;
        final restoredId = await _db.into(_db.carCaptureRows).insert(
              CarCaptureRowsCompanion.insert(
                carModelId: modelId,
                imagePath: capture.imagePath,
                date: capture.date,
                latitude: Value(capture.latitude),
                longitude: Value(capture.longitude),
                locationName: Value(capture.locationName),
                confidence: capture.confidence,
                recognitionProvider: capture.recognitionProvider,
                manuallyVerified: capture.manuallyVerified,
              ),
            );
        capture.id = restoredId;
        await saveOrganization(capture);
        restored++;
      }
    });

    await CardCollectorCache.clearAllCache();
    return restored;
  }

  static void validateBackup({
    required List<CarModel> models,
    required List<BackupCapture> captures,
  }) {
    final keys = <String>{};
    for (final model in models) {
      if (model.uniqueKey.trim().isEmpty || !keys.add(model.uniqueKey)) {
        throw const FormatException('Clé de modèle vide ou dupliquée');
      }
    }
    for (final entry in captures) {
      if (!keys.contains(entry.modelUniqueKey)) {
        throw const FormatException('Capture associée à un modèle absent');
      }
    }
  }
}

/// Capture issue d'une sauvegarde, en attente de rattachement à son modèle.
class BackupCapture {
  final CarCapture capture;
  final String modelUniqueKey;

  const BackupCapture(this.capture, this.modelUniqueKey);
}

/// Modèle d'affichage pour l'onglet Marques
class BrandSummary {
  final String brandName;
  final int modelCount;
  final int captureCount;

  BrandSummary({
    required this.brandName,
    required this.modelCount,
    required this.captureCount,
  });
}

/// Provider pour CollectionRepository
final collectionRepositoryProvider = Provider<CollectionRepository>((ref) {
  return CollectionRepository(ref.watch(appDatabaseProvider));
});
