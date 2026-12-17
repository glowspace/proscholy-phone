import 'dart:convert';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';
import 'package:proscholy_common/components/playlist/playlist_button.dart';
import 'package:proscholy_common/components/playlist/playlist_record_row.dart';
import 'package:proscholy_common/components/playlist/playlist_row.dart';
import 'package:proscholy_common/models/generated/objectbox.g.dart';
import 'package:proscholy_common/models/playlist.dart';
import 'package:proscholy_common/models/playlist_record.dart';
import 'package:proscholy_common/models/song_lyric.dart';
import 'package:proscholy_common/models/user_text.dart';
import 'package:proscholy_common/providers/app_dependencies.dart';
import 'package:proscholy_common/screens/playlist.dart';

import '../utils.dart';

final class _PickedFile extends PlatformFile {
  final String content;

  _PickedFile(this.content);

  @override
  String get name => 'Mše.json';

  @override
  Uri get uri => Uri.file(name);

  @override
  get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => content.length;

  @override
  Future<int?> length() async => content.length;

  @override
  Future<Uint8List> readAsBytes() async => utf8.encode(content);

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(utf8.encode(content));
}

class _FakeFilePicker extends Fake with MockPlatformInterfaceMixin implements FilePickerPlatform {
  final PlatformFile? file;

  _FakeFilePicker(this.file);

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async => file;
}

