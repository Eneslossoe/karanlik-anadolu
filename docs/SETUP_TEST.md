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

## Çok oyunculu
- Ana menüde **Dünya Kur / Devam Et (Host)** (host + 3 oyuncu, UDP port **24565**). Diğerleri host'un IP'sini girip **Katıl** der.
- Aynı yerel ağda çalışır. İnternet üzerinden oynamak için host'ta 24565/UDP port yönlendirmesi gerekir.
- Kalıcı veriler (envanter, yapılar, ortak depo, kaynaklar, saat) host'ta durur ve `user://saves/<dünya>.json` dosyasına kaydedilir. Otomatik kayıt 5 dakikada bir; F5 ile veya menüden elle kayıt yapılabilir.

## Kontroller (PC)
| Tuş | İşlev |
|---|---|
| WASD / oklar | Yürü |
| Shift | Koş (dayanıklılık harcar) |
| Space | Zıpla |
| E | Etkileşim (topla, ye, iç, depo, yağma, yatak) |
| V | FPP ↔ TPP kamera |
| Tab / I | Envanter, üretim ve beceriler |
| B | İnşa menüsü (kamp ateşi, barınak, depo) |
| R / sol tık / sağ tık | İnşa: döndür / yerleştir / iptal |
| F5 | Hızlı kayıt |
| Esc | Menü (kayıt, grafik ayarı, dokunmatik arayüz, ana menü) |

**Mobil:** sol yarıda kayan joystick, sağ yarıda sürükleyerek bakış. Butonlar: Zıpla, Etkileşim, Koş, Kamera, Döndür, Envanter, İnşa, Menü.
Android'de dokunmatik arayüz kendiliğinden açılır; PC'de menüden açılıp kapatılabilir.

## Grafik ayar profilleri
`mobile_low`, `mobile_med`, `pc_med`, `pc_high`, `pc_ultra`. Bunlar render ölçeği, MSAA, gölge, SSAO, SSR, glow, hacimsel sis, SDFGI, görüş mesafesi ve çimen yoğunluğunu ayarlar. Android `mobile_med`, PC `pc_high` ile başlar. Ayar `user://settings.cfg` dosyasına kaydedilir.

## Otomatik testler
```
# Tek oyunculu duman testi (20 kontrol: dünya, toplama, üretim, yeme, inşa, depo, kayıt/yükleme)
godot --headless --path . -- --smoke --no-hud

# 1 host + 3 istemci, headless (GODOT ve LOG_DIR ortam değişkenleri)
GODOT=/yol/godot LOG_DIR=/tmp/mp bash tools/test_multiplayer.sh

# Referans ekran görüntüleri (GPU ya da yazılımsal Vulkan gerekir)
godot --path . -- --shots /tmp/shots
```
Son durum: duman testi 20/20 GEÇTİ (editörde ve dışa aktarılmış Linux derlemesinde). Çok oyunculu test GEÇTİ: host 12/12, her istemci 7/7.
Windows .exe ve APK **gerçek cihazda test edilmedi**: yalnızca üretildiler ve APK imzası doğrulandı.

## Asset hattı
- `tools/blender/process_assets.py`: GLB'leri ölçekler, pivotu tabana alır, inceltir, dokuları sınırlar (bpy 4.x/5.x).
- `tools/blender/merge_animations.py`: aynı rig'e ait animasyon GLB'lerini tek dosyada birleştirir.
