import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/models/ai_provider.dart';
import '../../core/models/ai_provider_info.dart';
import '../../core/providers/recognition_provider.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/services/ai_recognition/car_recognition_provider.dart';
import '../../core/services/ai_recognition/model_catalog.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/theme/stat_tiles.dart';

/// Pastille d'un fournisseur : son initiale sur sa teinte.
class AiProviderAvatar extends StatelessWidget {
  final AiProvider provider;
  final double size;
  const AiProviderAvatar({super.key, required this.provider, this.size = 40});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final tint = AppTheme.tintOn(provider.tint, isDark);
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: tint.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      alignment: Alignment.center,
      child: provider == AiProvider.mock
          ? Icon(Icons.science_rounded, size: size * 0.5, color: tint)
          : Text(
              provider.shortName[0],
              style: AppFonts.redHat(fontSize: size * 0.45, fontWeight: FontWeight.w800, color: tint),
            ),
    );
  }
}

/// Configurer un fournisseur : obtenir sa cle, la coller, choisir le modele,
/// et verifier le tout d'un seul bouton avant de l'utiliser.
///
/// Renvoie `true` quand le fournisseur est verifie et devenu actif.
class AiProviderScreen extends ConsumerStatefulWidget {
  final AiProvider provider;

  /// Premier lancement : la reussite termine aussi la configuration initiale.
  final bool onboarding;

  const AiProviderScreen({super.key, required this.provider, this.onboarding = false});

  @override
  ConsumerState<AiProviderScreen> createState() => _AiProviderScreenState();
}

enum _Status { idle, checking, ok, noVision, error }

class _AiProviderScreenState extends ConsumerState<AiProviderScreen> {
  final _key = TextEditingController();
  final _customModel = TextEditingController();
  bool _obscure = true;
  bool _hadKey = false;
  late String _model;
  bool _customMode = false;
  _Status _status = _Status.idle;
  String? _message;

  /// Modeles du compte lus chez le fournisseur (null : pas encore lus).
  List<RemoteModel>? _remote;
  bool _loadingRemote = false;
  bool _showAllRemote = false;

  AiProvider get p => widget.provider;
  SettingsRepository get _repo => ref.read(settingsRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _model = _repo.getActiveModel(p);
    _customMode = p.findModel(_model) == null;
    if (_customMode) _customModel.text = _model;
    _repo.getApiKey(p).then((k) {
      if (!mounted || k == null || k.isEmpty) return;
      setState(() {
        _key.text = k;
        _hadKey = true;
      });
      _loadRemote();
    });
    _key.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _key.dispose();
    _customModel.dispose();
    super.dispose();
  }

  String get _effectiveModel => _customMode ? _customModel.text.trim() : _model;

  /// Avertissement sur la forme de la cle, avant meme de la verifier.
  ({String text, AiProvider? switchTo})? get _keyHint {
    final k = _key.text.trim();
    if (k.isEmpty) return null;
    final guess = AiProviderInfo.guessFromKey(k);
    if (guess != null && guess != p && !(guess == AiProvider.gemini && p == AiProvider.custom)) {
      return (text: 'Cette clé ressemble à une clé ${guess.shortName}.', switchTo: guess);
    }
    final prefix = p.keyPrefix;
    if (prefix != null && !k.startsWith(prefix)) {
      return (text: 'Les clés ${p.shortName} commencent d\'habitude par « $prefix ».', switchTo: null);
    }
    if (k.contains(' ')) return (text: 'La clé contient un espace : vérifiez le copier-coller.', switchTo: null);
    return null;
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim();
    if (text == null || text.isEmpty) {
      _setResult(_Status.error, 'Le presse-papiers est vide : copiez d\'abord la clé.');
      return;
    }
    unawaited(HapticFeedback.selectionClick());
    setState(() {
      _key.text = text;
      _status = _Status.idle;
      _message = null;
    });
  }

  Future<void> _loadRemote() async {
    final key = _key.text.trim();
    if (key.isEmpty || _loadingRemote) return;
    setState(() => _loadingRemote = true);
    final list = await const ModelCatalog().fetch(p, key);
    if (!mounted) return;
    setState(() {
      _loadingRemote = false;
      _remote = list ?? const [];
      // Un modele saisi a la main qui existe sur le compte devient un choix normal.
      final typed = _customModel.text.trim();
      if (_customMode && list != null && list.any((m) => m.id == typed)) {
        _customMode = false;
        _model = typed;
      }
    });
  }

  void _setResult(_Status s, String? m) => setState(() {
        _status = s;
        _message = m;
      });

