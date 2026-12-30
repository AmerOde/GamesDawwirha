import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:majlis/features/rounds/round_widgets.dart';
import 'package:majlis/main.dart';
import 'package:majlis/widgets/big_button.dart';
import 'package:majlis/widgets/slab.dart';

/// The real app on a phone of any size, used the way a player does: by what
/// is on the screen. It writes down in [problems] what would have stopped or
/// annoyed them: a button that is off the screen or under something else,
/// whatever runs over its place, letters too small to read, texts cut short,
/// an emoji on a button, where a picture or an icon belongs.
/// It goes on after a problem, to find them all in one go.
///
/// `SHOTS=<folder> flutter test …` also saves a picture of every screen
/// (without emoji: tests have no font for them).
class Phone {
  Phone(this.tester, {this.size = const Size(450, 800), this.bars = EdgeInsets.zero, this.letters = 1, this.name = 'phone', this.onScreen});
  final WidgetTester tester;

  /// The screen in dp, what the system's own bars take of it, and how much
  /// bigger than usual the letters are.
  final Size size;
  final EdgeInsets bars;
  final double letters;

  /// For the pictures.
  final String name;

  /// Hears about every screen, when it has settled.
  final void Function(String screen)? onScreen;

  final problems = <String>[];
  final screens = <String>[];
  final _whole = GlobalKey();
  static final _shots = Platform.environment['SHOTS'];

  /// The pixels to one dp. Only the pictures need more than one.
  static final _sharp = _shots == null ? 1.0 : 2.0;
  static const _plus = 'dev.fluttercommunity.plus';

  /// Opens the app on [home], with [box] behind it, and closes both after
  /// [play]. That begins when the screen has settled, or, with [atOnce], at its
  /// very first frame.
  Future<void> use(ProviderContainer box, Widget home, Future<void> Function() play, {bool atOnce = false}) async {
    final usual = FlutterError.onError;
    FlutterError.onError = _complain;
    try {
      _hold();
      await tester.pumpWidget(
        RepaintBoundary(
          key: _whole,
          child: UncontrolledProviderScope(
            container: box,
            child: DawwerhaApp(home: home),
          ),
        ),
      );
      if (!atOnce) await wait(2);
      await play();
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    } finally {
      FlutterError.onError = usual;
    }
    box.dispose();
  }

  void _hold() {
    tester.view
      ..physicalSize = size * _sharp
      ..devicePixelRatio = _sharp
      ..padding = FakeViewPadding(top: bars.top * _sharp, bottom: bars.bottom * _sharp)
      ..viewPadding = FakeViewPadding(top: bars.top * _sharp, bottom: bars.bottom * _sharp);
    tester.platformDispatcher.textScaleFactorTestValue = letters;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    if (_shots == null) return;
    // Pictures take real time, in which what a test doesn't have would complain.
    for (final missing in ['xyz.luan/audioplayers', 'xyz.luan/audioplayers.global', '$_plus/sensors/method', '$_plus/sensors/accelerometer']) {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(MethodChannel(missing), (_) async => null);
    }
  }

  Finder button(bool Function(String label) test) => find.byWidgetPredicate((w) => w is BigButton && test(w.label));
  Future<void> press(String label, {double then = 1}) => tap(button((l) => l == label), then: then);

  Future<void> wait(double seconds) async {
    for (var i = 0; i < seconds * 4; i++) {
      await tester.pump(const Duration(milliseconds: 250));
    }
  }

  /// Presses [f] where a finger would. When something is in the way, that is
  /// a problem, and it is pressed all the same.
  Future<void> tap(Finder f, {double then = 1}) async {
    expect(f, findsOneWidget, reason: 'on: ${screens.lastOrNull}');
    final at = tester.getCenter(f);
    final wrong = !(bars.deflateRect(Offset.zero & size)).contains(at)
        ? 'off the screen'
        : !tester.hitTestOnBinding(at).path.any((h) => h.target == tester.renderObject(f))
        ? 'under something else'
        : null;
    if (wrong == null) {
      await tester.tapAt(at);
    } else {
      final w = f.evaluate().single.widget;
      final what = switch (w) {
        BigButton(:final label) => label,
        Text(:final data) => data,
        _ => '${w.runtimeType}',
      };
      problems.add('${screens.lastOrNull}: «$what» is $wrong, at $at');
      _pressAnyway(f);
    }
    await tester.pump();
    await wait(then);
  }

