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

  bool moves(WidgetTester t) => t.binding.hasScheduledFrame;

  testWidgets('both move, and come back to where they began', (t) async {
    await put(t);
    final first = await look(t), steps = <int>{};
    for (var i = 0; i < 200; i++) {
      await t.pump(const Duration(milliseconds: 16));
      if (i > 60 && Platform.environment['PICTURES'] == null) continue;
      steps.add(Object.hashAll(await look(t)));
      if (Platform.environment['PICTURES'] case final to?) {
        await t.runAsync(() async {
          final p = await t.renderObject<RenderRepaintBoundary>(find.byKey(spot)).toImage();
          File('$to/lively-${'$i'.padLeft(3, '0')}.png').writeAsBytesSync((await p.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
        });
      }
    }
    expect(steps.length, greaterThan(55)); // a new picture every time
    // One circle of the sparkle is two of the fire
    await put(t, still: true);
    expect(await look(t), first);
    await put(t);
    await t.pump(const Duration(milliseconds: 3200));
    expect(await look(t), first);
  });

  testWidgets('they stand still where animations are off, and on a hidden screen', (t) async {
    for (final (still, here) in const [(true, true), (false, false)]) {
      await put(t, still: still, here: here);
      expect(moves(t), false);
      await put(t);
      expect(moves(t), true);
      await put(t, still: still, here: here);
      await t.pump();
      expect(moves(t), false);
    }
  });
}
