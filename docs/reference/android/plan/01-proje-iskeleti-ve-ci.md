# Adım 01 — Proje iskeleti ve CI

**Proje:** Fitness Log · **Bağımlılık:** Yok · **Tahmini süre:** 0.5–1 gün

## Hedef
Derlenen, boş ama mimarisi kurulmuş bir Compose uygulaması ve her push'ta çalışan CI.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [ ] **T1** · `android-architect` — Proje oluştur (paket: `com.<kullanıcı>.fitnesslog`, minSdk 26, targetSdk güncel). Version catalog, Hilt, Navigation Compose, Room, DataStore, Vico bağımlılıkları. `data/domain/ui` paket yapısı.

### Grup B (paralel çalışabilir)
- [ ] **T2** · `android-architect` — ktlint + detekt kurulumu; `.github/workflows/android.yml` (build, unit test, lint).
- [ ] **T3** · `compose-ui` — Material 3 tema (renk paleti, tipografi, dark mode, dynamic color opsiyonel) ve alt navigasyon iskeleti: Antrenman · Geçmiş · İlerleme · Ayarlar (boş ekranlar).

### Grup C (tek görev)
- [ ] **T4** · `docs-writer` — İlk README taslağı, MIT LICENSE, `.gitignore`.

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] Uygulama emülatörde açılıyor, 4 sekme arasında geçiş yapılabiliyor
- [ ] GitHub Actions iş akışı yerelde `act` olmadan da mantıklı (komutlar yerelde çalışıyor)
- [ ] `git init` yapıldı, ilk commit atıldı
- [ ] Lint, test ve build yeşil
- [ ] `docs/PROGRESS.md` güncellendi

## Kullanıcıdan beklenen
- Android Studio ve bir emülatör (veya cihaz) hazır olmalı
- Proje Android Studio wizard'ı ile oluşturulacaksa: Empty Activity (Compose), bu klasöre — şef talimat verir

## Şefe notlar
- Gradle wrapper yerelde yoksa kullanıcıdan Android Studio ile projeyi bir kez açmasını iste.
