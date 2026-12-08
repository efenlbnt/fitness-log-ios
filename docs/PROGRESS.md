# Fitness Log iOS — İlerleme

Durumlar: ⏳ Bekliyor · 🚧 Devam ediyor · ✅ Tamamlandı · ⏸️ Ertelendi

| # | Adım | Durum | Tarih | Not |
|---|---|---|---|---|
| 01 | Proje iskeleti ve CI | ✅ Tamamlandı | 2026-12-08 | Yerelde ve GitHub CI'da (`xcode-27`, 11 dk) lint/test/build yeşil |
| 02 | Domain modeli ve veritabanı | ✅ Tamamlandı | 2026-12-08 | Yerelde ve CI'da (9 dk 44 sn) lint + 47 test yeşil |
| 03 | Egzersiz kütüphanesi | ⏳ Bekliyor | | |
| 04 | Aktif antrenman kaydı akışı | ⏳ Bekliyor | | |
| 05 | Rutinler (antrenman şablonları) | ⏳ Bekliyor | | |
| 06 | Antrenman geçmişi ve detay | ⏳ Bekliyor | | |
| 07 | İlerleme grafikleri ve kişisel rekorlar | ⏳ Bekliyor | | |
| 08 | HealthKit entegrasyonu | ⏳ Bekliyor | | |
| 09 | Ayarlar, birimler ve hatırlatıcılar | ⏳ Bekliyor | | |
| 10 | Cila, testler, README ve sürüm | ⏳ Bekliyor | | |

