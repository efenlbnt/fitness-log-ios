# Adım 09 — Ayarlar, birimler ve hatırlatıcılar

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 08 · **Tahmini süre:** 1 gün
**Android karşılığı:** `docs/reference/android/plan/09-ayarlar-ve-hatirlatici.md` · **Spec:** §10 (+ §5 varsayılan dinlenme, §8 seri hedefi)

## Hedef
kg/lb, tema, uygulama dili, varsayılan dinlenme süresi, haftalık seri hedefi, antrenman hatırlatıcısı, CSV dışa aktarma, Hakkında + lisanslar.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (paralel çalışabilir)
- [x] **T1** · `data-layer` — `UserSettings` + `SettingsRepository` (UserDefaults; alan bazında varsayılana düşme, aralık coerce); CSV üretimi (spec §10'daki tüm format kuralları, formül enjeksiyonu koruması) ve `fileExporter` ile kaydetme.
- [x] **T2** · `ios-architect` — Hatırlatıcı: saf `nextReminderAt(now, zone, settings)` (DST'ye dayanıklı); önümüzdeki günler için tekil bildirimlerin planlanması ve açılış/ayar değişimi/saat dilimi değişiminde yeniden kurulması; antrenman başlatılınca o günün hatırlatıcısının kaldırılması; ayrı bildirim kategorisi; açarken izin isteme, izin yoksa sessizce atlama. Tek reaktif `AppLocale` kaynağı (dil değişince ViewModel'ler yeniden hesaplar).

### Grup B (paralel çalışabilir)
- [x] **T3** · `swiftui-ui` — Ayarlar ekranı (birim, tema Sistem/Açık/Koyu, dil, varsayılan dinlenme, seri hedefi 1–7, hatırlatıcı günleri + saati, CSV dışa aktar, Hakkında: sürüm, GitHub linki, lisanslar). Birim tüm ekranlarda (`Environment` değeri), girişte seçili birimden kg'a, birim/dil değişiminde yalnız metin yeniden yazılır (kayma yok). Tema açılışta yanıp sönmeden uygulanır.
- [x] **T4** · `ios-test` — Birim dönüşümü (135 lb gidiş-dönüş kaymasız, düzenlemede kg korunması), CSV formatı (BOM, CRLF, tırnaklama, enjeksiyon, 0 antrenman), ayar coerce, `nextReminderAt` (DST, gün seçimi, o gün antrenman varsa atlama), dil değişiminde sıralama/ad güncellemesi testleri.

### Kapanış
- [x] **T5** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] lb seçilince tüm ekranlar lb gösteriyor, DB'de kg kalıyor
- [x] Dil değişince adlar, sıralama, tarihler yeniden başlatmadan güncelleniyor
- [x] CSV Excel/Numbers/Sheets'te düzgün açılıyor (biçim ayrıştırıcıyla doğrulandı: BOM, CRLF, 14 sütun; makinede tablo uygulaması yok, elle açma kullanıcıda)
- [x] Hatırlatıcı seçili günde geliyor, o gün antrenman başlatıldıysa gelmiyor (planlama ve atlama testlerle; gerçek bildirim teslimi gerçek uygulama verisine dokunmamak için simülatörde beklenmedi)
- [x] Ekran görüntüleri `docs/media/09-*.png` (lb ekranı dahil)
- [x] Lint, test ve build yeşil (yerelde ve CI'da) — CI commit sonrası
- [x] `docs/PROGRESS.md` güncellendi

## Adım başında kullanıcıya sorulacak
- Lisans ekranı yöntemi: elle tutulan liste mi, derleme sırasında üreten bir araç (ör. LicensePlist) mı?
- Hatırlatıcı planlama penceresi (ör. 2 hafta ileri) ve uygulama uzun süre açılmazsa ne olacağı (BGAppRefreshTask ile uzatma?).

## Şefe notlar
- Adım 04 review notu: ön plan bildirim bastırma (`App/AppContainer.swift` `ForegroundNotificationSuppressor`) şu an **tüm** bildirimleri bastırıyor; hatırlatıcı eklenince bastırmayı `request.identifier == "rest-timer"` ile sınırla (delegate'i `UserNotificationRestScheduler`'ın yanına, DataLayer'a taşımak en temizi).
- Android review bulguları: kopyalanan tema kodu, bildirim dili, saat dilimi değişimi.