  Future<void> _verifyAndUse() async {
    FocusScope.of(context).unfocus();
    final key = _key.text.trim();
    final model = _effectiveModel;
    if (key.isEmpty) return _setResult(_Status.error, 'Collez d\'abord votre clé API.');
    if (model.isEmpty) return _setResult(_Status.error, 'Indiquez le nom du modèle.');

    _setResult(_Status.checking, null);
    VisionTestResult result;
    try {
      result = await recognitionEngineFor(p).testVisionSupport(key, model);
    } catch (_) {
      result = VisionTestResult.failure('Connexion impossible. Vérifiez votre réseau.');
    }
    if (!mounted) return;

    if (!result.connectionOk) {
      // La cle precedente, si elle existait, reste en place.
      return _setResult(_Status.error, result.message);
    }
    if (_remote == null) unawaited(_loadRemote());

    await _repo.setApiKey(p, key);
    await _repo.setActiveModel(p, model);
    final notifier = ref.read(aiSettingsProvider.notifier);
    await notifier.updateProvider(p);
    if (widget.onboarding) await notifier.setOnboardingComplete(true);
    if (!mounted) return;

    unawaited(HapticFeedback.mediumImpact());
    if (result.visionSupported) {
      _setResult(_Status.ok, '${p.shortName} est prêt : vos photos seront analysées avec $model.');
      await Future<void>.delayed(const Duration(milliseconds: 900));
      if (mounted) Navigator.of(context).pop(true);
    } else {
      _setResult(
        _Status.noVision,
        'La clé fonctionne, mais ce modèle ne lit pas les images : choisissez un modèle « Vision ».',
      );
    }
  }

