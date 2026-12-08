# Adım 02 — Domain modeli ve veritabanı

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 01 · **Tahmini süre:** 1 gün
**Android karşılığı:** `docs/reference/android/plan/02-domain-ve-veritabani.md` · **Spec:** §2, §3

## Hedef
Egzersiz, antrenman, set ve rutin verisinin saklandığı, test edilmiş veri katmanı.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [ ] **T1** · `ios-architect` — Domain modelleri (`Sendable` struct'lar): `Exercise` (ad, `nameTr`, kas grubu, ekipman, tip, özel, arşivli), `Workout` (başlangıç/bitiş, ad, not), `WorkoutExercise`, `WorkoutSet` (ağırlık kg, tekrar, süre sn, RPE ops., tamamlandı), `Routine` + `RoutineExercise`, enum'lar (spec §2'deki değerler aynen), `ExerciseRemoval`, görünen ad kuralı. Repository protokolleri (`AsyncSequence` döndüren gözlem metotları + async yazma metotları). (`AppClock` Adım 01'de var.)

### Grup B (paralel çalışabilir)
- [ ] **T2** · `data-layer` — GRDB şeması (ilk migration: 6 tablo; FK'ler CASCADE/RESTRICT, `position` kolonu, NOCASE sıralama), kayıt tipleri + domain eşlemeleri, gözlem sorguları (`ValueObservation`), repository implementasyonları, `AppContainer`'a bağlama. Veritabanı dosyası Application Support'ta; test/UI test için in-memory fabrika.
- [ ] **T3** · `ios-test` — Repository protokollerine karşı fake implementasyonlar (`Tests/Fakes`) — sonraki adımlar bunları kullanacak; gerçek implementasyonla aynı sıralama/sözleşme.

### Grup C (tek görev)
- [ ] **T4** · `ios-test` — In-memory GRDB testleri: ekleme, ilişkili sorgular, silmede cascade, egzersiz referansında restrict, sona ekleme `max + 1`, sıralama; migration'ın boş veritabanında sorunsuz koştuğu test.

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] Tüm sorgu/repository metotları için testler geçiyor (CI'da simülatörsüz `swift test`)
- [ ] Migration'lar sıralı ve isimli (`v1`, …); şema testle doğrulanıyor
- [ ] Domain katmanında Foundation dışı import yok
- [ ] Fake ve gerçek repository aynı sözleşme testlerinden geçiyor
- [ ] Lint, test ve build yeşil (yerelde ve CI'da)
- [ ] `docs/PROGRESS.md` güncellendi

## Şefe notlar
- Android'de review bulgusu: fake/gerçek sözleşme uyumsuzluğu → T3/T4'te ortak sözleşme testi yazdır.
- Yedekleme kararı (Android backlog'u: `dataExtractionRules`): iOS'ta veritabanı varsayılan olarak iCloud/iTunes yedeğine girer; bu varsayılan kabul ediliyor mu? Adım başında kullanıcıya sor, PROGRESS'e yaz.
