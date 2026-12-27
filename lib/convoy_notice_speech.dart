/// Shared voice text for received convoy notices from both dashboard and
/// navigation. The wire status codes stay compatible with previous versions.
String convoyNoticeSpeech(String status, String sender) {
  final code = status.trim().toUpperCase().replaceAll('İ', 'I');
  switch (code) {
    case 'BENZIN':
      return 'Benzin molası';
    case 'YEMEK':
      return 'Yemek molası';
    case 'MOLA':
      return 'Mola';
    case 'ACIL':
    case 'SESLI UYARI':
      return 'Sesli uyarı. Sesli uyarı. Sesli uyarı.';
    case 'ROTA DIŞI':
      return 'Dikkat! $sender rota dışına çıktı.';
    case 'VARIŞ':
      return '$sender hedefe ulaştı.';
    case 'MESAFE':
      return 'Dikkat! $sender konvoydan uzaklaştı.';
    case 'DURDU':
      return 'Dikkat! $sender araç durdu.';
    default:
      return status.trim();
  }
}
