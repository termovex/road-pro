# ROAD PRO 0.5.25

## 0.5.25 – Hastane/konaklama noktaları ve tablet ses kontrolü
- Yol üstü noktalarından Pastane kategorisi kaldırıldı.
- Hastane noktaları OpenStreetMap `amenity=hospital` ve `healthcare=hospital` etiketlerinden aranır.
- Konaklama noktaları otel, motel, misafirhane, hostel, apartman konaklama, dağ evi ve kamp alanı türlerinde aranır.
- Sesli rota bildirimi kontrolü yalnızca adım listesine bağlı olmaktan çıkarıldı; rota oluşturulduğunda telefon ve tablet ekranlarında görünür.
- Ses kontrolü uyarlanabilir Switch ile gösterilir; kapatıldığında devam eden TTS konuşması durdurulur.

## Veri notu
Yer kayıtları OpenStreetMap/Overpass verilerine bağlıdır; her bölgede tüm işletmeler bulunmayabilir ve bilgiler güncel olmayabilir.

## Sürüm
Flutter package version: 0.5.25+30


## ROAD PRO 0.5.26 – Flutter analyze düzeltmesi

Bu pakette `shared_preferences: ^2.3.2` bağımlılığı `pubspec.yaml` içinde tanımlıdır. `lib/main.dart` bu paketi kullanır. GitHub Actions iş akışı `flutter pub get` adımını analizden önce çalıştırır.

**Önemli kurulum:** Yalnızca `lib/main.dart` dosyasını kopyalamayın. Proje kökündeki `pubspec.yaml` dahil bu ZIP içindeki proje dosyalarını birlikte güncelleyin; ardından Actions iş akışını yeniden çalıştırın.
