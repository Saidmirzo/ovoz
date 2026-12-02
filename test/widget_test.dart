import 'package:flutter_test/flutter_test.dart';
import 'package:ovoz/core/gemini.dart';
import 'package:ovoz/core/settings.dart';

void main() {
  test('apostrophe normalisation', () {
    expect(Gemini.postProcess(' oʻzbek gʻisht ', 'simple'), "o'zbek g'isht");
    expect(Gemini.postProcess('oʻzbek', 'official'), 'oʻzbek');
  });

  test('silence detection', () {
    final silent = List<int>.filled(44 + 3200, 0);
    expect(Gemini.isSilent(silent), isTrue);
    final loud = [...silent]..[100] = 0x00..[101] = 0x10; // 4096
    expect(Gemini.isSilent(loud), isFalse);
    final neg = [...silent]..[100] = 0x00..[101] = 0xF0; // -4096
    expect(Gemini.isSilent(neg), isFalse);
  });

  test('key ordering puts active key first', () {
    const s = AppSettings(keys: [
      ApiKey(id: 'a', name: 'A', key: '1'),
      ApiKey(id: 'b', name: 'B', key: '2'),
    ], activeKeyId: 'b');
    expect(s.orderedKeys.map((k) => k.id), ['b', 'a']);
    expect(s.copyWith(keyFallback: false).orderedKeys.map((k) => k.id), ['b']);
  });
  test('audio MIME type follows the file extension', () {
    expect(Gemini.mimeFor('/a/rec_1.ogg'), 'audio/ogg');
    expect(Gemini.mimeFor('/a/rec_1.m4a'), 'audio/aac');
    expect(Gemini.mimeFor('/a/old.wav'), 'audio/wav');
  });
}
