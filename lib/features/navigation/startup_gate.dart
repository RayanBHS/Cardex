import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/location_provider.dart';
import '../../core/theme/cardex_logo.dart';
import '../gallery/gallery_viewmodel.dart';

/// Montre la marque qui respire tant que l'accueil n'est pas pret : la
/// collection lue et la position connue (ou refusee). L'accueil se construit
/// dessous pendant ce temps, si bien que la carte est deja la au fondu.
class StartupGate extends ConsumerStatefulWidget {
  final Widget child;
  const StartupGate({super.key, required this.child});

  @override
  ConsumerState<StartupGate> createState() => _StartupGateState();
}

class _StartupGateState extends ConsumerState<StartupGate> {
  /// Le temps que la marque se lise, et que les premieres tuiles arrivent.
  static const _minimum = Duration(milliseconds: 1100);

  /// Jamais plus : une localisation lente ne doit pas bloquer l'app.
  static const _maximum = Duration(seconds: 3);

  bool _minElapsed = false;
  bool _forced = false;
  bool _gone = false;
  Timer? _minTimer;
  Timer? _maxTimer;

  @override
  void initState() {
    super.initState();
    _minTimer = Timer(_minimum, () => setState(() => _minElapsed = true));
    _maxTimer = Timer(_maximum, () => setState(() => _forced = true));
  }

  @override
  void dispose() {
    _minTimer?.cancel();
    _maxTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final captures = ref.watch(galleryViewModelProvider);
    final position = ref.watch(userPositionProvider);
    final ready = _forced || (_minElapsed && !captures.isLoading && !position.isLoading);

    return Stack(
      children: [
        widget.child,
        if (!_gone)
          IgnorePointer(
            ignoring: ready,
            child: AnimatedOpacity(
              opacity: ready ? 0 : 1,
              duration: const Duration(milliseconds: 450),
              curve: Curves.easeOut,
              onEnd: () {
                if (ready) setState(() => _gone = true);
              },
              child: const CardexSplash(),
            ),
          ),
      ],
    );
  }
}
