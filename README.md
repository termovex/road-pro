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


## 0.5.28 – Neon konvoy görseli ve sürücü kartları
- Navigasyon ekranına neon konvoy rota banner'ı eklendi.
- Sürücü kartlarına neon kenarlık ve yumuşak ışık vurgusu eklendi.
- Canlı OpenStreetMap, GPS işaretçileri ve mor rota çizgisi korunmuştur.
- Yeni görsel `assets/images/roadpro_neon_convoy.png` olarak projeye eklendi.


## 0.5.29 görünüm güncellemesi
- Harita görünümü otomatik/gece/gündüz olarak seçilebilir.
- Otomatik mod cihazın yerel saatine göre 19:00-07:00 arasında gece haritasını uygular ve dakika başı kontrol eder.
- Gece görünümü API anahtarı gerektirmeyen OpenStreetMap döşemelerine koyu renk filtresi uygular.
- Seçim cihazda saklanır; küçük harita ve tam ekran harita aynı tercihi kullanır.
- Neon Konvoy başlığı inceltildi ve daha az yer kaplayacak şekilde küçültüldü.


## 0.5.31 – Konvoy konum paylaşımı ve kanal gizleme
- Navigasyon ekranına 'Konumumu Konvoyla Paylaş' eylemi eklendi; bağlı LiveKit grubuna anlık GPS konumu güvenilir veri paketiyle gönderir. Sürekli konum yayını mevcut ayar açıkken devam eder.
- Genel telsiz kanal kodu giriş alanı Telsiz ekranından kaldırıldı, Ayarlar > Telsiz Kanal Ayarları bölümüne taşındı.
- Kanal kodu cihazda SharedPreferences ile saklanır. Ana Telsiz/Sürücüler ekranlarında kod rakamları gösterilmez; kopyalama eylemi korunur.
- Gerçek cihazlar arası test için iki cihazın aynı oda koduyla bağlanması, konum izni ve GPS'in açık olması gerekir.
