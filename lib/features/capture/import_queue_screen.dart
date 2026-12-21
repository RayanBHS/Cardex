import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/storage_providers.dart';
import '../../core/services/thumbnail_service.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/liquid_glass.dart';
import '../validation/validation_screen.dart';
import '../gallery/gallery_viewmodel.dart';

class ImportQueueScreen extends ConsumerStatefulWidget {
  const ImportQueueScreen({super.key});
  @override
  ConsumerState<ImportQueueScreen> createState() => _ImportQueueScreenState();
}

class _ImportQueueScreenState extends ConsumerState<ImportQueueScreen> {
  List<String> _queue = [];
  bool _busy = false;
  String _status = '';
  @override
  void initState() {
    super.initState();
    _queue = List.of(
        ref.read(sharedPreferencesProvider).getStringList('import_queue') ??
            []);
  }

  Future<void> _persist() =>
      ref.read(sharedPreferencesProvider).setStringList('import_queue', _queue);
  Future<void> _add() async {
    setState(() => _busy = true);
    try {
      final result =
          await FilePicker.pickFiles(type: FileType.image, allowMultiple: true);
      if (result == null) return;
      final root = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(root.path, 'import_queue'));
      await dir.create(recursive: true);
      for (final selected in result.files) {
        if (selected.path == null) continue;
        final destination = p.join(
            dir.path, '${const Uuid().v4()}${p.extension(selected.path!)}');
        await File(selected.path!).copy(destination);
        _queue.add(destination);
        await _persist();
      }
    } catch (_) {
      _status = 'Import impossible. Les photos déjà ajoutées sont conservées.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<bool> _duplicate(File file) async {
    final size = await file.length();
    final captures =
        await ref.read(collectionRepositoryProvider).getAllCaptures();
    List<int>? bytes;
    for (final capture in captures) {
      if (capture.imagePath.startsWith('http')) continue;
      final other = File(capture.imagePath);
      if (!await other.exists() || await other.length() != size) continue;
      bytes ??= await file.readAsBytes();
      if (listEquals(bytes, await other.readAsBytes())) return true;
    }
    return false;
  }

  Future<void> _remove(String path) async {
    await ThumbnailService.deleteForImage(path);
    final root = await getApplicationDocumentsDirectory();
    if (p.isWithin(p.join(root.path, 'import_queue'), path)) {
      final file = File(path);
      if (await file.exists()) await file.delete();
    }
    _queue.remove(path);
    await _persist();
  }

  Future<void> _process(String path) async {
    setState(() => _busy = true);
    try {
      final file = File(path);
      if (!await file.exists()) throw const FileSystemException();
      final duplicate = await _duplicate(file);
      if (!mounted) return;
      final proceed = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: Text(duplicate
                      ? 'Photo déjà présente'
                      : 'Analyser cette photo ?'),
                  content: Text(duplicate
                      ? 'Une copie identique existe dans votre collection. Continuer quand même ?'
                      : 'La photo sera envoyée au fournisseur IA choisi. Un appel peut être facturé par ce fournisseur. Vous validerez le résultat avant enregistrement.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Plus tard')),
                    TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Continuer'))
                  ]));
      if (proceed != true || !mounted) return;
      final saved = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
              builder: (_) => ValidationScreen(
                  imageFile: file, isSimulation: false, isGpsEnabled: true)));
      if (saved == true) {
        await _remove(path);
        await ref.read(galleryViewModelProvider.notifier).reload();
      }
    } catch (_) {
      _status =
          'Photo inaccessible ou analyse interrompue. Vous pouvez réessayer.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
          body: SafeArea(
              child: Column(children: [
        Padding(
            padding: const EdgeInsets.all(16),
            child: Row(children: [
              LiquidGlassCircle(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Mettre en pause',
                  onTap: _busy ? null : () => Navigator.pop(context)),
              const SizedBox(width: 16),
              Expanded(
                  child: Text('Importer',
                      style: AppFonts.redHat(
                          fontSize: 28, fontWeight: FontWeight.w800))),
              if (!_busy)
                LiquidGlassCircle(
                    icon: Icons.add_photo_alternate_outlined,
                    tooltip: 'Ajouter des photos',
                    onTap: _add),
            ])),
        Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
                '${_queue.length} photo(s) en attente. Validez chaque photo à votre rythme. La file est conservée si vous quittez cet écran.',
                style: AppFonts.redHat())),
        if (_busy) const LinearProgressIndicator(),
        if (_status.isNotEmpty)
          Padding(padding: const EdgeInsets.all(16), child: Text(_status)),
        Expanded(
            child: ListView.builder(
                itemCount: _queue.length,
                itemBuilder: (context, i) {
                  final path = _queue[i];
                  return ListTile(
                    leading: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.file(File(path),
                            width: 56,
                            height: 56,
                            fit: BoxFit.cover,
                            cacheWidth: 150,
                            errorBuilder: (_, __, ___) =>
                                const Icon(Icons.broken_image_outlined))),
                    title: Text('Photo ${i + 1}'),
                    subtitle: const Text('Analyser et valider'),
                    onTap: _busy ? null : () => _process(path),
                    trailing: IconButton(
                        tooltip: 'Retirer de la file',
                        icon: const Icon(Icons.close_rounded),
                        onPressed: _busy
                            ? null
                            : () async {
                                await _remove(path);
                                if (mounted) setState(() {});
                              }),
                  );
                })),
        Padding(
            padding: const EdgeInsets.all(20),
            child: FilledButton.icon(
                onPressed: _busy ? null : _add,
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Choisir des photos'))),
      ])));
}
