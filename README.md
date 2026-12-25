# ROAD PRO 0.4.0 - İki Telefon Testi

## Test
1. Her iki telefona aynı APK'yı kurun.
2. Her telefonda Telsiz sekmesine girin.
3. Farklı sürücü adları yazın (ör. Tolga ve Ahmet).
4. İki telefonda da aynı grup kodunu girin (ör. 58321).
5. İkisinde de TELSİZE BAĞLAN'a basın ve mikrofon/konum izinlerini verin.
6. Harita sekmesinde diğer telefonun konumunun görünmesini bekleyin. Konum güncellemeleri hareket ettikçe gönderilir.
7. Bas-konuş düğmesini basılı tutarak ses deneyin.

## Önemli
- Bu, iki cihazlı teknik test sürümüdür. Grup kodu yalnızca LiveKit odasını seçer; kimlik doğrulama, yönetici onayı, OTP ve uçtan uca şifreleme bu testte henüz uygulanmış değildir.
- Geliştirme token sunucusu test içindir; herkese açık üretim sürümünde kullanılmamalıdır.
- Konum paylaşımı uygulama açıkken test edilir. Arka plan konum servisi henüz eklenmemiştir.
- Harita OpenStreetMap standart karo hizmetini kullanır; üretim kullanımında uygun bir harita sağlayıcısı ve kullanım koşulları seçilmelidir.


## 0.5.0 Konvoy ve rota prototipi
- Sürücüler sekmesi eklendi; aynı konvoy kodu ile katılım bilgisi gösterilir.
- Araçlar arası tüm ikili mesafeler canlı GPS verilerinden kuş uçuşu hesaplanır.
- Hedef metinle aranabilir veya haritaya dokunarak seçilebilir.
- OSRM test servisiyle sürüş rotası çizilir; hedef aynı LiveKit odasına paylaşılır.
- Flutter TTS ile rota talimatları Türkçe okutulabilir (bu sürümde elle başlatılır).
- Rota ve konum geçmişi uygulama içinde kalıcı olarak saklanmaz.
- Ana ekrana sarı sıfırlama ve kırmızı kapatma simgeleri eklendi.

Not: Nominatim ve OSRM herkese açık test servisleridir; üretim SLA'sı yoktur. Hedef/konum istekleri bu üçüncü taraf servislere gider. Tam otomatik dönüş anı navigasyonu, arka plan konum takibi, güvenli sürücü davet onayı ve uygulama seviyesinde E2EE bu sürümde tamamlanmış değildir.


## 0.5.1 düzeltmesi
- Harita sürücü kartlarında `_VehiclePosition` modelinin gerçek alanları (`lat` / `lng`) kullanıldı.
- Hedef değişimi kontrolündeki tek satırlı `if` bloğu süslü parantezlerle düzenlendi.