## Açık kararlar
Yok (2026-12-06'da kullanıcı önerilen seçenekleri onayladı; aşağıda).

## Alınan kararlar
- 2026-12-05 — Android v1.0.0'ın yerel iOS karşılığı yazılacak: **SwiftUI**, ayrı repo (`../fitness-log-ios`); KMP seçilmedi (yayınlanmış Android reposuna dokunmamak için).
- 2026-12-05 — Ürün davranışının tek kaynağı `docs/PRODUCT-SPEC.md` (Android'deki tüm ürün kararları); Android teknolojisi/kararı ↔ iOS eşlemesi `docs/ANDROID-PARITY.md`; Android md dosyalarının değiştirilmemiş arşivi `docs/reference/android/` (commit `b0d81a0`). Seed verisi aynı (`docs/reference/android/exercises.json`, 64 egzersiz).
- 2026-12-05 — Android'de sonradan yapılan düzeltme/refactor'lar iOS'ta baştan uygulanır (transaction'lı çoklu yazma, ortak `UI/Components`, ayrı başlat/aktif antrenman VM'leri, `started_at` index'i, Geçmiş'te ikincil sıralama, tek "rutin olarak kaydet" diyaloğu, rutin aralıklarının domain'de coerce edilmesi, enjekte edilebilir sağlık istemcisi, mesajlara benzersiz id, 1RM grafiğinde gerçek zaman ekseni).
- 2026-12-06 — Kurulum kararları (kullanıcı onayı, şef önerileri): veritabanı **GRDB**; minimum **iOS 26**; proje **XcodeGen** (`project.yml`, `.xcodeproj` gitignore'da); uygulama dili **iOS'un uygulama başına dil ayarı** (uygulama içinden Ayarlar'a bağlantı, uygulama içi seçici yok); dağıtım **ücretsiz GitHub Release** (simülatör derlemesi + README GIF; TestFlight yok); repo **`efenlbnt/fitness-log-ios`, public**.
- 2026-12-06 — Adlandırma (Adım 01): veri modülü `Data` değil **`DataLayer`** (Foundation `Data` tipiyle çakışma); saat soyutlaması `Clock` değil **`AppClock`** (stdlib `Clock` protokolünü gölgelememek için); paket UI test hedefi `UIModuleTests` (Xcode `FitnessLogUITests` ile karışmasın). GRDB 7.12.1 `exact`; `swift-tools-version: 6.4`, platformlar iOS 26 + macOS 26 (macOS yalnızca `swift test` için). `FitnessLog` şeması paket testlerini de koşar.
- 2026-12-06 — CI: `runs-on: xcode-27` (GitHub'ın macOS 27 arm64 imajı; `macos-26` imajında yalnızca Xcode 26.x var — runner-images README'sinden doğrulandı), `/Applications/Xcode_27.2.app` seçilir, iPhone 17 / iOS 27.2, simülatör testleri sıralı (`-parallel-testing-enabled NO`; yük altında paralel klonlar çöküyordu). XcodeGen 2.49.0 ve SwiftLint 0.65.1 CI'da GitHub release binary'leriyle **sabit** (`.swiftlint.yml` > `swiftlint_version` yerelde de aynı sürümü şart koşar); swift-format Xcode ile gelir. Paket testleri iki kez koşar (macOS'ta `swift test` + simülatörde şema) — bilerek: iki platformu doğrular.
- 2026-12-06 — Tema (Adım 01): Android `Color.kt`'den accent `#A04100` / `#FFB594` (Primary light/dark) ve zemin `#FBF8F6` / `#141312`; Material rolleri taşınmadı, iOS semantik renkleri. Renkler kodda (`UI/Theme/Palette.swift`, paket preview'ları ve macOS `swift test` için) + uygulamanın `AccentColor` asset'i (aynı değer, iki yerde — bilerek). Antrenman sekmesi ikonu `figure.strengthtraining.traditional` (spec'teki `play.fill` örneği yerine).
- 2026-12-08 — Yedekleme (Adım 02, kullanıcı kararı): veritabanı (`Application Support/fitness-log.sqlite`) iCloud/bilgisayar yedeğine **dahil**; `isExcludedFromBackup` yok.
- 2026-12-08 — Veri katmanı (Adım 02, şef kararları): Android'deki `Routine.note` / `routine.note` alınmadı (spec'te ve UI'da yok); `WorkoutExercise`'ta `workoutId` yok (Android gibi). Bulunamayan id: güncelle/sil/bitir/çıkar sessiz no-op, ekleme metotları (olmayan ebeveyn/egzersiz) hata fırlatır ve hiçbir şey yazmaz. Zamanlar ms'ye **yuvarlanır** (Android kırpar; `floor` tam ms değerlerde kayan nokta hatasıyla 1 ms geri kayabildiği için). Gözlemler değişmeyen değeri tekrar yaymaz (`removeDuplicates`; aksi halde her set yazımı tüm geçmişi yeniden yayıyordu). Kolon NOCASE yalnızca `exercise.name` ve `routine.name`'de. Sonraki adımların repository metotları (`deleteOrArchive`, tarih aralıklı geçmiş, önceki setler, düzenle/geri yükle) kendi adımlarında eklenir.
- 2026-12-08 — Fake'ler planlanan `Tests/Fakes` yerine kütüphane hedefi **`Sources/TestSupport`**'ta (SPM'de test hedefleri birbirini import edemez; `UIModuleTests` vb. sonraki adımlarda kullanacak). Aynı 25 sözleşme testi fake ve GRDB'ye karşı parametreli koşar. UI testleri `-uiTesting` argümanıyla bellek içi veritabanında çalışır.
- 2026-12-05 — Bundle id `com.efenlbnt.fitnesslog` (Android paket adıyla aynı).
- 2026-12-06 — Ortam: Xcode 27.2 (27B52), Swift 6.4.2, iOS 27.2 simülatör runtime'ı kuruldu ve `xcode-select` ile etkin; simülatörler: iPhone 17, iPhone 18 Pro/Pro Max, iPhone Air, iPhone 17e, iPad Pro/Air. Araçlar: XcodeGen 2.49.0, SwiftLint 0.65.1 (Homebrew), swift-format 6.4.4 (Xcode ile).

## Son oturum
2026-12-05 — iOS yol haritası çıkarıldı: CLAUDE.md, 6 ajan, 10 adım planı, PRODUCT-SPEC, ANDROID-PARITY, BACKLOG ve Android md arşivi. Kod yok, commit yok.
2026-12-06 — Adım 01 yerelde tamamlandı: XcodeGen projesi + `FitnessLogKit` (Domain / DataLayer / UI, GRDB 7.12.1), `AppClock`, turuncu/kömür tema, 5 sekmeli iskelet (tr + en), light/dark preview'lar, SwiftLint + swift-format, `xcode-27` runner'lı CI, README taslağı + MIT LICENSE, `01-skeleton-*` ekran görüntüleri. Temiz build ile 6 paket testi (macOS + simülatör) ve 2 XCUITest (5 sekme geçişi) yeşil. Code review: kritik yok; CI kararının PROGRESS'e yazılması ve CI araç sürümlerinin sabitlenmesi (önemli) + ölü imza ayarı, önbellek anahtarı, gereksiz `build` (küçük) düzeltildi. Açık küçükler: `AppContainer` henüz kullanılmıyor (Adım 02'de `Environment` ile bağlanacak), kullanılmayan `app.name` anahtarı.
2026-12-08 — Commit `166d820`, public repo `efenlbnt/fitness-log-ios` açıldı; ilk CI koşusu yeşil (11 dk 25 sn). Uyarı: `actions/checkout@v4` ve `actions/cache@v4` Node 20 hedefliyor (runner Node 24'e zorluyor, şimdilik zararsız) — ileride v5'e yükseltilecek.
2026-12-08 — Adım 02 yerelde tamamlandı: domain modelleri (`Exercise`, `Workout`, `WorkoutExercise`, `WorkoutSet`, `Routine`, `RoutineExercise`, enum'lar, `ExerciseRemoval`, görünen ad kuralı), 3 repository protokolü, GRDB `v1` migration'ı (6 tablo, CASCADE/RESTRICT, FK index'leri), GRDB repository'leri + `AppContainer` bağlantısı, `TestSupport` fake'leri, fake + GRDB ortak sözleşme testleri ve şema testleri. Temiz build: lint 0 ihlal, 45 paket testi (macOS, 2 kez) + simülatörde 47 test yeşil. Code review: kritik yok; önemli 2 (gözlemlerde tekrar yayın → `removeDuplicates`, UI testleri `-uiTesting` geçmiyordu) ve küçük 6 (fake sıralama eşitliği, fake ms yuvarlama, gereksiz NOCASE, ölü `TestSupport.swift`, gereksiz id ataması, kullanılmayan `arguments` parametresi) düzeltildi.
2026-12-08 — Commit `06abed7` push edildi; CI yeşil (9 dk 44 sn).
Sıradaki: Adım 03 — Egzersiz kütüphanesi (`docs/plan/03-egzersiz-kutuphanesi.md`).
