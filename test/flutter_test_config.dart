import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const cjkFamily = 'Noto Sans CJK SC';

Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final comparator = goldenFileComparator;
  if (comparator is LocalFileComparator &&
      comparator.basedir.path.endsWith('/goldens/')) {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final entry in const {
      'JetBrainsMono': 'assets/fonts/JetBrainsMono-Regular.ttf',
      'Twemoji': 'assets/fonts/Twemoji.Mozilla.ttf',
      cjkFamily: '/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc',
    }.entries) {
      final bytes = await File(entry.value).readAsBytes();
      if (entry.key == cjkFamily) {
        // FontLoader uses face zero. Debian's Noto collection puts SC third.
        final header = ByteData.sublistView(bytes);
        header.setUint32(12, header.getUint32(20));
      }
      final loader = FontLoader(entry.key)
        ..addFont(Future.value(ByteData.sublistView(bytes)));
      await loader.load();
    }
  }
  await testMain();
}
