# Bitmemiş / eksik özellikler

Prototipte **olmayanlar** ya da yarım kalanlar:

- **Düşmanlar:** ogre ve tepegöz rig'siz, sabit modeller (nirengi noktası). Saldıran canlılar yaban domuzu ve geceleri kurt.
- **Yay:** ok anında isabet eder (balistik yok), oklar yerden geri toplanmaz.
- **Hayvanlar:** koyun ve domuz modellerinde yürüme animasyonu yok (kayarak hareket ediyorlar). Evcilleştirme, binme, balıkçılık, tarım yok.
- **Oyuncu dövüşü:** blok/kaçınma tuşa bağlı değil. Oyuncular birbirine hasar vermiyor.
- **Beceriler:** toplama/avlanma verimi ve hasarı etkiliyor; başka etkisi yok.
- **Bölge yükleme:** tek bölge (512×512 m). Bölgeler arası geçiş yok.
- **Çok oyunculu:** yalnızca aynı yerel ağ (kod / liste / IP). İnternet üzerinden oyun, NAT delme ve yeniden bağlanma yok. Ayrı cihazlarla gerçek ağ testi yapılmadı.
- **Çeviri:** arayüz Türkçe/İngilizce. Eşya ve yapı adları da çevriliyor; oyun kayıtlarındaki dünya ve oyuncu adları çevrilmez.
- **Kalıntılar:** Quaternius Ancient Ruins paketi indirilemedi. Hitit/Anadolu'ya özgü mimari (kerpiç, düz dam, aslanlı kapı) yok.
- **Kuyu:** Meshy modeli; Quaternius stiline tam uymuyor. **Kamp ateşi** kütük ve alevleri yer tutucu.
- **Derleme boyutu büyük:** kullanılmayan Quaternius modelleri de pakete giriyor. Export filtresiyle küçültülmeli.
- **Gerçek cihaz testi yapılmadı:** Android performansı ve dokunmatik his ölçülmedi. Windows sürümü Windows'ta çalıştırılmadı.
- **Ses:** kurt için ayrı ses yok.
