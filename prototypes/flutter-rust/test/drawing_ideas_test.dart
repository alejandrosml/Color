// SPDX-License-Identifier: MIT
// « Une idée ? » (Color 1.5): what is drawn by lot, and the dialog in the
// studio.
import 'dart:io';
import 'dart:math' as math;

import 'package:edupaint_flutter_study/drawing_ideas.dart';
import 'package:edupaint_flutter_study/stamp_catalog.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/studio_driver.dart';

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;
  Finder key(String name) => find.byKey(Key(name));

  test('an idea never shows the same picture twice, nor follows itself', () {
    final random = math.Random(5);
    DrawingIdea? before;
    final sentences = <String>{};
    for (var i = 0; i < 3000; i++) {
      final idea = DrawingIdea.drawn(random, than: before);
      final stamps = [for (final part in idea.parts) part.stamp];
      expect(stamps.toSet(), hasLength(stamps.length), reason: idea.sentence);
      expect(idea.parts.length, inInclusiveRange(2, 3));
      expect(idea.parts.first.stamp, isNot(before?.parts.first.stamp));
      sentences.add(idea.sentence);
      before = idea;
    }
    expect(sentences.length, greaterThan(400));
    expect(
      const DrawingIdea([
        IdeaPart('Un chat', 8),
        IdeaPart('avec une couronne', 19),
        IdeaPart('sous la pluie', 20),
      ]).sentence,
      'Un chat avec une couronne, sous la pluie.',
    );
  });

  test('every picture of an idea is a stamp of the core', () {
    final known = {for (final stamp in StampCatalog.instance.stamps) stamp.id};
    for (final part in [...ideaSubjects, ...ideaTwists, ...ideaMoments]) {
      expect(known, contains(part.stamp), reason: part.french);
    }
  }, skip: !available);

  testWidgets('the idea kept is said until the drawing is saved', (
    tester,
  ) async {
    final studio = StudioDriver(tester);
    // The letters of a test are twice as wide as real ones: a window where
    // the longest idea has room beside the companion.
    await studio.start(size: const Size(2600, 1100));
    await studio.tap('drawingIdea');
    String sentence() => tester.widget<Text>(key('ideaSentence')).data!;
    final first = sentence();
    await tester.tap(key('anotherIdea'));
    await tester.pumpAndSettle();
    final second = sentence();
    expect(second, isNot(first));
    await tester.tap(key('keepIdea'));
    await tester.pumpAndSettle();
    expect(key('ideaDialog'), findsNothing);
    expect(find.textContaining(second, findRichText: true), findsWidgets);
    // Asked again, the same idea comes first.
    await studio.tap('drawingIdea');
    expect(sentence(), second);
    await tester.tapAt(const Offset(8, 400));
    await tester.pumpAndSettle();
    await studio.drag(const Offset(-40, 0), const Offset(60, 20));
    await studio.tap('saveProject');
    expect(find.textContaining(second, findRichText: true), findsNothing);
    await studio.finish();
  }, skip: !available);
}
