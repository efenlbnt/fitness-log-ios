# Adım 10 — Cila, testler, README ve sürüm

**Proje:** Fitness Log · **Bağımlılık:** Adım 09 · **Tahmini süre:** 1–2 gün

## Hedef
Portfolyoya hazır: tutarlı UI, yeşil CI, güçlü README, indirilebilir APK.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `compose-ui` — UI turu: boş durumlar, yükleme durumları, geçiş animasyonları, tablet/yatay düzen kontrolü, uygulama ikonu (adaptive) ve splash.
- [x] **T2** · `android-test` — Eksik testleri tamamla; kritik akış için uçtan uca Compose testi (antrenman başlat → set kaydet → bitir → geçmişte gör).

### Grup B (paralel çalışabilir)
- [x] **T3** · `android-architect` — Release build: R8/minify, imzalama için `keystore.properties` (gitignore'da), GitHub Actions'ta tag push'unda imzalı APK'yı GitHub Release'e yükleyen iş akışı.
- [x] **T4** · `docs-writer` — Final README: ekran görüntüleri/GIF, özellikler, mimari Mermaid diyagramı, teknoloji gerekçeleri, APK indirme linki. CHANGELOG `v1.0.0`.

### Kapanış
- [x] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] `v1.0.0` tag'i ile GitHub Release'te APK var
- [ ] README'de en az 4 ekran görüntüsü ve 1 GIF
- [ ] detekt/ktlint uyarısı yok
- [ ] Lint, test ve build yeşil
- [ ] `docs/PROGRESS.md` güncellendi

## Kullanıcıdan beklenen
- İmzalama anahtarı (keystore) oluşturmak ve GitHub Secrets'a eklemek senin işin — şef adımları anlatır
- Ekran kaydı/GIF için emülatörden kayıt al

## Kararlar (2026-12-05)
- İmzalama: gerçek keystore. Kullanıcı keystore'u oluşturup GitHub Secrets'a ekler; `keystore.properties` gitignore'da. CI, `v*` tag push'unda imzalı APK'yı GitHub Release'e yükler.
- GIF: şef, emulator-5556'da `adb screenrecord` + ffmpeg ile çeker.
- README İngilizce kalır.
- Kapsam genişletildi; backlog'daki "Adım 10 adayı" maddeleri de bu adımda:
  - Küçük: adaptive launcher ikonu + hatırlatıcı bildirim ikonu, README'de Excel/CSV notu, minify için AboutLibraries keep kuralı, egzersiz kütüphanesi snackbar tekrar hatası, ViewModel yazma hatalarında genel hata mesajı, egzersiz editör sheet'i için Compose testi.
  - Büyük: `WorkoutViewModel`'i başlat ekranı ve aktif antrenman olarak ikiye bölme; `ui/history`'nin `ui/workout`/`ui/routines`'ten kullandığı ortak parçaları `ui/components`'e taşıma; text field'ların `TextFieldState`'e geçişi.

## Uygulama sırası (güncel)
- **Grup A (paralel):**
  - A1 `compose-ui`: ortak parçaları taşıma + `WorkoutViewModel` bölme (ui/workout, ui/history, ui/routines, ui/components)
  - A2 `compose-ui`: ikonlar, splash, navigasyon geçişleri, egzersiz/ilerleme/ayarlar ekranlarında boş/yükleme durumları, snackbar düzeltmesi
  - A3 `android-architect`: release (R8, imzalama, release iş akışı, sürüm 1.0.0)
  - A4 `android-test`: uçtan uca akış testi + editör sheet testi
- **Grup B (paralel):**
  - B1/B2 `compose-ui`: `TextFieldState` geçişi + yazma hatası mesajları + kalan ekranlarda boş/yükleme/yatay düzen; özelliklere göre bölünür
  - B3 `docs-writer`: README + CHANGELOG
- **Kapanış:** şef ekran görüntülerini + GIF'i alır, ardından `code-reviewer` incelemesi ve düzeltmeler; kullanıcı keystore/secrets'ı ekler, onayla commit + `v1.0.0` tag'i.
