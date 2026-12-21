import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_fonts.dart';
import '../../core/providers/settings_provider.dart';
import '../../core/theme/liquid_glass.dart';
import '../gallery/gallery_screen.dart';
import '../brands/brands_screen.dart';
import '../success/success_screen.dart';
import '../settings/settings_screen.dart';
import '../capture/capture_screen.dart';

/// Mesures du dock, partagees avec les ecrans qui doivent finir au-dessus.
class DockMetrics {
  DockMetrics._();

  static const double height = 62;
  static const double actionSize = 62;
  static const double gap = 10;
  static const double maxTabWidth = 67;

  /// Distance entre le bas de l'ecran et le bas du dock.
  static double bottom(BuildContext context) {
    final inset = MediaQuery.of(context).padding.bottom;
    return inset > 0 ? inset + 8 : 22;
  }

  /// Hauteur totale reservee en bas d'un ecran pour ne pas finir sous le dock.
  static double reserved(BuildContext context) => bottom(context) + height;
}

class _Tab {
  final IconData icon;
  final IconData activeIcon;
  final String label;
  const _Tab(this.icon, this.activeIcon, this.label);
}

const _tabs = [
  _Tab(Icons.home_outlined, Icons.home_rounded, 'Accueil'),
  _Tab(Icons.grid_view_outlined, Icons.grid_view_rounded, 'Collection'),
  _Tab(Icons.emoji_events_outlined, Icons.emoji_events_rounded, 'Succès'),
  _Tab(Icons.tune_outlined, Icons.tune_rounded, 'Menu'),
];

class MainNavigationScreen extends ConsumerStatefulWidget {
  const MainNavigationScreen({super.key});

  @override
  ConsumerState<MainNavigationScreen> createState() =>
      _MainNavigationScreenState();
}

