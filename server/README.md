# ROAD PRO özel konvoy sunucusu

Bu klasör, varsayılan sandbox yerine kullanılabilecek özel LiveKit token
sunucusu ve mikrofon izin sırası içerir. Henüz dağıtılmış veya gerçek LiveKit
ile doğrulanmış bir hizmet değildir.

## Kurulum

1. Ayrı bir LiveKit Cloud projesi oluşturun. Eski herkese açık sandbox
   projesinin API anahtarlarını kullanmayın.
2. Python 3.10+ veya Docker olan bir sunucuda aşağıdaki ortam değişkenlerini
   **sunucu tarafında** ayarlayın. Anahtarları GitHub'a, uygulamaya veya APK'ya
   koymayın.

```bash
export LIVEKIT_URL='wss://YOUR-PROJECT.livekit.cloud'
export LIVEKIT_API_KEY='YOUR-SERVER-API-KEY'
export LIVEKIT_API_SECRET='YOUR-SERVER-API-SECRET'
# Her grup için farklı, güçlü ve rastgele en az 12 karakterlik parola:
export ROADPRO_GROUPS_JSON='{"roadpro-58321":"REPLACE-WITH-STRONG-RANDOM-PASSWORD"}'
export ROADPRO_DB='/persistent/path/roadpro_floor.sqlite3'
python3 roadpro_server.py
```

Dockerfile kullanılabilir; DB için /data kalıcı volume tanımlanmalıdır.
Tek sunucu işlemi çalıştırın. Halka açık ağda Python HTTP portunu doğrudan
açmayın; önüne geçerli TLS sertifikalı HTTPS reverse proxy, istek süresi ve
gövde boyutu sınırı, IP başına hız sınırı koyun. Proxy bu üç POST endpoint'ini
ve GET /health'i yönlendirsin. Parola/token/Authorization gövdesini proxy
loglarına yazmayın. Sunucu veya DB yedeği erişimini sınırlayın.

3. Uygulamada Ayarlar → Gizlilik ve Güvenlik → Özel sunucu HTTPS adresi
   ve grup parolası → Kaydet. Grup kodu örnekte 58321. Tüm arkadaşlar aynı
   URL ve aynı grubun parolasını girmeli. Özel gruplar sandbox odalarından ayrıdır.
4. Telsiz'e bağlanın. İki cihazla aynı anda bas-konuş, hızlı bırakma,
   internet kesilmesi ve 45 saniyelik üst süreyi kontrol edin.

## Tasarım ve sınırlar

Join token yalnızca özel odaya bağlanmaya, dinlemeye ve veri mesajı göndermeye
izin verir. Mikrofon yayını başta kapalı yetkilendirilmiştir. Konuşma talebinde
sunucu SQLite'daki tek kira kaydını kontrol eder ve LiveKit UpdateParticipant
ile yayın izni açar. Bırakıldığında kapatır. Süresi 50 saniyedir; sunucu
arka plan temizleyicisi yayın yetkisini kapatmayı tekrar dener. Yetki kapatılamazsa
başka sürücüye yayın izni vermez. Uygulama 45 saniyede konuşmayı bırakır.
Birden çok backend replikası, dağıtık kilit ve yüksek erişilebilirlik bu örnekte
desteklenmez. LiveKit Cloud token iptali davranışı kullanılır; farklı sunucu
sürümleri ayrıca test edilmelidir. Session bellekte tutulur, sunucu yeniden
başladığında yeniden bağlanmak gerekir. Grup parolası ortak üyelik kontrolüdür;
bireysel kullanıcı kimliği, yönetici onayı ve E2EE değildir. Yetkili grup üyeleri
veri mesajı gönderebilir; konvoy lideri rolü istemcide hesaplanır.
 
Yerel test: `python3 -m unittest -v`. Testlerde gerçek LiveKit API'si yerine
kontrollü sahte izin güncelleyicisi kullanılır; gerçek cihaz/LiveKit testi
zorunludur.
