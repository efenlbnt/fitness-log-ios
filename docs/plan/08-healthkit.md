# Adım 08 — HealthKit entegrasyonu

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 07 · **Tahmini süre:** 1 gün
**Android karşılığı:** `docs/reference/android/plan/08-health-connect.md` · **Spec:** §9

## Hedef
Tamamlanan antrenmanlar kullanıcı izniyle Apple Sağlık'a `HKWorkout` olarak yazılır; düzenleme, silme ve geri alma yansır; başarısız yazmalar kalıcı kuyrukta kalıp yeniden denenir.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [ ] **T1** · `ios-architect` — Domain sözleşmeleri: `HealthGateway` protokolü (uygunluk, izin durumu, izin iste, upsert, sil), `HealthSyncRepository` (anahtar + kuyruk), `SyncHealthUseCase` (kuyruk işleyici: yoksa sil / bitmişse upsert / başarıda `deleteIfVersion`; version = `max(şimdi ms, eski + 1)`), uygulama düzeyi `HealthSyncRunner` (tetikler: açılış, kapalı→açık, yeni kuyruk girişi; "senkronlandı" tetik değil). HealthKit yeteneği/entitlement ve `NSHealthUpdateUsageDescription` (`project.yml`).

### Grup B (paralel çalışabilir)
- [ ] **T2** · `data-layer` — Migration: `health_sync_queue(workout_id PK, version)` (FK yok) + migration testi; repository bitir/düzenle/sil(bitmişse)/geri yükle yollarında aynı transaction'da kuyruğa ekleme (senkron kapalıyken de; aktif antrenman set işlemleri ve iptal hariç). HealthKit gateway: `HKWorkoutBuilder` ile `.traditionalStrengthTraining`, `HKMetadataKeySyncIdentifier = "workout-<id>"`, `HKMetadataKeySyncVersion`, `WasUserEntered`, `TimeZone`, ad/not metadata; `finishedAt <= startedAt → +1 sn`; sync id ile silme. Hatalar `os.Logger`'a.
- [ ] **T3** · `swiftui-ui` — Ayarlar ekranı iskeleti (bölüm başlığı + anahtar satırı bileşenleri, Adım 09 bunları kullanır) ve Sağlık bölümü: "Apple Sağlık ile senkronize et" anahtarı, açıklama, desteklenmiyorsa bölüm gizli, izin yok/reddedildi → "İzin gerekli" kartı (Ayarlar'a yönlendirme), izin durumu her öne gelişte yenilenir.
- [ ] **T4** · `ios-test` — Fake gateway ile: senkron açılınca tüm bitmişlerin kuyruğa girmesi, düzenleme/silme/geri al yansıması, başarısız yazmanın kuyrukta kalıp sonraki tetikte denenmesi, işlem sırasında yeniden eklenen satırın kalması, version kuralı, kapalıyken kuyruğa ekleme, iptalin kuyruğa girmemesi; migration testi.

### Kapanış
- [ ] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [ ] İzin reddedilince uygulama çalışmaya devam ediyor; kart doğru durumu gösteriyor
- [ ] Sağlık verisi desteklenmeyen cihazda bölüm gizli
- [ ] Simülatörde (Sağlık uygulaması) uçtan uca: izin → örnek verideki antrenmanların görünmesi → düzenleme ve silmenin yansıması → yeni biten antrenman
- [ ] Ekran görüntüleri `docs/media/08-*.png`
- [ ] Lint, test ve build yeşil (yerelde ve CI'da)
- [ ] `docs/PROGRESS.md` güncellendi

## Kullanıcıdan beklenen
- Simülatördeki Sağlık uygulamasında izin akışını birlikte deneriz. Gerçek cihaz testi isteğe bağlı (Apple ID ile imzalama; ücretsiz hesapta HealthKit yeteneğinin desteklenip desteklenmediği adım başında doğrulanır).

## Şefe notlar
- Android review bulguları: loglama, hata/iptal sertleştirmesi, runner akış hataları, main thread'de iş.
- iOS'ta upsert = aynı sync id + daha yüksek sync version ile yeniden kaydetme; bu davranışı simülatörde doğrula, PROGRESS'e yaz.
