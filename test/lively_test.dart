import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ipoflag/ui/lively.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const spot = ValueKey('spot');

  Future<void> put(WidgetTester t, {bool still = false, bool here = true}) async {
    await t.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(disableAnimations: still),
          child: Visibility.maintain(
            visible: here,
            child: const Center(
              child: RepaintBoundary(
                key: spot,
                child: ColoredBox(
                  color: Color(0xFFFFFFFF),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Spark(size: 96, color: Color(0xFF0B7A4B)),
                      Flame(size: 96),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await t.runAsync(() => precacheImage(Flame.strip, t.element(find.byKey(spot))));
    await t.pump();
  }

  Future<Uint8List> look(WidgetTester t) async => (await t.runAsync(() async {
    final i = await t.renderObject<RenderRepaintBoundary>(find.byKey(spot)).toImage();
    return (await i.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  }))!;

  testWidgets('both move, and come back to where they began', (t) async {
    await put(t);
    expect(Beat.it.beats, true);
    final steps = <String>{};
    for (var i = 0; i < 40; i++) {
      await t.pump(Beat.step);
      final p = await look(t);
      steps.add('${Object.hashAll(p)}');
      if (Platform.environment['PICTURES'] case final to?) {
        await t.runAsync(() async {
          final i2 = await t.renderObject<RenderRepaintBoundary>(find.byKey(spot)).toImage();
          File('$to/lively-${'$i'.padLeft(2, '0')}.png').writeAsBytesSync((await i2.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    }
    expect(steps.length, greaterThan(36));
    // After both circles it is the same picture again
    final before = await look(t);
    for (var i = 0; i < Spark.steps * Flame.steps; i++) {
      await t.pump(Beat.step);
    }
    expect(await look(t), before);
    await t.pumpWidget(const SizedBox());
    expect(Beat.it.beats, false);
  });

  testWidgets('they stand still where animations are off, and on a hidden screen', (t) async {
    for (final (still, here) in const [(true, true), (false, false)]) {
      await put(t, still: still, here: here);
      expect(Beat.it.beats, false);
      await put(t);
      expect(Beat.it.beats, true);
      await put(t, still: still, here: here);
      expect(Beat.it.beats, false);
    }
  });

  testWidgets('they rest while the app is in the background', (t) async {
    await put(t);
    for (final (state, beats) in const [(AppLifecycleState.inactive, true), (AppLifecycleState.hidden, false), (AppLifecycleState.paused, false), (AppLifecycleState.hidden, false), (AppLifecycleState.inactive, true), (AppLifecycleState.resumed, true)]) {
      t.binding.handleAppLifecycleStateChanged(state);
      expect(Beat.it.beats, beats, reason: '$state');
    }
  });
}
