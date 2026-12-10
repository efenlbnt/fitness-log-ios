# Adım 06 — Antrenman geçmişi ve detay

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 05 · **Tahmini süre:** 1 gün
**Android karşılığı:** `docs/reference/android/plan/06-gecmis.md` · **Spec:** §7

## Hedef
Geçmiş antrenmanların takvim/liste görünümü, detay ekranı, düzenleme ve silme.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `swiftui-ui` — Geçmiş ekranı: özel aylık takvim (antrenman olan günler işaretli, haftanın ilk günü locale'den) + liste; detay ekranı (egzersizler, setler, toplam hacim, süre; menüde düzenle / sil / rutin olarak kaydet); düzenleme modu (ad, not, set değerleri, set ekle/sil, egzersiz çıkar; Kaydet/İptal). Eylemli "geri al" toast bileşeni `UI/Components`'te.
- [x] **T2** · `data-layer` — Tarih aralığı sorguları (yerel saat diliminde yarı açık ay aralığı; sıralama başlangıç azalan + id azalan), `started_at` index'i (Android backlog'undaydı; burada baştan, migration'la), silme + aynı id'lerle transaction'lı `restoreWorkout`, transaction'lı düzenleme kaydı. Use case: `SaveEditedWorkout` (setsiz egzersizleri çıkar, yeniden numarala, ad/not kırp).

### Grup B (tek görev)
- [x] **T3** · `ios-test` — Hacim (yalnız tamamlanmış + iki değer dolu; BODYWEIGHT ek ağırlık; DURATION 0), süre, tarih aralığı/DST sınırları, sil → geri al (ekrandan ayrılınca kalıcı), düzenleme kaydı testleri + "sil → geri al" UI akış testi.

### Kapanış
- [x] **T4** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] Silinen antrenman Geçmiş ekranındayken geri alınabiliyor; ekrandan ayrılınca silme kalıcı
- [x] Hacim = Σ(ağırlık × tekrar), sadece tamamlanan setler; hacim 0 → listede gizli, detayda "—"
- [x] Ekran görüntüleri `docs/media/06-*.png`
- [x] Lint, test ve build yeşil (yerelde ve CI'da)
- [x] `docs/PROGRESS.md` güncellendi

## Şefe notlar
- Android review bulguları: geri al mesajının yaşam döngüsü, yakalanmayan yazma hataları.
