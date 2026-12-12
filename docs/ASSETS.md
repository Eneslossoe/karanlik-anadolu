# Asset kaynakları ve lisanslar

| Klasör | Kaynak | Lisans | Oyunda kullanım |
|---|---|---|---|
| `assets/models/quaternius/nature/` | Quaternius – Stylized Nature MegaKit (ücretsiz Standard sürüm, 68/116 model), quaternius.com / quaternius.itch.io | CC0 1.0 (`LICENSE.txt`) | Ağaçlar (Common, Pine, Twisted, Dead), kayalar, çakıl, çalılar, çimen/çiçek/eğrelti dekoru, arka plan kayalıkları |
| `assets/models/quaternius/village/` | Quaternius – Medieval Village MegaKit (Standard, glTF) | CC0 1.0 | Yerleşim evleri, duvarlar, köşeler, zemin, kemer, sur ve kuleler |
| `assets/models/quaternius/props/` | Quaternius – Fantasy Props MegaKit (Standard, glTF) | CC0 1.0 | Sandık, varil, kasa, vazo/çömlek (ganimet), kazan, tezgâh, örs, araba, yatak, çit, tuğla molozu, barınak (Stall_Empty) |
| `assets/models/meshy/` | Kullanıcının Meshy hesabındaki modeller (preview) | Kullanıcıya ait | Kuyu (`well.glb`). Diğerleri projede duruyor ama artık dünyada kullanılmıyor |
| `assets/models/user/` | Kullanıcının yüklediği Tripo modelleri (golembig, mantar, tekgoz) | Kullanıcıya ait | Kaynak modeller. Oyunda bunların rig'li hâlleri (`assets/models/monsters/`) kullanılıyor. `mushroom.glb` tanımlı ama mantar kaynağı Quaternius modelini kullanıyor |
| `assets/models/characters/quaternius/` | Quaternius – Universal Base Characters, Modular Character Outfits – Fantasy, Universal Animation Library (ücretsiz Standard sürümler, quaternius.itch.io). `tools/blender/build_characters.py` ile birleştirildi | CC0 1.0 (`LICENSE_*.txt`) | 4 oyuncu karakteri: erkek/kadın × köylü/korucu kıyafeti, 23 animasyon (yürü, koş, zıpla, eğil, yüz, saldır, topla, vb.) |
| `assets/models/characters/quaternius/` (v0.6 klipleri) | Quaternius – Universal Animation Library 2 (Standard, quaternius.itch.io) | CC0 1.0 | Kılıç kombo (A/B/C), ağır darbe, blok, gard, gard kırılması, geri savrulma, atılma, tarım (ekme, sulama, hasat), odun kesme, yeme. Karakterlerde artık 39 klip var |
| `assets/models/kenney/crops/` | Kenney – Nature Kit 2.1 (opengameart.org "nature-kit") | CC0 1.0 (`LICENSE_KenneyNatureKit.txt`) | Tarla toprağı ve buğday büyüme evreleri (renkleri kodda boyanıyor) |
| `assets/models/characters/mannequin.glb` | Kullanıcının yüklediği Mannequin rig'i + animasyonları | Kullanıcıya ait | Yalnızca `get_up` ve `block` animasyonlarının kaynağı (aynı iskelet) |
| `assets/models/quaternius/animals/` | Quaternius – LowPoly Animated Animals (FBX → GLB, `tools/blender/convert_quaternius_fbx.py`) | CC0 1.0 | Yaban koyunu (Sheep), yaban domuzu (Pig), yaban sığırı (Cow), yaban atı (Horse) |
| `assets/models/quaternius/weapons/` | Quaternius – LowPoly Medieval Weapons (FBX → GLB) | CC0 1.0 | Elde tutulan aletler: balta, kazma (çekiç), mızrak, bıçak, yay |
| `assets/audio/` | opengameart.org, ayrıntılı liste `assets/audio/CREDITS.md` (Kenney, qubodup, RandomMind, Thimras …) | CC0 1.0 | Arayüz, adım, toplama, dövüş sesleri; ateş/nehir/kuş/rüzgâr ortam sesleri; 5 müzik |
| `assets/ui/menu_bg.jpg` | Oyunun kendi ekran görüntüsü | Proje | Ana menü ve yükleme ekranı arka planı |
| `assets/ui/icons/` | Kenney – Mobile Controls ve Game Icons (opengameart.org kopyaları) | CC0 1.0 (`LICENSE_Kenney*.txt`) | Dokunmatik butonlar, menü ve HUD ikonları |
| `assets/ui/items/` | Oyunun kendi modellerinden `--icons` moduyla render edildi (`scripts/ui/icon_renderer.gd`) | Proje (kaynak modeller CC0 / kullanıcıya ait) | Envanter, hızlı çubuk, üretim ve bildirim ikonları |
| `icon.png`, `assets/ui/icon_*.png`, `assets/ui/splash.png` | Eşya ikonları ve menü arka planından birleştirildi | Proje | Uygulama ikonu (Android adaptif ikon dahil) ve açılış ekranı |
| `assets/ui/rpg/` | Kenney – UI Pack RPG Expansion (opengameart.org "ui-pack-rpg-extension", 2× büyütüldü) ve Kenney – Fantasy UI Borders ile üretilen çerçeveler (`window`, `card`, `slot`, `slot_hl`, `hud`). `bar_fill.png`: sarı çubuğun gri tonlu hâli (renk kodda veriliyor) | CC0 1.0 (`LICENSE_Kenney*.txt`) | Pencereler, kartlar, butonlar, sekmeler, eşya yuvaları, durum çubukları |
| `assets/ui/fonts/` | Cinzel (Natanael Gama), Alegreya Sans (Huerta Tipográfica), Google Fonts | SIL OFL 1.1 (`OFL_*.txt`) | Başlıklar (Cinzel), metin (Alegreya Sans) |
| `assets/models/monsters/` (`cyclops.glb`, `ogre.glb`) | Kullanıcının Tripo modelleri, kullanıcının Tripo Studio hesabında rig'lendi ve hazır hareketlere (idle, walk, run, slash, hit, fall, roar) uyarlandı. gltf-transform ile meshopt çözüldü, klipler yeniden adlandırıldı, kalça X/Z kayması kilitlendi (`fix.mjs`) | Kullanıcıya ait | Tekgöz ve Tepegöz (cyclops), Dev (ogre). Tepegöz aynı modelin büyütülüp boyanmış hâli |
| Mağaralar (`scripts/world/caves.gd`) | Meshy kaya/dağ modelleri (koyulaştırılarak) + Quaternius Props (meşale, sandık, altın, kazan, sancak) + Stylized Nature kayaları | Kullanıcıya ait / CC0 | Mağara ağızları ve boss salonları. Goblinler oyuncu karakter modelinin yeşile boyanmış, küçültülmüş hâli |
| `assets/models/quaternius/animals/Wolf.glb` | Quaternius – Animal Pack Vol.2 (opengameart.org, FBX → GLB) | CC0 1.0 | Kurt (idle, walking) |

