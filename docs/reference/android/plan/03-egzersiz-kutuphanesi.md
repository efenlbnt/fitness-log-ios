# Adım 03 — Egzersiz kütüphanesi

**Proje:** Fitness Log · **Bağımlılık:** Adım 02 · **Tahmini süre:** 1 gün

## Hedef
Hazır ~60 egzersizle gelen, aranabilir ve filtrelenebilir egzersiz kütüphanesi; kullanıcı kendi egzersizini ekleyebilir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `data-layer` — Seed verisi: `assets/exercises.json` (~60 egzersiz, tr/en ad, kas grubu, ekipman). İlk açılışta veritabanına yükleme (RoomDatabase.Callback).
- [x] **T2** · `compose-ui` — Egzersiz listesi ekranı: arama çubuğu, kas grubu filtre chip'leri, kas grubuna göre gruplanmış liste, boş durum.

### Grup B (paralel çalışabilir)
- [x] **T3** · `compose-ui` — Özel egzersiz ekleme/düzenleme bottom sheet'i (form doğrulama).
- [x] **T4** · `android-test` — ViewModel testleri: arama + filtre kombinasyonu, özel egzersiz ekleme doğrulaması.

### Kapanış
- [x] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] İlk açılışta egzersizler yükleniyor ve ikinci açılışta tekrar eklenmiyor
- [x] Arama ve filtre birlikte çalışıyor
- [x] Ekran görüntüsü `docs/media/` altında
- [x] Lint, test ve build yeşil
- [x] `docs/PROGRESS.md` güncellendi
