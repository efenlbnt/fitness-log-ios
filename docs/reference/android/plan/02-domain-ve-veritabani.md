# Adım 02 — Domain modeli ve Room veritabanı

**Proje:** Fitness Log · **Bağımlılık:** Adım 01 · **Tahmini süre:** 1 gün

## Hedef
Egzersiz, antrenman, set ve rutin verisinin saklandığı, test edilmiş veri katmanı.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [ ] **T1** · `android-architect` — Domain modelleri: `Exercise` (ad, kas grubu, ekipman, tip), `Workout` (başlangıç/bitiş, not), `WorkoutExercise`, `WorkoutSet` (ağırlık kg, tekrar, RPE ops., tamamlandı), `Routine` + `RoutineExercise`. Repository arayüzleri.

### Grup B (paralel çalışabilir)
- [ ] **T2** · `data-layer` — Room entity'leri, ilişkiler (`@Relation`), DAO'lar (Flow), TypeConverter'lar (Instant, enum), mapper'lar, repository implementasyonları, Hilt modülü.
- [ ] **T3** · `android-test` — Repository arayüzlerine karşı sahte (fake) implementasyonlar (`testFixtures` veya `test/fake`) — diğer adımlar bunları kullanacak.

### Grup C (tek görev)
- [ ] **T4** · `android-test` — Room in-memory DAO testleri: ekleme, ilişkili sorgular, silmede cascade.

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] Tüm DAO'lar için testler geçiyor
- [ ] Şema `schemas/` altında export ediliyor
- [ ] Domain katmanında Android import'u yok
- [ ] Lint, test ve build yeşil
- [ ] `docs/PROGRESS.md` güncellendi
