// SPDX-License-Identifier: MIT
// The journal of the errors: what it keeps, what it never keeps, and that it
// never makes things worse. Then what an adult reads of it in the options.
import 'dart:convert';
import 'dart:io';

import 'package:edupaint_flutter_study/error_journal.dart';
import 'package:edupaint_flutter_study/error_watch.dart';
import 'package:edupaint_flutter_study/file_operation_cleanup_exception.dart';
import 'package:edupaint_flutter_study/language.dart';
import 'package:edupaint_flutter_study/small_file.dart';
import 'package:edupaint_flutter_study/studio_options.dart';
import 'package:edupaint_flutter_study/studio_problem.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/review_fonts.dart';
import 'support/studio_driver.dart';

/// A small file that counts its writes.
class _CountedFile extends SmallFile {
  _CountedFile(super.file) : super(maxBytes: ErrorJournal.maxBytes);
  int writes = 0;

  @override
  Future<void> write(Object json) {
    writes++;
    return super.write(json);
  }
}

class _Unspeakable {
  @override
  String toString() => throw StateError('même pas');
}

/// Where an error came from, as a version that has its names says it.
StackTrace _from(String function, [int line = 12]) => StackTrace.fromString(
  '#0      $function (package:edupaint_flutter_study/main.dart:$line:3)\n'
  '#1      State.setState (package:flutter/src/widgets/framework.dart:9:1)\n',
);

