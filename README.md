# Karanlık Anadolu (prototip)

MÖ 1200, Hitit çöküşü sonrası Anadolu. 1–4 oyunculu, açık dünya, co-op hayatta kalma oyunu. Godot 4.5.1 ile GDScript kullanılarak yapıldı, Windows ve Android hedefleniyor.

**İlk faz:** orman, nehir, kayalık bölge ve terk edilmiş yerleşim. Yürüme, koşma, zıplama, etkileşim; odun, taş ve lif toplama; açlık, susuzluk, sağlık ve dayanıklılık; envanter ve üretim; kamp ateşi, barınak ve ortak depo; ENet ile host + 3 oyuncu; kayıt sistemi.

**v0.2:** ana menü (Yeni Oyun / Devam / Çok Oyunculu / Ayarlar); Türkçe–İngilizce dil; tuş atama ve dokunmatik buton düzeni; aynı ağda oda koduyla katılma; Quaternius CC0 karakterler, animasyonlar, hayvanlar ve silahlar; avlanma ve et pişirme; CC0 ses efektleri, ortam sesleri ve müzik.

**v0.3 (mobil odaklı):** yeniden tasarlanmış HUD (durum çubukları, pusula, saat, hedef kartı, toplanan eşya bildirimleri, 6 yuvalı hızlı çubuk); sekmeli envanter / üretim / beceri / hedef pencereleri; eşya ikonları; 11 adımlı rehber hedefler; yay ve ok; geceleri avlanan kurtlar; bayılma ekranı; yükleme ekranı ve ipuçları; uygulama ikonu ve açılış ekranı; tamamen yeniden yazılan çoklu dokunmatik kontroller ve Android geri tuşu.

**v0.4 (yerleşim ve köy):** batıda bir göçer obası; obabaşı, tüccar, avcı, çömlekçi ve işçilerden görev, takas ve köye katılım; kendi köyün (kerpiç ev, çit, taş duvar, kafes tuzak), köylülerin ortak depoya çalışması ve yiyecek ihtiyacı; gece haydut baskınları; kamp ateşi envanteri (odun yakıt, çiğ et kendiliğinden pişer); sürükle-bırak envanter ve hızlı çubuk; tunç balta/kazma/kılıç; devrilen ağaçlar ve parçalanan kayalar; eğimde oturan, içinden geçilemeyen yapılar; 768 m harita; Kenney RPG dokuları ve Cinzel/Alegreya yazı tipleriyle yeni arayüz; Android'de tam ekran.

**v0.5 (hikâye ve boss'lar):** Tepegöz hikâyesi: 12 ana görev, giriş ve bitiş sahnesi (son boss'u yenince hikâye biter, oyun devam eder). Goblinler ve tekgözler; üç boss mağarası (Cin İni → Goblin Reisi, Dev'in Mağarası → Dev, Kara Mağara → Tepegöz; son mağara iki mühürle açılır), boss can çubuğu, pusulada görev mağarası. Zorluk seçimi (Kolay/Normal/Zor), daha sert düşmanlar, gece ve yüzme dayanıklılık bedeli, boğulma. Şifalı merhem. Nehirde yüzme ve sığ suda yürüme, gerçekçi nehir yatağı (çakıl, kaya, saz). İç içe görünen karakter bacakları düzeltildi. Play Store için Gradle derlemesi (hedef SDK 35, AAB).

**v0.6 (dövüş ve köy hayatı):** Kingdom Come tarzı gerçek zamanlı yakın dövüş: hafif 3'lü kombo ve basılı tutulan ağır darbe, blok, zamanlı savuşturma ve karşı darbe, dokunulmaz kaçınma yuvarlanması, hedefe kilitlenme, dayanıklılık bedeli ve vuruş donması. Düşmanlar saldırıdan önce uyarır (sarı "!": bloklanır, kırmızı: kaçın); aynı anda en fazla ikisi saldırır, diğerleri etrafında döner; haydut ve goblinler gard alır, devler sendelemez. Medieval Dynasty tarzı köy hayatı: tarla sür, buğday ek, sula, hasat et, ekmek pişir; 4 günlük mevsimler (kışın ekin büyümez); çiftçi Ziti köye katılıp tarlalara bakar; evler önce temel olarak kurulur, emekle tamamlanır. Yeni CC0 animasyonlar (kılıç kombo, blok, tarım, odun kesme), kılıç ve blok sesleri.

- Play Store yayın rehberi: [docs/PLAY_STORE.md](docs/PLAY_STORE.md)
- Kurulum, kontroller, testler: [docs/SETUP_TEST.md](docs/SETUP_TEST.md)
- Asset kaynakları ve lisanslar: [docs/ASSETS.md](docs/ASSETS.md)
- Eksikler: [docs/TODO.md](docs/TODO.md)
