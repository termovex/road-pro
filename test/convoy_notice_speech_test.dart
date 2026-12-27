import 'package:flutter_test/flutter_test.dart';
import 'package:road_pro/convoy_notice_speech.dart';

void main() {
  test('ordinary quick notices contain only the requested single phrase', () {
    expect(convoyNoticeSpeech('BENZİN', 'ALFA'), 'Benzin molası');
    expect(convoyNoticeSpeech('benzin', 'ALFA'), 'Benzin molası');
    expect(convoyNoticeSpeech('YEMEK', 'ALFA'), 'Yemek molası');
    expect(convoyNoticeSpeech('MOLA', 'ALFA'), 'Mola');
  });

  test('red alert repeats only the requested phrase', () {
    const expected = 'Sesli uyarı. Sesli uyarı. Sesli uyarı.';
    expect(convoyNoticeSpeech('ACİL', 'ALFA'), expected);
    expect(convoyNoticeSpeech('SESLİ UYARI', 'ALFA'), expected);
  });

  test('automatic safety messages retain existing wording', () {
    expect(convoyNoticeSpeech('ROTA DIŞI', 'ALFA'),
        'Dikkat! ALFA rota dışına çıktı.');
    expect(convoyNoticeSpeech('VARIŞ', 'ALFA'), 'ALFA hedefe ulaştı.');
    expect(convoyNoticeSpeech('MESAFE', 'ALFA'),
        'Dikkat! ALFA konvoydan uzaklaştı.');
    expect(convoyNoticeSpeech('DURDU', 'ALFA'), 'Dikkat! ALFA araç durdu.');
  });
}