void main() {
  final available = Platform.environment['EDUPAINT_CORE_LIBRARY'] != null;

  group('the file', () {
    late Directory folder;
    late _CountedFile file;
    var now = DateTime(2026, 12, 23, 14, 5);

    setUp(() {
      now = DateTime(2026, 12, 23, 14, 5);
      folder = Directory.systemTemp.createTempSync('color-journal-');
      file = _CountedFile(File('${folder.path}/Color/erreurs.json'));
    });
    tearDown(() => folder.deleteSync(recursive: true));

    ErrorJournal open({
      Duration rest = const Duration(milliseconds: 20),
      SmallFile? at,
    }) => ErrorJournal(
      file: Future.value(at ?? file),
      version: '1.5.0 (47)',
      system: 'essai',
      clock: () => now,
      rest: rest,
    );

    List<Object?> written() {
      if (!file.file.existsSync()) return const [];
      final json = jsonDecode(file.file.readAsStringSync()) as Map;
      return json['erreurs'] as List;
    }

    // The writes are nobody's to wait for: the test looks until they are
    // there.
    Future<void> until(bool Function() there) async {
      // Windows refuses to read a file while it is being replaced.
      bool now() {
        try {
          return there();
        } on FileSystemException {
          return false;
        }
      }

      for (var turn = 0; turn < 400; turn++) {
        if (now()) return;
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(there(), isTrue);
    }

    test('an error is kept with its moment, its version and its place, and '
        'found at the next launch', () async {
      final journal = open()..note(StateError('Boum.'), _from('_potTouch'));
      await until(() => written().isNotEmpty);
      expect(written(), [
        {
          'date': '2026-12-23T14:05:00',
          'fois': 1,
          'color': '1.5.0 (47)',
          'systeme': 'essai',
          'texte': 'Bad state: Boum.',
          'trace': [
            '#0      _potTouch (package:edupaint_flutter_study/main.dart:12:3)',
            '#1      State.setState '
                '(package:flutter/src/widgets/framework.dart:9:1)',
          ],
        },
      ]);
      final again = open();
      await again.ready;
      expect(again.text, journal.text);
      expect(
        again.text,
        startsWith('2026-12-23 14:05:00 · Color 1.5.0 (47) · essai\nBad state'),
      );

      // The same one in the next session is counted with it.
      now = DateTime(2026, 12, 24, 9);
      again.note(StateError('Boum.'), _from('_potTouch'));
      await until(
        () => (written().single! as Map)['date'] == '2026-12-24T09:00:00',
      );
      expect((written().single! as Map)['fois'], 2);
    });

    test(
      'what comes before the file is read comes after what it holds',
      () async {
        open().note(StateError('hier'), _from('a'));
        await until(() => written().isNotEmpty);
        final journal = open()..note(StateError('aujourd’hui'), _from('b'));
        expect(journal.errors, hasLength(1));
        await journal.ready;
        expect(
          [for (final error in journal.errors) error.text],
          ['Bad state: aujourd’hui', 'Bad state: hier'],
        );
        await until(() => written().length == 2);
      },
    );

    test(
      'the same error again is a number, whatever numbers it says',
      () async {
        final journal = open();
        for (var i = 0; i < 500; i++) {
          journal.note(StateError('Le trait $i est perdu.'), _from('_draw'));
        }
        expect(journal.errors.single.times, 500);
        expect(journal.text, contains('× 500'));
        // From another place, it is another one.
        journal.note(StateError('Le trait 1 est perdu.'), _from('_erase'));
        expect(journal.errors, hasLength(2));
        // The one that came last is read first.
        journal.note(StateError('Le trait 1 est perdu.'), _from('_draw'));
        expect([for (final error in journal.errors) error.times], [501, 1]);
      },
    );

    test('twenty errors at most, in thirty-two kibibytes at most', () async {
      final journal = open(rest: Duration.zero);
      String word(int i) => String.fromCharCode(0x4e00 + i);
      for (var i = 0; i < 60; i++) {
        journal.note(StateError(word(i)), _from('f'));
      }
      expect(journal.errors, hasLength(ErrorJournal.capacity));
      expect(journal.errors.first.text, contains(word(59)));
      await until(() => written().length == ErrorJournal.capacity);
      expect(jsonEncode(written()), isNot(contains(word(39))));

      // Long ones, three bytes a character: fewer are kept.
      for (var i = 0; i < 60; i++) {
        journal.note(
          StateError(word(i) * 5000),
          StackTrace.fromString(
            [
              for (var line = 0; line < 50; line++)
                '#$line ${word(i) * 400} (package:edupaint_flutter_study/a.dart)',
            ].join('\n'),
          ),
        );
      }
      await until(() => jsonEncode(written()).contains(word(59) * 100));
      expect(file.file.lengthSync(), lessThanOrEqualTo(ErrorJournal.maxBytes));
      expect(written(), isNotEmpty);
      for (final error in written().cast<Map<String, Object?>>()) {
        expect((error['texte']! as String).length, lessThanOrEqualTo(600));
        expect(error['trace'], hasLength(lessThanOrEqualTo(12)));
      }
      final again = open();
      await again.ready;
      expect(again.errors, hasLength(written().length));
    });

    test(
      'a burst is one write, and an error at every frame hardly any',
      () async {
        final journal = open(rest: const Duration(seconds: 5));
        await journal.ready;
        for (var i = 0; i < 15; i++) {
          journal.note(StateError('a' * (i + 1)), _from('f'));
        }
        expect(
          file.writes,
          0,
          reason: 'nothing is written in the frame itself',
        );
        await until(() => written().length == 15);
        expect(file.writes, 1);
        for (var frame = 0; frame < 100; frame++) {
          journal.note(StateError('encore'), _from('paint'));
          await Future<void>.delayed(const Duration(milliseconds: 1));
        }
        expect(file.writes, 1);
        expect(journal.errors.first.times, 100);
      },
    );

    test('the rest between two writes grows while errors go on', () async {
      final journal = open(rest: const Duration(milliseconds: 40));
      await journal.ready;
      final clock = Stopwatch()..start();
      while (clock.elapsedMilliseconds < 600) {
        journal.note(StateError('encore'), _from('paint'));
        await Future<void>.delayed(const Duration(milliseconds: 1));
      }
      // At once, then after 40, 80, 160 and 320 milliseconds: five by then.
      expect(file.writes, inInclusiveRange(2, 5));
      // The last ones are not forgotten.
      final times = journal.errors.single.times;
      await until(() => (written().single! as Map)['fois'] == times);
    });

    test(
      'a damaged file, or one that is not a journal, is begun again',
      () async {
        for (final content in [
          '{"erreurs": [',
          '[]',
          '{"erreurs": 3}',
          '{"erreurs": [1, null, {"date": "hier"}, {"texte": "seul"}, '
              '{"date": "2026-12-23", "texte": 4}]}',
          ' ' * (ErrorJournal.maxBytes + 1),
        ]) {
          file.file
            ..createSync(recursive: true)
            ..writeAsStringSync(content);
          final journal = open();
          await journal.ready;
          expect(journal.errors, isEmpty, reason: content.trim());
          journal.note(StateError('neuve'), _from('f'));
          await until(
            () => file.file.readAsStringSync().contains('Bad state: neuve'),
          );
          expect(written(), hasLength(1));
        }
        // What can be read of a file that a hand has changed is read.
        file.file.writeAsStringSync(
          jsonEncode({
            'erreurs': [
              {
                'date': '2026-01-02',
                'texte': 'x' * 5000,
                'fois': -3,
                'trace': 7,
              },
            ],
          }),
        );
        final journal = open();
        await journal.ready;
        expect(journal.errors.single.times, 1);
        expect(journal.errors.single.text.length, 600);
      },
    );

    test(
      'without a place to write, the journal lasts as long as the session',
      () async {
        // A file where the folder should be, a folder where the file should
        // be, and no folder of Color at all.
        File('${folder.path}/pris').writeAsStringSync('');
        Directory('${folder.path}/dossier/erreurs.json')
            .createSync(recursive: true);
        for (final path in ['pris/erreurs.json', 'dossier/erreurs.json']) {
          final blocked = _CountedFile(File('${folder.path}/$path'));
          final journal = open(at: blocked);
          await journal.ready;
          journal.note(StateError('Boum.'), _from('f'));
          await until(() => blocked.writes > 0);
          await Future<void>.delayed(const Duration(milliseconds: 30));
          expect(journal.errors, hasLength(1), reason: path);
          await journal.clear();
          expect(journal.errors, isEmpty, reason: path);
        }
        final journal = ErrorJournal(
          file: Future.error(const FileSystemException('aucun dossier')),
        );
        await journal.ready;
        journal.note(StateError('Boum.'));
        expect(journal.errors, hasLength(1));
        await journal.clear();
        expect(journal.errors, isEmpty);
      },
    );

    test('erased, nothing of it is left on the device', () async {
      final journal = open(rest: const Duration(minutes: 1))
        ..note(StateError('Boum.'), _from('f'));
      await until(() => written().isNotEmpty);
      await journal.clear();
      expect(journal.text, isEmpty);
      expect(file.file.parent.listSync(), isEmpty);
      // And the same error can come again.
      journal.note(StateError('Boum.'), _from('f'));
      expect(journal.errors.single.times, 1);
    });
  });

  group('nothing of anybody', () {
    test('no path is kept, whatever the system and the name', () {
      for (final path in [
        '/Users/lea/Documents/Mon chat.edupaint',
        '/Users/lea/L’été de l\'ours (2), "le gris".edupaint',
        '/home/léa martin/Images/chat.png',
        '/var/mobile/Containers/Data/Application/12-AB/Documents/Léa.edupaint',
        '/private/var/folders/x/T/Léa.png',
        '/data/user/0/io.github.alejandrosml.color/files/Léa.edupaint',
        '/storage/emulated/0/Download/Léa.png',
        '/Volumes/Clé de Léa/chat',
        r'C:\Users\Léa Martin\Documents\Mon chat.edupaint',
        'C:/Users/Léa/chat',
        r'\\serveur\partage\Léa\chat.edupaint',
        'file:///Users/lea/Mon%20chat.edupaint',
        'content://com.android.providers/document/Léa',
        '~/Léa',
      ]) {
        const reason = OSError('No such file or directory', 2);
        for (final (error, kept) in <(Object, String)>[
          (
            PathNotFoundException(path, reason, 'Cannot open file'),
            'PathNotFoundException: Cannot open file, path = ',
          ),
          (
            FileOperationCleanupException(
              FileSystemException('Cannot rename file to \'$path\'', path),
              [FileSystemException('reste', path)],
            ),
            'FileSystemException: Cannot rename file to ',
          ),
          (StateError('Illisible : $path'), 'Bad state: Illisible : …'),
          (Exception('$path (2)'), 'Exception: …'),
          (ArgumentError.value(path, 'path'), 'Invalid argument (path): '),
          (
            PlatformException(
              code: 'WRITE',
              message: 'Refusé, $path',
              details: path,
            ),
            'PlatformException(WRITE): Refusé, …',
          ),
        ]) {
          final journal = ErrorJournal(system: 'essai')..note(error);
          final text = journal.errors.single.text;
          expect(text, startsWith(kept.trimRight()), reason: '$error');
          expect(
            text.toLowerCase(),
            isNot(
              matches(
                RegExp(
                  r'l[ée]a|chat|ours|gris|martin|edupaint|users|home|serveur|'
                  'images|documents|download|clé',
                ),
              ),
            ),
            reason: '$error',
          );
        }
      }
      // The reason of the system says what went wrong, and nobody's name.
      final journal = ErrorJournal()
        ..note(
          const FileSystemException(
            'Cannot open file',
            '/Users/lea/a.png',
            OSError('Permission denied', 13),
          ),
        );
      expect(
        journal.errors.single.text,
        contains('(OS Error: Permission denied, errno = 13)'),
      );
    });

    test('nor the name of a drawing, nor what it says', () {
      for (final (error, kept) in <(Object, String)>[
        // As Apple writes it, in the language of the device.
        for (final said in [
          'The file “Mon chat” doesn’t exist.',
          'Le fichier « Mon chat » n’existe pas.',
          'Die Datei „Mon chat“ existiert nicht.',
          'Filen ”Mon chat” finns inte.',
          'ファイル「Mon chat」がありません。',
          '‘Mon chat’ 파일이 없습니다.',
          "The file 'Mon chat' is gone.",
          "The file 'Mon' chat' is gone.",
          'The file “Mon “petit” chat” is gone.',
          "« L'ours et le chat",
          'The file "Mon \\"petit\\" chat" is gone.',
          'Le fichier Mon chat.edupaint a disparu.',
          'Copie : Mon chat.PNG',
        ])
          (
            PlatformException(code: 'X', message: said),
            'PlatformException(X): ',
          ),
        (
          const FormatException('Illisible', '{"texte": Mon chat}', 4),
          'FormatException: Illisible',
        ),
        (const FormatException('Illisible', 'Mon chat'), 'FormatException: '),
        (
          StateError('${const FormatException('Refus', 'Mon chat', 2)}'),
          'Bad state: FormatException: Refus (at character 3)',
        ),
        (
          ArgumentError.value('Mon chat', 'text', 'Texte trop long'),
          'Invalid argument (text): Texte trop long',
        ),
        (
          StateError('Receiver: "Mon chat"\nTried calling: write("Mon chat"'),
          'Bad state: Receiver: “…”\nTried calling: write(“…”',
        ),
      ]) {
        final journal = ErrorJournal(system: 'essai')..note(error);
        final text = journal.errors.single.text;
        expect(text, startsWith(kept.trimRight()), reason: '$error');
        expect(text.toLowerCase(), isNot(contains('chat')), reason: '$error');
      }
    });

    test('but the names of the program are, which say where to look', () {
      // As the language itself makes them.
      final journal = ErrorJournal(system: 'essai');
      for (final wrong in <void Function()>[
        () => (<String, Object>{'nom': 'Mon chat'}['nom']! as int).isEven,
        () => ('Mon chat' as dynamic).colorier('Le chat "gris" de Léa'),
      ]) {
        try {
          wrong();
        } on Error catch (error) {
          journal.note(error);
        }
      }
      expect(journal.errors, hasLength(2));
      expect(
        journal.errors[1].text,
        contains("type 'String' is not a subtype"),
      );
      expect(journal.errors[0].text, contains("no instance method 'colorier'"));
      expect(journal.text.toLowerCase(), isNot(contains('chat')));
      expect(journal.text, isNot(contains('Léa')));
      expect(
        withoutPersonal(
          "type 'Null' is not a subtype of type 'Map<String, dynamic>?' in "
          "type cast, package:edupaint_flutter_study/main.dart 12/40",
          code: true,
        ),
        "type 'Null' is not a subtype of type 'Map<String, dynamic>?' in type "
        'cast, package:edupaint_flutter_study/main.dart 12/40',
      );
      // Who wrote it with an apostrophe quotes nothing.
      const said =
          "Looking up a deactivated widget's ancestor is unsafe: the "
          "state of the widget's element is gone.";
      expect(withoutPersonal(said), said);
      const channel =
          'No implementation found for method say on channel org.edupaint/voice';
      expect(withoutPersonal(channel), channel);
      expect(
        usefulTrace(
          '#0      main (file:///Users/lea/Mon%20code/lib/main.dart:3:1)\n'
          '#1      main (file:///C:/Users/lea/lib/main.dart:4:1)\n'
          '#2      _run (dart:isolate-patch/isolate_patch.dart:5:1)',
        ),
        [
          '#0      main (…/main.dart:3:1)',
          '#1      main (…/main.dart:4:1)',
          '#2      _run (dart:isolate-patch/isolate_patch.dart:5:1)',
        ],
      );
    });

    test('of a long trace, the nearest places and those of Color', () {
      final trace = usefulTrace(
        [
          for (var i = 0; i < 40; i++)
            if (i.isEven)
              '#$i      layout (package:flutter/src/rendering/object.dart:$i:1)'
            else
              '#$i      _paint (package:edupaint_flutter_study/main.dart:$i:1)',
          '<asynchronous suspension>',
          '',
        ].join('\n'),
      );
      expect(trace, hasLength(12));
      expect(trace.take(4).map((line) => line.split(' ').first), [
        '#0',
        '#1',
        '#2',
        '#3',
      ]);
      expect(trace.skip(4), everyElement(contains('edupaint_flutter_study')));
    });

    test('a version of the stores has numbers for names, and its build', () {
      String trace(String base) => [
        '*** *** *** *** *** *** *** *** *** *** *** *** *** *** *** ***',
        'pid: 4357, tid: 6178, name 1.ui',
        'os: android arch: arm64 comp: yes sim: no',
        "build_id: '3a8e7c21'",
        'isolate_dso_base: ${base}00000, vm_dso_base: ${base}00000',
        for (var i = 0; i < 20; i++)
          '    #${'$i'.padLeft(2, '0')} abs ${base}e8234 virt 00000000002e8234 '
              '_kDartIsolateSnapshotInstructions+0x1ed23$i',
      ].join('\n');
      final journal = ErrorJournal(system: 'essai');
      for (final base in ['7a9d3', '6b221']) {
        journal.note(StateError('Boum.'), StackTrace.fromString(trace(base)));
      }
      // Loaded elsewhere at the next launch, the same error is the same.
      final error = journal.errors.single;
      expect(error.times, 2);
      expect(error.trace.first, 'os: android arch: arm64 comp: yes sim: no');
      expect(error.trace[1], "build_id: '3a8e7c21'");
      expect(error.trace, hasLength(14));
      expect(error.trace[2], startsWith('#00 abs 7a9d3e8234 virt'));
    });
  });

  test('an error that cannot say what it is does no harm', () {
    final journal = ErrorJournal(system: 'essai')
      ..note(_Unspeakable())
      ..note('🎨' * 3000)
      ..note(StateError('\ud83c'), StackTrace.empty);
    expect(journal.errors, hasLength(3));
    expect(journal.errors[2].text, '…');
    expect(journal.errors[2].trace, isNotEmpty);
    expect(journal.errors[1].text, '🎨' * 300);
  });

  test('what the studio catches and shows is noted, with its place', () {
    final before = errorJournal;
    addTearDown(() => errorJournal = before);
    errorJournal = ErrorJournal();
    StudioProblem.fromError(
      const FileSystemException('Cannot open file', '/Users/lea/chat.edupaint'),
      message: 'Ce projet n’a pas pu être ouvert.',
    );
    final error = errorJournal.errors.single;
    expect(error.text, startsWith('FileSystemException: Cannot open file'));
    expect(error.text, isNot(contains('lea')));
    // Not the journal itself: who called it.
    expect(error.trace.first, contains('error_journal_test.dart'));
    expect(error.system.toLowerCase(), startsWith(Platform.operatingSystem));
  });

  group('what nobody caught', () {
    test('is noted, and the handlers of before are still called', () {
      final journal = errorJournal;
      final flutter = FlutterError.onError;
      final dispatcher = PlatformDispatcher.instance;
      final system = dispatcher.onError;
      final box = ErrorWidget.builder;
      addTearDown(() {
        errorJournal = journal;
        FlutterError.onError = flutter;
        dispatcher.onError = system;
        ErrorWidget.builder = box;
      });
      TestWidgetsFlutterBinding.ensureInitialized();
      final shown = <Object>[];
      FlutterError.onError = (details) => shown.add(details.exception);
      dispatcher.onError = null;
      watchForErrors();
      final painting = StateError('peinture');
      FlutterError.reportError(FlutterErrorDetails(exception: painting));
      FlutterError.reportError(
        FlutterErrorDetails(exception: StateError('attendue'), silent: true),
      );
      // Not handled: the system says it as it did.
      expect(dispatcher.onError!(StateError('ailleurs'), _from('f')), isFalse);
      expect(shown, hasLength(2));
      expect(shown.first, same(painting));
      expect(
        [for (final error in errorJournal.errors) error.text],
        ['Bad state: ailleurs', 'Bad state: peinture'],
      );
      // The red box stays for whoever writes Color.
      expect(ErrorWidget.builder, same(box));
    });

    testWidgets('leaves a quiet box where it cannot be shown', (tester) async {
      await tester.runAsync(loadReviewFonts);
      final handle = tester.ensureSemantics();
      final details = FlutterErrorDetails(exception: StateError('Boum.'));
      const said =
          'Cette partie de Color ne peut pas s’afficher. Demande à un adulte '
          'de fermer Color, puis de le rouvrir.';
      // No direction of reading, no theme, and the most absurd of rooms.
      for (final around in <Widget Function(Widget box)>[
        (box) => box,
        (box) => Center(child: box),
        (box) => Center(child: SizedBox(width: 30, height: 14, child: box)),
        (box) => Center(child: SizedBox.shrink(child: box)),
        (box) => UnconstrainedBox(child: box),
        (box) => Center(child: IntrinsicWidth(child: box)),
        (box) => Center(child: IntrinsicHeight(child: box)),
      ]) {
        for (final language in AppLanguage.values) {
          appLanguage.value = language;
          await tester.pumpWidget(around(softErrorBox(details)));
          expect(tester.takeException(), isNull);
        }
      }
      appLanguage.value = AppLanguage.french;
      await tester.pumpWidget(Center(child: softErrorBox(details)));
      expect(tester.getSize(find.byType(SoftErrorBox)), const Size(320, 120));
      expect(
        tester.getSemantics(find.byType(SoftErrorBox)),
        matchesSemantics(label: said),
      );
      // Its words are written, in every language, in the room it asks for.
      final box = tester.renderObject(find.byType(SoftErrorBox));
      for (final language in AppLanguage.values) {
        appLanguage.value = language;
        expect(
          box,
          paints
            ..rect()
            ..rect()
            ..paragraph(),
          reason: language.name,
        );
      }
      handle.dispose();
    });
  });

  group('in the options', () {
    Finder key(String name) => find.byKey(Key(name));

    late ErrorJournal before;
    setUp(() {
      before = errorJournal;
      errorJournal = ErrorJournal(version: '1.5.0 (47)', system: 'essai');
    });
    tearDown(() => errorJournal = before);

    Future<void> openJournal(StudioDriver studio) async {
      await studio.openOptions();
      await studio.tester.ensureVisible(key('optionErrorJournal'));
      await studio.tester.pumpAndSettle();
      await studio.tester.tap(key('optionErrorJournal'));
      await studio.tester.pumpAndSettle();
      expect(key('errorJournalDialog'), findsOneWidget);
    }

    testWidgets('the journal is read, copied and erased', (tester) async {
      final handle = tester.ensureSemantics();
      String? copied;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method == 'Clipboard.setData') {
            copied = (call.arguments as Map)['text'] as String;
          }
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      errorJournal
        ..note(StateError('première'), _from('a'))
        ..note(StateError('seconde'), _from('b'));
      final options = StudioOptionsStore.memory();
      addTearDown(options.dispose);
      final studio = StudioDriver(tester, options: options);
      await studio.start();
      await studio.openOptions();
      await tester.ensureVisible(key('optionErrorJournal'));
      await tester.pumpAndSettle();
      final row = tester
          .getSemantics(key('optionErrorJournal'))
          .getSemanticsData();
      expect(row.label, 'Journal des erreurs');
      expect(row.flagsCollection.isButton, isTrue);
      expect(row.hasAction(SemanticsAction.tap), isTrue);
      expect(
        tester.getSize(key('optionErrorJournal')).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(key('optionErrorJournal'));
      await tester.pumpAndSettle();

      expect(find.textContaining('Rien n’est envoyé'), findsOneWidget);
      final shown = tester
          .widget<SelectableText>(key('errorJournalText'))
          .data!;
      expect(shown, errorJournal.text);
      expect(shown.indexOf('seconde'), lessThan(shown.indexOf('première')));
      for (final (button, label) in [
        ('eraseErrorJournal', 'Effacer'),
        ('copyErrorJournal', 'Tout copier'),
        ('closeErrorJournal', 'Fermer'),
      ]) {
        final size = tester.getSize(key(button));
        expect(size.height, greaterThanOrEqualTo(48), reason: button);
        expect(size.width, greaterThanOrEqualTo(48), reason: button);
        final said = tester.getSemantics(key(button)).getSemanticsData();
        expect(said.label, label, reason: button);
        expect(said.flagsCollection.isButton, isTrue, reason: button);
      }

      await tester.tap(key('copyErrorJournal'));
      await tester.pumpAndSettle();
      expect(copied, shown);
      expect(find.text('C’est copié.'), findsOneWidget);

      await tester.tap(key('eraseErrorJournal'));
      await tester.pumpAndSettle();
      expect(errorJournal.errors, isEmpty);
      expect(key('errorJournalText'), findsNothing);
      expect(key('errorJournalEmpty'), findsOneWidget);
      expect(key('copyErrorJournal'), findsNothing);
      expect(key('eraseErrorJournal'), findsNothing);
      // The keyboard is on what is left: « Entrée » closes the journal, and
      // the options are still there.
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(key('errorJournalDialog'), findsNothing);
      expect(key('optionsDialog'), findsOneWidget);
      expect(tester.takeException(), isNull);
      handle.dispose();
      await studio.finish();
    }, skip: !available);

    testWidgets('with nothing in it, it says so', (tester) async {
      final studio = StudioDriver(tester);
      await studio.start();
      await openJournal(studio);
      expect(find.text('Aucune erreur pour le moment.'), findsOneWidget);
      expect(find.textContaining('Rien n’est envoyé'), findsOneWidget);
      expect(key('copyErrorJournal'), findsNothing);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(key('errorJournalDialog'), findsNothing);
      await studio.finish();
    }, skip: !available);

    testWidgets('a full journal fits a telephone and a small window, in every '
        'language, with large letters', (tester) async {
      for (var i = 0; i < ErrorJournal.capacity; i++) {
        errorJournal.note(
          StateError('${'a' * (i + 1)} ${'mot ' * 200}'),
          _from('f'),
        );
      }
      for (final (size, phone, scale) in [
        (const Size(680, 520), false, 1.5),
        (const Size(667, 375), true, 1.0),
      ]) {
        for (final language in LanguageChoice.values) {
          if (language == LanguageChoice.device) continue;
          final options = StudioOptionsStore.memory(
            StudioOptions(language: language),
          );
          final studio = StudioDriver(tester, options: options);
          await studio.start(size: size, phone: phone, textScale: scale);
          await tester.pumpAndSettle();
          await openJournal(studio);
          expect(tester.takeException(), isNull, reason: language.name);
          final screen = Offset.zero & size;
          for (final button in [
            'eraseErrorJournal',
            'copyErrorJournal',
            'closeErrorJournal',
          ]) {
            final place = tester.getRect(key(button));
            expect(
              screen.expandToInclude(place),
              screen,
              reason: '${language.name}: $button',
            );
          }
          await studio.finish();
          options.dispose();
        }
      }
    }, skip: !available);
  });
}
