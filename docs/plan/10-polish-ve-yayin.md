# Adım 10 — Cila, testler, README ve sürüm

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 09 · **Tahmini süre:** 1–2 gün
**Android karşılığı:** `docs/reference/android/plan/10-polish-ve-yayin.md` · **Spec:** §11

## Hedef
Portfolyoya hazır: tutarlı UI, yeşil CI, güçlü README, `v1.0.0` sürümü.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `swiftui-ui` — UI turu: boş/yükleme durumları, geçiş animasyonları, iPad/yatay düzen (içerik ≤ 720 pt ortalı), Dynamic Type ve VoiceOver turu, uygulama ikonu (açık/koyu/tinted) ve açılış ekranı, yazma hatası mesajları.
- [x] **T2** · `ios-test` — Eksik testleri tamamla; kritik akış için uçtan uca XCUITest (antrenman başlat → set kaydet → bitir → geçmişte gör → ilerlemede rekor).

### Grup B (paralel çalışabilir)
- [x] **T3** · `ios-architect` — Release yapılandırması: sürüm 1.0.0 (build 1), `PrivacyInfo.xcprivacy`, `v*` tag push'unda iş akışı (lint + test + release build → GitHub Release; notlar CHANGELOG'dan; tag/sürüm kontrolü). Dağıtım: GitHub Release'e simülatör derlemesi (`.app` zip) eklenir; TestFlight yok (karar 2026-12-06).
- [x] **T4** · `docs-writer` — Final README (İngilizce): ekran görüntüleri/GIF, özellikler, mimari Mermaid diyagramı, teknoloji gerekçeleri, Android sürümüne bağlantı, kurulum. CHANGELOG `v1.0.0`. CSV için Excel notu.

### Kapanış
- [x] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] `v1.0.0` tag'i ile GitHub Release oluştu (ve seçilen dağıtım çalışıyor)
- [x] README'de en az 4 ekran görüntüsü ve 1 GIF
- [x] SwiftLint/swift-format uyarısı yok
- [ ] Lint, test ve build yeşil (yerelde ve CI'da)
- [x] `docs/PROGRESS.md` güncellendi

## Kullanıcıdan beklenen
- TestFlight seçilirse: Apple Developer Program üyeliği (yıllık 99 $), App Store Connect'te uygulama kaydı ve imzalama için gerekli secret'lar — şef adımları anlatır.
- Ekran kaydı/GIF'i şef simülatörden alır (`xcrun simctl io booted recordVideo` + ffmpeg).

## Şefe notlar
- Android'deki Adım 10 büyük refactor'larının (VM bölünmesi, ortak bileşenler, TextField geçişi) iOS'ta gerekmemesi için Adım 04'ten itibaren bu yapı baştan kuruluyor; burada yalnızca kontrol et.
