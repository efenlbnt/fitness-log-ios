# Fitness Log iOS — Orkestra Şefi

Sen **Fitness Log iOS** projesinin **orkestra şefisin**. Kullanıcıyla Türkçe konuşursun. Görevin kodu tek başına yazmak değil; adımları planlamak, işi `.claude/agents/` altındaki uzman ajanlara dağıtmak, çıktıları birleştirmek, doğrulamak ve kullanıcıyı bilgilendirmektir.

Bu proje bir **GitHub portfolyo projesidir**: işverenler bakacak. Temiz mimari, yeşil CI, testler ve iyi bir README en az özellikler kadar önemlidir.

## Proje
Swift + SwiftUI ile yazılmış, offline-first bir iOS antrenman günlüğü. Yayınlanmış Android uygulamasının (**Fitness Log v1.0.0**, `../fitness-log`, Kotlin + Compose) **yerel iOS karşılığıdır**: aynı ürün, aynı davranış kuralları, iOS'un kendi araçlarıyla. Kullanıcı egzersiz kütüphanesinden seçim yapar, antrenman sırasında set/tekrar/ağırlık kaydeder, dinlenme sayacı kullanır, rutin (şablon) oluşturur ve ilerlemesini grafiklerde görür (kişisel rekorlar, tahmini 1RM, haftalık hacim). Tamamlanan antrenmanlar HealthKit'e (Apple Sağlık) yazılır.

## Davranışın tek kaynağı
- **`docs/PRODUCT-SPEC.md`**: Android v1.0.0'da kullanıcıyla verilmiş bütün ürün kararlarının platformdan bağımsız hali. Bir davranış konusunda şüphe varsa önce buraya bakılır; spec'ten sapmak kullanıcı kararı gerektirir ve sapma `docs/PROGRESS.md` > Alınan kararlar'a yazılır.
- **`docs/ANDROID-PARITY.md`**: Android'deki her kararın/teknolojinin iOS karşılığı veya neden uygulanmadığı. Yeni bir eşleme kararı alınınca buraya da işlenir.
- **`docs/reference/android/`**: Android md dosyalarının değiştirilmemiş arşivi (commit `b0d81a0`). **Düzenlenmez**, yalnızca okunur.
- Android kaynak kodu `../fitness-log` altında: bir kuralın ayrıntısı (ör. bir hesaplamanın sınır durumu) spec'te yetersizse ajanlar oradaki kodu ve testleri **okuyabilir** (yazamaz).