class _MainNavigationScreenState extends ConsumerState<MainNavigationScreen>
    with SingleTickerProviderStateMixin {
  int _currentIndex = 0;
  bool _isAnimatingToPage = false;
  late final PageController _pageController;

  // ── Lentille ──────────────────────────────────────────────────────────────
  // Position en « index d'onglet » (0.0 a 3.0) : elle suit le glissement des
  // pages, le doigt, ou s'anime avec rebond vers l'onglet choisi.
  final _lensPosition = ValueNotifier<double>(0);
  double get _lens => _lensPosition.value;
  set _lens(double value) => _lensPosition.value = value;
  bool _dragging = false;
  late final AnimationController _lensController;
  Animation<double>? _lensAnimation;

  static const _bounce = Cubic(0.3, 1.3, 0.5, 1);

  final List<Widget> _screens = const [
    GalleryScreen(),
    BrandsScreen(),
    SuccessScreen(),
    SettingsScreen(),
  ];

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _currentIndex)
      ..addListener(_followPage);
    _lensController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 460),
    )..addListener(() {
        final a = _lensAnimation;
        if (a != null) _lens = a.value;
      });
  }

  @override
  void dispose() {
    _pageController.removeListener(_followPage);
    _pageController.dispose();
    _lensController.dispose();
    _lensPosition.dispose();
    super.dispose();
  }

  /// Quand on fait glisser les pages au doigt, la lentille les accompagne.
  void _followPage() {
    if (_isAnimatingToPage || _dragging || _lensController.isAnimating) return;
    final page = _pageController.page;
    if (page != null) _lens = page;
  }

  void _moveLensTo(int index) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) {
      _lensController.stop();
      _lens = index.toDouble();
      return;
    }
    _lensAnimation = Tween<double>(begin: _lens, end: index.toDouble())
        .chain(CurveTween(curve: _bounce))
        .animate(_lensController);
    _lensController.forward(from: 0);
  }

  void _select(int index) {
    if (_currentIndex == index) {
      _moveLensTo(index);
      if (index == 0 || index == 1) {
        ref.read(searchFocusTriggerProvider.notifier).state++;
      }
      return;
    }
    HapticFeedback.selectionClick();
    setState(() {
      _currentIndex = index;
      _isAnimatingToPage = true;
    });
    _moveLensTo(index);
    _pageController
        .animateToPage(
      index,
      duration: const Duration(milliseconds: 380),
      curve: const Cubic(0.16, 1, 0.3, 1),
    )
        .then((_) {
      if (mounted) _isAnimatingToPage = false;
    });
  }

  void _openCamera() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (context) => const CaptureScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Edge-to-edge declaratif : AnnotatedRegion applique le style tant que
    // l'ecran est monte, au lieu d'un effet de bord rejoue a chaque rebuild.
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness:
          isDark ? Brightness.light : Brightness.dark,
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        body: Stack(
          children: [
            PageView(
              controller: _pageController,
              physics: const BouncingScrollPhysics(),
              onPageChanged: (index) {
                if (!_isAnimatingToPage) {
                  setState(() => _currentIndex = index);
                }
              },
              children: [
                for (var index = 0; index < _screens.length; index++)
                  TickerMode(
                    enabled: index == _currentIndex,
                    child: _screens[index],
                  ),
              ],
            ),

            // Dock flottant : le contenu defile dessous, seul le verre a de
            // la matiere. Le bandeau lui-meme ne capte aucun appui.
            Positioned(
              left: 0,
              right: 0,
              bottom: DockMetrics.bottom(context),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final available = constraints.maxWidth -
                      32 -
                      DockMetrics.actionSize -
                      DockMetrics.gap;
                  final tabWidth = math.min(
                    DockMetrics.maxTabWidth,
                    (available - 8) / _tabs.length,
                  );
                  return BackdropGroup(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ValueListenableBuilder<double>(
                          valueListenable: _lensPosition,
                          builder: (_, __, ___) => _buildDock(isDark, tabWidth),
                        ),
                        const SizedBox(width: DockMetrics.gap),
                        LiquidGlassCircle(
                          icon: Icons.photo_camera_rounded,
                          size: DockMetrics.actionSize,
                          iconSize: 24,
                          tone: GlassTone.dock,
                          tooltip: 'Photographier une voiture',
                          onTap: _openCamera,
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDock(bool isDark, double tabWidth) {
    const pad = 4.0;
    final hovered = _dragging ? _lens.round() : _currentIndex;

    int indexAt(double dx) =>
        ((dx - pad) / tabWidth).floor().clamp(0, _tabs.length - 1);
    double lensAt(double dx) =>
        ((dx - pad - tabWidth / 2) / tabWidth).clamp(0.0, _tabs.length - 1.0);

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapUp: (d) => _select(indexAt(d.localPosition.dx)),
      // Saisie de la lentille : elle grossit, suit le doigt sans transition,
      // eclaire l'onglet survole et se pose ou on la lache.
      onHorizontalDragStart: (d) {
        _lensController.stop();
        setState(() {
          _dragging = true;
          _lens = lensAt(d.localPosition.dx);
        });
      },
      onHorizontalDragUpdate: (d) {
        final next = lensAt(d.localPosition.dx);
        if (next.round() != _lens.round()) HapticFeedback.selectionClick();
        _lens = next;
      },
      onHorizontalDragEnd: (_) {
        final target = _lens.round();
        setState(() => _dragging = false);
        // Reposer la lentille sur l'onglet deja actif ne doit pas ouvrir la
        // recherche, contrairement a un second appui.
        if (target == _currentIndex) {
          _moveLensTo(target);
        } else {
          _select(target);
        }
      },
      onHorizontalDragCancel: () {
        setState(() => _dragging = false);
        _moveLensTo(_currentIndex);
      },
      child: GlassSurface(
        tone: GlassTone.dock,
        width: tabWidth * _tabs.length + pad * 2,
        height: DockMetrics.height,
        child: Stack(
          children: [
            Positioned(
              left: pad + _lens * tabWidth,
              top: pad,
              bottom: pad,
              width: tabWidth,
              child: AnimatedScale(
                scale: _dragging ? 1.14 : 1,
                duration: const Duration(milliseconds: 260),
                curve: _bounce,
                child: _Lens(isDark: isDark),
              ),
            ),
            Positioned.fill(
              left: pad,
              right: pad,
              child: Row(
                children: [
                  for (var i = 0; i < _tabs.length; i++)
                    SizedBox(
                      width: tabWidth,
                      child: _TabLabel(
                        tab: _tabs[i],
                        active: i == hovered,
                        isDark: isDark,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// La goutte de verre clair qui marque l'onglet actif.
class _Lens extends StatelessWidget {
  final bool isDark;
  const _Lens({required this.isDark});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: isDark
            ? Colors.white.withValues(alpha: 0.16)
            : Colors.black.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.14)
              : Colors.white.withValues(alpha: 0.6),
          width: 0.6,
        ),
      ),
    );
  }
}

class _TabLabel extends StatelessWidget {
  final _Tab tab;
  final bool active;
  final bool isDark;

  const _TabLabel(
      {required this.tab, required this.active, required this.isDark});

  @override
  Widget build(BuildContext context) {
    final base = isDark ? Colors.white : Colors.black;
    final color = base.withValues(alpha: active ? 1 : 0.55);

    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AnimatedScale(
            scale: active ? 1.06 : 1,
            duration: const Duration(milliseconds: 200),
            child: Icon(active ? tab.activeIcon : tab.icon,
                size: 20, color: color),
          ),
          const SizedBox(height: 3),
          Text(
            tab.label,
            maxLines: 1,
            overflow: TextOverflow.fade,
            softWrap: false,
            style: AppFonts.redHat(
              color: color,
              fontSize: 9.6,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.1,
            ),
          ),
        ],
      ),
    );
  }
}
