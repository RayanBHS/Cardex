import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/car_capture.dart';
import '../../core/repositories/collection_repository.dart';

class GalleryViewModel extends StateNotifier<AsyncValue<List<CarCapture>>> {
  final CollectionRepository _repository;
  String _searchQuery = '';
  int _generation = 0;

  static const _debounceDelay = Duration(milliseconds: 250);
  Timer? _debounce;

  GalleryViewModel(this._repository) : super(const AsyncValue.loading()) {
    loadCaptures();
  }

  String get searchQuery => _searchQuery;

  /// Charge ou recharge les captures de l'utilisateur en appliquant le filtre de recherche actif
  Future<void> loadCaptures() async {
    final generation = ++_generation;
    try {
      final captures = await _repository.searchCaptures(_searchQuery);
      if (!mounted || generation != _generation) return;
      // Charger les liaisons des modèles pour être sûr qu'elles sont disponibles dans l'UI
      state = AsyncValue.data(captures);
    } catch (e, st) {
      if (mounted && generation == _generation) state = AsyncValue.error(e, st);
    }
  }

  /// Applique un filtre de recherche.
  ///
  /// Chaque frappe relit toute la collection puis filtre en memoire : sans
  /// temporisation, taper « porsche » declenchait sept rechargements complets.
  void search(String query) {
    _generation++;
    _searchQuery = query;
    _debounce?.cancel();
    _debounce = Timer(_debounceDelay, loadCaptures);
  }

  /// Recharge immediatement, sans attendre la temporisation.
  ///
  /// Utilise apres une modification de la collection, ou l'attente n'a pas
  /// lieu d'etre.
  Future<void> reload() {
    _debounce?.cancel();
    return loadCaptures();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  /// Supprime une capture et recharge la galerie
  Future<void> deleteCapture(int id) async {
    await _repository.deleteCapture(id);
    await reload();
  }
}

/// Provider global pour le ViewModel de la galerie
final galleryViewModelProvider =
    StateNotifierProvider<GalleryViewModel, AsyncValue<List<CarCapture>>>(
        (ref) {
  final repository = ref.watch(collectionRepositoryProvider);
  return GalleryViewModel(repository);
});