void main() {
  setUpAll(mockFirebase);

  Future<AppDependencies> pumpPlaylists(WidgetTester tester) async {
    final appDependencies = (await tester.runAsync(() async {
      final appDependencies = await createAppDependencies();

      await storeTestData(appDependencies);

      appDependencies.store.box<Playlist>().put(Playlist(id: 2, name: 'Mše', rank: 0, records: ToMany()));

      return appDependencies;
    }))!;

    await pumpApp(tester, appDependencies, route: '/playlists');

    // label for importing playlist in test font doesn't fit on smaller phone
    tester.view.physicalSize = const Size(1290, 2796);
    await tester.pumpAndSettle();

    return appDependencies;
  }

  Future<void> createPlaylist(WidgetTester tester, String name) async {
    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('nový playlist'));
    await tester.pumpAndSettle();

    await tester.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), name);
    await tester.tap(find.text('Vytvořit'));
    await tester.pumpAndSettle();
  }

  testWidgets('creates playlist', (tester) async {
    final appDependencies = await pumpPlaylists(tester);

    await createPlaylist(tester, 'Adorace');

    expect(find.byType(Dialog), findsNothing);
    expect(find.text('Adorace'), findsOneWidget);
    expect(appDependencies.store.box<Playlist>().getAll().map((playlist) => playlist.name), contains('Adorace'));
  });

  testWidgets('does not create playlist with existing name', (tester) async {
    final appDependencies = await pumpPlaylists(tester);

    await createPlaylist(tester, 'Mše');

    expect(find.text('Playlist s tímto názvem již existuje'), findsOneWidget);
    expect(appDependencies.store.box<Playlist>().getAll().where((playlist) => playlist.name == 'Mše'), hasLength(1));
  });

  Future<void> openPlaylistMenu(WidgetTester tester, String action) async {
    await tester.tap(find.text('Mše'));
    await tester.pumpAndSettle();

    await tester.tap(find.descendant(of: find.byType(AppBar), matching: find.byType(PlaylistButton)));
    await tester.pumpAndSettle();

    await tester.tap(find.text(action));
    await tester.pumpAndSettle();
  }

  testWidgets('renaming open playlist changes its title', (tester) async {
    await pumpPlaylists(tester);
    await openPlaylistMenu(tester, 'Přejmenovat');

    await tester.enterText(find.descendant(of: find.byType(Dialog), matching: find.byType(TextField)), 'Adorace');
    await tester.tap(find.text('Přejmenovat'));
    await tester.pumpAndSettle();

    // changes in store are notified asynchronously
    final title = find.descendant(of: find.byType(AppBar), matching: find.text('Adorace'));
    await pumpUntil(tester, () => title.evaluate().isNotEmpty);

    expect(title, findsOneWidget);
  });

  testWidgets('records removed from store are removed from open playlist', (tester) async {
    final appDependencies = await pumpPlaylists(tester);
    final store = appDependencies.store;
    final names = [
      for (final id in [1, 2]) store.box<SongLyric>().get(id)!.name,
    ];

    store.box<PlaylistRecord>().putMany([
      for (final id in [1, 2])
        PlaylistRecord(
          id: id,
          rank: id,
          songLyric: ToOne(targetId: id),
          userText: ToOne(),
          biblePassage: ToOne(),
          playlist: ToOne(targetId: 2),
        ),
    ]);

    await tester.tap(find.text('Mše'));
    await tester.pumpAndSettle();

    expect(find.text(names[1]), findsOneWidget);

    // e.g. update removes records of song lyrics that are not on server
    store.box<PlaylistRecord>().remove(2);

    await pumpUntil(tester, () => find.text(names[1]).evaluate().isEmpty);

    expect(find.text(names[0]), findsOneWidget);
    expect(find.text(names[1]), findsNothing);
  });

  testWidgets('dragging playlist moves that playlist', (tester) async {
    final appDependencies = await pumpPlaylists(tester);

    // ranks can have gaps, e.g. after removing playlist
    appDependencies.store.box<Playlist>().putMany([
      Playlist(id: 3, name: 'Adorace', rank: 2, records: ToMany()),
      Playlist(id: 4, name: 'Svatba', rank: 5, records: ToMany()),
    ]);

    await pumpUntil(tester, () => find.text('Svatba').evaluate().isNotEmpty);

    final row = find.ancestor(of: find.text('Svatba'), matching: find.byType(PlaylistRow));

    await dragHandle(
      tester,
      find.descendant(of: row, matching: find.byIcon(Icons.drag_indicator)),
      const Offset(0, -300),
    );

    final query = appDependencies.store.box<Playlist>().query(Playlist_.id.notEquals(1)).order(Playlist_.rank).build();

    expect(query.find().map((playlist) => playlist.name), ['Svatba', 'Mše', 'Adorace']);

    query.close();
  });

  testWidgets('dragging record of scrolled playlist moves that record', (tester) async {
    final appDependencies = await pumpPlaylists(tester);
    final store = appDependencies.store;

    store.box<UserText>().putMany([for (var id = 1; id <= 30; id++) UserText(id: id, name: 'Text $id', content: '')]);
    store.box<PlaylistRecord>().putMany([
      for (var id = 1; id <= 30; id++)
        PlaylistRecord(
          id: id,
          rank: id - 1,
          songLyric: ToOne(),
          userText: ToOne(targetId: id),
          biblePassage: ToOne(),
          playlist: ToOne(targetId: 2),
        ),
    ]);

    await tester.tap(find.text('Mše'));
    await tester.pumpAndSettle();

    // first records are no longer built
    await tester.drag(find.byType(ReorderableListView), const Offset(0, -3000));
    await tester.pumpAndSettle();

    final row = find.ancestor(of: find.text('Text 30'), matching: find.byType(PlaylistRecordRow));

    await dragHandle(
      tester,
      find.descendant(of: row, matching: find.byIcon(Icons.drag_indicator)),
      const Offset(0, -100),
    );

    final query = store.box<PlaylistRecord>().query().order(PlaylistRecord_.rank).build();

    expect(query.find().last.id, isNot(30));

    query.close();
  });

  testWidgets('removing open playlist removes its texts and returns to playlists', (tester) async {
    final appDependencies = await pumpPlaylists(tester);
    final store = appDependencies.store;

    store.box<UserText>().put(const UserText(id: 1, name: 'Ohlášky', content: 'text'));
    store.box<PlaylistRecord>().put(
      PlaylistRecord(
        id: 1,
        rank: 0,
        songLyric: ToOne(),
        userText: ToOne(targetId: 1),
        biblePassage: ToOne(),
        playlist: ToOne(targetId: 2),
      ),
    );

    await openPlaylistMenu(tester, 'Odstranit');

    await tester.tap(find.text('Smazat'));
    await tester.pumpAndSettle();

    expect(find.byType(PlaylistScreen), findsNothing);
    expect(find.text('Mše'), findsNothing);
    expect(store.box<Playlist>().get(2), isNull);
    expect(store.box<UserText>().isEmpty(), isTrue);
  });

  Future<void> importPlaylist(WidgetTester tester, PlatformFile? file) async {
    final filePicker = FilePickerPlatform.instance;

    FilePickerPlatform.instance = _FakeFilePicker(file);
    addTearDown(() => FilePickerPlatform.instance = filePicker);

    await tester.tap(find.byIcon(Icons.add));
    await tester.pumpAndSettle();
    await tester.tap(find.text('importovat existující'));
    await tester.pumpAndSettle();
  }

  testWidgets('imports playlist from picked file', (tester) async {
    final appDependencies = await pumpPlaylists(tester);

    await importPlaylist(tester, _PickedFile('{"name": "Adorace", "records": []}'));

    await tester.tap(find.text('Přidat'));
    await tester.pumpAndSettle();

    expect(appDependencies.store.box<Playlist>().getAll().map((playlist) => playlist.name), contains('Adorace'));
  });

  testWidgets('picked file that is not playlist shows error', (tester) async {
    await pumpPlaylists(tester);

    await importPlaylist(tester, _PickedFile('[{"name": "Weapon"}]'));

    expect(find.text('Chyba při importu playlistu.'), findsOneWidget);
  });

  testWidgets('canceled picking does nothing', (tester) async {
    await pumpPlaylists(tester);

    await importPlaylist(tester, null);

    expect(find.byType(Dialog), findsNothing);
  });
}
