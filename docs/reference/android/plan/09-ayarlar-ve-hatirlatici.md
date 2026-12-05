# Adım 09 — Ayarlar, birimler ve hatırlatıcılar

**Proje:** Fitness Log · **Bağımlılık:** Adım 08 · **Tahmini süre:** 1 gün

## Hedef
kg/lb, tema, varsayılan dinlenme süresi, haftalık antrenman hatırlatıcısı, veri dışa aktarma.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [ ] **T1** · `data-layer` — DataStore ile ayarlar; CSV dışa aktarma (Storage Access Framework ile dosya seçtirerek).
- [ ] **T2** · `android-architect` — WorkManager ile seçilen günlerde hatırlatıcı bildirimi; Android 13+ bildirim izni.

### Grup B (paralel çalışabilir)
- [ ] **T3** · `compose-ui` — Ayarlar ekranı (tüm ayarlar + Hakkında: sürüm, GitHub linki, lisanslar).
- [ ] **T4** · `android-test` — Birim dönüşümü ve CSV formatı testleri.

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] lb seçilince tüm ekranlar lb gösteriyor, DB'de kg kalıyor
- [ ] CSV Excel/Sheets'te düzgün açılıyor
- [ ] Lint, test ve build yeşil
- [ ] `docs/PROGRESS.md` güncellendi
