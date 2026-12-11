# Google Play'e yükleme rehberi

Proje Play Store'un 2026 koşullarına göre ayarlandı: **Gradle derlemesi, hedef SDK 35, AAB paketi, arm64-v8a**. Aşağıdaki adımların bir kısmını yalnızca hesap sahibi yapabilir (geliştirici hesabı, imza anahtarı, mağaza formları).

## 1. Hazır olanlar
| Konu | Durum |
|---|---|
| Paket adı | `com.karanlikanadolu.game`. **Play'e ilk yüklemeden sonra değiştirilemez**; istiyorsanız şimdi değiştirin (`export_presets.cfg`, iki Android ön ayarı) |
| Sürüm | `version/code=5`, `version/name=0.5.0`. Her yüklemede `version/code` bir artırılmalı |
| Hedef / en düşük SDK | 35 / 24 |
| Paket türü | "Android Play Store" ön ayarı → `.aab`; "Android" ön ayarı → test için `.apk` |
| Mimari | Yalnızca arm64-v8a (Play 64-bit şartı karşılanıyor) |
| İzinler | Yalnızca `INTERNET` ve `ACCESS_NETWORK_STATE` (yerel ağ çok oyunculu) |
| Gizlilik politikası | `docs/privacy-policy.md` (TR/EN). Herkese açık bir adreste yayınlanmalı (aşağıya bakın) |
| Mağaza görselleri | `store/icon_512.png` (512×512), `store/feature_graphic_1024x500.png`, `store/screenshots/` (1280×720, en az 2 gerekli) |

## 2. Yükleme anahtarı (upload key): sizde kalmalı
Anahtar **asla** bu depoya eklenmemeli (depo herkese açık; `.gitignore` `*.keystore` dosyalarını zaten dışarıda bırakıyor).
```
keytool -genkeypair -v -keystore karanlik-upload.keystore -alias upload \
  -keyalg RSA -keysize 2048 -validity 10000
```
Dosyayı ve şifreyi güvenli bir yerde yedekleyin. Play Console'da **Play App Signing** açık kalsın: Google asıl imza anahtarını kendisi saklar, siz yalnızca bu yükleme anahtarıyla imzalarsınız. Anahtar kaybolursa Play Console'dan sıfırlama istenebilir.