  void _pressAnyway(Finder f) {
    switch (f.evaluate().single.widget) {
      case final BigButton b:
        b.onPressed!();
      case final ButtonStyleButton b:
        b.onPressed!();
      case final PlayerPick p:
        p.onTap!();
      case final PressSlab s:
        s.onTap!();
      default:
        final around = find.ancestor(of: f, matching: find.byType(GestureDetector)), inside = find.descendant(of: f, matching: find.byType(GestureDetector));
        tester.widget<GestureDetector>((inside.evaluate().isEmpty ? around : inside).first).onTap!();
    }
  }

  /// Looks at the screen as it is now.
  Future<void> see(String screen) async {
    screens.add(screen);
    onScreen?.call(screen);
    await _readIt(screen);
    if (_shots == null) return;
    // The pictures on it are read from the disk: a moment for that.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
    await tester.pump();
    final image = await tester.runAsync(() => (_whole.currentContext!.findRenderObject()! as RenderRepaintBoundary).toImage(pixelRatio: _sharp));
    final png = await tester.runAsync(() => image!.toByteData(format: ui.ImageByteFormat.png));
    File('$_shots/${name}_${'${screens.length}'.padLeft(3, '0')}_${screen.replaceAll(RegExp(r'[ ?]'), '_')}.png')
      ..createSync(recursive: true)
      ..writeAsBytesSync(png!.buffer.asUint8List());
  }

  /// Looks at a screen that scrolls, down to its end.
  Future<void> seeAll(String screen) async {
    await see(screen);
    final lists = [
      for (final s in tester.stateList<ScrollableState>(find.byType(Scrollable)))
        if (s.position.axis == Axis.vertical && s.position.hasContentDimensions && s.position.maxScrollExtent > 0) s.position,
    ]..sort((a, b) => b.viewportDimension.compareTo(a.viewportDimension));
    if (lists.isEmpty) return;
    final list = lists.first;
    while (list.pixels < list.maxScrollExtent - 1) {
      list.jumpTo((list.pixels + list.viewportDimension * .8).clamp(0, list.maxScrollExtent));
      await wait(1);
      await see('$screen, further down');
    }
  }

  /// What Flutter complains about while a screen is built or drawn, with the
  /// line of code it is about.
  void _complain(FlutterErrorDetails d) {
    final what = '${d.exception}'.split('\n').first, where = RegExp(r'(\w+\.dart:\d+)').firstMatch('$d'.split('error-causing widget').last)?.group(1);
    problems.add('${screens.lastOrNull ?? 'start'}: $what ($where)');
  }

  /// What is hard to read on a screen: letters that came out too small, and
  /// texts that are cut short. What is just coming or going doesn't count.
  Future<void> _readIt(String screen) async {
    for (final BigButton(:label) in tester.widgetList<BigButton>(find.byType(BigButton))) {
      if (label.runes.any((c) => c >= 0x2300 && c < 0xFB50 || c >= 0x1F000)) problems.add('$screen: an emoji on the button «$label»');
    }
    final before = _texts();
    if (before.values.every((t) => t.size >= 8 && !t.cut)) return;
    // Twice: what has only just come starts to grow a frame later.
    await tester.pump(const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 50));
    for (final MapEntry(key: o, value: t) in _texts().entries) {
      if ((before[o]?.size ?? 0) != t.size) continue;
      if (t.size < 8) problems.add('$screen: letters of ${t.size.toStringAsFixed(1)} in «${t.said}»');
      if (t.cut) problems.add('$screen: «${t.said}» is cut short');
    }
  }

  /// The texts on the screen, with the size of their letters on the glass.
  /// What has yet to appear is not there.
  Map<RenderObject, ({String said, double size, bool cut})> _texts() {
    final texts = <RenderObject, ({String said, double size, bool cut})>{};
    void look(RenderObject o) {
      if (o is RenderAnimatedOpacity && o.opacity.value == 0 || o is RenderOpacity && o.opacity == 0) return;
      // On a wheel, what is not in front is turned away on purpose.
      if (o is RenderListWheelViewport) return;
      if (o is RenderParagraph) {
        final said = o.text.toPlainText(includePlaceholders: false).replaceAll('\n', ' ');
        if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(said)) {
          final onGlass = o.getTransformTo(null);
          final scale = (MatrixUtils.transformPoint(onGlass, const Offset(0, 1)) - MatrixUtils.transformPoint(onGlass, Offset.zero)).distance;
          if (scale > 0) texts[o] = (said: said, size: o.textScaler.scale(o.text.style!.fontSize!) * scale, cut: o.didExceedMaxLines);
        }
      }
      o.visitChildren(look);
    }

    look(_whole.currentContext!.findRenderObject()!);
    return texts;
  }
}
