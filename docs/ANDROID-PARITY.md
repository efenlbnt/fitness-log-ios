# Android → iOS eşleme

Android v1.0.0'daki her teknoloji, karar ve backlog maddesinin iOS'taki karşılığı. Amaç: **hiçbir kararın kaybolmaması**. Ürün davranışı `PRODUCT-SPEC.md`'de; burada *nasıl* karşılandığı ve neden uygulanmadığı yazılıdır. Kaynakların değiştirilmemiş hali: `docs/reference/android/`.

Durum: **=** aynı · **→** iOS karşılığıyla · **✕** iOS'ta geçersiz (neden yazılı) · **B** iOS BACKLOG'unda · **?** Açık karar (PROGRESS)

## 1. Teknoloji yığını
| Android | iOS | Durum |
|---|---|---|
| Kotlin 2.4, AGP 9.5, Gradle 9.9, version catalog | Swift 6, Xcode (sürüm Adım 01'de), XcodeGen `project.yml`, SPM `Package.swift` (sürümler sabit) | → |
| Jetpack Compose, Material 3 | SwiftUI, Apple HIG | → |
| Navigation Compose (type-safe routes) | `NavigationStack` + `Hashable` rota enum'ları, `TabView` | → |
| Clean Architecture + MVVM, `StateFlow<UiState>` + UiEvent | Aynı katmanlar; `@MainActor @Observable` VM, tek `UiState`, `onEvent` | → |
| Hilt (DI) | Elle kompozisyon kökü `AppContainer` + `Environment` | → |
| Coroutines + Flow | async/await + `AsyncSequence` | → |
| Room (+ exportSchema, AutoMigration, MigrationTestHelper) | GRDB `DatabaseMigrator` (isimli migration'lar) + migration testleri | → |
| DataStore (ayarlar, tek örnek) | `UserDefaults` (tek sarmalayıcı) | → |
| Vico 3.4 | Swift Charts | → |
| WorkManager (hatırlatıcı) | `UserNotifications`: önümüzdeki 14 gün için tekil `UNTimeIntervalNotificationTrigger` bildirimleri; açılış / ayar / aktif antrenman / saat dilimi ve saat değişiminde yeniden kurulur; `BGAppRefreshTask` yok (karar Adım 09: uygulama 2 haftadan uzun açılmazsa durur; uygulama açılmadan saat dilimi değişirse bir sonraki açılışa kadar eski mutlak anda çalar) | → |
| AlarmManager (dinlenme bildirimi; exact/inexact) | `UNTimeIntervalNotificationTrigger` | → (exact izni ✕) |
| Health Connect (`connect-client` 1.1.0, `WRITE_EXERCISE`) | HealthKit (`HKWorkout` paylaşım izni; `HKWorkoutBuilder`, sync id + version ile upsert — Adım 08'de simülatörde doğrulandı; izin reddinde anahtar açık kalıp kart gösterilir) | → |
| AppCompat per-app locales, `locales_config.xml` | iOS uygulama başına dil ayarı + `Localizable.xcstrings` (karar 12-06) | → |
| `strings.xml` (tr + en) | String Catalog (tr + en) | → |
| Dynamic color (Android 12+) | Karşılığı yok; özel palet + accent color | ✕ |
| Adaptive ikon, core-splashscreen | App Icon (açık/koyu/tinted; Android ikonundan uyarlandı), Launch Screen (tema zemin rengi; Adım 10) | → |
| AboutLibraries (lisanslar) | Uygulama içi lisans ekranı, elle tutulan liste (yalnız GRDB, MIT; karar Adım 09) | → |
| `sh.calvin.reorderable` (sürükle-bırak) | SwiftUI `onMove` / `draggable` + erişilebilirlik eylemleri | → |
| SAF `CreateDocument` (CSV) | `fileExporter` / `ShareLink` | → |
| R8 + resource shrink, imzalı APK, keystore + 4 secret | Release build; `v*` tag → `release.yml` (tag/sürüm kontrolü, tam CI, notlar CHANGELOG'dan) → GitHub Release'te ad-hoc imzalı simülatör derlemesi (secret yok) + README'de GIF (karar 12-06; TestFlight yok; Adım 10) | → |
| JUnit 4, Turbine, Robolectric, Compose UI test, MockK (kullanılmadı) | Swift Testing, `AsyncSequence` test yardımcıları, in-memory GRDB, XCUITest; mock kütüphanesi yok (fake'ler) | → |
| ktlint 1.8 + detekt 1.23.8 | swift-format + SwiftLint | → |
| GitHub Actions (ubuntu, JDK 21, SDK 37.1) | GitHub Actions (`xcode-27` runner, Xcode 27.2, XcodeGen/SwiftLint sabit sürüm) | → |
| minSdk 26, targetSdk 37 | minimum iOS 26 (karar 12-06) | → |
| Paket `com.efenlbnt.fitnesslog` | Bundle id `com.efenlbnt.fitnesslog` | = |
| `INTERNET` izni yok | Ağ çağrısı yok, Privacy Manifest, "Data Not Collected" | → |

## 2. Alınan kararlar (Android PROGRESS > Alınan kararlar, sırayla)
| Tarih | Android kararı (özet) | iOS | Durum |
|---|---|---|---|
| 12-03 | Paket adı, minSdk 26, JVM 17 | Bundle id aynı; min iOS 26 | = / → |
| 12-03 | AGP/Kotlin/Gradle sürümleri | Xcode/Swift sürümleri Adım 01'de | → |
| 12-03 | SDK 37, Kotlin 2.4'te kalma (Hilt) | Hilt yok, kısıt yok | ✕ |
| 12-03 | JUnit 4, espresso sürümü | Swift Testing + XCTest | ✕ |
| 12-03 | ktlint/detekt yapılandırması, CI JDK | SwiftLint/swift-format, macOS CI | → |
| 12-03 | Tema: turuncu/kömür + dynamic color, sekme ikonları | Palet = ; dynamic color ✕; SF Symbols | Spec §1, §10 |
| 12-03 | Domain modeli kararları (ad/nameTr, tipler, set alanları, arşivleme, rutin alanları) | Aynen | = Spec §2 |
| 12-03 | Veri: ID, zaman, enum, CASCADE/RESTRICT, `position`, max+1, NOCASE, `finishedAt = null` | Aynen | = Spec §3 |
| 12-03 | DAO testleri Robolectric ile JVM'de; CI JDK 21 | `swift test` ile simülatörsüz | → |
| 12-03/04 | detekt `TooManyFunctions` 15 → 20 | SwiftLint eşikleri Adım 01'de; büyüyen tipler için aynı yaklaşım (tek tek susturma değil, eşik) | → |
| 12-03 | 5. sekme Egzersizler; düzenleme/silme yalnız özel; `ExerciseRemoval` | Aynen; 5 sekme baştan | = Spec §1, §4 |
| 12-03 | Seed 64 egzersiz, oluşturmada tek transaction | Aynen (aynı JSON) | = Spec §4 |
| 12-03 | Kütüphane kuralları (görünen ad, Collator, Türkçe I duyarsız arama, tek filtre, ad doğrulama) | Aynen | = Spec §4 |
| 12-03 / 12-05 | TextField deseni: VM'de senkron state; `TextFieldState` köprüsü | Kural = (senkron, geri beslenmez); köprü kodu ✕ (SwiftUI `Binding` doğrudan senkron) | Spec §11 |
| 12-03 | Gradle daemon JVM 21, foojay | Geçersiz | ✕ |
| 12-03 | Ekran görüntüleri İngilizce, `NN-*.png`, 1200 px | Aynen | = Spec §11 |
| 12-03 | Antrenman akışı (tek aktif, ipucu, alan bazında doldurma, bitirme kuralları, aynı egzersiz 2×) | Aynen | = Spec §5 |
| 12-03 | Use case listesi, `Clock` DI | Aynen | = Spec §5 |
| 12-03 | Girdi kuralları, her değişiklik DB'ye | Aynen | = Spec §5 |
| 12-03 | Dinlenme sayacı (90 sn, ±15, atla, bellek içi, banner, titreşim) | Aynen; bitiş `Date`'i | = Spec §5 |
| 12-03 | Arka plan bildirimi: AlarmManager exact/inexact, POST_NOTIFICATIONS ilk başlatmada, DataStore tek örnek | Yerel bildirim; izin ilk başlatmada; exact ✕ | → Spec §5 |
| 12-03 | Seçici sonucu `savedStateHandle` ile | Closure/`Binding` ile | → |
| 12-03 | Robolectric + Hilt UI akış testleri, cihaz duman testi | XCUITest (`-uiTesting` in-memory DB) + ViewModel testleri | → |
| 12-03 | Paralel ajanlar Gradle önbelleğini bozuyor → hedefli test | Ayrı `-derivedDataPath` + hedefli test | → CLAUDE.md |
| 12-04 | Rutin kararları (kartlar, editör rotası, sürükle-bırak + TalkBack, aralıklar, ad, geri onayı) | Aynen; VoiceOver | = Spec §6 |
| 12-04 | Şema v2 (AutoMigration), rutinden kopyalama, şema JSON'ları debug asset | Migration = ; şema JSON'u ✕ (GRDB migration testi şema dosyası gerektirmez) | Spec §3, §6 |
| 12-04 | İpucu kuralı + `targetReps`, dinlenme `restSec ?: 90` | Aynen | = Spec §5 |
| 12-04 | Rutin olarak kaydet, NOT_FOUND, rutin yoksa no-op | Aynen | = Spec §5, §6 |
| 12-04 | Sil → geri al (ON_STOP'ta kalıcı), detay silmez | Aynen; `onDisappear`/scenePhase | = Spec §7 |
| 12-04 | Geçmişte düzenleme kapsamı ve kaydetme kuralları | Aynen | = Spec §7 |
| 12-04 | Hacim kuralı, özel takvim, `WeekFields`, yarı açık ay, `runWrite` | Aynen | = Spec §7 |
| 12-04 | İlerleme: haftalık seri, rekorlar, epsilon, yalnız 1RM'de kutlama, konfeti | Aynen | = Spec §8 |
| 12-04 | Vico index ekseni, 12 hafta, 1RM aralıkları, bellekte hesap, `Formatting.kt` | Aynen; zaman ekseni gerçek tarih (Android backlog'u) | = Spec §8 |
| 12-04 | Debug örnek veri (src/debug + src/release), CI release + detekt kapsamı | `#if DEBUG`; CI release derlemesi | → Spec §8 |
| 12-04 | Paralel ajanlar scratchpad'de ayrı dizin | Aynen | = CLAUDE.md |
| 12-05 | HC: tümünü gönder, yansıma, kalıcı kuyruk, varsayılan kapalı, yalnız yazma | Aynen | = Spec §9 |
| 12-05 | HC eşleme (ExerciseSessionRecord, clientRecordId/Version, zone, +1 sn) | `HKWorkout` + SyncIdentifier/SyncVersion | → Spec §9 |
| 12-05 | Kuyruk (outbox) kuralları | Aynen | = Spec §9 |
| 12-05 | Tetik kuralları, hatalar loglanır | Aynen; `os.Logger` | = Spec §9 |
| 12-05 | Ayarlar listesi bileşenleri; HC NOT_SUPPORTED/NOT_INSTALLED; ON_RESUME; rationale activity | Gizli = ; NOT_INSTALLED ✕ (Sağlık sistemde); scenePhase; Info.plist metni | → Spec §9 |
| 12-05 | Test emülatörü Pixel_6_API_34, `adb pm revoke` | iOS simülatörü + Sağlık uygulaması; izin sıfırlama `xcrun simctl privacy` | → |
| 12-05 | CSV standardı, hatırlatıcı o gün atlanır, AboutLibraries, seri hedefi + uygulama içi dil | Aynen; lisans: elle tutulan liste (Adım 09); dil: iOS uygulama başına dil ayarı | Spec §10 |
| 12-05 | Varsayılanlar (kg, tema, dinlenme seçenekleri, 18:00, bugün, 0 antrenman CSV) | Aynen (dinamik renk ✕) | = Spec §10 |
| 12-05 | Ayar modeli (coerce, dil platformda, HC anahtarı ayrı) | Aynen | = Spec §10 |
| 12-05 | Birim: tam katsayı, `LocalWeightUnit`, kaymasız giriş | Aynen; `Environment` değeri | = Spec §10 |
| 12-05 | Locale: tek reaktif kaynak, 6 VM combine | ✕ reaktif kaynak gerekmiyor: dil değişince iOS uygulamayı yeniden başlatır; metin/sıralama/tarih `Locale.current` / `\.locale`'den | → Spec §10 |
| 12-05 | Tema: ayarlar okunmadan çizim yok, `UiModeManager`, `configChanges` | Kural = ; mekanizma ✕ (`preferredColorScheme`) | Spec §10 |
| 12-05 | Hatırlatıcı: WorkManager, `nextReminderAt`, KEEP/REPLACE, saat dilimi receiver, kanal, izin | Saf hesap = (`ReminderSchedule`, DST testli); 14 günlük tekil bildirim planlama; `NSSystemTimeZoneDidChange` + `significantTimeChange`; ayrı kategori; izin reddinde kapalı kalır + Ayarlar eylemli mesaj (Android gibi); ön planda hatırlatıcı gösterilir, yalnız dinlenme bildirimi bastırılır | → Spec §10 |
| 12-05 | `@ApplicationScope` CoroutineScope, `localeFilters`, AboutLibraries ağ | Uygulama ömürlü `Task`'lar `AppContainer`'da; diğerleri ✕ | → |
| 12-05 | CSV ayrıntıları (enjeksiyon, `Locale.ROOT`, sıra, görünen ad, IO'da yazma) | Aynen | = Spec §10 |
| 12-05 | Adım 10: gerçek keystore, GIF, README İngilizce, backlog maddeleri adıma alındı | Dağıtım: GitHub Release + simülatör derlemesi; GIF simctl ile; README İngilizce = | Plan 10 |
| 12-05 | Release: R8, proguard boş, release.yml, splash tutma kaldırıldı | Release iş akışı → ; R8/proguard ✕ | Plan 10 |
| 12-05 | UI yapısı: VM bölünmesi, `ui/components`, 720dp, geniş önizleme, `runWrite` | Baştan bu yapı; 720 pt | = Spec §11 |
| — | `local.properties`, JAVA_HOME (JBR) | Geçersiz; yerine Xcode kurulumu + `xcode-select` (Adım 01) | ✕ |

## 3. Plan dosyalarındaki notlar
| Android | iOS |
|---|---|
| 01: Android Studio + emülatör, wizard, Gradle wrapper | 01: Xcode kurulumu + simülatör, XcodeGen (wizard yok) |
| 04: "A grubu bitmeden B'yi başlatma" | 04'te aynen |
| 07: debug "örnek veri üret" önerisi | 07'de T5 olarak görev |
| 08: emülatörde Health Connect (Android 14+) | 08: simülatörde Sağlık uygulaması |
| 10: keystore ve GitHub Secrets kullanıcıda; GIF emülatörden | 10: TestFlight seçilirse hesap/secret kullanıcıda; GIF simülatörden |

## 4. Android BACKLOG maddeleri
| Android maddesi | iOS |
|---|---|
| Wear OS eşlik uygulaması | B (Apple Watch) |
| Bulut yedekleme | B (iCloud/CloudKit) |
| Plaka hesaplayıcı | B |
| Süperset ve drop set | B |
| Sekmeler için özel vector ikonlar | ✕ (SF Symbols) |
| Yedekleme kuralları kararı | Adım 02'de sorulacak (iOS yedeğe dahil etme) |
| detekt 2.x, Compose detekt kuralları | ✕ |
| CI hata raporlarını artifact olarak yükleme | B (`xcresult` artifact) |
| Hilt / Kotlin 2.5 | ✕ |
| Robolectric jar cache | ✕ (SPM/DerivedData cache → Adım 01 CI'da) |
| `(parent_id, position)` unique index | B |
| Room 3 geçişi | ✕ |
| RESISTANCE_BAND ekipmanlı hazır egzersizler | B |
| Süre girişi dk/sn ayrı alanlar | B |
| Tamamlanmış seti olan egzersizi çıkarırken onay | B |
| Cihaz testi için HiltTestRunner + in-memory DB | → Adım 04: XCUITest baştan in-memory DB ile |
| Antrenman çoklu yazımlarını transaction'lı repository metotlarına taşıma | → Baştan (Spec §3: çoklu yazma tek transaction) |
| Eski "Dinlenme bitti" bildirimini kaldırma; exact alarm izni | Kaldırma → Adım 04 T5 (baştan); exact ✕ |
| Rutin egzersizi için hedef süre | B |
| Rutin editöründe süreç ölümünde koruma (`SavedStateHandle`) | B (state restoration) |
| Rutin aralıklarını domain'e taşıma, kaydette coerce | → Adım 05 T3 (baştan) |
| `RoutineIcons.kt` vektörleri | ✕ (SF Symbols) |
| `workout.started_at` index'i | → Adım 06 T2 (baştan) |
| Geçmişte egzersiz ekleme, tarih/saat değiştirme | B |
| BODYWEIGHT/DURATION rekorları ve grafiği | B |
| 1RM grafiğinde gerçek zaman ekseni + animasyon | → Adım 07 T2 (zaman ekseni baştan); animasyon B |
| İlerleme özetinin gece yarısı/hafta dönümünde yenilenmesi | B |
| HC: ön plana dönünce senkron tetiği | B (HealthKit için) |
| HC: availability testi | → Adım 08 T4 (gateway uygunluk dalları fake ile) |
| HC: "verileri yönet" bağlantısı | B (Sağlık uygulamasını açma) |
| HC: segmentler, kalori/hacim kayıtları | B |
| Antrenmanın yapıldığı zone'u saklama | B |
| AboutLibraries ağdan bağımsız | → Adım 09: elle tutulan liste, ağsız |
| Bildirim izni kaldırılınca Ayarlar'da uyarı | B |
| `observeFinished*` ikincil sıralama | → Baştan (Spec §7) |
| CSV'de gece yarısını geçen antrenman bitiş tarihi | B |
| Hatırlatıcının gerçek WorkManager testi | ✕ (iOS'ta karşılığı: planlayıcı fake + `nextReminderAt` testleri) |
| Auto Backup'a ayarların dahil edilmesi | Adım 02 yedekleme kararıyla birlikte |
| Aynı hata mesajı art arda gösterilmiyor | → Baştan (Spec §4: mesajlara benzersiz id) |
| Tablette NavigationRail, detayda alt bar gizleme | B (iPad'de `sidebarAdaptable` TabView) |
| Egzersiz seçici yatay telefonda dar | → Adım 10 T1 yatay düzen turunda kontrol |
| `SaveAsRoutineDialog` tek bileşen | → Baştan (Spec §6) |
| Yazma hatasında iyimser set durumunun geri döndürülmesi | B |
| `PlaceholderContent` kaydırılabilir | ✕ (`ContentUnavailableView`) |
| CI'a `actionlint` | B |
| Testlerde `ExperimentalCoroutinesApi` uyarıları | ✕ |
| HC istemcisinin enjekte edilebilir olması | → Baştan (Spec: platform servisleri protokol arkasında) |
| Üçüncü taraf Action'ları SHA ile sabitleme | B |
| Release: tag main'de mi, `--clobber`, build numarası artış kontrolü | B |
| MockK kullanılmıyor | ✕ (iOS'ta mock kütüphanesi eklenmiyor) |