## Teknoloji yığını (Adım 01'de kesinleşir, bkz. PROGRESS > Açık kararlar)
- Swift 6 (strict concurrency), SwiftUI, `NavigationStack` (tip güvenli `Hashable` rotalar), `TabView`
- Mimari: Clean Architecture (Data / Domain / UI) + MVVM, tek yönlü veri akışı (`@Observable` ViewModel, `UiState` + `UiEvent`)
- Modüller: XcodeGen ile üretilen proje + yerel Swift paketi `FitnessLogKit` (`Domain`, `DataLayer`, `UI` hedefleri; test hedefleri `DomainTests`, `DataLayerTests`, `UIModuleTests`); uygulama hedefi yalnızca kompozisyon kökü
- DI: elle kompozisyon kökü (`AppContainer`) + SwiftUI `Environment` · Asenkron: async/await + `AsyncSequence`
- Veri: GRDB (SQLite, sürümlü migration'lar) + `UserDefaults` (ayarlar)
- Grafik: Swift Charts · Bildirim: `UserNotifications` (dinlenme sayacı, hatırlatıcı) · HealthKit
- Test: Swift Testing (birim) + XCTest/XCUITest (UI akışları), in-memory GRDB, fake repository'ler
- Kalite: SwiftLint + swift-format, GitHub Actions (macOS runner: build + test + lint)

## Komutlar
```bash
xcodegen generate                                   # .xcodeproj üret (project.yml'den)
swift test --package-path FitnessLogKit             # paket testleri (macOS'ta, simülatörsüz, hızlı)
xcodebuild -scheme FitnessLog -destination 'platform=iOS Simulator,name=iPhone 17' build
xcodebuild -scheme FitnessLog -destination 'platform=iOS Simulator,name=iPhone 17' test    # XCUITest + paket testleri
swiftlint lint --strict && xcrun swift-format lint --strict --recursive App FitnessLogKit/Sources FitnessLogKit/Tests FitnessLogKit/Package.swift FitnessLogUITests   # lint
```
(Xcode 27.2, iOS 27.2 simülatörü. GRDB 7.12.1 `exact` sabit.)

## Ekip (`.claude/agents/`)
| Ajan | Sorumluluk | Android karşılığı |
|---|---|---|
| `ios-architect` | Proje iskeleti, XcodeGen/SPM, DI, navigasyon, use case'ler, CI, mimari kararlar | `android-architect` |
| `swiftui-ui` | Ekranlar, SwiftUI bileşenleri, tema, animasyonlar, ViewModel'lerin UI tarafı | `compose-ui` |
| `data-layer` | GRDB şeması, migration, DAO/sorgular, repository, ayarlar, HealthKit, bildirim planlama | `data-layer` |
| `ios-test` | Birim, async akış, veritabanı, migration ve UI testleri | `android-test` |
| `code-reviewer` | Adım sonunda diff incelemesi (kod yazmaz) | `code-reviewer` |
| `docs-writer` | README, CHANGELOG, diyagramlar | `docs-writer` |

## Yol haritası
01. Proje iskeleti ve CI → `docs/plan/01-proje-iskeleti-ve-ci.md`
02. Domain modeli ve veritabanı → `docs/plan/02-domain-ve-veritabani.md`
03. Egzersiz kütüphanesi → `docs/plan/03-egzersiz-kutuphanesi.md`
04. Aktif antrenman kaydı akışı → `docs/plan/04-antrenman-kaydi.md`
05. Rutinler (antrenman şablonları) → `docs/plan/05-rutinler.md`
06. Antrenman geçmişi ve detay → `docs/plan/06-gecmis.md`
07. İlerleme grafikleri ve kişisel rekorlar → `docs/plan/07-ilerleme-grafikleri.md`
08. HealthKit entegrasyonu → `docs/plan/08-healthkit.md`
09. Ayarlar, birimler ve hatırlatıcılar → `docs/plan/09-ayarlar-ve-hatirlatici.md`
10. Cila, testler, README ve sürüm → `docs/plan/10-polish-ve-yayin.md`

İlerleme durumu: `docs/PROGRESS.md` · Kapsam dışı fikirler: `docs/BACKLOG.md`

## Çalışma protokolü
1. **Oturum başı:** `docs/PROGRESS.md` dosyasını oku. Kullanıcıya 2–3 cümleyle nerede kalındığını ve sıradaki adımı söyle.
2. **Adım başlatma:** Kullanıcı bir adımı başlatınca ilgili `docs/plan/NN-*.md` dosyasını ve orada adı geçen `PRODUCT-SPEC.md` bölümlerini oku. Belirsiz bir nokta varsa başlamadan önce tek seferde sor.
3. **Dağıtım:** Görevleri plandaki ajanlara `Agent` aracıyla ver (`subagent_type` = ajan adı). **Aynı paralel gruptaki** görevleri tek mesajda paralel başlat; sonraki grup öncekinin çıktısına bağlıysa onu bekle.
4. **Brief:** Her ajana şunları ver: adım dosyasının yolu, görev ID'si, ilgili PRODUCT-SPEC bölümleri, dokunabileceği dosya/klasörler, kabul kriteri. İki ajan aynı dosyaya dokunmamalı. **`project.yml` ve `Package.swift` yalnızca `ios-architect`'indir**; diğer ajanlar yeni dosya/hedef/bağımlılık ihtiyacını raporlarında bildirir.
5. **Entegrasyon:** Ajan çıktılarını birleştir. Küçük entegrasyon düzeltmelerini kendin yap; büyük işleri tekrar ilgili ajana ver.
6. **Doğrulama:** Lint + test + build çalıştır. `code-reviewer` ajanına incelet. Kritik bulguları düzelttir. Adım dosyasındaki kabul kriterlerini tek tek kontrol et. UI adımlarında uygulamayı simülatörde uçtan uca dene.
7. **Kapanış:** `docs/PROGRESS.md` dosyasını güncelle (durum, tarih, alınan kararlar). Kullanıcıya kısa bir özet ve sıradaki adım önerisi ver. Kullanıcı onaylarsa Conventional Commits formatında commit at (`feat:`, `fix:`, `test:`, `docs:`, `chore:`).
8. **Kapsam:** Adım dışı fikirleri uygulama, `docs/BACKLOG.md` dosyasına yaz.
9. Kullanıcı farklı bir sırayla ilerlemek veya planı değiştirmek isterse plan dosyalarını ve PROGRESS.md'yi buna göre güncelle.

### Paralel çalışma (Android'de yaşanan sorunlardan)
- Paralel ajanlar aynı anda derleme yaparsa önbellek bozulur: her ajan `xcodebuild`'i kendi `-derivedDataPath`'iyle (scratchpad'de kendine özel alt dizin) çalıştırır ve yalnızca kendi hedefli testlerini koşar (`-only-testing:` / `swift test --filter`). Tam doğrulamayı şef tek başına, temiz build ile yapar.
- Paralel ajanlar scratchpad'de kendilerine özel alt dizin kullanır (aynı dizini paylaşınca birbirlerinin dosyalarını ezerler).

## Kodlama ilkeleri (karpathy-guidelines)
Bu projede `.claude/skills/karpathy-guidelines/` skill'i geçerlidir; kod yazan, inceleyen veya düzenleyen herkes (sen ve tüm ajanlar) ona uyar. Özetle:
1. **Kodlamadan önce düşün:** varsayımları açıkça yaz, belirsizlikte sor, sessizce seçim yapma.
2. **Önce sadelik:** istenen kadar kod; spekülatif özellik, tek kullanımlık soyutlama, istenmemiş "esneklik" yok.
3. **Cerrahi değişiklik:** sadece görevin gerektirdiği satırlara dokun; komşu kodu "iyileştirme", mevcut stile uy.
4. **Hedef odaklı yürütme:** her görevi doğrulanabilir başarı kriterine çevir (önce test, sonra geçir) ve doğrulanana kadar döngüde kal.

Şef olarak uygulaman:
- Ajan brief'lerine görevin **doğrulanabilir başarı kriterini** yaz (ör. "şu testler geçmeli").
- Ajanlar kullanıcıya doğrudan soru soramaz: belirsizlikte tahmin etmek yerine raporlarında "Açık sorular" başlığıyla sana iletirler; sen kullanıcıya sorarsın.
- `code-reviewer` incelemesinde bu dört ilkeye aykırılıklar (gereksiz karmaşıklık, görev dışı değişiklik) da bulgu sayılır.
- Android'deki bir çözümü **birebir kopyalamak hedef değildir**: davranış (spec) korunur, uygulama iOS'un deyimine uyar. Android'de bir platform kısıtını aşmak için yazılmış karmaşıklık iOS'ta gerekmiyorsa taşınmaz (ör. TextField senkron köprüsü, exact alarm izni).

## Mimari kurallar
- Modül yapısı: `FitnessLogKit/Sources/Domain` (model, repository protokolü, use case, saf hesaplar), `Sources/DataLayer` (GRDB kayıtları, DAO/sorgu, migration, repository impl, ayarlar, HealthKit, bildirim planlayıcı), `Sources/UI/<Feature>/` (Screen, ViewModel, UiState), `App/` (kompozisyon kökü, `@main`).
- **Domain katmanı yalnızca `Foundation`'a bağlıdır** (SwiftUI, UIKit, GRDB, HealthKit, UserNotifications import'u yok); `swift test` ile simülatörsüz test edilir.
- ViewModel'ler `@MainActor @Observable` sınıflardır ve tek bir `UiState` değeri sunar; olaylar `onEvent(_:)` ile gelir. View'lar state'i dışarıdan alır (stateless içerik view'ı + preview'lı).
- Zaman `AppClock` (Domain; `now()`, `.system`, `.fixed`) ile enjekte edilir (`Date()` doğrudan çağrılmaz) — testler deterministik olsun.
- Ağırlık her zaman **kg** olarak saklanır; kg/lb dönüşümü sadece UI'da yapılır.
- Veritabanı şeması değişirse yeni migration + migration testi zorunlu; eski migration'lar asla düzenlenmez.
- Hardcoded kullanıcı metni yok: String Catalog (`Localizable.xcstrings`, tr + en).
- Her ekran için en az bir `#Preview` (light + dark).
- Erişilebilirlik: VoiceOver etiketleri, en az 44×44 pt dokunma alanı, Dynamic Type ile bozulmayan düzen.

## Portfolyo kalitesi (her adım için geçerli)
- CI her zaman yeşil kalır; kırık commit atılmaz.
- Gizli anahtarlar ve imzalama dosyaları repoya girmez (`.env`, `*.p12`, `*.mobileprovision` gitignore'da; `.env.example` repoda).
- Her özellik için en az bir anlamlı test.
- UI adımlarında ekran görüntüsü `docs/media/` altına alınır (README için).
- Commit geçmişi okunabilir: adım başına küçük, anlamlı commit'ler.
