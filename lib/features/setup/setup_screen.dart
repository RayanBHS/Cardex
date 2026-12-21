import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/models/ai_provider.dart';
import '../../core/models/ai_provider_info.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/cardex_logo.dart';
import '../../core/theme/liquid_glass.dart';
import '../../core/theme/stat_tiles.dart';
import '../settings/ai_provider_screen.dart';

/// Premier lancement : la marque, puis le choix de l'IA qui reconnaitra les
/// voitures. Chaque fournisseur ouvre la meme page que dans les reglages
/// (obtenir la cle, la coller, verifier) ; la configuration n'est validee
/// que lorsque la cle a repondu.
class SetupScreen extends ConsumerStatefulWidget {
  const SetupScreen({super.key});

  @override
  ConsumerState<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends ConsumerState<SetupScreen> {
  bool _choosing = false;

  Future<void> _skipSetup() async {
    final notifier = ref.read(aiSettingsProvider.notifier);
    await notifier.updateProvider(AiProvider.mock);
    await notifier.setOnboardingComplete(true);
  }

  void _open(AiProvider p) {
    Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => AiProviderScreen(provider: p, onboarding: true)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Scaffold(
      body: SafeArea(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          switchInCurve: const Cubic(0.16, 1, 0.3, 1),
          child: _choosing ? _buildChoice(isDark) : _buildWelcome(isDark),
        ),
      ),
    );
  }

  Widget _buildWelcome(bool isDark) {
    final ink = AppTheme.ink(isDark);
    return Padding(
      key: const ValueKey('welcome'),
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          const Spacer(flex: 3),
          CardexMark(width: 200, color: ink),
          const SizedBox(height: 26),
          Text(
            'Cardex',
            style: AppFonts.redHat(fontSize: 40, fontWeight: FontWeight.w800, letterSpacing: -1.4, color: ink),
          ),
          const SizedBox(height: 8),
          Text(
            'Photographiez les voitures que vous croisez,\nl\'IA les reconnaît et les range dans votre collection.',
            textAlign: TextAlign.center,
            style: AppFonts.redHat(fontSize: 15, height: 1.45, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.6)),
          ),
          const Spacer(flex: 4),
          SizedBox(
            width: double.infinity,
            height: 54,
            child: ElevatedButton(
              onPressed: () => setState(() => _choosing = true),
              child: const Text('Choisir mon IA'),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: TextButton(
              onPressed: _skipSetup,
              child: const Text('Essayer sans clé (simulateur)'),
            ),
          ),
          const SizedBox(height: 16),
        ],
      ),
    );
  }

  Widget _buildChoice(bool isDark) {
    final ink = AppTheme.ink(isDark);
    final providers = AiProviderInfo.listed;
    return ListView(
      key: const ValueKey('choice'),
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: LiquidGlassCircle(
            icon: Icons.chevron_left_rounded,
            iconSize: 26,
            tooltip: 'Retour',
            onTap: () => setState(() => _choosing = false),
          ),
        ),
        const SizedBox(height: 20),
        Text(
          'Choisissez votre IA',
          style: AppFonts.redHat(fontSize: 30, fontWeight: FontWeight.w800, letterSpacing: -1, color: ink),
        ),
        const SizedBox(height: 6),
        Text(
          'Il vous faudra une clé API, gratuite chez Gemini. On vous guide à l\'étape suivante.',
          style: AppFonts.redHat(fontSize: 14.5, height: 1.45, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.6)),
        ),
        const SizedBox(height: 22),
        GroupCard(
          children: [
            for (final p in providers)
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _open(p),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: Row(
                    children: [
                      AiProviderAvatar(provider: p, size: 38),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(p.shortName, style: AppFonts.redHat(fontSize: 16, fontWeight: FontWeight.w800, color: ink)),
                                if (p == AiProvider.gemini) ...[
                                  const SizedBox(width: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(color: ink, borderRadius: BorderRadius.circular(999)),
                                    child: Text(
                                      'Recommandé',
                                      style: AppFonts.redHat(fontSize: 11, fontWeight: FontWeight.w800, color: AppTheme.onInk(isDark)),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 2),
                            Text(
                              p.tagline,
                              style: AppFonts.redHat(fontSize: 12.5, fontWeight: FontWeight.w500, color: ink.withValues(alpha: 0.58)),
                            ),
                          ],
                        ),
                      ),
                      Icon(Icons.chevron_right_rounded, color: ink.withValues(alpha: 0.35)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
