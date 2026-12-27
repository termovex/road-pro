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

### 0.5.46 – Sürüş ve telsiz birinci geliştirme paketi

- Sürüş ekranında mevcut LiveKit konvoyuna bağlı bas-konuş ve dört hızlı bildirim.
- Bas-konuş bırakma, iptal, ekran kapanması, uygulama arka plana geçişi ve 45 saniyelik üst sınırda mikrofonu kapatmayı ister.
- Bağlantı durumu ve kopma sonrası en çok dört otomatik tekrar bağlantı girişimi; otomatik kopmada aktif rota korunur.
- Tahmini kalan süre ve varış saati; trafik bilgisi içermez. Konuma izin verilen ve aktif aynı konvoyda hedefe varış bildirimi.
- Radyo müziği konuşma sırasında %20 seviyesine iner, konuşma bitince geri gelir. Telsiz ve kadın sesi ayarları korunmuştur.
- Lider/artçı rolleri, gelişmiş konvoy mesafe uyarıları, Bluetooth/arka plan altyapısı, çevrimdışı harita, sunucu yetkilendirmesi ve konuşma sırası sonraki aşamalardır.

## 0.5.47 – Akıllı konvoy, Bluetooth, arka plan ve özel sunucu

Mevcut Android ve iOS iş akışları, sürüş ekranı, mavi rota, telsiz, radyo ve dört hızlı bildirim korunmuştur. Türkçe kadın sesi, konuşma hızı ve perde ayarları değiştirilmemiştir.

### Konvoy
- Ayarlar → Konvoy sırası: otomatik varsayılan veya 1–50. En küçük sıra lider, en büyük sıra artçı; eşitlikte kimliğe göre sabit sıralama. Roller yalnızca güncel konum paylaşan sürücüler arasında hesaplanır; fiziksel araç dizilişi veya yönetici yetkisi değildir.
- Lider hedefi mevcut grup üyelerine gönderir, 20 saniyede bir yeniden paylaşır; yeni katılanlar da hedefi alabilir. Rol bilinmiyorsa önceki sürüm uyumluluğu için grup hedefi paylaşımı engellenmez.
- En yakın araçla kuş uçuşu mesafe varsayılan 500 m; 300 / 500 / 1000 / 2000 seçilebilir. 15 saniye aşım sonrası bir uyarı, mesafe %80 altına inince yeniden kurulur. Sürüş sırasında daha önce hareket eden araç yaklaşık 90 saniye durursa bir bildirim gönderilir; bu acil durum tespiti değildir.
- GPS verisi 35 saniye gelmeyen araçlar diğer sürücülerde konum kaybı olarak görünür; sürüş ekranında sesli uyarı denenir. Bağlantı kopunca mevcut tekrar bağlanma mekanizması devam eder. Gerçek teslimat için bağlantı ve güncel konum gerekir; eski sürücüler yeni otomatik uyarıları genel bildirim olarak alabilir.
- Telsiz → Bluetooth / ses çıkışı: telefonda eşleştirilmiş cihazlar ve hoparlör seçimi. Donanımsal PTT tuşu eşleştirmesi yoktur; ses yönlendirme telefonun işletim sistemine ve kulaklığa bağlıdır.

