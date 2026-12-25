# ROAD PRO

Android/iOS için grup bas-konuş ve navigasyon uygulaması.

## Bu sürüm (0.3.0)
- ROAD PRO marka adı
- LiveKit Cloud Development Token Server ile test amaçlı ses odasına bağlanma
- Basılı tutarken mikrofonu açma, bırakınca kapatma
- Uygulama içinde OpenStreetMap haritası, GPS konumu ve OSRM rota çizimi
- Türkçe sesli rota özeti (adım adım dönüş anonsları henüz yok)
- GitHub Actions ile Android APK derleme

## LiveKit test ayarı
Uygulama, LiveKit Cloud projesinin geliştirme belirteci sunucusu kimliğini `lib/main.dart` içindeki `liveKitTokenServerId` sabitinden kullanır. Mevcut proje için değer `roadpro-h8cs1q` olarak ayarlanmıştır.

Geliştirme token sunucusu yalnızca prototip ve test içindir; herhangi bir istemci kısıtlanmamış katılım belirteci isteyebildiğinden üretimde kullanılmamalıdır. Yayın öncesi kullanıcı kimlik doğrulaması, yönetici onayı, tek kullanımlık güvenlik kodu ve oda/katılımcı yetkilerini kontrol eden kendi token backend'iniz kurulmalıdır.

## Güvenlik durumu
Bu sürümde LiveKit'in bağlantı/medya aktarım şifrelemesi vardır. Uygulama tarafından yönetilen grup anahtarlı uçtan uca şifreleme (E2EE), üye ekleme/çıkarma sonrası anahtar yenileme ve sunucu tarafında tek konuşmacı kilidi henüz uygulanmamıştır. Bu nedenle bu sürüm hassas/özel grup görüşmeleri için üretim sürümü değildir. Ses kaydı uygulama tarafından başlatılmaz.

## Navigasyon ve konum
Harita uygulama içinde OpenStreetMap ile gösterilir. Cihaz GPS konumu, Nominatim hedef araması ve OSRM araç rotası test amaçlı kullanılır. Diğer konvoy üyelerinin canlı konumları için henüz ortak konum backend'i eklenmemiştir. Sesli özellik şu aşamada rota özeti okur; gerçek adım adım navigasyon değildir. Kamuya açık harita/rota servisleri prototip içindir ve kullanım limitleri/değişiklikleri olabilir.

## APK oluşturma
1. ZIP içeriğini GitHub deposunun kök dizinine yükleyin.
2. Actions sekmesinde `ROAD PRO Android APK` iş akışının tamamlanmasını bekleyin.
3. Çalışmanın Artifacts bölümünden `road-pro-release-apk` dosyasını indirin.

Bu paket GitHub Actions üzerinde derlenmek üzere hazırlanmıştır; bu ortamda gerçek Android derlemesi çalıştırılmamıştır.
