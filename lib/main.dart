import 'package:flutter/foundation.dart';
import 'dart:async';
import 'dart:math';
import 'dart:typed_data';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'quotes.dart';
import 'records.dart';
import 'update.dart';

const MethodChannel _channel = DemoChannel();

class AppItem {
  final String name;
  final String package;
  AppItem(this.name, this.package);
}

// Talks to the Kotlin code
class Blocker {
  static Future<bool> hasUsage() async =>
      (await _channel.invokeMethod<bool>('hasUsageAccess')) ?? false;
  static Future<bool> hasOverlay() async =>
      (await _channel.invokeMethod<bool>('hasOverlay')) ?? false;
  static Future<void> openUsage() => _channel.invokeMethod('openUsageSettings');
  static Future<void> openOverlay() => _channel.invokeMethod('openOverlaySettings');
  static Future<void> start(List<String> allowed) =>
      _channel.invokeMethod('startBlocking', allowed);
  static Future<void> stop() => _channel.invokeMethod('stopBlocking');

  static Future<Uint8List?> icon(String pkg) =>
      _channel.invokeMethod<Uint8List>('getIcon', pkg);
  static Future<void> launch(String pkg) => _channel.invokeMethod('launchApp', pkg);

  static Future<List<AppItem>> getApps() async {
    final list = await _channel.invokeMethod<List<dynamic>>('getApps') ?? [];
    return list
        .map((e) => AppItem(e['name'] as String, e['package'] as String))
        .toList();
  }
}

void main() => runApp(const FocusNestApp());

class FocusNestApp extends StatelessWidget {
  const FocusNestApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FocusNest',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
          colorSchemeSeed: const Color(0xFF7CF5D4),
          brightness: Brightness.dark,
          useMaterial3: true),
      home: const SplashScreen(),
    );
  }
}

// ---------------- HOME SCREEN ----------------
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});
  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int minutes = 25;
  List<String> allowed = [];

  @override
  void initState() {
    super.initState();
    loadAllowed();
    checkForUpdate(context);
  }

  Future<void> loadAllowed() async {
    final prefs = await SharedPreferences.getInstance();
    setState(() => allowed = prefs.getStringList('allowed') ?? []);
  }

  Future<void> askPermission(String title, String text, Future<void> Function() open) {
    return showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              open();
            },
            child: const Text('Open settings'),
          ),
        ],
      ),
    );
  }

  Future<void> startFocus() async {
    if (!await Blocker.hasUsage()) {
      await askPermission('Usage access needed',
          'Find FocusNest in the list and turn it ON. Then come back and press Start again.',
          Blocker.openUsage);
      return;
    }
    if (!await Blocker.hasOverlay()) {
      await askPermission('Display over other apps needed',
          'Find FocusNest in the list and turn it ON. Then come back and press Start again.',
          Blocker.openOverlay);
      return;
    }
    if (!mounted) return;
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => FocusScreen(minutes: minutes, allowed: allowed)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: NightSky(
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('FocusNest',
                  style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Study without distractions'),
              const SizedBox(height: 40),
              Text('$minutes min',
                  style: const TextStyle(fontSize: 48, fontWeight: FontWeight.w600)),
              Slider(
                value: minutes.toDouble(),
                min: 1,
                max: 120,
                divisions: 119,
                onChanged: (v) => setState(() => minutes = v.round()),
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  onPressed: () async {
                    await Navigator.push(context,
                        MaterialPageRoute(builder: (_) => const AllowedAppsScreen()));
                    loadAllowed();
                  },
                  child: Text('Choose study apps (${allowed.length} selected)'),
                ),
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  onPressed: startFocus,
                  child: const Text('Start Focus', style: TextStyle(fontSize: 18)),
                ),
              ),
              TextButton(
                onPressed: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => const RecordsScreen())),
                child: const Text('My study records'),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }
}

// ---------------- ALLOWED APPS SCREEN ----------------
class AllowedAppsScreen extends StatefulWidget {
  const AllowedAppsScreen({super.key});
  @override
  State<AllowedAppsScreen> createState() => _AllowedAppsScreenState();
}

class _AllowedAppsScreenState extends State<AllowedAppsScreen> {
  List<AppItem> apps = [];
  Set<String> selected = {};
  bool loading = true;

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = (prefs.getStringList('allowed') ?? []).toSet();
    final list = await Blocker.getApps();
    setState(() {
      selected = saved;
      apps = list;
      loading = false;
    });
  }

  Future<void> toggle(String pkg, bool on) async {
    setState(() {
      if (on) {
        selected.add(pkg);
      } else {
        selected.remove(pkg);
      }
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList('allowed', selected.toList());
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Choose study apps')),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: apps.length,
              itemBuilder: (context, i) {
                final app = apps[i];
                return CheckboxListTile(
                  title: Text(app.name),
                  subtitle: Text(app.package, style: const TextStyle(fontSize: 11)),
                  value: selected.contains(app.package),
                  onChanged: (v) => toggle(app.package, v ?? false),
                );
              },
            ),
    );
  }
}

