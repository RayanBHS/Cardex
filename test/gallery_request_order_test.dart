import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cardex/core/database/car_capture.dart';
import 'package:cardex/core/repositories/collection_repository.dart';
import 'package:cardex/features/gallery/gallery_viewmodel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'test_database.dart';

class _DelayedRepository extends CollectionRepository {
  final requests = <Completer<List<CarCapture>>>[];
  _DelayedRepository(super.db);
  @override
  Future<List<CarCapture>> searchCaptures(String query,
      {int? limit, int offset = 0}) {
    final result = Completer<List<CarCapture>>();
    requests.add(result);
    return result.future;
  }
}

void main() {
  test('une ancienne réponse ne remplace pas la nouvelle recherche', () async {
    final db = openTestDatabase();
    addTearDown(db.close);
    final repo = _DelayedRepository(db);
    final model = GalleryViewModel(repo);
    addTearDown(model.dispose);
    model.search('Porsche');
    final reload = model.reload();
    repo.requests[1].complete([CarCapture(id: 2)]);
    await reload;
    repo.requests[0].complete([CarCapture(id: 1)]);
    await Future<void>.delayed(Duration.zero);
    expect(model.state.requireValue.single.id, 2);
  });
}
