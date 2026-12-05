# Adım 04 — Aktif antrenman kaydı akışı

**Proje:** Fitness Log · **Bağımlılık:** Adım 03 · **Tahmini süre:** 2 gün

## Hedef
Uygulamanın kalbi: antrenmanı başlat, egzersiz ekle, set kaydet, dinlenme sayacı, antrenmanı bitir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [x] **T1** · `android-architect` — Use case'ler: `StartWorkout`, `AddExerciseToWorkout`, `LogSet`, `FinishWorkout`, `DiscardWorkout`. Devam eden antrenmanın uygulama kapanınca kaybolmaması (DB'de `finishedAt = null`).

### Grup B (paralel çalışabilir)
- [x] **T2** · `compose-ui` — Aktif antrenman ekranı: süre sayacı, egzersiz kartları, set satırları (ağırlık/tekrar giriş, tamamla checkbox'ı, önceki antrenmandaki değerleri ipucu olarak göster), egzersiz ekle, bitir/iptal diyalogları.
- [x] **T3** · `compose-ui` — Dinlenme sayacı: set tamamlanınca otomatik başlayan, +/-15 sn ayarlanabilen, bitince titreşim veren üst banner.
- [x] **T4** · `android-test` — Use case testleri + ViewModel state geçiş testleri (Turbine).

### Grup C (tek görev)
- [x] **T5** · `data-layer` — Dinlenme sayacı uygulama arka plandayken de bitince bildirim göstersin (foreground service veya AlarmManager — architect kararı).

### Kapanış
- [x] **T6** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] Uygulama öldürülüp açılınca devam eden antrenman kaldığı yerden sürüyor
- [x] Önceki ağırlık/tekrar ipuçları doğru
- [x] Kritik akış için en az bir Compose UI testi
- [x] Lint, test ve build yeşil
- [x] `docs/PROGRESS.md` güncellendi

## Şefe notlar
- Bu adım büyük: A grubu bitmeden B'yi başlatma; arayüzler net olsun.
