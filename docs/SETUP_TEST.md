# Kurulum, kontroller ve test

## Gereksinimler
- Godot **4.4.1** (standart sürüm, .NET gerekmez). Projeyi `project.godot` ile açın; ilk açılışta içe aktarma birkaç dakika sürer.
- Fizik motoru: Jolt (Godot 4.4'te dahili).

## Hazır derlemeler (`build/`, git'e eklenmez)
- `build/windows/KaranlikAnadolu.exe`: Windows x86_64, PCK gömülü, tek dosya.
- `build/android/KaranlikAnadolu.apk`: arm64-v8a, minSdk 21, **test anahtarıyla imzalı** (Android debug sertifikası). Mağaza için kendi anahtarınızla yeniden dışa aktarın.

## Kendiniz derlemek için
1. Godot'da Editor → Manage Export Templates → 4.4.1 şablonlarını indirin.
2. Android için Editor Settings → Export → Android: SDK yolu (platform-tools, build-tools 34, platforms;android-34) ve JDK 17+ yolu.
3. Release anahtarı ortam değişkenleriyle verilebilir:
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `GODOT_ANDROID_KEYSTORE_RELEASE_USER`, `GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD`.
4. Komut satırından:
   `godot --headless --path . --export-release "Windows Desktop" build/windows/KaranlikAnadolu.exe`
   `godot --headless --path . --export-release "Android" build/android/KaranlikAnadolu.apk`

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
| E / sol tık | Etkileşim (topla, ye, iç, depo, yağma, yatak, avı kes) |
| F | Saldır (elde silah ya da alet varsa onunla) |
| V | FPP ↔ TPP kamera |
| Tab / I | Envanter, üretim ve beceriler |
| B | İnşa menüsü (kamp ateşi, barınak, depo) |
| R / sol tık / sağ tık | İnşa: döndür / yerleştir / iptal |
| F5 | Hızlı kayıt |
| Esc | Menü (kayıt, oda kodu, ses/grafik, ana menü) |

**Mobil:** sol yarıda kayan joystick, sağ yarıda sürükleyerek bakış. Butonlar: Zıpla, Etkileşim, Saldır, Koş, Eğil, Kamera, Döndür, Envanter, İnşa, Menü. Yerleri Ayarlar > Dokunmatik'ten sürüklenerek değiştirilebilir.

## Avlanma
Yaban koyunu, yaban domuzu, yaban sığırı ve yaban atı sürü hâlinde dolaşır. Yaklaşınca kaçarlar; yaban domuzu saldırır. Öldürülen hayvan **E** ile kesilir (çiğ et, post, yün). Çiğ et yenebilir ama mideyi bozar; yanan bir kamp ateşinin başında **Pişmiş Et** üretilir. Yeni tarifler: Mızrak, Çakmaktaşı Bıçak.

## Grafik ayar profilleri
`mobile_low`, `mobile_med`, `pc_med`, `pc_high`, `pc_ultra`. Bunlar render ölçeği, MSAA, gölge, SSAO, SSR, glow, hacimsel sis, SDFGI, görüş mesafesi ve çimen yoğunluğunu ayarlar. Android `mobile_med`, PC `pc_high` ile başlar. Ayar `user://settings.cfg` dosyasına kaydedilir.

## Otomatik testler
```
# Tek oyunculu duman testi (24 kontrol: dünya, toplama, üretim, yeme, inşa, avlanma/kesme/pişirme, depo, kayıt/yükleme)
godot --headless --path . -- --smoke --no-hud

# 1 host + 3 istemci, headless (GODOT ve LOG_DIR ortam değişkenleri)
GODOT=/yol/godot LOG_DIR=/tmp/mp bash tools/test_multiplayer.sh

# Referans ekran görüntüleri (GPU ya da yazılımsal Vulkan gerekir)
godot --path . -- --shots /tmp/shots
# Ana menü sayfaları, Türkçe ve İngilizce
godot --path . -- --menu-shots /tmp/menu
```
Son durum (v0.2.0): duman testi 24/24 GEÇTİ. Çok oyunculu test GEÇTİ: host 12/12, her istemci 9/9. İstemci testi ağ taramasıyla oyunu bulup **oda koduyla** katılıyor. Bütün süreçler aynı makinede koştu; ayrı cihazlarla gerçek Wi-Fi testi yapılmadı.
Windows .exe ve APK **gerçek cihazda test edilmedi**: yalnızca üretildiler ve APK imzası doğrulandı.

## Asset hattı
- `tools/blender/process_assets.py`: GLB'leri ölçekler, pivotu tabana alır, inceltir, dokuları sınırlar (bpy 4.x/5.x).
- `tools/blender/merge_animations.py`: aynı rig'e ait animasyon GLB'lerini tek dosyada birleştirir.
