# Adım 05 — Rutinler (antrenman şablonları)

**Proje:** Fitness Log · **Bağımlılık:** Adım 04 · **Tahmini süre:** 1 gün

## Hedef
Kullanıcı 'Push Day' gibi şablonlar oluşturup tek dokunuşla antrenman başlatabilir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `compose-ui` — Rutin listesi + rutin oluşturma/düzenleme ekranı (egzersiz seç, sırala — sürükle-bırak, hedef set sayısı).
- [x] **T2** · `data-layer` — Rutin repository fonksiyonları; 'tamamlanan antrenmanı rutin olarak kaydet'.

### Grup B (paralel çalışabilir)
- [x] **T3** · `android-architect` — `StartWorkoutFromRoutine` use case'i; Antrenman sekmesinde rutin kartları.
- [x] **T4** · `android-test` — Rutinden başlatma ve sıralama testleri.

### Kapanış
- [x] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] Rutinden başlatılan antrenman doğru egzersiz ve set sayılarıyla açılıyor
- [x] Sıralama kalıcı
- [x] Lint, test ve build yeşil
- [x] `docs/PROGRESS.md` güncellendi
