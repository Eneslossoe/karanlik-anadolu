# Asset kaynakları ve lisanslar

| Klasör | Kaynak | Lisans | Oyunda kullanım |
|---|---|---|---|
| `assets/models/quaternius/nature/` | Quaternius – Stylized Nature MegaKit (ücretsiz Standard sürüm, 68/116 model), quaternius.com / quaternius.itch.io | CC0 1.0 (`LICENSE.txt`) | Ağaçlar (Common, Pine, Twisted, Dead), kayalar, çakıl, çalılar, çimen/çiçek/eğrelti dekoru, arka plan kayalıkları |
| `assets/models/quaternius/village/` | Quaternius – Medieval Village MegaKit (Standard, glTF) | CC0 1.0 | Yerleşim evleri, duvarlar, köşeler, zemin, kemer, sur ve kuleler |
| `assets/models/quaternius/props/` | Quaternius – Fantasy Props MegaKit (Standard, glTF) | CC0 1.0 | Sandık, varil, kasa, vazo/çömlek (ganimet), kazan, tezgâh, örs, araba, yatak, çit, tuğla molozu, barınak (Stall_Empty) |
| `assets/models/meshy/` | Kullanıcının Meshy hesabındaki modeller (preview) | Kullanıcıya ait | Kuyu (`well.glb`). Diğerleri projede duruyor ama artık dünyada kullanılmıyor |
| `assets/models/user/` | Kullanıcının yüklediği Tripo modelleri (golembig, mantar, tekgoz) | Kullanıcıya ait | Ogre ve tepegöz (`ogre.glb`, `cyclops.glb`) kayalık bölgede sabit nirengi noktası. `mushroom.glb` modeli tanımlı ama mantar kaynağı Quaternius modelini kullanıyor |
| `assets/models/characters/mannequin.glb` | Kullanıcının yüklediği Mannequin rig'i + 10 animasyon GLB'si, `tools/blender/merge_animations.py` ile tek dosyada birleştirildi | Kullanıcıya ait | Tüm oyuncu karakterleri (köken rengine göre boyanıyor) |

## Değiştirilen dosyalar
- `nature/Leaves_TwistedTree_Olive.png`: Quaternius'un kırmızı `Leaves_TwistedTree_C` dokusunun zeytin yeşiline boyanmış hâli. `TwistedTree_*.gltf` ve `Bush_Common.gltf` bu dokuyu kullanacak şekilde düzenlendi (CC0 olduğu için serbest).
- Kullanıcı modelleri: Tripo GLB'leri meshopt'tan çözüldü (gltf-transform), Blender ile ölçeklendi, pivotları ayarlandı ve inceltildi (ogre 1,45M → 18k üçgen). Ayrıntılar `asset_report.json` dosyalarında.

## Yer tutucular (geçici, prosedürel)
- **Kamp ateşi:** kütükler ve alev partikülleri kodla üretiliyor (`AssetLibrary._ph_campfire`); taş halkası Quaternius çakıllarından.
- `AssetLibrary._ph_bush` ve `scripts/player/player_visual.gd`: yalnızca model yüklenemezse devreye giren yedekler.
- Arazi ve su: shader ile üretilen yüzeyler, model değil (`assets/shaders/`).

## Alınamayanlar
- Quaternius **Ancient Ruins** ve **Survival** paketleri: yalnızca Google Drive'da bulunuyor, indirme kotası doldu (0/55 dosya). Daha sonra yeniden denenebilir.
- **Kenney.nl:** sunucu otomatik indirmeyi reddetti (403), atlandı.
