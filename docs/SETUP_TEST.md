# Kurulum, kontroller ve test

## Gereksinimler
- Godot **4.5.1** (standart sürüm, .NET gerekmez). Projeyi `project.godot` ile açın; ilk açılışta içe aktarma birkaç dakika sürer.
- Fizik motoru: Jolt (Godot 4.5 içinde dahili).

## Hazır derlemeler (`build/`, git'e eklenmez)
- `build/windows/KaranlikAnadolu.exe`: Windows x86_64, PCK gömülü, tek dosya.
- `build/android/KaranlikAnadolu.apk`: arm64-v8a, minSdk 24, hedef SDK 35, Gradle derlemesi, paket `com.karanlikanadolu.game`, **test anahtarıyla imzalı** (Android debug sertifikası). Mağaza için kendi anahtarınızla yeniden dışa aktarın.

## Kendiniz derlemek için
1. Godot'da Editor → Manage Export Templates → 4.5.1 şablonlarını indirin.
2. Android için Editor Settings → Export → Android: SDK yolu (platform-tools, build-tools 35, platforms;android-35) ve JDK 17 yolu. Project → Install Android Build Template (ya da `android_source.zip`'i `android/build/` içine açın; bu klasör git'e eklenmez).
3. Release anahtarı ortam değişkenleriyle verilebilir:
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
4. Komut satırından:
   `godot --headless --path . --export-release "Windows Desktop" build/windows/KaranlikAnadolu.exe`
   `godot --headless --path . --export-release "Android" build/android/KaranlikAnadolu.apk`
   `godot --headless --path . --export-release "Android Play Store" build/android/KaranlikAnadolu.aab` (Play Store, ayrıntılar `docs/PLAY_STORE.md`)

## Ana menü (lobi)
- **Yeni Oyun:** dünya adı, karakter adı, görünüm (erkek/kadın) ve geçmiş seçilir. Tek oyunculu başlar.
- **Oyuna Devam Et:** kayıtlı dünyalar (en yenisi üstte). *Oyna*, *Ağda Aç* (çok oyunculu başlat) ve *Sil* (onaylı).
- **Çok Oyunculu:** oda koduyla katıl, ağdaki oyunlar listesi (kendiliğinden aranır), IP ile bağlan, ya da *Oyunu Kur ve Kodu Al*.
- **Ayarlar:** *Genel* (dil Türkçe/English, grafik kalitesi), *Ses* (genel/müzik/efekt), *Kontroller* (fare hassasiyeti, Y ekseni ters, tuş atama), *Dokunmatik* (aç/kapa, hassasiyet, buton boyutu ve saydamlığı, sürükleyerek buton yerleşimi).

## Çok oyunculu (aynı ağ + kod)
- Oyunu kuran kişi bir **oda kodu** alır (ör. `K7M-4QXA`). Kod, host'un yerel IP adresini içerir. Oyun içinde Esc menüsünde ve sağ üstte de görünür. Tek oyunculu başlayan bir oyun Esc → *Çok oyunculuya aç* ile sonradan açılabilir.
- Diğer oyuncular *Çok Oyunculu* ekranında kodu yazar, ya da listede çıkan oyuna tıklar. Liste UDP **24566** yayınıyla bulunur; oyun bağlantısı UDP **24565** üzerinden yapılır. En fazla 4 oyuncu.
- Yalnızca aynı Wi-Fi / yerel ağda çalışır. Bazı ağlar (misafir Wi-Fi, "AP isolation") cihazların birbirini görmesini engeller; o durumda IP ile bağlanmak da çalışmaz.
- Kalıcı veriler (envanter, yapılar, ortak depo, kaynaklar, saat) host'ta durur ve `user://saves/<dünya>.json` dosyasına kaydedilir. Otomatik kayıt 5 dakikada bir; F5 ile veya menüden elle kayıt yapılabilir.

