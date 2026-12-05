# Adım 03 — Egzersiz kütüphanesi

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 02 · **Tahmini süre:** 1 gün
**Android karşılığı:** `docs/reference/android/plan/03-egzersiz-kutuphanesi.md` · **Spec:** §2, §4

## Hedef
64 hazır egzersizle gelen, aranabilir ve filtrelenebilir egzersiz kütüphanesi; kullanıcı kendi egzersizini ekleyebilir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [ ] **T1** · `data-layer` — Seed: `docs/reference/android/exercises.json`'u (64 egzersiz, tr/en ad, kas grubu, ekipman, tip) uygulama paketine kaynak olarak taşı; veritabanı ilk oluşturulurken tek transaction'da yükle (migration içinde veya oluşturma kancasında; ekstra bayrak yok). `deleteOrArchive` → `ExerciseRemoval`.
- [ ] **T2** · `swiftui-ui` — Egzersiz listesi ekranı: `.searchable` arama, kas grubu filtre chip'leri (tek seçim), kas grubuna göre gruplanmış liste (locale'e duyarlı sıralama), boş durumlar (`ContentUnavailableView`).

### Grup B (paralel çalışabilir)
- [ ] **T3** · `swiftui-ui` — Özel egzersiz ekleme/düzenleme sheet'i (form doğrulama spec §4: kırp, boş değil, ≤ 50, ad çakışması, alan bazında hata temizleme), swipe ile sil + onay, arşivlendi/silindi mesajları (art arda aynı mesaj da görünür).
- [ ] **T4** · `ios-test` — ViewModel testleri: arama + filtre kombinasyonu, Türkçe I/ı/İ/i duyarsız arama, görünen ad (tr/en), özel egzersiz doğrulaması, silme vs arşivleme; seed testi (64 kayıt, ikinci açılışta tekrar eklenmiyor).

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] İlk açılışta egzersizler yükleniyor ve ikinci açılışta tekrar eklenmiyor
- [ ] Arama ve filtre birlikte çalışıyor; Türkçe I/ı/İ/i harfleri büyük/küçük duyarsız eşleşiyor
- [ ] Hızlı yazımda arama ve form alanlarında harf karışması yok (Android hatası: "press" → "pessr")
- [ ] Ekran görüntüleri `docs/media/03-*.png` altında
- [ ] Lint, test ve build yeşil (yerelde ve CI'da)
- [ ] `docs/PROGRESS.md` güncellendi
