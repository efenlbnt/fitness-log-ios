# Fitness Log iOS — İlerleme

Durumlar: ⏳ Bekliyor · 🚧 Devam ediyor · ✅ Tamamlandı · ⏸️ Ertelendi

| # | Adım | Durum | Tarih | Not |
|---|---|---|---|---|
| 01 | Proje iskeleti ve CI | 🚧 Devam ediyor | 2026-12-06 | |
| 02 | Domain modeli ve veritabanı | ⏳ Bekliyor | | |
| 03 | Egzersiz kütüphanesi | ⏳ Bekliyor | | |
| 04 | Aktif antrenman kaydı akışı | ⏳ Bekliyor | | |
| 05 | Rutinler (antrenman şablonları) | ⏳ Bekliyor | | |
| 06 | Antrenman geçmişi ve detay | ⏳ Bekliyor | | |
| 07 | İlerleme grafikleri ve kişisel rekorlar | ⏳ Bekliyor | | |
| 08 | HealthKit entegrasyonu | ⏳ Bekliyor | | |
| 09 | Ayarlar, birimler ve hatırlatıcılar | ⏳ Bekliyor | | |
| 10 | Cila, testler, README ve sürüm | ⏳ Bekliyor | | |

## Açık kararlar
Yok (2026-12-06'da kullanıcı önerilen seçenekleri onayladı; aşağıda).

## Alınan kararlar
- 2026-12-05 — Android v1.0.0'ın yerel iOS karşılığı yazılacak: **SwiftUI**, ayrı repo (`../fitness-log-ios`); KMP seçilmedi (yayınlanmış Android reposuna dokunmamak için).
- 2026-12-05 — Ürün davranışının tek kaynağı `docs/PRODUCT-SPEC.md` (Android'deki tüm ürün kararları); Android teknolojisi/kararı ↔ iOS eşlemesi `docs/ANDROID-PARITY.md`; Android md dosyalarının değiştirilmemiş arşivi `docs/reference/android/` (commit `b0d81a0`). Seed verisi aynı (`docs/reference/android/exercises.json`, 64 egzersiz).
- 2026-12-05 — Android'de sonradan yapılan düzeltme/refactor'lar iOS'ta baştan uygulanır (transaction'lı çoklu yazma, ortak `UI/Components`, ayrı başlat/aktif antrenman VM'leri, `started_at` index'i, Geçmiş'te ikincil sıralama, tek "rutin olarak kaydet" diyaloğu, rutin aralıklarının domain'de coerce edilmesi, enjekte edilebilir sağlık istemcisi, mesajlara benzersiz id, 1RM grafiğinde gerçek zaman ekseni).
- 2026-12-06 — Kurulum kararları (kullanıcı onayı, şef önerileri): veritabanı **GRDB**; minimum **iOS 26**; proje **XcodeGen** (`project.yml`, `.xcodeproj` gitignore'da); uygulama dili **iOS'un uygulama başına dil ayarı** (uygulama içinden Ayarlar'a bağlantı, uygulama içi seçici yok); dağıtım **ücretsiz GitHub Release** (simülatör derlemesi + README GIF; TestFlight yok); repo **`efenlbnt/fitness-log-ios`, public**.
- 2026-12-05 — Bundle id `com.efenlbnt.fitnesslog` (Android paket adıyla aynı).
- 2026-12-06 — Ortam: Xcode 27.2 (27B52), Swift 6.4.2, iOS 27.2 simülatör runtime'ı kuruldu ve `xcode-select` ile etkin; simülatörler: iPhone 17, iPhone 18 Pro/Pro Max, iPhone Air, iPhone 17e, iPad Pro/Air. Araçlar: XcodeGen 2.49.0, SwiftLint 0.65.1 (Homebrew), swift-format 6.4.4 (Xcode ile).

## Son oturum
2026-12-05 — iOS yol haritası çıkarıldı: CLAUDE.md, 6 ajan, 10 adım planı, PRODUCT-SPEC, ANDROID-PARITY, BACKLOG ve Android md arşivi. Kod yok, commit yok.
Sıradaki: Açık kararların yanıtlanması → Adım 01.
