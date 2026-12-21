import 'dart:io';
import 'dart:async';
import '../validation/validation_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/database/car_capture.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/services/storage_providers.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/liquid_glass.dart';
import '../widgets/car_image.dart';
import '../collection/collection_detail_screen.dart';

class OrganizeScreen extends ConsumerStatefulWidget {
  const OrganizeScreen({super.key});
  @override
  ConsumerState<OrganizeScreen> createState() => _OrganizeScreenState();
}

class _OrganizeScreenState extends ConsumerState<OrganizeScreen> {
  List<CarCapture>? _captures;
  String _query = '';
  bool _favorites = false, _review = false, _trash = false, _oldest = false;
  String _album = '';
  DateTimeRange? _dates;
  String? _error;
  @override
  void initState() {
    super.initState();
    final prefs = ref.read(sharedPreferencesProvider);
    _favorites = prefs.getBool('library_favorites') ?? false;
    _oldest = prefs.getBool('library_oldest') ?? false;
    _album = prefs.getString('library_album') ?? '';
    _review = prefs.getBool('library_review') ?? false;
    final start =
        DateTime.tryParse(prefs.getString('library_date_start') ?? '');
    final end = DateTime.tryParse(prefs.getString('library_date_end') ?? '');
    if (start != null && end != null && !end.isBefore(start)) {
      _dates = DateTimeRange(start: start, end: end);
    }
    _load();
  }

