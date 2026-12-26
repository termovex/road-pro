# ROAD PRO 0.5.8

- Gece haritası varsayılan CARTO dark; gece rota çizgisi sıcak amber.
- Gündüz haritası CARTO light; gündüz rota çizgisi mavi.
- Harita üzerindeki konum yayınlayan her sürücü numaralı, renkli avatar/araç işaretiyle gösterilir.
- Tam ekran haritada da gece/gündüz seçimi ve rota rengi eşleşir.

## Önemli: üretim durumu
Bu sürüm arayüz/harita geliştirme sürümüdür; üretim sürümü değildir. Ayarlar ekranında görülen E2EE ve yönetici onayı özellikleri mevcut mimaride etkin değildir. LiveKit sandbox bağlantısı ve ortak grup kodu kullanılır; üyelik doğrulaması sunucu tarafında yapılmaz. Gerçek E2EE için güvenli grup anahtarı dağıtımı, yönetici onayı için kimlik doğrulamalı backend ve yetkilendirme gerekir. Bunlar tamamlanmadan bu güvenlik seçenekleri etkin olarak gösterilmemelidir.

APK'yı mevcut uygulamanın üzerine kurmak için aynı applicationId ve aynı imzalama anahtarı gerekir.

## 0.5.7 tabanından 0.5.8 test güncellemesi
- Telsiz ana sayfasında oluşturulan/katılınan gruplar grup adı ve ayrı kopyalanabilir konvoy grup kodu butonuyla listelenir.
- İlk açılışta ROAD PRO logolu kapak ekranı ve GİRİŞ düğmesi gösterilir.
- Aynı konvoy odasındaki sürücüler ana sayfadaki ÇAĞIR düğmesiyle birbirlerine klasik zil sesi gönderebilir. Alıcı uygulamasının açık ve aynı gruba bağlı olması gerekir; bu bir sesli görüşme başlatmaz.
- Rota talimatları için metin kaldırıldı; yalnızca mikrofon ve kırmızı çarpılı mikrofon simgeleri bulunur.
- Gece rota rengi amber, gündüz rota rengi mavidir. Araç işaretleri numaralı ve renkli sürücü avatarlarıdır.
- Araçlar arası mesafeler tüm konum paylaşan grup sürücüleri arasında GPS koordinatlarından doğrusal olarak hesaplanır.

## Test sınırları
Bu hâlâ test sürümüdür. Çağrı uyarısı yalnızca uygulama açıkken ve iki sürücü aynı LiveKit grubuna bağlıyken çalışır. Üretim için güvenli backend, sunucu tarafı üyelik doğrulaması ve uçtan uca şifreleme henüz tamamlanmış değildir.

## 0.5.9 – Canlı Trafik ve Acil Durum
- Yeni CANLI TRAFİK sekmesi eklendi.
- İBB trafik bilgilendirme, KGM kapalı yollar ve yol çalışması sayfalarına bağlantılar eklendi.
- 112 acil arama kısayolu eklendi.
- Yalnızca herkese açık ve yayıncısı tarafından dinlenmesine izin verilmiş HTTPS internet ses yayınlarını URL girerek dinleme alanı eklendi.
- Özel/kapalı kolluk ve ambulans haberleşmesini dinleme veya çözme özelliği eklenmedi.
- Bu sürüm resmî trafik kaynaklarını harita içine canlı veri olarak aktarmamaktadır; ilgili resmî sayfaları açar.