## 3. AAB üretmek
Godot 4.5.1 + export şablonları, Android SDK (platforms;android-35, build-tools 35.0.0), JDK 17 gerekir (Gradle derlemesi başka sürümü kabul etmez). Godot 4.5 ile gelen Android kütüphaneleri 16 KB bellek sayfası şartını karşılar (4.4.1 karşılamıyordu). Derleme şablonu bir kez kurulmalı: Project → Install Android Build Template (`android/build/` git'e eklenmez).
```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=/yol/karanlik-upload.keystore
export GODOT_ANDROID_KEYSTORE_RELEASE_USER=upload
export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD='şifreniz'
godot --headless --path . --export-release "Android Play Store" build/android/KaranlikAnadolu.aab
```
İlk Gradle derlemesi bağımlılıkları indirdiği için birkaç dakika sürer.

## 4. Play Console adımları
1. Geliştirici hesabı (tek seferlik ücret). Yeni **kişisel** hesaplarda üretime çıkmadan önce **en az 12 test kullanıcısıyla 14 gün kapalı test** zorunlu.
2. Uygulama oluştur → ad "Karanlık Anadolu", tür Oyun, Ücretsiz.
3. **Kapalı test** kanalına `.aab` yükleyin, test kullanıcılarını e-posta listesiyle ekleyin.
4. **Uygulama içeriği** formları:
   - *Gizlilik politikası URL'si*: `docs/privacy-policy.md` dosyasını herkese açık bir adrese koyun (ör. GitHub Pages ya da depo bağlantısı).
   - *Veri güvenliği*: "Veri toplanmıyor, paylaşılmıyor". Hesap yok, reklam yok, analitik yok.
   - *Reklamlar*: Hayır.
   - *İçerik derecelendirmesi* (IARC anketi): fantastik şiddet (canavarlar, hayvan avı, kan yok), kullanıcılar arası etkileşim yalnızca yerel ağda, sohbet yok. Beklenen sonuç PEGI 7–12 civarı.
   - *Hedef kitle*: 13+ önerilir (çocuklara yönelik değil seçeneği, Aileler politikası yükümlülüklerini önler).
   - *Haber uygulaması / COVID / devlet*: Hayır.
5. **Mağaza girişi** (metinler aşağıda), görseller `store/` klasöründen.
6. Kapalı test süresi dolunca **Üretim** için erişim başvurusu → inceleme (genelde birkaç gün).

## 5. Mağaza metinleri

**Kısa açıklama (TR, ≤80):** MÖ 1200 Anadolu'sunda hayatta kal, köyünü kur, Tepegöz'ü yen.

**Short description (EN, ≤80):** Survive Bronze Age Anatolia, build a village and slay the cyclops Tepegöz.

**Tam açıklama (TR):**
> MÖ 1200. Hatti'nin büyük başkenti yandı, kervan yolları kesildi. Eski masallardaki tek gözlü dev Tepegöz, Kara Mağara'da uyandı.
>
> • Açık dünyada odun, taş ve lif topla; balta, mızrak, yay ve tunç silahlar üret.
> • Açlık, susuzluk ve dayanıklılığını yönet; nehirde yüz, avlan, eti ateşte pişir.
> • Göçer obasına yardım et, görevleri tamamla, kerpiç evlerle kendi köyünü kur. Geceleri haydut baskınlarına karşı çit ve duvar ör.
> • Ormanlardaki goblinler, kayalıklardaki tekgözler ve geceleri avlanan kurtlarla savaş.
> • Üç boss mağarası: Goblin Reisi, Dev ve son olarak Tepegöz. İki mührü topla, Kara Mağara'yı aç, hikâyeyi bitir.
> • Aynı Wi-Fi'da 4 kişiye kadar co-op (oda kodu ile).
> • Kolay / Normal / Zor seçenekleri, Türkçe ve İngilizce dil, dokunmatik buton düzenini ayarlama.
>
> Reklam yok, uygulama içi satın alma yok, veri toplanmaz.

**Full description (EN):**
> 1200 BC. The great capital of Hatti has burned and the caravan roads are cut. Tepegöz, the one-eyed giant of the old tales, has woken in the Black Cave.
>
> • Gather wood, stone and fibre in an open world; craft axes, spears, bows and bronze weapons.
> • Manage hunger, thirst and stamina; swim the river, hunt, and cook meat over the fire.
> • Help the nomad camp, complete quests and build your own village of mud-brick houses. Raise fences and walls against bandit raids at night.
> • Fight goblins in the forests, cyclopes on the rocky ridges and wolves that hunt at night.
> • Three boss caves: the Goblin King, the Ogre and finally Tepegöz. Take both seals, open the Black Cave and end the story.
> • Co-op for up to 4 players on the same Wi-Fi (room code).
> • Easy / Normal / Hard, Turkish and English, adjustable touch controls.
>
> No ads, no in-app purchases, no data collection.

**Kategori:** Oyun → Macera (ya da Rol Yapma). **Etiketler:** hayatta kalma, açık dünya, co-op.

## 6. Yayından önce kontrol listesi
- [ ] Gerçek bir Android cihazda oynandı (performans, dokunmatik, durum çubuğunun gizlenmesi, kayıt/yükleme).
- [ ] `.aab` kendi yükleme anahtarınızla imzalandı; test (debug) anahtarıyla imzalı dosya Play'e yüklenmez.
- [ ] Paket adı son hâlinde.
- [ ] Gizlilik politikası herkese açık bir URL'de.
- [ ] Ekran görüntüleri güncel (cihazdan alınanlar daha iyi sonuç verir).
- [ ] `docs/ASSETS.md`'deki tüm lisanslar ticari kullanıma uygun: Quaternius/Kenney/OpenGameArt CC0, yazı tipleri OFL. Meshy ve Tripo modelleri kullanıcının kendi hesabından; ücretsiz planlarda üretilen modellerin ticari kullanım koşullarını kendi hesabınızın planına göre kontrol edin.
