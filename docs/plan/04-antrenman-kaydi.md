# Adım 04 — Aktif antrenman kaydı akışı

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 03 · **Tahmini süre:** 2 gün
**Android karşılığı:** `docs/reference/android/plan/04-antrenman-kaydi.md` · **Spec:** §5

## Hedef
Uygulamanın kalbi: antrenmanı başlat, egzersiz ekle, set kaydet, dinlenme sayacı, antrenmanı bitir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [ ] **T1** · `ios-architect` — Use case'ler: `StartWorkout`, `ObserveActiveWorkout`, `AddExercisesToWorkout`, `CompleteSet`, `FinishWorkout` (sonuç: başarılı / tamamlanmış set yok / NOT_FOUND), `DiscardWorkout`. `ActiveWorkout.hintFor` ipucu kuralı ve girdi ayrıştırma (ağırlık `,`/`.` ≤ 2 ondalık; süre sn ve "m:ss"). Devam eden antrenman DB'de `finishedAt = nil`. Dinlenme sayacı modeli (`RestTimer`: bitiş zamanı, ±15, atla; uygulama ömrü boyunca tek örnek) ve bildirim planlayıcı protokolü.

### Grup B (paralel çalışabilir)
- [ ] **T2** · `swiftui-ui` — Başlat ekranı (Antrenman başlat butonu; rutin kartları Adım 05'te) + aktif antrenman ekranı: süre sayacı, egzersiz kartları, set satırları (ağırlık/tekrar/süre girişi, tamamla tiki, "Önceki" ipucu sütunu), çoklu seçimli egzersiz seçici (sheet; sonucu closure ile döner, Adım 05'te tekrar kullanılacak), bitir/iptal onayları. Ortak parçalar baştan `UI/Components`'te (`SetTable`, `SetInput`).
- [ ] **T3** · `swiftui-ui` — Dinlenme sayacı: set tamamlanınca başlayan, ±15 sn, atla; tüm sekmelerin üstünde görünen uygulama düzeyi banner; ön planda sıfırda titreşim (Reduce Motion/haptics'e saygı).
- [ ] **T4** · `ios-test` — Use case testleri (ipucu kuralının tüm dalları, alan bazında doldurma, bitirme kuralları, NOT_FOUND yarışı) + ViewModel state geçiş testleri.

### Grup C (tek görev)
- [ ] **T5** · `data-layer` — Arka planda sayaç bitince yerel bildirim (`UNUserNotificationCenter`, bitiş zamanına planlı; ön planda bastırılır; başlat/atla/±15/bitir/iptal'de yeniden planla/kaldır). Bildirim izni ilk "Antrenman başlat"ta istenir.

### Kapanış
- [ ] **T6** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] Uygulama öldürülüp açılınca devam eden antrenman kaldığı yerden sürüyor
- [ ] Önceki ağırlık/tekrar ipuçları doğru (önceki antrenman → üstteki set → hedef tekrar)
- [ ] Arka planda sayaç bitince bildirim geliyor, ön plandayken gelmiyor
- [ ] Kritik akış için en az bir XCUITest (başlat → egzersiz ekle → set tamamla → bitir)
- [ ] Ekran görüntüleri `docs/media/04-*.png`
- [ ] Lint, test ve build yeşil (yerelde ve CI'da)
- [ ] `docs/PROGRESS.md` güncellendi

## Şefe notlar
- Bu adım büyük: A grubu bitmeden B'yi başlatma; arayüzler net olsun.
- Android review bulguları (iOS'ta baştan önle): seçicide seçimin kaybolması, tamamlama ile değer yazımı arasında yarış (tike basınca son yazılan değer kaybolmamalı), UI'ın Data'ya doğrudan bağımlılığı.
- Android'de exact alarm izni/inexact geri dönüşü vardı; iOS'ta gerekmez — taşıma.
