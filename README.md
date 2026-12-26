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

## 0.5.37 – Tek konvoy sesli uyarı butonu
- Telsiz ekranındaki Benzin, Yemek ve Mola hızlı bildirimleri kaldırıldı.
- Acil butonu kırmızı ve tam genişlikte SESLİ UYARI olarak değiştirildi.
- Aynı LiveKit grubuna bağlı diğer sürücülerde kırmızı uyarı ve Türkçe sesli mesaj gösterilir; cihaz destekliyorsa kadın sesi seçilir.
- Eski sürümle uyum için acil bildirim paket kodu korundu. Tüm sürücülerin yeni sürümü kullanması önerilir.
- Sesli uyarının cihazlar arası doğrulanması için aynı konvoy kanalına bağlı iki cihazla test yapılmalıdır.

## 0.5.38 – Konvoy hızlı bildirimleri geri yüklendi
- Benzin (turuncu), Yemek (yeşil), Mola (mavi) butonları eski sesli bildirim işlevleriyle geri eklendi.
- Acil butonunun yerine kırmızı SESLİ UYARI butonu yer alır; aynı konvoydaki bağlı sürücülere "Dikkat! Konvoydan sesli uyarı var." mesajı okunur.
- Dört buton aynı satırda gösterilir; dar ekranlarda etiketler uygun ölçüde küçültülür.
- Eski acil paket kodu uyumluluk amacıyla korundu; yeni sesli mesajın alınabilmesi için alıcı cihazın bu sürüme güncellenmesi gerekir.

## 0.5.39 – Gerçek sürüş navigasyonu
- Haritada hedef belirlenip ROTA OLUŞTUR ve NAVİGASYONU BAŞLAT seçilerek ayrı canlı sürüş ekranı açılır.
- GPS konumu yüksek doğrulukta sürekli izlenir; konvoy bağlantısı şart değildir. Yaklaşık 400 m yatay harita kapsamı, yumuşak takip, sürüş yönüne göre döndürme ve kuzey yukarı seçeneği vardır.
- Ekranın üstünde sonraki manevra ve rota boyunca kalan mesafe gösterilir. Yaklaşık 500/150/45 m eşiklerinde Türkçe sesli uyarı (cihaz destekliyorsa kadın sesi) üretilir.
- GPS doğruluğu 35 m'den kötü olduğunda sesli manevra ve rota dışı kararları duraklatılır. Rota dışı kararında en az üç ölçüm, en az dört saniye ve doğruluğa göre en az 45 m uzaklık kullanılır; OSRM'den mevcut hedefe yeni rota istenir. İnternet gereklidir.
- Elle sürükleme/yakınlaştırma takibi duraklatır; TAKİBE DÖN ile yeniden merkezlenir.
- Rota dışı bildirim, konum paylaşımı açıkken sürüş başlangıcındaki aynı bağlı konvoy kanalına gönderilir. Alıcıda kırmızı ve sesli uyarı çıkar.
- Dört hızlı konvoy bildirimi ve normal konvoy haritası değişmeden korunur.
- Sürüş modu ön plandaki navigasyondur; ekran kapalı/arka planda kesintisiz çalışması garanti edilmez. OSRM/OSM yol bilgileri gerçek zamanlı trafik veya şerit rehberliği sağlamaz.
- Test: flutter test, flutter analyze ve APK derlemesi; ardından iki cihazla hareket halinde GPS, kavşak, rota dışına çıkma, elle harita kaydırma ve takip testi yapılmalıdır.

## 0.5.40 – Flutter analyze düzeltmesi
- 0.5.39 sürümünde bildirilen iki süslü parantez uyarısı giderildi.
- Sürüş ekranında mevcut Flutter Material entegrasyonunu korumak için yalnızca bildirilen import satırındaki kullanımdan kaldırma uyarısı bastırıldı.
- Navigasyon, konvoy ve hızlı uyarı işlevleri değişmedi.