### Arka plan ve çevrimdışı sürüş
- Android konum akışı, sistem bildirimi gösteren foreground location service ile desteklenir (sürüş veya paylaşılan konum açık olduğunda). Uygulama zorla kapatılırsa veya işletim sistemi servisi durdurursa konum/telsiz devamı garanti edilmez. Mikrofon bas-konuş bırakıldığında/arka plana geçildiğinde kapatılır. iOS bu sürümde mevcut ön plan konum yetkisini korur.
- Ayarlar → Son rotayı çevrimdışı sakla: yalnızca bir son rota, 7 günlük kullanım sınırı ve cihaz üzerinde saklama. Aynı hedefe yakın mevcut yol çizgisi kayıtlıysa internetsiz navigasyon devam edebilir, kapatınca kayıt silinir. Yeni rota arama ve yanlış yola sapınca yeniden hesaplama çevrimiçi OSRM servisi gerektirir.
- Ayarlar → Çevrimdışı harita paketi yükle: izinli OSM tabanlı raster XYZ PNG ZIP; ZIP kökünde `z/x/y.png` (TMS değil), z=0–19, en çok 10.000 karo, 80 MB ZIP ve 240 MB açılmış dosya sınırı. Açtıktan sonra çevrimdışı harita seçeneğini kullan. Paket sağlanmamıştır. Sadece çevrimdışı kullanıma izin verilen sağlayıcıdan veya kendi harita sunucundan elde ettiğin paketi yükle. OSM genel karo sunucusundan toplu indirme yapılmaz. Eksik karolar çevrimdışı görünmez.
- İnternet olmadan harita ve kayıtlı rota GPS ile kullanılabiliyorken internet gerektiren telsiz ve konvoy mesajları gönderilemez.

### Özel konvoy sunucusu ve konuşma sırası
Varsayılan eski test bağlantısı çalışmaya devam eder. Özel sunucu kurulmadan güvenli özel oda ve kesin tek konuşmacı kilidi etkin değildir. Test modunda aktif uzaktan ses algılandığında bas-konuş engellenir; eşzamanlı basmalarda mutlak garanti yoktur.

Özel mod için `server/` klasörü bağımsız Python sunucusudur. Ayrıntılı kurulum ve sınırlar `server/README.md` içinde. Uygulama Ayarlar bölümüne HTTPS adresi ve grup parolası girilir. Sunucu girilmişse bağlantı hatasında eski test moduna otomatik geçilmez. Parola telefonda kaydedilmez. Özel sunucu gruba özel oda token'ı, tek konuşmacı izni ve 50 saniyelik sunucu kira süresi kullanır; yayını kapatmadan diğer sürücüye izin vermemeye çalışır. Uçtan uca şifreleme değildir; grup parolası ortak üyelik yetkisidir, bireysel hesap/yönetici onayı değildir. Gerçek LiveKit sunucusu ve iki telefonla entegrasyon testi gereklidir.

### Test
Android ve iOS CI: flutter analyze + rota, PTT, konvoy mantığı testleri. Android CI ayrıca Python sunucu birim testlerini çalıştırır. Python testleri yerel ortamda başarıyla çalıştırıldı; Flutter SDK yerel ortamda yoktur, APK/IPA derlemesi ve gerçek cihaz testi GitHub Actions ve telefonlarda yapılmalıdır.

### 0.5.48 – Bağımlılık uyumluluğu

- LiveKit 2.16 korunur. Archive paketi 4.8.3 ve ZIP okuma kodu yeni API ile uyumlu hale getirildi.
- Önceki ekranlar, ses ayarları ve konvoy işlevleri korunur.
- Flutter SDK yerel olarak mevcut olmadığı için gerçek pub get ve analyze sonuçları GitHub Actions üzerinde doğrulanmalıdır.

### 0.5.49 – Flutter analyze düzeltmesi

- Son kayıtlı rotayı açma işleminde asenkron çağrı sonrasında kullanılan BuildContext için context.mounted kontrolü uygulandı.
- Archive 4.8.3 / LiveKit 2.16 paket uyumu ve önceki işlevler korunur.

### 0.5.50 – Android AAR SDK uyumluluğu

- Android API 34 ile derlenen eski file_picker yerine Flutter tarafından yayımlanan file_selector 1.1.0 kullanılır. Yeni Android uygulaması Flutter derleme SDK düzeyini kullanır.
- Android ve iOS için ZIP dosyası seçimi, boyut kontrolleri ve çevrimdışı harita içe aktarma işlevi korunmuştur.
- LiveKit ve archive sürümleri, mevcut Android/iOS GitHub iş akışları ve ses ayarları korunur. Gerçek derleme GitHub Actions üzerinde doğrulanmalıdır.
