# DOST TELSİZ

Android ve iPhone için grup bas-konuş ve canlı konum paylaşımı uygulaması.

## Bu ilk pakette
- Flutter başlangıç projesi
- Türkçe siyah-sarı arayüz
- Telsiz, Harita, Arkadaşlar, Gruplar ve Ayarlar ekranları
- Basılı tutma etkileşimli PTT arayüz prototipi
- GitHub Actions ile Android APK derleme

## GitHub üzerinden APK oluşturma
1. ZIP'i bilgisayarında aç.
2. `DOST_TELSIZ_GITHUB` klasörünün içindeki dosyaları GitHub deponun kök dizinine yükle.
3. GitHub'da **Actions** sekmesine gir.
4. **Android APK** iş akışını çalıştır veya `main` / `master` dalına yükleme yapınca otomatik başlamasını bekle.
5. Tamamlanan çalışmanın **Artifacts** bölümünden `dost-telsiz-release-apk` dosyasını indir.

## Önemli
Bu ilk paket arayüz ve proje iskeletidir. PTT düğmesi henüz gerçek ses göndermez. Gerçek ses aktarımı, uçtan uca şifreleme, grup üyeliği, yönetici onayı, ek güvenlik kodu, canlı konum ve navigasyon sonraki aşamalarda sunucu ve istemci tarafına bağlanacaktır.

## Güvenlik hedefleri
- Medya sunucusunun çözemediği uçtan uca şifreli grup sesi.
- Katılımda yönetici onayı ve ek güvenlik kodunun birlikte zorunlu olması.
- Üye ekleme/çıkarma durumunda grup anahtarlarının güvenli yenilenmesi.
- Konum paylaşımının kullanıcı iznine ve grup yetkilerine bağlı olması.
- Varsayılan ses kaydı olmaması.

iOS derlemesi için macOS/Xcode ortamı ve Apple geliştirici dağıtım gereksinimleri ayrıca karşılanmalıdır.