## 0.5.41 – Android derleme şablonu koruması
- Gerçek ROAD PRO kaynakları, sesler ve görseller pakette eksiksiz bulunur.
- GitHub Actions, derlemeden önce gerekli dosyaların ve RoadProApp sınıfının mevcut olduğunu kontrol eder. Eksik yükleme varsa hangi dosyaların eksik olduğunu bildirir.
- Android şablonu gerekiyorsa ayrı bir geçici klasörde, önceki varsayılan com.example.road_pro kimliğiyle üretilir; yalnızca Android platform dosyaları kopyalanır. Mevcut tam Android projesi ve imzalama yapılandırması korunur. Eksik Android klasörü varsa iş akışı onu kendiliğinden silmez.
- Flutter örnek main.dart veya widget_test.dart dosyalarının gerçek ROAD PRO uygulamasını değiştirmesi engellenir.
- Flutter analyze ve rota testi adımları korunur.

**GitHub yükleme:** ZIP dosyasını açıp içindeki lib, assets, test, .github/workflows klasörlerini, pubspec.yaml, analysis_options.yaml ve README.md dosyalarını depo köküne aktarın. ZIP dosyasını veya fazladan bir ROAD_PRO klasörünü depo içine tek başına yüklemeyin. .github gizli klasördür; iş akışı güncellemesini atlamayın. Mevcut imzalama dosyalarını veya uygulama verilerini silmeyin.

## 0.5.42 – Mavi rota ve alt menü düzeni
- Normal harita, tam ekran rota ve sürüş ekranı rota çizgileri canlı mavi olarak güncellendi.
- Alt menü: Telsiz, Harita, Radyo, Sürücüler, Fotoğraf, Ayarlar. Menü ve ekran indeksleri birlikte güncellendi.
- Diğer işlevler ve derleme koruması korunmuştur.

## 0.5.43 – iPhone (iOS) geliştirme altyapısı
- Aynı Flutter kaynakları Android ve iPhone için kullanılır. Android APK iş akışı değişmedi.
- GitHub Actions > **ROAD PRO iPhone Build** > **Run workflow** adımı macOS/Xcode üzerinde iOS derlemesi yapar. İlk aşama yalnızca imzasız Runner.app arşivi üretir; IPA değildir ve iPhone'a doğrudan yüklenemez.
- iOS platformu gerektiğinde ayrı geçici klasörde oluşturulur; lib, assets ve test dosyaları korunur. iOS hedefi en az 15.0 olarak ayarlanır (bir bağımlılık daha yeni bir sürüm gerektirirse Xcode hedefinin güncellenmesi gerekebilir). İlk oluşturulan bundle kimliği com.roadpro organizasyonu altında geçicidir; Apple hesabında kayıt yapılırken benzersiz kimlik kesinleştirilmelidir.
- Mikrofon, kamera, galeri ve uygulama kullanım süresince GPS izin açıklamaları Türkçe tanımlanır. Konum için daima izin veya arka plan modu eklenmedi; ekran kilitliyken veya uygulama arka plandayken kesintisiz navigasyon/telsiz garanti edilmez.
- Swift Package Manager desteklenen eklentiler için kullanılabilir; CocoaPods fallback ve geolocator foreground izni yapılandırılır.
- iPhone'da uygulamayı zorla kapatma butonu gizlendi. iOS güvenli bağlantı politikası nedeniyle HTTP radyo istasyonları yerine HTTPS yayınları seçilmelidir. Fotoğraf paylaşım ekranı iPad popover konumu için de uyarlanmıştır.
- Alt menü başlıkları Harita/Radyo sırasıyla eşleştirildi; mavi rota ve diğer ROAD PRO özellikleri korunur.

