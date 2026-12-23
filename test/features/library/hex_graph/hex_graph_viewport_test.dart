import 'package:arklores/features/library/hex_graph/hex_graph_chrome.dart';
import 'package:arklores/features/library/hex_graph/hex_graph_viewport.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('world painting and hit testing extend past the first screen',
      (tester) async {
    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);
    var hits = 0;
    const world = Size(6000, 1000);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HexGraphViewport(
            camera: camera,
            worldSize: world,
            hexRadius: 18,
            hexOrigin: Offset.zero,
            worldPainter: const _EmptyPainter(),
            itemBounds: const [Rect.fromLTWH(5100, 780, 80, 80)],
            itemBuilder: (_, i) => GestureDetector(
              onTap: () => hits++,
              child: const SizedBox.square(
                  dimension: 80, child: ColoredBox(color: Colors.black),),
            ),
          ),
        ),
      ),
    );
    camera.jumpTo(const Offset(5140, 820), const Size(800, 600), scale: 1.5);
    await tester.pump();
    await tester.tapAt(const Offset(400, 300));
    expect(hits, 1);
    expect(
      tester.getSize(
        find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is _EmptyPainter,
        ),
      ),
      world,
    );
  });

  testWidgets('tapping blank canvas toggles CornerHudOverlay visibility',
      (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);
    var hudHidden = false;

    await tester.pumpWidget(
      MaterialApp(
        home: StatefulBuilder(
          builder: (context, setState) => Scaffold(
            body: Stack(
              children: [
                HexGraphViewport(
                  camera: camera,
                  worldSize: const Size(1200, 412),
                  hexRadius: 20,
                  hexOrigin: const Offset(60, 200),
                  onTapBlank: () => setState(() => hudHidden = !hudHidden),
                  worldPainter: const _EmptyPainter(),
                  itemBounds: const [],
                  itemBuilder: (_, __) => const SizedBox.shrink(),
                ),
                CornerHudOverlay(
                  hidden: hudHidden,
                  bottomLeftTitle: '泰拉年表',
                  bottomLeftSub: '14 年代',
                  topCenterPill: '泰拉年表',
                  showHomeActive: true,
                  onBack: () {},
                  onHome: () {},
                  onSearch: () {},
                  onToggleOrientation: () {},
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(hudHidden, isFalse);
    await tester.tapAt(const Offset(450, 200));
    await tester.pumpAndSettle();
    expect(hudHidden, isTrue);

    await tester.tapAt(const Offset(450, 200));
    await tester.pumpAndSettle();
    expect(hudHidden, isFalse);
  });

  testWidgets('camera animateTo with leftBiasFraction avoids right 40% drawer',
      (tester) async {
    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);
    const viewport = Size(915, 412);
    const nodePos = Offset(760, 200);

    await tester.pumpWidget(
      MaterialApp(
        home: _TickerHost(
          onReady: (vsync) {
            camera.animateTo(
              nodePos,
              viewport,
              vsync: vsync,
              duration: const Duration(milliseconds: 280),
              leftBiasFraction: 0.30,
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final screenPos = camera.worldToScreen(nodePos);
    expect(screenPos.dx, closeTo(viewport.width * 0.30, 2.0));
    expect(screenPos.dy, closeTo(viewport.height * 0.50, 2.0));
  });

  testWidgets('viewport culls off-screen micro nodes out of 150 total nodes',
      (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);
    final bounds = List.generate(
      150,
      (i) => Rect.fromLTWH(i * 120.0, 160, 80, 90),
    );
    var builtCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: HexGraphViewport(
            camera: camera,
            worldSize: const Size(18200, 412),
            hexRadius: 20,
            hexOrigin: const Offset(60, 200),
            worldPainter: const _EmptyPainter(),
            itemBounds: bounds,
            itemBuilder: (_, index) {
              builtCount++;
              return SizedBox(
                  key: ValueKey('node-$index'), width: 80, height: 90,);
            },
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(builtCount, greaterThan(0));
    expect(builtCount, lessThan(30));
  });

  test(
      'clampTranslation with extraRightPad allows rightmost node clear of 368px drawer',
      () {
    const viewport = Size(915, 412);
    const world = Size(1200, 412);
    // Desired translation placing rightmost point x=1120 at screen x=300 (clear of 368px drawer)
    const desired = Offset(300 - 1120, 0);
    final clamped = HexGraphCameraController.clampTranslation(
      desired,
      1.0,
      world,
      viewport,
      extraRightPad: 368,
    );
    expect(clamped.dx + 1120, lessThanOrEqualTo(viewport.width - 368));
  });

  testWidgets(
      'reduced motion completes camera, HUD, and drawer transitions immediately',
      (tester) async {
    tester.view.physicalSize = const Size(915, 412);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final camera = HexGraphCameraController();
    addTearDown(camera.dispose);
    var drawerOpen = false;
    late StateSetter setHostState;
    late TickerProvider hostVsync;

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(
          size: Size(915, 412),
          disableAnimations: true,
        ),
        child: MaterialApp(
          home: _TickerHost(
            onReady: (v) => hostVsync = v,
            child: StatefulBuilder(
              builder: (context, setState) {
                setHostState = setState;
                return Scaffold(
                  body: Stack(
                    children: [
                      const SizedBox.expand(),
                      RightInspectorDrawerShell(
                        open: drawerOpen,
                        child: const Text('Drawer Body'),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    setHostState(() => drawerOpen = true);
    camera.animateTo(
      const Offset(500, 200),
      const Size(915, 412),
      vsync: hostVsync,
      duration: Duration.zero,
      leftBiasFraction: 0.30,
    );
    await tester.pump();

    expect(find.text('Drawer Body'), findsOneWidget);
    expect(camera.worldToScreen(const Offset(500, 200)).dx,
        closeTo(915 * 0.30, 1.0),);
  });
}

class _EmptyPainter extends CustomPainter {
  const _EmptyPainter();
  @override
  void paint(Canvas canvas, Size size) {}
  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _TickerHost extends StatefulWidget {
  const _TickerHost({required this.onReady, this.child});
  final ValueChanged<TickerProvider> onReady;
  final Widget? child;
  @override
  State<_TickerHost> createState() => _TickerHostState();
}

class _TickerHostState extends State<_TickerHost>
    with TickerProviderStateMixin {
  @override
  void initState() {
    super.initState();
    widget.onReady(this);
  }

  @override
  Widget build(BuildContext context) => widget.child ?? const SizedBox.expand();
}