## Kontroller (PC, varsayılan — Ayarlar > Kontroller'den değiştirilebilir)
| Tuş | İşlev |
|---|---|
| WASD / oklar | Yürü |
| Shift | Koş (dayanıklılık harcar) |
| Space | Zıpla |
| C | Eğil (hayvanlar daha geç fark eder) |
| E | Etkileşim (topla, ye, iç, depo, yağma, yatak, avı kes, tarla, inşaat) |
| Sol tık / F | Saldır: bas = hafif (3 vuruşluk kombo), basılı tut = ağır darbe (gardı kırar). Kaynağa bakarken sol tık toplar |
| Sağ tık / X | Blok (basılı tut). Düşman vurmadan hemen önce basarsan **savuşturma**; ardından vuruşun **karşı darbe** olur |
| Q | Kaçın (yuvarlan; kısa süre dokunulmaz). Kırmızı "!" uyarılı darbeler bloklanmaz, kaçınılır |
| T / orta tık | Hedefe kilitlen |
| V | FPP ↔ TPP kamera |
| Tab / I | Envanter, üretim ve beceriler |
| B | İnşa menüsü (kamp ateşi, barınak, depo) |
| R / sol tık / sağ tık | İnşa: döndür / yerleştir / iptal |
| F5 | Hızlı kayıt |
| Esc | Menü (kayıt, oda kodu, ses/grafik, ana menü) |

| 1–6 | Hızlı çubuk: yiyeceği ye / suyu iç / aleti kuşan |

**Mobil:** sol yarıda kayan joystick (ileri sonuna kadar itince otomatik koşu, ayarlardan kapatılabilir), sağ yarıda sürükleyerek bakış; aynı anda birden çok parmak desteklenir. Butonlar: Saldır (bas / basılı tut), Blok, Kaçın, Kilitlen, Zıpla, Etkileşim, Koş, Eğil, Kamera, İnşa, Envanter, Menü; inşa modunda Koş ve Saldır yerine Döndür ve İptal çıkar. Hızlı çubuk yuvalarına ve ekrandaki etkileşim balonuna dokunulabilir. Pencere açıkken dokunmatik butonlar gizlenir. Android geri tuşu açık pencereyi kapatır, oyunda menüyü açar. Buton yerleri Ayarlar > Dokunmatik > Düzeni düzenle'den sürüklenerek değiştirilir.

