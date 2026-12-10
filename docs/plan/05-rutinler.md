# Adım 05 — Rutinler (antrenman şablonları)

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 04 · **Tahmini süre:** 1 gün
**Android karşılığı:** `docs/reference/android/plan/05-rutinler.md` · **Spec:** §6 (+ §5 ipucu kuralındaki hedef tekrar)

## Hedef
Kullanıcı 'Push Day' gibi şablonlar oluşturup tek dokunuşla antrenman başlatabilir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `swiftui-ui` — Başlat ekranında rutin kartları + rutin oluşturma/düzenleme ekranı (egzersiz seç — Adım 04 seçicisi, sürükle-bırak sıralama + VoiceOver "yukarı/aşağı taşı" eylemleri, hedef set 1..10 / tekrar 1..100 / dinlenme 0..600 stepper'ları; DURATION'da tekrar yok; kaydedilmemiş değişiklikte geri onayı). "Rutin olarak kaydet" ad diyaloğu `UI/Components`'te tek bileşen.
- [x] **T2** · `data-layer` — Migration: `workout.name`, `workout_exercise.target_reps`, `workout_exercise.rest_sec` (nullable) + migration testi. Rutin repository fonksiyonları (sıralama kalıcı, transaction'lı kaydet); "tamamlanan antrenmanı rutin olarak kaydet".

### Grup B (paralel çalışabilir)
- [x] **T3** · `ios-architect` — `StartWorkoutFromRoutine` (ad, hedef tekrar, dinlenme kopyalanır, routineId yok, tek transaction, rutin yoksa no-op), `SaveWorkoutAsRoutine` (targetSets = set sayısı, targetReps = ilk set; değerler rutin aralıklarına coerce edilir — Android'de 12 set yazılabiliyordu). Dinlenme `restSec ?? varsayılan`.
- [x] **T4** · `ios-test` — Rutinden başlatma, sıralama, aralık doğrulaması, migration testi ve rutin akış UI testi.

### Kapanış
- [x] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] Rutinden başlatılan antrenman doğru ad, egzersiz, set sayısı, hedef tekrar ve dinlenmeyle açılıyor
- [x] Sıralama kalıcı
- [x] Önceki şema sürümünden migration testi geçiyor
- [x] Ekran görüntüleri `docs/media/05-*.png`
- [x] Lint, test ve build yeşil (yerelde ve CI'da)
- [x] `docs/PROGRESS.md` güncellendi

## Şefe notlar
- Android review bulguları: iptal/bitir yarışında çökme yolu; DURATION egzersizinde kullanılmayan hedef tekrar.