Oyuncu yapıları (kerpiç ev, çit, taş duvar, kafes tuzak) ve göçer obası (tezgâhlar, arabalar, sancaklar, kazan, çömlekler) Quaternius Village/Props kitlerinin parçalarından kodla birleştiriliyor (`scripts/world/buildings.gd`, `World._build_nomad_camp`). Tunç aletler, Medieval Weapons modellerinin metal kısımları tunç rengine boyanarak çiziliyor. Haydutlar ve oba halkı oyuncu karakter modelleriyle yapılıyor.

## Değiştirilen dosyalar
- `nature/Leaves_TwistedTree_Olive.png`: Quaternius'un kırmızı `Leaves_TwistedTree_C` dokusunun zeytin yeşiline boyanmış hâli. `TwistedTree_*.gltf` ve `Bush_Common.gltf` bu dokuyu kullanacak şekilde düzenlendi (CC0 olduğu için serbest).
- Kullanıcı modelleri: Tripo GLB'leri meshopt'tan çözüldü (gltf-transform), Blender ile ölçeklendi, pivotları ayarlandı ve inceltildi (ogre 1,45M → 18k üçgen). Ayrıntılar `asset_report.json` dosyalarında.

## Yer tutucular (geçici, prosedürel)
- **Kamp ateşi:** kütükler ve alev partikülleri kodla üretiliyor (`AssetLibrary._ph_campfire`); taş halkası Quaternius çakıllarından.
- `AssetLibrary._ph_bush` ve `scripts/player/player_visual.gd`: yalnızca model yüklenemezse devreye giren yedekler.
- Arazi ve su: shader ile üretilen yüzeyler, model değil (`assets/shaders/`).

## Alınamayanlar
- Quaternius **Ancient Ruins** ve **Survival** paketleri: yalnızca Google Drive'da bulunuyor, indirme kotası doldu (0/55 dosya). Daha sonra yeniden denenebilir.
- **Kenney.nl:** sunucu otomatik indirmeyi reddetti (403). Kenney'nin ses paketleri bunun yerine opengameart.org'daki CC0 kopyalarından alındı.
- Kurt modelinde koşu animasyonu yok; koşarken yürüme klibi 2 kat hızla oynatılıyor.
- Koyun ve domuz modellerinde yalnızca `idle` ve `jump` animasyonu var. Yürürken/kaçarken kayarak hareket ediyorlar.
