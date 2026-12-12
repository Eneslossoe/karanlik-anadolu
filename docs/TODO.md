# Bitmemiş / eksik özellikler

Prototipte **olmayanlar** ya da yarım kalanlar:

- **Düşmanlar (v0.5):** goblin, tekgöz ve 3 boss (Goblin Reisi, Dev, Tepegöz) var. Goblinler oyuncu modelinin boyanmış hâli; kendi goblin modeli yok. Boss'ların özel saldırı desenleri basit (yakın vuruş + her 3. vuruşta alan ezmesi, %35 can altında öfke). Yol bulma yok: mağara salonları düz zemin.
- **Mağaralar:** salonlar haritanın dışında ayrı bir alan (giriş ışınlanma ile). Mağara içi keşif / labirent yok, tek salon.
- **Boss müziği ve kükreme sesi:** ayrı müzik yok; vuruş sesleri ortak.
- **Yay:** ok anında isabet eder (balistik yok), oklar yerden geri toplanmaz.
- **Hayvanlar:** koyun ve domuz modellerinde yürüme animasyonu yok (kayarak hareket ediyorlar). Evcilleştirme, binme, balıkçılık yok.
- **Oyuncu dövüşü (v0.6):** blok, savuşturma, kaçınma, kombo ve ağır darbe var. Kalkan yok (blok silahla yapılıyor); oyuncular birbirine hasar vermiyor; yönlü (KCD'deki gibi 5 yönlü) saldırı yok. Denge bir test botuyla ölçüldü, gerçek oyuncularla denenmedi.
- **Tarım (v0.6):** tek ürün (buğday). Kışın kar ve sonbaharda zemin rengi değişiyor (v0.7), ama ağaç yaprakları dökülmüyor/beyazlamıyor; kışın açlık artmıyor.
- **İnşaat (v0.7):** ev ve iş yerleri temelden çekiçle kurulur; kamp ateşi, barınak, depo, tarla, çit ve duvar anında çıkar. Köylüler inşaata yardım etmiyor. İş yeri binaları Quaternius parçalarından birleştirilmiş tek bir 4×4 m kulübe tipi; içleri işe göre farklı eşyalarla dolu.
- **Köy ekonomisi (v0.7):** köylüler işyerinde animasyonla çalışıyor ama ürettikleri saatlik hesapla doğrudan ortak depoya ekleniyor (malları taşıdıkları görünmüyor). Evlilik, varis ve hanedan devri yok. Köylülerin tek tek ihtiyaçları yok; ruh hali köy geneli. Ekonomi dengesi test botuyla değil elle ayarlandı, uzun oyunda denenmedi.
- **Dayanıklılık (v0.7):** aletler aşınır ve kırılır; tamir yok, yenisini yapmak ya da satın almak gerekiyor.
- **Beceriler:** toplama/avlanma verimi ve hasarı etkiliyor; başka etkisi yok.
- **Köy / görevler (v0.4):** 8 ana görev, 2 tekrarlanabilir yan görev, 6 takas. Köylüler kendi başına bina kurmuyor; işleri yalnızca ortak depoya kaynak taşımak. Haydutlar depoya yürüyüp çalıyor, yapıları yıkmıyor; kuşatma/yol bulma yok (çit ve duvarın etrafından dolanmazlar, içinden de geçmezler, takılabilirler).
- **Oba halkı:** diyaloglar tek satır; seslendirme ve dudak animasyonu yok. Haydutlar oyuncu karakter modelinin koyu boyanmış hâli.
- **Tuzak:** yakalanan av soyut (çanta modeli); içinde canlı hayvan görünmüyor.
- **Sürükle-bırak:** dokunmatikte HUD'daki hızlı çubukta değil, envanter penceresinde çalışıyor. Bilgisayarda ikisinde de.
- **Bölge yükleme:** tek bölge (768×768 m). Bölgeler arası geçiş yok.
- **Çok oyunculu:** yalnızca aynı yerel ağ (kod / liste / IP). İnternet üzerinden oyun, NAT delme ve yeniden bağlanma yok. Ayrı cihazlarla gerçek ağ testi yapılmadı.
- **Çeviri:** arayüz Türkçe/İngilizce. Eşya ve yapı adları da çevriliyor; oyun kayıtlarındaki dünya ve oyuncu adları çevrilmez.
- **Kalıntılar:** Quaternius Ancient Ruins paketi indirilemedi. Hitit/Anadolu'ya özgü mimari (kerpiç, düz dam, aslanlı kapı) yok.
- **Kuyu:** (köyde kazılabilir, v0.7) Meshy modeli; Quaternius stiline tam uymuyor. **Kamp ateşi** kütük ve alevleri yer tutucu.
- **Derleme boyutu büyük:** kullanılmayan Quaternius modelleri de pakete giriyor. Export filtresiyle küçültülmeli.
- **Gerçek cihaz testi yapılmadı:** Android performansı ve dokunmatik his ölçülmedi. Windows sürümü Windows'ta çalıştırılmadı. Android'de durum çubuğunu gizleme kodu (immersive) cihazda denenmedi.
- **Ses:** kurt için ayrı ses yok.
