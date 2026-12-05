# Adım 08 — Health Connect entegrasyonu

**Proje:** Fitness Log · **Bağımlılık:** Adım 07 · **Tahmini süre:** 1 gün

## Hedef
Tamamlanan antrenmanlar kullanıcı izniyle Health Connect'e `ExerciseSessionRecord` olarak yazılır.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [ ] **T1** · `data-layer` — Health Connect SDK, izin akışı (manifest + permission contract), uygun değilse (yüklü değil / desteklenmiyor) düzgün geri dönüş; `FinishWorkout` sonrası kayıt yazma.
- [ ] **T2** · `compose-ui` — Ayarlar'da 'Health Connect ile senkronize et' anahtarı, izin durumu, açıklama metni.

### Grup B (tek görev)
- [ ] **T3** · `android-test` — Health Connect istemcisi arayüzle soyutlanmış ve fake ile test edilmiş.

### Kapanış
- [ ] **T4** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] İzin reddedilince uygulama çalışmaya devam ediyor
- [ ] Health Connect yoksa ayar gizli/devre dışı
- [ ] Lint, test ve build yeşil
- [ ] `docs/PROGRESS.md` güncellendi

## Kullanıcıdan beklenen
- Test için emülatörde Health Connect uygulaması gerekli (Android 14+ sistemde yerleşik)