### iPhone'a yüklemek (Mac üzerinde)
1. ZIP içeriğini açın. Flutter, Xcode ve gerektiğinde CocoaPods kurulu olmalıdır.
2. Proje kökünde `bash scripts/prepare_ios.sh` ve ardından `flutter pub get` çalıştırın.
3. `open ios/Runner.xcworkspace` ile Xcode'da açın. Runner > Signing & Capabilities bölümünde kendi Apple hesabınızın Team bilgisini ve benzersiz Bundle Identifier'ı seçin.
4. Bağlı iPhone'u hedef olarak seçip Run ile cihazda deneyin. Gerekirse iPhone Developer Mode'u etkinleştirin.
5. TestFlight/App Store dağıtımı için Apple Developer Program üyeliği, App Store Connect uygulaması ve Apple imzalama bilgileri gereklidir. İmzalı IPA, hesap ve imza ayarları tamamlandıktan sonra `flutter build ipa` ile üretilebilir.

Apple belgeleri: https://developer.apple.com/help/account/membership/program-enrollment
Flutter iOS: https://docs.flutter.dev/deployment/ios

**Test kapsamı:** macOS/Xcode derlemesi ve gerçek iPhone testi henüz yapılmamıştır. Özellikle Android-iPhone ortak konvoy odası, bas-konuş, konum paylaşımı, rota uyarıları, sesli navigasyon, kamera/galeri ve radyo ayrı ayrı denenmelidir. App Store dağıtımı öncesi mevcut geliştirme token sunucusu ve erişim yetkilendirmesi de üretime hazırlanmalıdır.

## 0.5.44 – Windows bilgisayarla kişisel iPhone kurulumu
- GitHub Actions macOS üzerinde iOS'u derler ve imzasız `ROAD_PRO_iOS_UNSIGNED.ipa` üretir. IPA içinde standart Payload/Runner.app yapısı ve gerçek uygulama çalıştırılabilir dosyası kontrol edilir.
- Android APK iş akışı, konvoy, navigasyon, telsiz ve diğer özellikler korunur.
- Bu IPA doğrudan telefona kurulu ve imzalanmış değildir. Windows'ta AltStore Classic / AltServer gibi kişisel imzalama aracıyla, kendi Apple hesabınız ve kendi cihazınız için imzalanması gerekir. Bu üçüncü taraf kurulum yöntemi henüz gerçek iPhone ile test edilmemiştir.
- GitHub'da Actions > ROAD PRO iPhone Build > Run workflow ile derlemeyi başlatın. Başarıyla tamamlanırsa Artifacts bölümündeki ROAD-PRO-iPhone-IPA-UNSIGNED ZIP'ini indirin ve içindeki IPA'yı çıkarın.
- AltStore Classic Windows kurulum kılavuzu: https://faq.altstore.io/altstore-classic/how-to-install-altstore-windows
- iPhone, Windows ve AltServer aynı yerel Wi-Fi ağında veya USB ile bağlı olmalıdır; Apple hesabıyla yerel imzalama yapılır. Apple şifrenizi GitHub Secrets'a veya sohbetlere göndermeyin. İndirmeyi yalnızca resmi araç sitesinden yapın.
- AltStore Classic içindeki My Apps bölümünden IPA'yı seçip yükleyin. iOS 16 ve sonrası için Geliştirici Modu gerekebilir.
- Ücretsiz kişisel imzanın süresi 7 gündür; AltServer erişilebiliyorsa AltStore yenilemeyi dener. Süre dolmadan yenilemek gerekir. Diğer arkadaşların da kendi cihazları ve Apple hesapları ile imzalama yapması gerekir; IPA'yı göndermek tek başına kurulum sağlamaz.
- Bu sürüm kaynak proje paketidir; gerçek IPA yalnızca macOS GitHub Actions derlemesi başarı ile sonuçlandıktan sonra oluşur.

## 0.5.45 – Flutter analyze düzeltmesi
- iOS HTTPS radyo kontrolündeki eksik süslü parantezler düzeltildi. Android APK ve iPhone IPA iş akışları değiştirilmedi.
