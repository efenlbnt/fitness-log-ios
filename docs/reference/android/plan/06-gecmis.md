# Adım 06 — Antrenman geçmişi ve detay

**Proje:** Fitness Log · **Bağımlılık:** Adım 05 · **Tahmini süre:** 1 gün

## Hedef
Geçmiş antrenmanların takvim/liste görünümü, detay ekranı, düzenleme ve silme.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `compose-ui` — Geçmiş ekranı: aylık takvim (antrenman olan günler işaretli) + liste; detay ekranı (egzersizler, setler, toplam hacim, süre).
- [x] **T2** · `data-layer` — Tarih aralığına göre sorgular, toplam hacim hesaplayan sorgu/fonksiyon, silme (geri al Snackbar'ı ile).

### Grup B (tek görev)
- [x] **T3** · `android-test` — Hacim hesaplama ve tarih aralığı testleri.

### Kapanış
- [x] **T4** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] Silinen antrenman Snackbar'dan geri alınabiliyor
- [x] Hacim = Σ(ağırlık × tekrar), sadece tamamlanan setler
- [x] Lint, test ve build yeşil
- [x] `docs/PROGRESS.md` güncellendi