## HUD ve hedefler
Sol üstte sağlık, açlık, susuzluk ve dayanıklılık (20'nin altında yanıp söner); altında **HEDEF** kartı. Üstte pusula (yerleşim işaretli), sağ üstte saat. Hedefler sırayla: odun, taş, balta, çekiç, kamp ateşi, oba, su tulumu, mızrak, avlan, et pişir, barınak, yay + ok, depo, kerpiç ev, odunluk, köylü davet et, köylüye iş ver, 20 gümüş kazan, kuyu, mutfak, 6 nüfus, tunç ocağı. İlerleme dünya başına `user://goals.cfg` dosyasında tutulur. Envanterdeki **Hedefler** sekmesinde tüm liste görünür.

## Köy yönetimi (v0.7)
- **İnşaat:** İnşa menüsünde ev ve iş yerleri "Temeli at" ile ücretsiz yerleştirilir. Temelin yanında **E** (çekiç, taş kazma ya da tunç kazma gerekir) her basışta bir aşama kurar; o aşamanın malzemesi çantandan, eksikse 30 m içindeki ortak depodan alınır.
- **İş yerleri:** odunluk (odun), taşçı ocağı (taş, bakır cevheri), toplayıcı kulübesi (meyve, lif, mantar), avcı kulübesi (et, post; depoda yay + ok varsa), keçi ağılı (süt, yün), ambar (tarlalar), atölye (kalas, halat, ok, su tulumu), mutfak (çorba, lapa, yufka, pişmiş et, peynir, bira), tabakhane (deri, kürk pelerin), tunç ocağı (tunç külçe), kuyu (su). Çalışma saatleri 07:00–19:00; depoda uygun alet varsa üretim %50 artar ve alet aşınır.
- **Köy penceresi:** Envanter › **Köy** sekmesi ya da bir iş yerine **E**. Köylü satırındaki düğme işi sırayla değiştirir. Üstte gün/mevsim, nüfus, ruh hali ve depodaki gümüş.
- **İhtiyaçlar:** 20:00'de köylüler ortak depodan yemek yer ve su içer (kuyu varsa su gerekmez). Açlık, tek tip yiyecek ve kalabalık ruh halini düşürür; kuyu, çeşitli yiyecek ve bira yükseltir. Ruh hali 25'in altında ya da açken çalışmazlar. Mevsim sonunda mutlu köylüler gümüş vergi öder.
- **Göçmenler:** boş yatak varsa sabah 09:00'da bazen bir göçmen gelir; konuşup köye davet edilir.
- **Pazar:** tüccar Kubaba'nın 8 m yakınında konuş: Sat 1 / Hepsini sat / Al 1 / Al 5. Ticaret becerisi fiyatları iyileştirir; tunç aletler ve deri zırh itibar ister.
- **Kış:** kar yağar. Yanan ateşin 7 m, tamamlanmış ev/mutfak/tunç ocağının 3 m yakınında, mağarada ya da çantada kürk pelerinle üşümezsin; yoksa sağlık ve dayanıklılık düşer. Köy her ev için gece 3 odun yakar.

## Bayılma
Sağlık sıfıra inince "BAYILDIN" ekranı çıkar, oyuncu doğma noktasında 60 sağlıkla uyanır; envanter kaybolmaz.

## Avlanma
Yaban koyunu, yaban domuzu, yaban sığırı ve yaban atı sürü hâlinde dolaşır. Yaklaşınca kaçarlar; yaban domuzu saldırır. Geceleri (20:30–05:30) **kurtlar** oyuncuya saldırır; eğilmek fark edilme mesafesini 18 m'den 8 m'ye indirir, yanan kamp ateşinin 7 m yakınına gelmezler. Gündüz insandan kaçarlar. **Yay** (3 odun, 5 lif, 1 post) ve **ok** (1 odun, 1 taş, 1 lif → 5 ok) ile uzaktan avlanılır: yay kuşanılıp Saldır'a basılır, nişangâhın gösterdiği yöne ok atılır. Öldürülen hayvan **E** ile kesilir (çiğ et, post, yün). Çiğ et yenebilir ama mideyi bozar; yanan bir kamp ateşinin başında **Pişmiş Et** üretilir. Yeni tarifler: Mızrak, Çakmaktaşı Bıçak.

## Grafik ayar profilleri
`mobile_low`, `mobile_med`, `mobile_high`, `pc_med`, `pc_high`, `pc_ultra`. Bunlar render ölçeği, MSAA, gölge, SSAO, SSR, glow, hacimsel sis, SDFGI, görüş mesafesi ve çimen yoğunluğunu ayarlar. Android `mobile_med`, PC `pc_high` ile başlar. Telefonda yalnızca mobil profiller listelenir; kayıtlı bir PC profili telefonda `mobile_med`'e döner. Ayar `user://settings.cfg` dosyasına kaydedilir.

## Otomatik testler
```
# Tek oyunculu duman testi (44 kontrol: dünya, toplama, üretim, yeme, inşa, avlanma/kesme/pişirme, depo,
# sürükle-bırak, ateşte pişirme, oba görevi, takas, kilitli/açık ev, tuzak, baskın, goblinler, mağara giriş/çıkış, üç boss ve hikâye sonu, kayıt/yükleme)
godot --headless --path . -- --smoke --no-hud

# 1 host + 3 istemci, headless (GODOT ve LOG_DIR ortam değişkenleri)
GODOT=/yol/godot LOG_DIR=/tmp/mp bash tools/test_multiplayer.sh

# Referans ekran görüntüleri (GPU ya da yazılımsal Vulkan gerekir)
godot --path . -- --shots /tmp/shots
# Ana menü sayfaları, Türkçe ve İngilizce
godot --path . -- --menu-shots /tmp/menu
```
Son durum (v0.7.0): duman testi 77/77 GEÇTİ (köy ekonomisi kontrolleri dahil: iş yeri inşası, köylü işi, kalas üretimi, akşam yemeği, mevsim vergisi, göçmen, alet aşınması, kış karı). Çok oyunculu test GEÇTİ: host 12/12, her istemci 9/9. İstemci testi ağ taramasıyla oyunu bulup **oda koduyla** katılıyor. Bütün süreçler aynı makinede koştu; ayrı cihazlarla gerçek Wi-Fi testi yapılmadı.
Windows .exe ve APK **gerçek cihazda test edilmedi**: yalnızca üretildiler ve APK imzası doğrulandı.

## Asset hattı
- `tools/blender/process_assets.py`: GLB'leri ölçekler, pivotu tabana alır, inceltir, dokuları sınırlar (bpy 4.x/5.x).
- `tools/blender/merge_animations.py`: aynı rig'e ait animasyon GLB'lerini tek dosyada birleştirir.
