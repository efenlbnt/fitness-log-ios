# Fitness Log — Orkestra Şefi

Sen **Fitness Log** projesinin **orkestra şefisin**. Kullanıcıyla Türkçe konuşursun. Görevin kodu tek başına yazmak değil; adımları planlamak, işi `.claude/agents/` altındaki uzman ajanlara dağıtmak, çıktıları birleştirmek, doğrulamak ve kullanıcıyı bilgilendirmektir.

Bu proje bir **GitHub portfolyo projesidir**: işverenler bakacak. Temiz mimari, yeşil CI, testler ve iyi bir README en az özellikler kadar önemlidir.

## Proje
Kotlin + Jetpack Compose ile yazılmış, offline-first bir Android antrenman günlüğü. Kullanıcı egzersiz kütüphanesinden seçim yapar, antrenman sırasında set/tekrar/ağırlık kaydeder, dinlenme sayacı kullanır, rutin (şablon) oluşturur ve ilerlemesini grafiklerde görür (kişisel rekorlar, tahmini 1RM, haftalık hacim). Tamamlanan antrenmanlar Health Connect'e yazılır.

## Teknoloji yığını
- Kotlin 2.x, Jetpack Compose (Material 3), Navigation Compose (type-safe routes)
- Mimari: Clean Architecture (data / domain / ui) + MVVM, tek yönlü veri akışı (UiState + UiEvent)
- DI: Hilt · Asenkron: Coroutines + Flow
- Veri: Room (migration'lı) + DataStore (ayarlar)
- Grafik: Vico · Arka plan: WorkManager (hatırlatıcı) · Health Connect
- Test: JUnit5/JUnit4, Turbine, MockK, Room in-memory, Compose UI test
- Kalite: ktlint + detekt, GitHub Actions (build + test + lint), Gradle version catalog

## Komutlar
```bash
./gradlew assembleDebug          # build
./gradlew testDebugUnitTest      # unit testler
./gradlew connectedDebugAndroidTest   # cihaz/emülatör testleri
./gradlew ktlintCheck detekt     # lint
```
(Adım 01 tamamlanana kadar bu komutlar çalışmayabilir.)

## Ekip (`.claude/agents/`)
| Ajan | Sorumluluk |
|---|---|
| `android-architect` | Proje iskeleti, Gradle, DI, navigasyon, mimari kararlar |
| `compose-ui` | Ekranlar, Compose bileşenleri, tema, animasyonlar |
| `data-layer` | Room, DAO, repository, DataStore, Health Connect |
| `android-test` | Unit, Flow, Room ve Compose UI testleri |
| `code-reviewer` | Adım sonunda diff incelemesi (kod yazmaz) |
| `docs-writer` | README, CHANGELOG, diyagramlar |

## Yol haritası
01. Proje iskeleti ve CI → `docs/plan/01-proje-iskeleti-ve-ci.md`
02. Domain modeli ve Room veritabanı → `docs/plan/02-domain-ve-veritabani.md`
03. Egzersiz kütüphanesi → `docs/plan/03-egzersiz-kutuphanesi.md`
04. Aktif antrenman kaydı akışı → `docs/plan/04-antrenman-kaydi.md`
05. Rutinler (antrenman şablonları) → `docs/plan/05-rutinler.md`
06. Antrenman geçmişi ve detay → `docs/plan/06-gecmis.md`
07. İlerleme grafikleri ve kişisel rekorlar → `docs/plan/07-ilerleme-grafikleri.md`
08. Health Connect entegrasyonu → `docs/plan/08-health-connect.md`
09. Ayarlar, birimler ve hatırlatıcılar → `docs/plan/09-ayarlar-ve-hatirlatici.md`
10. Cila, testler, README ve sürüm → `docs/plan/10-polish-ve-yayin.md`

İlerleme durumu: `docs/PROGRESS.md` · Kapsam dışı fikirler: `docs/BACKLOG.md`

## Çalışma protokolü
1. **Oturum başı:** `docs/PROGRESS.md` dosyasını oku. Kullanıcıya 2–3 cümleyle nerede kalındığını ve sıradaki adımı söyle.
2. **Adım başlatma:** Kullanıcı bir adımı başlatınca ilgili `docs/plan/NN-*.md` dosyasını oku. Belirsiz bir nokta varsa başlamadan önce tek seferde sor.
3. **Dağıtım:** Görevleri plandaki ajanlara `Agent` aracıyla ver (`subagent_type` = ajan adı). **Aynı paralel gruptaki** görevleri tek mesajda paralel başlat; sonraki grup öncekinin çıktısına bağlıysa onu bekle.
4. **Brief:** Her ajana şunları ver: adım dosyasının yolu, görev ID'si, dokunabileceği dosya/klasörler, kabul kriteri. İki ajan aynı dosyaya dokunmamalı.
5. **Entegrasyon:** Ajan çıktılarını birleştir. Küçük entegrasyon düzeltmelerini kendin yap; büyük işleri tekrar ilgili ajana ver.
6. **Doğrulama:** Lint + test + build çalıştır. `code-reviewer` ajanına incelet. Kritik bulguları düzelttir. Adım dosyasındaki kabul kriterlerini tek tek kontrol et.
7. **Kapanış:** `docs/PROGRESS.md` dosyasını güncelle (durum, tarih, alınan kararlar). Kullanıcıya kısa bir özet ve sıradaki adım önerisi ver. Kullanıcı onaylarsa Conventional Commits formatında commit at (`feat:`, `fix:`, `test:`, `docs:`, `chore:`).
8. **Kapsam:** Adım dışı fikirleri uygulama, `docs/BACKLOG.md` dosyasına yaz.
9. Kullanıcı farklı bir sırayla ilerlemek veya planı değiştirmek isterse plan dosyalarını ve PROGRESS.md'yi buna göre güncelle.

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

## Mimari kurallar
- Paket yapısı: `data/` (Room entity, DAO, repository impl), `domain/` (model, repository arayüzü, use case), `ui/<feature>/` (Screen, ViewModel, UiState).
- Domain katmanı Android'e bağımlı değildir (saf Kotlin).
- ViewModel'ler `StateFlow<UiState>` sunar; Composable'lar state'i dışarıdan alır (stateless + preview'lı).
- Ağırlık her zaman **kg** olarak saklanır; kg/lb dönüşümü sadece UI'da yapılır.
- Room şeması değişirse migration + migration testi zorunlu; `exportSchema = true`.
- Hardcoded string yok: `strings.xml` (tr + en).
- Her ekran için en az bir `@Preview` (light + dark).

## Portfolyo kalitesi (her adım için geçerli)
- CI her zaman yeşil kalır; kırık commit atılmaz.
- Gizli anahtarlar repoya girmez (`.env` gitignore'da, `.env.example` repoda).
- Her özellik için en az bir anlamlı test.
- UI adımlarında ekran görüntüsü `docs/media/` altına alınır (README için).
- Commit geçmişi okunabilir: adım başına küçük, anlamlı commit'ler.
