# Adım 01 — Proje iskeleti ve CI

**Proje:** Fitness Log iOS · **Bağımlılık:** Yok · **Tahmini süre:** 0.5–1 gün
**Android karşılığı:** `docs/reference/android/plan/01-proje-iskeleti-ve-ci.md` · **Spec:** §1

## Hedef
Derlenen, boş ama mimarisi kurulmuş bir SwiftUI uygulaması ve her push'ta çalışan CI.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [ ] **T1** · `ios-architect` — XcodeGen `project.yml` (bundle id: `com.efenlbnt.fitnesslog`, minimum iOS: Açık kararlar'daki değer, iPhone + iPad), uygulama hedefi `FitnessLog`, UI test hedefi `FitnessLogUITests`. Yerel paket `FitnessLogKit` (`Domain`, `DataLayer`, `UI` hedefleri + test hedefleri), GRDB bağımlılığı (sürüm sabit). `AppContainer` iskeleti, Swift 6 strict concurrency açık. `.xcodeproj` gitignore'da (her zaman `xcodegen generate` ile üretilir).

### Grup B (paralel çalışabilir)
- [ ] **T2** · `ios-architect` — SwiftLint (`.swiftlint.yml`) + swift-format (`.swift-format`) kurulumu; `.github/workflows/ios.yml` (macOS runner, Xcode sürümü sabit: xcodegen → lint → `swift test` → simülatörde build + test). Simülatör adı/OS'u değişken olarak.
- [ ] **T3** · `swiftui-ui` — Tema (turuncu/kömür palet, açık/koyu, accent color, tipografi), String Catalog (tr + en) ve `TabView` iskeleti: Antrenman · Egzersizler · Geçmiş · İlerleme · Ayarlar (boş ekranlar, her biri kendi `NavigationStack`'iyle). Not: Android'de Egzersizler sekmesi Adım 03'te eklenmişti; iOS'ta 5 sekme baştan.

### Grup C (tek görev)
- [ ] **T4** · `docs-writer` — İlk README taslağı (İngilizce, Android sürümüne bağlantı), MIT LICENSE, `.gitignore` (Xcode, DerivedData, `.xcodeproj`, `*.p12`, `*.mobileprovision`, `.env`, `.claude/settings.local.json`), `.env.example` (gerekirse).

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] Uygulama simülatörde açılıyor, 5 sekme arasında geçiş yapılabiliyor (light + dark)
- [ ] Domain hedefi yalnızca Foundation'a bağlı; `swift test --package-path FitnessLogKit` çalışıyor
- [ ] GitHub Actions iş akışındaki komutlar yerelde de aynen çalışıyor
- [ ] `git init` yapıldı (repo mevcut), ilk commit atıldı, GitHub'da `fitness-log-ios` reposu oluşturuldu (kullanıcı onayıyla)
- [ ] Lint, test ve build yeşil (yerelde ve CI'da)
- [ ] `docs/PROGRESS.md` güncellendi

## Kullanıcıdan beklenen
- **Xcode'u App Store'dan kur** (şu an Mac'te yalnızca Command Line Tools var; `xcodebuild` ve `simctl` yok), bir kez açıp lisansı kabul et ve iOS simülatör runtime'ını indir. Ardından şu komutu sen çalıştır (şifre ister):
  `sudo xcode-select -s /Applications/Xcode.app/Contents/Developer`
- `brew install xcodegen swiftlint` (şef komutları verir; swift-format Xcode araç zinciriyle gelir)
- Açık kararlar'ın (PROGRESS.md) yanıtları

## Şefe notlar
- Kurulu Xcode/Swift/iOS SDK sürümüne göre minimum iOS ve CI'daki `macos-*` runner + Xcode sürümünü belirle; kararı PROGRESS'e yaz.
- Public repoda macOS runner dakikaları ücretsiz; private olursa 10× sayılır — repo public açılmalı (Android reposu da public).
