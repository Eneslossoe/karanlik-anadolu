# Bitmemiş / eksik özellikler

Prototipte **olmayanlar** ya da yarım kalanlar:

- **Dövüş ve düşman yapay zekâsı yok.** Ogre ve tepegöz rig'siz, sabit modeller (nirengi noktası). Kılıç ve kalkan animasyonları rig'de var ama bir silah sistemi yok.
- **Avcılık, balıkçılık, tarım, hayvanlar yok.** At modeli (Meshy) var ama kullanılmıyor.
- **Eğilme ve yuvarlanma** animasyonları birleştirildi ama tuşa bağlanmadı.
- **Beceriler:** yalnızca toplama verimini etkiliyor (seviye başına %12). Toplama, üretim ve inşa XP veriyor (25 XP = 1 seviye, en fazla 20); başka bir etkisi henüz yok.
- **Bölge yükleme:** tek bölge (512×512 m). Bölgeler arası geçiş yok; içerideki chunk'lar akışla yükleniyor.
- **Çok oyunculu:** yalnızca LAN/IP ile. NAT delme, lobi ve sunucu listesi yok. Bağlantı kopunca yeniden bağlanma yok (yeniden katılmak gerekiyor).
- **Kalıntılar:** Quaternius Ancient Ruins paketi indirilemedi (Drive kotası). Şimdilik kalıntılar Medieval Village parçalarıyla yapıldı; Hitit/Anadolu'ya özgü mimari (kerpiç, düz dam, aslanlı kapı) yok.
- **Kuyu:** Meshy modeli. Quaternius stiline tam uymuyor.
- **Kamp ateşi:** kütük ve alevler yer tutucu.
- **Ses ve müzik yok.**
- **Derleme boyutu büyük** (exe ~237 MB, APK ~165 MB): kullanılmayan Quaternius modelleri de pakete giriyor. Export filtresiyle küçültülmeli.
- **Gerçek cihaz testi yapılmadı:** Android performansı ve dokunmatik his ölçülmedi. Windows sürümü Windows'ta çalıştırılmadı.
- Uygulama ikonu yok (varsayılan Godot ikonu).