// ---------------- FOCUS SCREEN ----------------
class FocusScreen extends StatefulWidget {
  final int minutes;
  final List<String> allowed;
  const FocusScreen({super.key, required this.minutes, required this.allowed});
  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  late DateTime endTime;
  late int total;
  String note = '';
  int left = 0;
  Timer? timer;
  Timer? exitTimer;
  int? exitLeft;
  bool caught = false;
  String line = '';
  DateTime shownAt = DateTime(2000);
  late final List<Future<Uint8List?>> icons;

  @override
  void initState() {
    super.initState();
    total = widget.minutes * 60;
    left = total;
    endTime = DateTime.now().add(Duration(seconds: total));
    icons = widget.allowed.map(Blocker.icon).toList();
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'caught' && mounted && left > 0 && DateTime.now().difference(shownAt).inSeconds >= 3) {
        setState(() {
          caught = true;
          line = nextLine();
          shownAt = DateTime.now();
        });
      }
    });
    startTimer();
  }

  void startTimer() {
    timer?.cancel();
    Blocker.start(widget.allowed);
    timer = Timer.periodic(const Duration(seconds: 1), (t) {
      final remaining = endTime.difference(DateTime.now()).inSeconds;
      if (remaining <= 0) {
        t.cancel();
        exitTimer?.cancel();
        Blocker.stop();
        saveSession(total);
        setState(() {
          left = 0;
          exitLeft = null;
          note = finishNotes[Random().nextInt(finishNotes.length)];
        });
      } else {
        setState(() => left = remaining);
      }
    });
  }

  void addTime(int mins) {
    setState(() {
      total = mins * 60;
      left = total;
      caught = false;
      endTime = DateTime.now().add(Duration(seconds: total));
    });
    startTimer();
  }

  @override
  void dispose() {
    timer?.cancel();
    exitTimer?.cancel();
    Blocker.stop();
    _channel.setMethodCallHandler(null);
    super.dispose();
  }

  String get timeText {
    final m = (left ~/ 60).toString().padLeft(2, '0');
    final s = (left % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  // Emergency exit: wait 30 seconds, tap again to cancel
  void tapExit() {
    if (exitLeft != null) {
      exitTimer?.cancel();
      setState(() => exitLeft = null);
      return;
    }
    setState(() => exitLeft = 30);
    exitTimer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (exitLeft! <= 1) {
        t.cancel();
        saveSession(total - left);
        Navigator.pop(context);
      } else {
        setState(() => exitLeft = exitLeft! - 1);
      }
    });
  }

  Widget studyApps() => Wrap(
        spacing: 16,
        runSpacing: 16,
        alignment: WrapAlignment.center,
        children: [
          for (var i = 0; i < widget.allowed.length; i++)
            GestureDetector(
              onTap: () {
                setState(() => caught = false);
                Blocker.launch(widget.allowed[i]);
              },
              child: FutureBuilder<Uint8List?>(
                future: icons[i],
                builder: (_, snap) => snap.data == null
                    ? const Icon(Icons.apps, size: 48)
                    : Image.memory(snap.data!, width: 48, height: 48),
              ),
            ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final finished = left == 0;
    return PopScope(
      canPop: finished,
      child: Scaffold(
        body: NightSky(
          child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: caught && !finished
                  ? Column(children: [
                      const DancingBird(size: 220),
                      const SizedBox(height: 20),
                      Text(line,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
                      const SizedBox(height: 16),
                      Text('$timeText left', style: const TextStyle(fontSize: 34)),
                      const SizedBox(height: 24),
                      studyApps(),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: () => setState(() => caught = false),
                        child: const Text('Back to study'),
                      ),
                    ])
                  : Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(finished ? 'Well done! 🎉' : 'Stay focused!',
                    style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold)),
                const SizedBox(height: 40),
                SizedBox(
                  width: 260,
                  height: 260,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 260,
                        height: 260,
                        child: CircularProgressIndicator(
                          value: left / total,
                          strokeWidth: 12,
                        ),
                      ),
                      Text(timeText,
                          style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w600)),
                    ],
                  ),
                ),
                const SizedBox(height: 30),
                if (finished) const DancingBird(size: 140) else studyApps(),
                const SizedBox(height: 30),
                if (finished)
                  Column(children: [
                    Text(note,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontSize: 20)),
                    const SizedBox(height: 16),
                    Wrap(spacing: 10, children: [
                      for (final m in [5, 10, 15])
                        OutlinedButton(
                            onPressed: () => addTime(m), child: Text('+$m min')),
                    ]),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('Back to Home'),
                    ),
                  ])
                else
                  TextButton(
                    onPressed: tapExit,
                    child: Text(exitLeft == null
                        ? 'Emergency exit'
                        : 'Exiting in ${exitLeft}s (tap to cancel)'),
                  ),
              ],
            ),
          ),
        ),
        ),
        ),
      ),
    );
  }
}

// ---------------- FUN PARTS ----------------