  Future<void> _deleteKey() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Supprimer la clé ${p.shortName} ?'),
        content: const Text('Elle sera effacée de ce téléphone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.danger),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _repo.deleteApiKey(p);
    // Sans cle, ce fournisseur ne peut plus servir : on repasse au simulateur.
    if (ref.read(aiSettingsProvider).provider == p) {
      await ref.read(aiSettingsProvider.notifier).updateProvider(AiProvider.mock);
    }
    if (mounted) Navigator.of(context).pop(false);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ink = AppTheme.ink(isDark);
    final topInset = MediaQuery.of(context).padding.top;
    final bottomInset = MediaQuery.of(context).padding.bottom;

    return Scaffold(
      body: Stack(
        children: [
          ListView(
            padding: EdgeInsets.fromLTRB(20, topInset + 74, 20, bottomInset + 120),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            children: [
              Row(
                children: [
                  AiProviderAvatar(provider: p, size: 60),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          p.shortName,
                          style: AppFonts.redHat(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -1, color: ink),
                        ),
                        Text(
                          p.company,
                          style: AppFonts.redHat(fontSize: 14, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.58)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                p.tagline,
                style: AppFonts.redHat(fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.78)),
              ),

              if (p.keyUrl != null) ...[
                const SizedBox(height: 26),
                const GroupTitle('Obtenir une clé'),
                GroupCard(
                  children: [
                    _Step(
                      n: 1,
                      text: 'Ouvrez la console ${p.company} et connectez-vous.',
                      action: GlassPress(
                        onTap: () => launchUrl(p.keyUrl!, mode: LaunchMode.externalApplication),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                          decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(999)),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Ouvrir',
                                style: AppFonts.redHat(fontSize: 13, fontWeight: FontWeight.w800, color: AppTheme.onInk(isDark)),
                              ),
                              const SizedBox(width: 4),
                              Icon(Icons.open_in_new_rounded, size: 14, color: AppTheme.onInk(isDark)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const _Step(n: 2, text: 'Créez une clé API, puis copiez-la.'),
                    const _Step(n: 3, text: 'Revenez ici et collez-la ci-dessous.'),
                  ],
                ),
              ],

              const SizedBox(height: 26),
              const GroupTitle('Votre clé'),
              _buildKeyField(isDark),
              if (_keyHint != null) ...[
                const SizedBox(height: 8),
                _Notice(
                  color: AppTheme.warning,
                  icon: Icons.info_rounded,
                  text: _keyHint!.text,
                  action: _keyHint!.switchTo == null
                      ? null
                      : TextButton(
                          onPressed: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute<bool>(
                              builder: (_) => AiProviderScreen(provider: _keyHint!.switchTo!, onboarding: widget.onboarding),
                            ),
                          ),
                          child: Text('Utiliser ${_keyHint!.switchTo!.shortName}'),
                        ),
                ),
              ],
              Padding(
                padding: const EdgeInsets.only(left: 14, top: 8),
                child: Text(
                  'La clé reste chiffrée sur ce téléphone. Elle n\'est envoyée qu\'à ${p.company}.',
                  style: AppFonts.redHat(fontSize: 12, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.5)),
                ),
              ),

              const SizedBox(height: 26),
              const GroupTitle('Modèle'),
              _buildModels(isDark),

              if (_message != null) ...[
                const SizedBox(height: 16),
                _Notice(
                  color: switch (_status) {
                    _Status.ok => AppTheme.success,
                    _Status.noVision => AppTheme.warning,
                    _ => AppTheme.danger,
                  },
                  icon: switch (_status) {
                    _Status.ok => Icons.check_circle_rounded,
                    _Status.noVision => Icons.visibility_off_rounded,
                    _ => Icons.error_rounded,
                  },
                  text: _message!,
                ),
              ],

              if (_hadKey) ...[
                const SizedBox(height: 26),
                Center(
                  child: TextButton.icon(
                    onPressed: _deleteKey,
                    style: TextButton.styleFrom(foregroundColor: AppTheme.dangerText),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Supprimer la clé'),
                  ),
                ),
              ],
            ],
          ),

          // Fondu sous la barre d'etat : le texte qui defile n'y heurte pas l'heure.
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: topInset + 24,
            child: IgnorePointer(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Theme.of(context).scaffoldBackgroundColor,
                      Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0),
                    ],
                  ),
                ),
              ),
            ),
          ),

          // En-tete flottant
          Positioned(
            top: topInset + 10,
            left: 16,
            child: LiquidGlassCircle(
              icon: Icons.chevron_left_rounded,
              iconSize: 26,
              tooltip: 'Retour',
              onTap: () => Navigator.of(context).pop(),
            ),
          ),

          // Action principale, posee sur le contenu qui defile
          Positioned(
            left: 20,
            right: 20,
            bottom: bottomInset + 16,
            child: SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: _status == _Status.checking ? null : _verifyAndUse,
                child: _status == _Status.checking
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(strokeWidth: 2, color: ink.withValues(alpha: 0.6)),
                          ),
                          const SizedBox(width: 10),
                          const Text('Vérification…'),
                        ],
                      )
                    : Text('Vérifier et utiliser ${p.shortName}'),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildKeyField(bool isDark) {
    final ink = AppTheme.ink(isDark);
    final empty = _key.text.isEmpty;
    return Container(
      padding: const EdgeInsets.only(left: 14, right: 6),
      decoration: BoxDecoration(
        color: isDark ? ink.withValues(alpha: 0.08) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.key_rounded, size: 18, color: ink.withValues(alpha: 0.5)),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              controller: _key,
              obscureText: _obscure,
              autocorrect: false,
              enableSuggestions: false,
              cursorColor: ink,
              style: AppFonts.redHat(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
              decoration: InputDecoration(
                hintText: p.keyPrefix == null ? 'Collez votre clé' : '${p.keyPrefix}…',
                border: InputBorder.none,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 16),
              ),
              onChanged: (_) {
                if (_status != _Status.idle) _setResult(_Status.idle, null);
              },
            ),
          ),
          if (!empty)
            IconButton(
              tooltip: _obscure ? 'Afficher' : 'Masquer',
              onPressed: () => setState(() => _obscure = !_obscure),
              icon: Icon(_obscure ? Icons.visibility_rounded : Icons.visibility_off_rounded, size: 19, color: ink.withValues(alpha: 0.6)),
            ),
          GlassPress(
            onTap: empty ? _paste : () => setState(() => _key.clear()),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(color: ink.withValues(alpha: 0.1), borderRadius: BorderRadius.circular(999)),
              child: Text(
                empty ? 'Coller' : 'Effacer',
                style: AppFonts.redHat(fontSize: 13, fontWeight: FontWeight.w800, color: ink),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModels(bool isDark) {
    final ink = AppTheme.ink(isDark);
    final models = p.availableModels;
    Widget row({required String title, required bool selected, Widget? trailing, required VoidCallback onTap}) {
      return GlassPress(
        onTap: onTap,
        scale: 0.99,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 13),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                size: 20,
                color: selected ? ink : ink.withValues(alpha: 0.35),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  title,
                  style: AppFonts.redHat(fontSize: 15, fontWeight: selected ? FontWeight.w800 : FontWeight.w600, color: ink),
                ),
              ),
              if (trailing != null) trailing,
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupCard(
          children: [
            for (final m in models)
              row(
                title: m.displayName,
                selected: !_customMode && _model == m.id,
                trailing: _VisionChip(vision: m.supportsVision),
                onTap: () => setState(() {
                  _customMode = false;
                  _model = m.id;
                  _status = _Status.idle;
                  _message = null;
                }),
              ),
            row(
              title: 'Autre modèle…',
              selected: _customMode,
              onTap: () => setState(() {
                _customMode = true;
                if (_customModel.text.isEmpty) _customModel.text = _model;
              }),
            ),
          ],
        ),
        ..._buildRemote(isDark, row, {for (final m in models) m.id}),
        if (_customMode) ...[
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14),
            decoration: BoxDecoration(
        color: isDark ? ink.withValues(alpha: 0.08) : Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
            child: TextField(
              controller: _customModel,
              autocorrect: false,
              cursorColor: ink,
              style: AppFonts.redHat(fontSize: 15, fontWeight: FontWeight.w600, color: ink),
              decoration: InputDecoration(
                hintText: 'Identifiant exact, ex. ${p.defaultModel}',
                border: InputBorder.none,
                contentPadding: const EdgeInsets.symmetric(vertical: 15),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// Modeles du compte, en plus des suggestions : l'app suit ainsi les
  /// nouveaux modeles sans mise a jour.
  List<Widget> _buildRemote(
    bool isDark,
    Widget Function({required String title, required bool selected, Widget? trailing, required VoidCallback onTap}) row,
    Set<String> curated,
  ) {
    final ink = AppTheme.ink(isDark);
    final muted = AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w600, color: ink.withValues(alpha: 0.5));
    if (ModelCatalog.endpointFor(p) == null) return const [];

    Widget header(String text, {Widget? action}) => Padding(
          padding: const EdgeInsets.fromLTRB(14, 18, 4, 6),
          child: Row(
            children: [
              Expanded(child: Text(text, style: muted)),
              if (action != null) action,
            ],
          ),
        );

    if (_loadingRemote) {
      return [
        header('Lecture des modèles de votre compte…',
            action: SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: ink.withValues(alpha: 0.5)))),
      ];
    }
    final remote = _remote;
    if (remote == null) {
      if (_key.text.trim().isEmpty) return const [];
      return [
        header('Un modèle plus récent ?',
            action: TextButton(onPressed: _loadRemote, child: const Text('Voir ceux de mon compte'))),
      ];
    }
    final extra = [for (final m in remote) if (!curated.contains(m.id)) m];
    if (extra.isEmpty) {
      return [
        header(remote.isEmpty ? 'Liste des modèles indisponible pour le moment.' : 'Aucun autre modèle sur votre compte.',
            action: TextButton(onPressed: _loadRemote, child: const Text('Réessayer'))),
      ];
    }
    const preview = 8;
    final shown = _showAllRemote ? extra : extra.take(preview).toList();
    return [
      header('Aussi sur votre compte (${extra.length})',
          action: IconButton(
            onPressed: _loadRemote,
            tooltip: 'Actualiser',
            icon: Icon(Icons.refresh_rounded, size: 18, color: ink.withValues(alpha: 0.5)),
          )),
      GroupCard(
        children: [
          for (final m in shown)
            row(
              title: m.id,
              selected: !_customMode && _model == m.id,
              trailing: m.vision == null ? null : _VisionChip(vision: m.vision!),
              onTap: () => setState(() {
                _customMode = false;
                _model = m.id;
                _status = _Status.idle;
                _message = null;
              }),
            ),
          if (extra.length > preview)
            row(
              title: _showAllRemote ? 'Afficher moins' : 'Afficher les ${extra.length - preview} autres',
              selected: false,
              trailing: Icon(_showAllRemote ? Icons.expand_less_rounded : Icons.expand_more_rounded, color: ink.withValues(alpha: 0.5)),
              onTap: () => setState(() => _showAllRemote = !_showAllRemote),
            ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(left: 14, top: 6),
        child: Text("La vérification confirme qu'un modèle lit bien les photos.", style: muted),
      ),
    ];
  }
}

class _Step extends StatelessWidget {
  final int n;
  final String text;
  final Widget? action;
  const _Step({required this.n, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink(Theme.of(context).brightness == Brightness.dark);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        children: [
          Container(
            width: 30,
            height: 30,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ink.withValues(alpha: 0.1), shape: BoxShape.circle),
            child: Text('$n', style: AppFonts.redHat(fontSize: 14, fontWeight: FontWeight.w800, color: ink)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(text, style: AppFonts.redHat(fontSize: 14.5, fontWeight: FontWeight.w600, color: ink)),
          ),
          if (action != null) ...[const SizedBox(width: 8), action!],
        ],
      ),
    );
  }
}

class _VisionChip extends StatelessWidget {
  final bool vision;
  const _VisionChip({required this.vision});

  @override
  Widget build(BuildContext context) {
    final color = vision ? AppTheme.success : AppTheme.warning;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.16), borderRadius: BorderRadius.circular(999)),
      child: Text(
        vision ? 'Photos' : 'Texte seul',
        style: AppFonts.redHat(fontSize: 11, fontWeight: FontWeight.w800, color: color),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  final Color color;
  final IconData icon;
  final String text;
  final Widget? action;
  const _Notice({required this.color, required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) {
    final ink = AppTheme.ink(Theme.of(context).brightness == Brightness.dark);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(text, style: AppFonts.redHat(fontSize: 13.5, height: 1.35, fontWeight: FontWeight.w600, color: ink)),
          ),
          if (action != null) action!,
        ],
      ),
    );
  }
}