  Future<void> _load() async {
    try {
      final captures =
          await ref.read(collectionRepositoryProvider).getLibrary();
      if (mounted) {
        setState(() {
          _captures = captures;
          _error = null;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _error = 'Chargement impossible. Réessayez.');
    }
  }

  Future<void> _saveFilters() async {
    final prefs = ref.read(sharedPreferencesProvider);
    await prefs.setBool('library_favorites', _favorites);
    await prefs.setBool('library_oldest', _oldest);
    await prefs.setString('library_album', _album);
    await prefs.setBool('library_review', _review);
    await prefs.setString(
        'library_date_start', _dates?.start.toIso8601String() ?? '');
    await prefs.setString(
        'library_date_end', _dates?.end.toIso8601String() ?? '');
  }

  Future<void> _edit(CarCapture capture) async {
    final album = TextEditingController(text: capture.album);
    final tags = TextEditingController(text: capture.tags.join(', '));
    bool favorite = capture.favorite;
    bool retry = false;
    final save = await showModalBottomSheet<bool>(
        context: context,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => SingleChildScrollView(
                child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 24, 24,
                        MediaQuery.viewInsetsOf(context).bottom + 32),
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text('Votre collection',
                              style: AppFonts.redHat(
                                  fontSize: 24, fontWeight: FontWeight.w800)),
                          SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Favori'),
                              value: favorite,
                              onChanged: (v) => update(() => favorite = v)),
                          TextField(
                              controller: album,
                              decoration: const InputDecoration(
                                  labelText: 'Album',
                                  hintText: 'Une sortie, un salon…')),
                          TextField(
                              controller: tags,
                              decoration: const InputDecoration(
                                  labelText: 'Tags séparés par des virgules')),
                          if (!capture.imagePath.startsWith('http'))
                            TextButton.icon(
                                onPressed: () {
                                  retry = true;
                                  Navigator.pop(context, false);
                                },
                                icon: const Icon(Icons.refresh_rounded),
                                label: const Text('Réidentifier avec mon IA')),
                          const SizedBox(height: 20),
                          FilledButton(
                              onPressed: () => Navigator.pop(context, true),
                              child: const Text('Enregistrer')),
                        ])))));
    if (save == true) {
      capture.favorite = favorite;
      capture.album = album.text.trim();
      capture.tags = tags.text
          .split(',')
          .map((t) => t.trim())
          .where((t) => t.isNotEmpty)
          .toSet()
          .toList();
      await ref.read(collectionRepositoryProvider).saveOrganization(capture);
      await _load();
    }
    album.dispose();
    tags.dispose();
    if (retry && mounted) {
      final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: const Text('Relancer la reconnaissance ?'),
                  content: const Text(
                      'Un nouvel appel sera envoyé à votre fournisseur IA et peut être facturé.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Annuler')),
                    TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Analyser'))
                  ]));
      if (confirm == true && mounted) {
        await Navigator.push<bool>(
            context,
            MaterialPageRoute(
                builder: (_) => ValidationScreen(
                    imageFile: File(capture.imagePath),
                    isSimulation: false,
                    existingCaptureId: capture.id)));
        await _load();
      }
    }
  }

  Future<void> _goals() async {
    final prefs = ref.read(sharedPreferencesProvider);
    var goals =
        List<String>.from(prefs.getStringList('collection_goals') ?? []);
    final input = TextEditingController();
    if (!mounted) return;
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => SingleChildScrollView(
                child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 24, 24,
                        MediaQuery.viewInsetsOf(context).bottom + 24),
                    child: SizedBox(
                        height: 360,
                        child: Column(children: [
                          Text('À trouver',
                              style: AppFonts.redHat(
                                  fontSize: 24, fontWeight: FontWeight.w800)),
                          Row(children: [
                            Expanded(
                                child: TextField(
                                    controller: input,
                                    decoration: const InputDecoration(
                                        hintText: 'Ex. Ferrari F40'))),
                            IconButton(
                                icon: const Icon(Icons.add_rounded),
                                onPressed: () async {
                                  final value = input.text.trim();
                                  if (value.isEmpty || goals.contains(value)) {
                                    return;
                                  }
                                  update(() {
                                    goals.add(value);
                                    input.clear();
                                  });
                                  await prefs.setStringList(
                                      'collection_goals', goals);
                                })
                          ]),
                          Expanded(
                              child: ListView(children: [
                            for (final goal in goals)
                              ListTile(
                                  leading: Icon((_captures ?? []).any((c) =>
                                          !c.trashed &&
                                          ('${c.carModel?.brand} ${c.carModel?.model}')
                                              .toLowerCase()
                                              .contains(goal.toLowerCase()))
                                      ? Icons.check_circle_outline
                                      : Icons.radio_button_unchecked),
                                  title: Text(goal),
                                  trailing: IconButton(
                                      icon: const Icon(Icons.close_rounded),
                                      onPressed: () async {
                                        update(() => goals.remove(goal));
                                        await prefs.setStringList(
                                            'collection_goals', goals);
                                      }))
                          ])),
                        ]))))));
    input.dispose();
  }

  Future<void> _purge(CarCapture capture) async {
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Effacer définitivement ?'),
                content: const Text('La photo ne pourra plus être restaurée.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Annuler')),
                  TextButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Effacer'))
                ]));
    if (confirmed == true) {
      await ref.read(collectionRepositoryProvider).deleteCapture(capture.id);
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final albums = (_captures ?? [])
        .where((c) => !c.trashed && c.album.isNotEmpty)
        .map((c) => c.album)
        .toSet()
        .toList()
      ..sort();
    final captures = (_captures ?? [])
        .where((c) =>
            c.trashed == _trash &&
            (!_favorites || c.favorite) &&
            (!_review || !c.manuallyVerified) &&
            (_album.isEmpty || c.album == _album) &&
            (_dates == null ||
                (!c.date.isBefore(_dates!.start) &&
                    c.date
                        .isBefore(_dates!.end.add(const Duration(days: 1))))) &&
            '${c.carModel?.brand} ${c.carModel?.model} ${c.locationName} ${c.tags.join(' ')} ${c.album}'
                .toLowerCase()
                .contains(_query.toLowerCase()))
        .toList();
    if (_oldest) captures.sort((a, b) => a.date.compareTo(b.date));
    return Scaffold(
        body: SafeArea(
            child: Column(children: [
      Padding(
          padding: const EdgeInsets.all(16),
          child: Row(children: [
            LiquidGlassCircle(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Retour',
                onTap: () => Navigator.pop(context)),
            const SizedBox(width: 16),
            Expanded(
                child: Text('Organiser',
                    style: AppFonts.redHat(
                        fontSize: 28, fontWeight: FontWeight.w800))),
            LiquidGlassCircle(
                icon: Icons.flag_outlined, tooltip: 'À trouver', onTap: _goals),
          ])),
      Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: LiquidGlassPill(
              child: TextField(
                  decoration: const InputDecoration(
                      hintText: 'Marque, lieu, tag…', border: InputBorder.none),
                  onChanged: (v) => setState(() => _query = v)))),
      SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            _LibraryFilter(
                label: const Text('Favoris'),
                selected: _favorites,
                onSelected: (v) {
                  setState(() => _favorites = v);
                  _saveFilters();
                }),
            const SizedBox(width: 6),
            _LibraryFilter(
                label: const Text('À vérifier'),
                selected: _review,
                onSelected: (v) {
                  setState(() => _review = v);
                  _saveFilters();
                }),
            const SizedBox(width: 6),
            _LibraryFilter(
                label: const Text('Corbeille'),
                selected: _trash,
                onSelected: (v) => setState(() {
                      _trash = v;
                      _favorites = false;
                      _album = '';
                      _review = false;
                    })),
            const SizedBox(width: 6),
            _LibraryFilter(
                label: const Text('Plus anciennes'),
                selected: _oldest,
                onSelected: (v) {
                  setState(() => _oldest = v);
                  _saveFilters();
                }),
            const SizedBox(width: 6),
            _LibraryAction(
                label: Text(_dates == null ? 'Dates' : 'Effacer les dates'),
                onPressed: () async {
                  if (_dates != null) {
                    setState(() => _dates = null);
                    unawaited(_saveFilters());
                    return;
                  }
                  final dates = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime(1900),
                      lastDate: DateTime.now());
                  if (mounted) {
                    setState(() => _dates = dates);
                    unawaited(_saveFilters());
                  }
                }),
            for (final album in albums)
              Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: _LibraryFilter(
                      label: Text(album),
                      selected: _album == album,
                      onSelected: (v) {
                        setState(() => _album = v ? album : '');
                        unawaited(_saveFilters());
                      })),
          ])),
      if (_error != null) TextButton(onPressed: _load, child: Text(_error!)),
      Expanded(
          child: _captures == null
              ? const Center(child: CircularProgressIndicator())
              : captures.isEmpty
                  ? const Center(child: Text('Aucune photo pour ces filtres.'))
                  : GridView.builder(
                      padding: const EdgeInsets.all(2),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 3,
                              crossAxisSpacing: 2,
                              mainAxisSpacing: 2),
                      itemCount: captures.length,
                      itemBuilder: (context, i) {
                        final c = captures[i];
                        return GestureDetector(
                            onLongPress: () => _edit(c),
                            onTap: () async {
                              if (_trash) {
                                await showModalBottomSheet<void>(
                                    context: context,
                                    builder: (context) => SafeArea(
                                            child: Column(
                                                mainAxisSize: MainAxisSize.min,
                                                children: [
                                              ListTile(
                                                  leading: const Icon(
                                                      Icons.restore_rounded),
                                                  title:
                                                      const Text('Restaurer'),
                                                  onTap: () async {
                                                    c.trashed = false;
                                                    await ref
                                                        .read(
                                                            collectionRepositoryProvider)
                                                        .saveOrganization(c);
                                                    if (context.mounted) {
                                                      Navigator.pop(context);
                                                    }
                                                  }),
                                              ListTile(
                                                  leading: const Icon(Icons
                                                      .delete_forever_rounded),
                                                  title: const Text(
                                                      'Effacer définitivement'),
                                                  onTap: () {
                                                    Navigator.pop(context);
                                                    _purge(c);
                                                  }),
                                            ])));
                                await _load();
                              } else {
                                await Navigator.push<void>(
                                    context,
                                    MaterialPageRoute(
                                        builder: (_) => CollectionDetailScreen(
                                            captures: captures,
                                            initialIndex: i,
                                            heroTagPrefix: 'organize_')));
                                await _load();
                              }
                            },
                            child: Stack(fit: StackFit.expand, children: [
                              CarImage(imagePath: c.imagePath),
                              Positioned(
                                  right: 2,
                                  top: 2,
                                  child: IconButton(
                                      tooltip: 'Album, tags et favori',
                                      icon: Icon(
                                          c.favorite
                                              ? Icons.favorite_rounded
                                              : Icons.more_horiz_rounded,
                                          color: Colors.white,
                                          shadows: const [
                                            Shadow(blurRadius: 6)
                                          ]),
                                      onPressed: () => _edit(c))),
                            ]));
                      })),
    ])));
  }
}

class _LibraryFilter extends StatelessWidget {
  final Widget label;
  final bool selected;
  final ValueChanged<bool> onSelected;
  const _LibraryFilter(
      {required this.label, required this.selected, required this.onSelected});
  @override
  Widget build(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final ink = dark ? Colors.white : Colors.black;
    return Semantics(
        selected: selected,
        button: true,
        child: LiquidGlassPill(
            height: 38,
            customColor: selected ? ink : null,
            onTap: () => onSelected(!selected),
            child: Center(
                child: DefaultTextStyle(
                    style: AppFonts.redHat(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected
                            ? (dark ? Colors.black : Colors.white)
                            : ink),
                    child: label))));
  }
}

class _LibraryAction extends StatelessWidget {
  final Widget label;
  final VoidCallback onPressed;
  const _LibraryAction({required this.label, required this.onPressed});
  @override
  Widget build(BuildContext context) => _LibraryFilter(
      label: label, selected: false, onSelected: (_) => onPressed());
}