class Loop extends StatefulWidget {
  final Widget Function(double t) builder;
  final int seconds;
  const Loop({super.key, required this.seconds, required this.builder});
  @override
  State<Loop> createState() => _LoopState();
}

class _LoopState extends State<Loop> with SingleTickerProviderStateMixin {
  late final AnimationController c =
      AnimationController(vsync: this, duration: Duration(seconds: widget.seconds))..repeat();
  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: c, builder: (_, __) => widget.builder(c.value));
}

class NightSky extends StatelessWidget {
  final Widget child;
  const NightSky({super.key, required this.child});
  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        Loop(seconds: 12, builder: (t) => CustomPaint(painter: SkyPainter(t))),
        child,
      ]);
}

class SkyPainter extends CustomPainter {
  final double t;
  SkyPainter(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFF0B0930), Color(0xFF2B1B6B), Color(0xFF0E4A5C)],
          ).createShader(rect));
    final r = Random(5);
    for (var i = 0; i < 70; i++) {
      final p = Offset(r.nextDouble() * size.width, r.nextDouble() * size.height);
      final glow = 0.5 + 0.5 * sin(t * 2 * pi * (1 + i % 4) + i);
      canvas.drawCircle(p, 1.5, Paint()..color = Colors.white.withValues(alpha: 0.2 + 0.7 * glow));
    }
    for (var i = 0; i < 12; i++) {
      final x = r.nextDouble() * size.width + 25 * sin(t * 2 * pi + i);
      final y = size.height * ((r.nextDouble() - t) % 1.0);
      final paint = Paint()..color = const Color(0xFFFFD27A).withValues(alpha: 0.25);
      canvas.drawCircle(Offset(x, y), 9, paint);
      canvas.drawCircle(Offset(x, y), 3, Paint()..color = const Color(0xFFFFE7A8));
    }
  }

  @override
  bool shouldRepaint(SkyPainter old) => old.t != t;
}

class DancingBird extends StatelessWidget {
  final double size;
  const DancingBird({super.key, required this.size});
  @override
  Widget build(BuildContext context) => Loop(
        seconds: 1,
        builder: (t) {
          final s = sin(t * 2 * pi);
          return Transform.translate(
            offset: Offset(s * 18, -(s.abs()) * 24),
            child: Transform.rotate(
              angle: s * 0.2,
              child: CustomPaint(size: Size.square(size), painter: BirdPainter(t)),
            ),
          );
        },
      );
}

class BirdPainter extends CustomPainter {
  final double t;
  BirdPainter(this.t);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 100);
    Paint p(int c) => Paint()..color = Color(c);
    final leg = Paint()
      ..color = const Color(0xFFF4A93F)
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(42, 78), const Offset(38, 94), leg);
    canvas.drawLine(const Offset(58, 78), const Offset(62, 94), leg);
    final flap = sin(t * 4 * pi) * 0.6;
    for (final side in [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(50 + side * 26, 52);
      canvas.rotate(side * (flap - 0.3));
      canvas.drawOval(Rect.fromLTWH(side < 0 ? -26 : 0, -8, 26, 16), p(0xFF35D6C0));
      canvas.restore();
    }
    canvas.drawCircle(const Offset(50, 50), 32, p(0xFF7CF5D4));
    canvas.drawOval(const Rect.fromLTWH(34, 52, 32, 26), p(0xFFFFF6DC));
    for (final x in [39.0, 61.0]) {
      canvas.drawCircle(Offset(x, 40), 8, p(0xFFFFFFFF));
      canvas.drawCircle(Offset(x, 41), 4, p(0xFF1B1650));
    }
    canvas.drawPath(
        Path()
          ..moveTo(43, 49)
          ..lineTo(57, 49)
          ..lineTo(50, 59)
          ..close(),
        p(0xFFF4A93F));
  }

  @override
  bool shouldRepaint(BirdPainter old) => old.t != t;
}

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});
  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    Future.delayed(const Duration(milliseconds: 2500), () {
      if (mounted) {
        Navigator.pushReplacement(
            context, MaterialPageRoute(builder: (_) => const HomeScreen()));
      }
    });
  }

  @override
  Widget build(BuildContext context) => const Scaffold(
        body: NightSky(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              DancingBird(size: 180),
              SizedBox(height: 24),
              Text('FocusNest', style: TextStyle(fontSize: 40, fontWeight: FontWeight.bold)),
              SizedBox(height: 8),
              Text('Your cosy place to study'),
            ],
          ),
        ),
      );
}
// In the browser demo there is no Android, so return sample answers
class DemoChannel extends MethodChannel {
  const DemoChannel() : super('focusnest/blocker');
  @override
  Future<T?> invokeMethod<T>(String method, [dynamic arguments]) async {
    if (!kIsWeb) return super.invokeMethod<T>(method, arguments);
    if (method == 'hasUsageAccess' || method == 'hasOverlay') return true as T;
    if (method == 'getApps') {
      return <dynamic>[
        {'name': 'Notes', 'package': 'demo.notes'},
        {'name': 'Dictionary', 'package': 'demo.dictionary'},
      ] as T;
    }
    return null;
  }
}