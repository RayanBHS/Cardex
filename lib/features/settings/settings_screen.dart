import 'dart:async';
import 'dart:convert';
import 'package:archive/archive.dart';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:share_plus/share_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/models/ai_provider.dart';
import '../../core/models/ai_provider_info.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/theme/stat_tiles.dart';
import 'ai_provider_screen.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/repositories/collection_repository.dart';
import '../../core/repositories/settings_repository.dart';
import '../../core/services/backup_service.dart';
import '../../core/services/storage_providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/glass_selector.dart';
import '../gallery/gallery_viewmodel.dart';
import '../map/map_screen.dart';
import '../brands/brands_screen.dart';
import '../brands/collection_stats.dart';

import '../../core/services/cloud_sync_service.dart';
import '../../core/services/google_drive_provider.dart';

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key});

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  /// Fournisseurs qui ont une cle enregistree, pour l'afficher dans la liste.
  Set<AiProvider> _withKey = {};

  CloudAccountInfo? _googleAccount;
  bool _isSyncingCloud = false;

  @override
  void initState() {
    super.initState();
    _refreshKeys();
    _loadCloudAccounts();
  }

  Future<void> _loadCloudAccounts() async {
    var gAcc = await CloudSyncService.getAccountInfo(CloudProvider.googleDrive);

    if (gAcc != null && (gAcc.email.isEmpty || gAcc.email == 'Compte Google')) {
      await CloudSyncService.disconnect(CloudProvider.googleDrive);
      gAcc = null;
    }

    if (mounted) {
      setState(() {
        _googleAccount = gAcc;
      });
    }
  }

  Future<void> _refreshKeys() async {
    final keys = await ref.read(settingsRepositoryProvider).providersWithKey();
    if (mounted) setState(() => _withKey = keys);
  }

  Future<void> _openProvider(AiProvider provider) async {
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AiProviderScreen(provider: provider)),
    );
    await _refreshKeys();
  }

  /// Fournisseur deja configure : un appui suffit pour basculer dessus.
  Future<void> _switchTo(AiProvider provider) async {
    await ref.read(aiSettingsProvider.notifier).updateProvider(provider);
    if (mounted) {
      _showCustomSnackBar('${provider.shortName} est maintenant utilisé.');
    }
  }

  void _showCustomSnackBar(String text, {Color? backgroundColor}) {
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final double marginBottom = bottomPadding > 0 ? bottomPadding + 90.0 : 96.0;

    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          text,
          style: AppFonts.redHat(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        duration: const Duration(milliseconds: 1500),
        behavior: SnackBarBehavior.floating,
        backgroundColor: backgroundColor,
        margin: EdgeInsets.only(
          bottom: marginBottom,
          left: 20,
          right: 20,
        ),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.sm)),
      ),
    );
  }

  Future<File> _prepareArchive(CollectionRepository repo) async {
    final progress = ValueNotifier<double>(0);
    bool cancelled = false;
    unawaited(showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (context) => PopScope(
            canPop: false,
            child: AlertDialog(
              title: const Text('Préparation de la sauvegarde'),
              content: ValueListenableBuilder<double>(
                  valueListenable: progress,
                  builder: (_, value, __) =>
                      Column(mainAxisSize: MainAxisSize.min, children: [
                        LinearProgressIndicator(value: value),
                        const SizedBox(height: 12),
                        Text('${(value * 100).round()} %')
                      ])),
              actions: [
                TextButton(
                    onPressed: () {
                      cancelled = true;
                    },
                    child: const Text('Annuler'))
              ],
            ))));
    try {
      return await BackupService.exportArchive(repo,
          goals: ref
                  .read(sharedPreferencesProvider)
                  .getStringList('collection_goals') ??
              [],
          onProgress: (value) => progress.value = value,
          isCancelled: () => cancelled);
    } finally {
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
      progress.dispose();
    }
  }

  Future<void> _exportBackup() async {
    try {
      final repo = ref.read(collectionRepositoryProvider);
      final archive = await _prepareArchive(repo);
      final sizeMb = (await archive.length()) / (1024 * 1024);

      if (!mounted) return;
      await Share.shareXFiles(
        [
          XFile(archive.path,
              name: p.basename(archive.path), mimeType: 'application/zip')
        ],
        subject: 'Sauvegarde CARDEX',
      );

      if (!mounted) return;
      _showCustomSnackBar(
        'Sauvegarde exportee (${sizeMb.toStringAsFixed(1)} Mo, photos incluses).',
      );
    } catch (e) {
      if (mounted) {
        _showCustomSnackBar('Erreur lors de l\'export : $e',
            backgroundColor: Colors.red);
      }
    }
  }

  Future<void> _importBackup() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Importer une sauvegarde',
            style: AppFonts.redHat(fontWeight: FontWeight.bold)),
        content: Text(
          'Votre collection actuelle sera entierement remplacee par le contenu '
          'de la sauvegarde.\n\nSi le fichier est illisible, rien ne sera '
          'modifie.',
          style: AppFonts.redHat(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text('Annuler', style: AppFonts.redHat(color: Colors.grey)),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text('Choisir un fichier',
                style: AppFonts.redHat(
                    fontWeight: FontWeight.bold,
                    color: Theme.of(context).colorScheme.primary)),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    try {
      final picked = await FilePicker.pickFiles(
        type: FileType.any,
        dialogTitle: 'Selectionner une sauvegarde CARDEX',
      );
      final pickedPath = picked?.files.single.path;
      if (pickedPath == null) return;

      final repo = ref.read(collectionRepositoryProvider);
      final restored = await BackupService.importFrom(File(pickedPath), repo);

      unawaited(ref.read(galleryViewModelProvider.notifier).loadCaptures());
      ref.invalidate(brandsProvider);
      ref.invalidate(collectionStatsProvider);

      if (!mounted) return;
      _showCustomSnackBar(
        '$restored photo(s) restauree(s) avec succes !',
        backgroundColor: AppTheme.success,
      );
    } catch (e) {
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          surfaceTintColor: Colors.transparent,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: Text('Erreur d\'import',
              style: AppFonts.redHat(fontWeight: FontWeight.bold)),
          content: Text(
            'Le fichier est invalide ou corrompu.\n'
            'Votre collection actuelle n\'a pas ete modifiee.\n\nDetail : $e',
            style: AppFonts.redHat(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: Text('OK',
                  style: AppFonts.redHat(
                      fontWeight: FontWeight.bold,
                      color: Theme.of(context).colorScheme.primary)),
            )
          ],
        ),
      );
    }
  }

  Future<void> _resetDatabase() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Tout effacer',
            style: AppFonts.redHat(
                fontWeight: FontWeight.bold, color: AppTheme.dangerText)),
        content: Text(
            'Cette action va supprimer définitivement toute votre collection de voitures ainsi que toutes les configurations de clé API.\nVoulez-vous continuer ?',
            style: AppFonts.redHat()),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text('Annuler',
                style: AppFonts.redHat(color: Colors.grey[700])),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppTheme.dangerText),
            child: Text('Tout supprimer',
                style: AppFonts.redHat(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    if (confirm == true && mounted) {
      final repo = ref.read(collectionRepositoryProvider);
      await repo.clearAll();

      await ref.read(aiSettingsProvider.notifier).resetAll();
      await ref.read(themeModeProvider.notifier).setThemeMode(ThemeMode.system);

      if (mounted) {
        _showCustomSnackBar('Application réinitialisée.');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeMode = ref.watch(themeModeProvider);
    final aiSettings = ref.watch(aiSettingsProvider);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: EdgeInsets.only(
            left: 20.0,
            right: 20.0,
            top: 20.0,
            bottom: 110.0 + MediaQuery.of(context).padding.bottom,
          ),
          children: [
            _buildSectionHeader('INTELLIGENCE ARTIFICIELLE'),
            const SizedBox(height: 12),
            _buildAiSection(aiSettings, isDark),
            const SizedBox(height: 28),
            _buildSectionHeader('SAUVEGARDE CLOUD (GOOGLE DRIVE)'),
            const SizedBox(height: 12),
            _buildCloudSyncSection(isDark),
            const SizedBox(height: 28),
            _buildSectionHeader('PRÉFÉRENCES APPARENCE'),
            const SizedBox(height: 12),
            _buildSettingsCard(
              isDark,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('THÈME DE L\'APPLICATION',
                      style: AppFonts.redHat(
                          fontSize: 11, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  GlassSelector<ThemeMode>(
                    value: themeMode,
                    onChanged: (mode) =>
                        ref.read(themeModeProvider.notifier).setThemeMode(mode),
                    items: const [
                      GlassSelectorItem(ThemeMode.system, 'Système'),
                      GlassSelectorItem(ThemeMode.light, 'Clair'),
                      GlassSelectorItem(ThemeMode.dark, 'Sombre'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 28),
            _buildSectionHeader('SAUVEGARDE ET DONNÉES'),
            const SizedBox(height: 12),
            _buildSettingsCard(
              isDark,
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Exporter la collection',
                        style: AppFonts.redHat(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        'Copie les données JSON de votre collection.',
                        style: AppFonts.redHat(fontSize: 13)),
                    trailing: const Icon(Icons.ios_share_rounded, size: 20),
                    onTap: _exportBackup,
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Importer une sauvegarde',
                        style: AppFonts.redHat(
                            fontSize: 15, fontWeight: FontWeight.w600)),
                    subtitle: Text(
                        'Restaure une collection à partir d\'un texte JSON.',
                        style: AppFonts.redHat(fontSize: 13)),
                    trailing: const Icon(Icons.download_rounded, size: 20),
                    onTap: _importBackup,
                  ),
                  const Divider(color: Colors.white10, height: 1),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Réinitialiser l\'application',
                        style: AppFonts.redHat(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.dangerText)),
                    subtitle: Text('Supprime toutes les captures et clés API.',
                        style: AppFonts.redHat(fontSize: 13)),
                    trailing: const Icon(Icons.delete_forever_rounded,
                        size: 20, color: AppTheme.dangerText),
                    onTap: _resetDatabase,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Center(
              child: Text(
                'CARDEX v1.1.0',
                style: AppFonts.redHat(
                  fontSize: 12,
                  color: isDark ? Colors.white30 : Colors.black38,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// L'IA utilisee en tete, puis les fournisseurs : un appui ouvre leur page
  /// (obtenir la cle, la coller, verifier), ou bascule dessus s'ils sont prets.
  Widget _buildAiSection(AiSettings ai, bool isDark) {
    final ink = AppTheme.ink(isDark);
    final active =
        ai.provider == AiProvider.custom ? AiProvider.gemini : ai.provider;
    final isMock = active == AiProvider.mock;
    final ready = isMock || _withKey.contains(ai.provider);

    final statusColor = AppTheme.tintOn(
        isMock ? AppTheme.blue : (ready ? AppTheme.success : AppTheme.warning),
        isDark);
    final statusText =
        isMock ? 'Résultats fictifs' : (ready ? 'Prêt' : 'Clé manquante');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // L'IA active
        GlassPress(
          onTap: isMock ? null : () => _openProvider(ai.provider),
          scale: 0.98,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF17171A) : Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                AiProviderAvatar(provider: active, size: 48),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'IA UTILISÉE',
                        style: AppFonts.redHat(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: ink.withValues(alpha: 0.5)),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isMock
                            ? 'Simulateur'
                            : '${active.shortName} · ${active.findModel(ai.model)?.displayName ?? ai.model}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppFonts.redHat(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: ink),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(999)),
                  child: Text(statusText,
                      style: AppFonts.redHat(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: statusColor)),
                ),
              ],
            ),
          ),
        ),
        if (isMock)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
            child: Text(
              'Choisissez un fournisseur ci-dessous pour une vraie reconnaissance des voitures.',
              style: AppFonts.redHat(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  color: ink.withValues(alpha: 0.6)),
            ),
          ),
        const SizedBox(height: 18),
        const GroupTitle('Fournisseurs'),
        GroupCard(
          children: [
            for (final p in AiProviderInfo.listed)
              _buildProviderRow(p, ai, isDark),
            _buildProviderRow(AiProvider.mock, ai, isDark),
          ],
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 8, 14, 0),
          child: Text(
            'Appui long sur un fournisseur pour modifier sa clé ou son modèle.',
            style: AppFonts.redHat(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: ink.withValues(alpha: 0.45)),
          ),
        ),
      ],
    );
  }

  Widget _buildProviderRow(AiProvider p, AiSettings ai, bool isDark) {
    final ink = AppTheme.ink(isDark);
    final isActive = ai.provider == p ||
        (p == AiProvider.gemini && ai.provider == AiProvider.custom);
    final hasKey = p == AiProvider.mock || _withKey.contains(p);

    final Widget trailing;
    if (isActive) {
      trailing = Icon(Icons.check_circle_rounded, size: 22, color: ink);
    } else if (hasKey) {
      trailing = Text('Utiliser',
          style: AppFonts.redHat(
              fontSize: 13.5, fontWeight: FontWeight.w800, color: ink));
    } else {
      trailing = Icon(Icons.chevron_right_rounded,
          size: 22, color: ink.withValues(alpha: 0.35));
    }

    void onTap() {
      if (isActive) {
        if (p != AiProvider.mock) _openProvider(p);
      } else if (hasKey) {
        _switchTo(p);
      } else {
        _openProvider(p);
      }
    }

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      onLongPress: p == AiProvider.mock ? null : () => _openProvider(p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            AiProviderAvatar(provider: p, size: 32),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.shortName,
                      style: AppFonts.redHat(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          color: ink)),
                  Text(
                    p == AiProvider.mock
                        ? 'Sans clé, résultats fictifs'
                        : (hasKey ? 'Clé enregistrée' : p.company),
                    style: AppFonts.redHat(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: hasKey && p != AiProvider.mock
                          ? AppTheme.success
                          : ink.withValues(alpha: 0.55),
                    ),
                  ),
                ],
              ),
            ),
            trailing,
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Text(
      title,
      style: AppFonts.redHat(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildSettingsCard(bool isDark, {required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16.0),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(AppRadius.md),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.30 : 0.04),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
        border: isDark
            ? null
            : Border.all(
                color: Colors.black.withValues(alpha: 0.05),
                width: 0.8,
              ),
      ),
      child: child,
    );
  }

  Widget _buildCloudSyncSection(bool isDark) {
    return Column(
      children: [
        // Carte Google Drive
        _buildSettingsCard(
          isDark,
          child: Column(
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 44,
                  height: 44,
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : const Color(0xFFF3F4F6),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: isDark ? Colors.transparent : Colors.black12),
                  ),
                  child: Image.asset('assets/icons/google_drive.png',
                      fit: BoxFit.contain),
                ),
                title: const Text('Google Drive',
                    style:
                        TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                subtitle: Text(
                  _googleAccount != null
                      ? 'Connecté : ${_googleAccount!.email}'
                      : 'Non connecté • Sauvegarde dans /CARDEX/',
                  style: TextStyle(
                      fontSize: 12,
                      color: _googleAccount != null
                          ? AppTheme.success
                          : (isDark ? Colors.white38 : Colors.black45)),
                ),
                trailing: _googleAccount != null
                    ? TextButton.icon(
                        onPressed: () =>
                            _disconnectCloud(CloudProvider.googleDrive),
                        icon: const Icon(Icons.link_off_rounded,
                            size: 16, color: AppTheme.dangerText),
                        label: const Text('Déconnecter',
                            style: TextStyle(
                                color: AppTheme.dangerText, fontSize: 12)),
                      )
                    : ElevatedButton(
                        onPressed: _connectGoogleDrive,
                        style: ElevatedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 8),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(100)),
                        ),
                        child: const Text('Connecter',
                            style: TextStyle(
                                fontSize: 12, fontWeight: FontWeight.bold)),
                      ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 12),

        TextButton.icon(
            onPressed: _isSyncingCloud || _googleAccount == null
                ? null
                : _restoreCloud,
            icon: const Icon(Icons.restore_rounded),
            label: const Text('Restaurer depuis Drive')),
        // Boutons d'action cloud (Sauvegarder + Auto-sync)
        _buildSettingsCard(
          isDark,
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed: _isSyncingCloud ? null : _triggerCloudSync,
                  icon: _isSyncingCloud
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.sync_rounded, size: 18),
                  label: Text(_isSyncingCloud
                      ? 'Synchronisation Cloud en cours…'
                      : 'Sauvegarder vers le Cloud maintenant'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(100)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _connectGoogleDrive() async {
    // 1. Ouvrir le navigateur vers la mire Google OAuth
    await GoogleDriveProvider.openGoogleOAuthPage();
    if (!mounted) return;

    // 2. Demander le jeton d'accès obtenu pour valider réellement la connexion
    final tokenController = TextEditingController();
    final String? token = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Row(
          children: [
            Image.asset('assets/icons/google_drive.png',
                width: 28, height: 28, fit: BoxFit.contain),
            const SizedBox(width: 10),
            Text('Validation Google Drive',
                style:
                    AppFonts.redHat(fontSize: 17, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'La mire Google s\'est ouverte dans votre navigateur.\n\nCollez le jeton d\'accès (Access Token / Code) obtenu après vous être connecté à votre compte Google :',
              style: AppFonts.redHat(fontSize: 13),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: tokenController,
              style: AppFonts.redHat(fontSize: 13),
              decoration: InputDecoration(
                hintText: 'Coller le jeton OAuth ici...',
                hintStyle: AppFonts.redHat(color: Colors.grey),
                prefixIcon: const Icon(Icons.key_rounded, color: Colors.grey),
                filled: true,
                fillColor:
                    Theme.of(context).colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: Text('Annuler',
                style: AppFonts.redHat(color: Colors.grey[700])),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(ctx).pop(tokenController.text.trim()),
            style: ElevatedButton.styleFrom(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(100)),
            ),
            child: Text('Valider le Jeton',
                style: AppFonts.redHat(fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );

    tokenController.dispose();

    if (token != null && token.isNotEmpty) {
      final info = await GoogleDriveProvider.authenticateWithToken(token);
      if (info != null && info.email.isNotEmpty && mounted) {
        setState(() => _googleAccount = info);
        _showCustomSnackBar('Connecté à Google Drive (${info.email}) !');
        return;
      }
    }

    if (mounted) {
      _showCustomSnackBar('Connexion non finalisée.');
    }
  }

  Future<void> _disconnectCloud(CloudProvider provider) async {
    await CloudSyncService.disconnect(provider);
    if (mounted) {
      setState(() {
        if (provider == CloudProvider.googleDrive) _googleAccount = null;
      });
      _showCustomSnackBar('Compte déconnecté.');
    }
  }

  Future<void> _restoreCloud() async {
    setState(() => _isSyncingCloud = true);
    File? downloaded;
    try {
      final backups = await GoogleDriveProvider.listBackups();
      if (!mounted) return;
      final selected = await showModalBottomSheet<Map<String, dynamic>>(
          context: context,
          builder: (context) => SafeArea(
                  child: ListView(shrinkWrap: true, children: [
                Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('Vos sauvegardes',
                        style: AppFonts.redHat(
                            fontSize: 24, fontWeight: FontWeight.w800))),
                if (backups.isEmpty)
                  const ListTile(title: Text('Aucune sauvegarde disponible.')),
                for (final backup in backups)
                  ListTile(
                      leading: const Icon(Icons.restore_rounded),
                      title: Text(backup['name'] as String),
                      subtitle: Text(backup['createdTime'] as String? ?? ''),
                      onTap: () => Navigator.pop(context, backup)),
              ])));
      if (selected == null) return;
      downloaded = await GoogleDriveProvider.fetchLatestBackupArchive(
          backupId: selected['id'] as String);
      if (downloaded == null) {
        throw const FormatException('Téléchargement impossible');
      }
      final bytes = await downloaded.readAsBytes();
      final jsonBytes = bytes.length > 3 && bytes[0] == 0x50 && bytes[1] == 0x4b
          ? ZipDecoder()
              .decodeBytes(bytes)
              .findFile(BackupService.manifestName)!
              .content
          : bytes;
      final bundle = BackupService.parseManifest(
          jsonDecode(utf8.decode(jsonBytes)) as Map<String, dynamic>);
      if (!mounted) return;
      final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
                  title: const Text('Restaurer cette sauvegarde ?'),
                  content: Text(
                      '${bundle.captures.length} photos, ${bundle.models.length} modèles. Cette opération remplace votre collection actuelle. Exportez-la avant de continuer si vous souhaitez la conserver.'),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Annuler')),
                    TextButton(
                        onPressed: () => Navigator.pop(context, true),
                        child: const Text('Restaurer'))
                  ]));
      if (confirm != true) return;
      await BackupService.importFrom(
          downloaded, ref.read(collectionRepositoryProvider));
      await ref.read(galleryViewModelProvider.notifier).reload();
      ref.invalidate(brandsProvider);
      ref.invalidate(collectionStatsProvider);
      ref.invalidate(mapCapturesProvider);
      if (mounted) _showCustomSnackBar('Collection restaurée.');
    } catch (_) {
      if (mounted) {
        _showCustomSnackBar(
            'Restauration impossible. Vérifiez la connexion et la sauvegarde.');
      }
    } finally {
      if (downloaded != null && await downloaded.exists()) {
        await downloaded.delete();
      }
      if (mounted) setState(() => _isSyncingCloud = false);
    }
  }

  Future<void> _triggerCloudSync() async {
    if (_googleAccount == null) {
      _showCustomSnackBar('Veuillez d\'abord connecter Google Drive.');
      return;
    }

    setState(() => _isSyncingCloud = true);

    try {
      final repo = ref.read(collectionRepositoryProvider);
      final archive = await _prepareArchive(repo);
      bool successGoogle;
      try {
        successGoogle = await GoogleDriveProvider.uploadBackupArchive(archive);
      } finally {
        if (await archive.exists()) await archive.delete();
      }

      if (mounted) {
        setState(() => _isSyncingCloud = false);
        if (successGoogle) {
          _showCustomSnackBar('Collection synchronisée sur Google Drive !');
        } else {
          _showCustomSnackBar('Erreur lors de la synchronisation Cloud.');
        }
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSyncingCloud = false);
        _showCustomSnackBar('Erreur de sauvegarde : $e');
      }
    }
  }
}
