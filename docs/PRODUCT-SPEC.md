# Fitness Log — Ürün Spec'i (platformdan bağımsız)

Bu belge, Android **Fitness Log v1.0.0** (`../fitness-log`, commit `b0d81a0`) geliştirilirken kullanıcıyla ve şefle alınmış **bütün ürün kararlarının** platformdan bağımsız halidir. Kaynak: `docs/reference/android/PROGRESS.md` > Alınan kararlar, `docs/reference/android/plan/*.md`, `docs/reference/android/README.md`.

- iOS sürümü bu davranışı **aynen** uygular. Sapma ancak kullanıcı kararıyla olur ve `docs/PROGRESS.md` > Alınan kararlar'a yazılır.
- `[iOS]` ile işaretli satırlar, kuralın iOS'taki karşılığıdır (Android'e özgü mekanizmanın yerine geçen). Ayrıntılı eşleme: `docs/ANDROID-PARITY.md`.
- Ayrıntı yetersizse Android kodu ve testleri referanstır (ör. `domain/model/*.kt`, `domain/usecase/*.kt`, `app/src/test/...`).

---

## §1 Genel
- Offline-first: hesap yok, ağ bağlantısı yok. Android `INTERNET` izni istemiyordu. `[iOS]` Uygulama hiçbir ağ çağrısı yapmaz; App Privacy etiketi "Data Not Collected"; `PrivacyInfo.xcprivacy` (kullanılan "required reason" API'leri, ör. `UserDefaults`) beyan edilir.
- Tüm veri cihazda. Ağırlık her zaman **kg** saklanır; kg/lb yalnızca gösterim/girişte dönüştürülür.
- Desteklenen diller: İngilizce + Türkçe. Hardcoded kullanıcı metni yok.
- Tema: turuncu/kömür özel palet; açık + koyu.
- Alt bar sekmeleri (bu sırayla): **Antrenman · Egzersizler · Geçmiş · İlerleme · Ayarlar**. Android ikonları: PlayArrow, DateRange, Star, Settings (+ egzersizler). `[iOS]` SF Symbols karşılıkları (ör. `play.fill`, `dumbbell.fill`, `calendar`, `chart.line.uptrend.xyaxis`, `gearshape`).

## §2 Domain modeli
- **Exercise**: `id`, `name` (hazırda İngilizce ad, özelde tek ad), `nameTr?` (yalnız hazır egzersizler), `muscleGroup`, `equipment`, `type`, özel mi, arşivli mi.
  - `MuscleGroup`: CHEST, BACK, SHOULDERS, BICEPS, TRICEPS, FOREARMS, CORE, QUADS, HAMSTRINGS, GLUTES, CALVES, FULL_BODY.
  - `Equipment`: BARBELL, DUMBBELL, KETTLEBELL, MACHINE, CABLE, BODYWEIGHT, RESISTANCE_BAND, OTHER.
  - `ExerciseType`: WEIGHT_REPS (ağırlık + tekrar), BODYWEIGHT_REPS (tekrar + isteğe bağlı ek ağırlık), DURATION (süre). **Mesafe yok.**
- **Workout**: `startedAt`, `finishedAt?` (`nil` = devam eden), `name?`, `note?`.
- **WorkoutExercise**: antrenmandaki egzersiz; `position`, `targetReps?`, `restSec?` (rutinden kopyalanır).
- **WorkoutSet**: `position`, `weightKg?`, `reps?`, `durationSec?`, `rpe?`, `completed`.
- **Routine** (`name`) + **RoutineExercise** (`position`, `targetSets`, `targetReps?`, `restSec?`).
- Antrenmanda veya rutinde kullanılan egzersiz silinmek istenince **arşivlenir**, değilse **silinir**; işlem sonucu `DELETED` / `ARCHIVED` olarak döner (UI ayrı mesaj gösterir).
- Görünen ad kuralı **domain'de tek yerde**: Türkçede `nameTr ?? name`, diğer dillerde `name`.

## §3 Veri kuralları
- ID'ler 64-bit tam sayı; zamanlar epoch milisaniye; enum'lar adıyla (`rawValue` = Android'deki `name`) saklanır.
- Çocuk tablolar (antrenman → egzersiz → set, rutin → rutin egzersizi) **CASCADE**; egzersiz referansları **RESTRICT**.
- Sıra kolonu `position` (`order` SQL'de ayrılmış); sona ekleme `max + 1`.
- Listeler ada göre büyük/küçük harf duyarsız (NOCASE) sıralı; Türkçe görünen ada göre sıralama UI'ın işi (locale'e duyarlı karşılaştırma).
- **Tek aktif antrenman**: DB'de `finishedAt = nil`; uygulama öldürülse de sürer.
- Şema geçmişi (Android): v1 6 tablo → v2 `workout.name`, `workout_exercise.target_reps`, `workout_exercise.rest_sec` → v3 `health_sync_queue`. `[iOS]` Yeni projede şema adım adım aynı sırayla migration olarak büyür (her adım kendi migration'ı + migration testi); Android sürüm numaralarına uymak zorunlu değil.
- Çoklu yazma gerektiren işlemler tek transaction'da (bkz. §5 rutinden başlatma, §6 geri al, §8 kuyruk).

## §4 Egzersiz kütüphanesi
- **Seed**: 64 hazır egzersiz (`docs/reference/android/exercises.json`: `name`, `nameTr`, `muscleGroup`, `equipment`, `type`). İlk kurulumda veritabanı oluşturulurken **tek transaction'da** yüklenir; ikinci açılışta tekrar eklenmez (ekstra bayrak yok, oluşturma anına bağlı).
- Arama `name` + `nameTr` içinde; büyük/küçük harf ve Türkçe **I/ı/İ/i** duyarsız.
- Kas grubu filtresi **tek seçim** (chip); arama ve filtre birlikte çalışır.
- Liste kas grubuna göre gruplu; grup içi sıralama locale'e duyarlı (`Collator` ↔ `[iOS]` `localizedStandardCompare`/`Locale` ile karşılaştırma).
- Boş durumlar: hiç sonuç yok / filtreyle sonuç yok.
- **Özel egzersiz** ekle/düzenle/sil (düzenleme/silme yalnız özel egzersizlerde): ad kırpılır, boş olamaz, **en fazla 50 karakter**, mevcut herhangi bir `name`/`nameTr` ile aynı olamaz; bir alan değişince yalnızca o alanın hatası temizlenir. Silme onay ister; arşivlenince ayrı mesaj.
- Aynı mesaj art arda gelirse ikincisi de gösterilmeli (mesajlara benzersiz id; Android'de bu hata Adım 10'da düzeltildi).

## §5 Aktif antrenman
- Use case'ler: Start, ObserveActive, AddExercises, CompleteSet, Finish, Discard (+ Adım 05'te StartFromRoutine). Tek repository çağrılı işler (değer güncelleme, set ekleme/silme, egzersiz çıkarma) için use case yok; ViewModel repository'yi doğrudan kullanır. Zaman enjekte edilen saatten.
- Egzersiz seçici **çoklu seçimli**; sonucu çağırana döner. Aynı seçici rutin editöründe de kullanılır. Aynı egzersiz bir antrenmana iki kez eklenebilir.
- Yeni set **boş** açılır; her set satırında ipucu gösterilir:
  - İpucu = önceki bitmiş antrenmanda aynı egzersizin **aynı sıradaki tamamlanmış seti**; yoksa **üstteki setin** girilen değerleri.
  - Boş `reps`, `targetReps` ile dolar; hiçbir kaynak yoksa yalnızca `reps = targetReps`.
  - "Önceki" sütunu süreyi `m:ss` gösterir.
- Tike basınca boş alanlar **alan bazında** ipucundan dolar ("ekranda ne görünüyorsa o kaydedilir").
- Girdi: ağırlıkta `,` ve `.` kabul, en fazla 2 ondalık; süre alanı saniye ("1:30" da ayrıştırılır). **Her değişiklik hemen DB'ye yazılır.**
- **Bitir** her zaman onay sorar. Tamamlanmamış setler uyarıyla silinir, setsiz egzersiz çıkar; hiç tamamlanmış set yoksa bitirilmez, iptal önerilir. İptal de onay sorar.
- Bitir/iptal yarışında antrenman bulunamazsa (`NOT_FOUND`) mesaj ve "rutin olarak kaydet" seçeneği gösterilmez; çökme yok.
- **Dinlenme sayacı**: set tamamlanınca otomatik başlar; süre `workoutExercise.restSec ?? ayarlardaki varsayılan (90 sn)`; 0 = dinlenme yok. ±15 sn ayarlanır, atlanabilir. Uygulama düzeyinde üst banner (her ekranda görünür). Ön planda sıfıra gelince titreşim. Finish/Discard sayacı durdurur.
- Arka planda sayaç bitince **bildirim**; ön plandaysa bildirim gösterilmez. Bildirim izni ilk "Antrenman başlat"ta istenir.
  - `[iOS]` Bitiş zamanına `UNTimeIntervalNotificationTrigger` ile yerel bildirim planlanır (exact alarm kavramı yok); sayaç bitiş `Date`'inden hesaplanır, böylece askıya alınma sayacı bozmaz. Ön planda bildirimi bastırmak için `UNUserNotificationCenterDelegate.willPresent` boş seçenek döner. Sayaç başladığında/atlandığında/±15'te bekleyen bildirim yeniden planlanır veya kaldırılır. Titreşim: `UIImpactFeedbackGenerator`/`sensoryFeedback`.
  - Android'de sayaç bellek içindeydi (süreç ölünce kaybolur). `[iOS]` Aynı kabul geçerli; bitiş zamanını kalıcılaştırmak BACKLOG'da.
- Antrenman adı rutinden gelir (§6); not Geçmiş'te düzenlenir.
- Aktif antrenmanda yazma hatası olursa genel hata mesajı gösterilir.

## §6 Rutinler
- Rutinler Antrenman sekmesinin başlat ekranında **kart** olarak; "Antrenman başlat" (boş) butonu da orada.
- Editör ayrı ekran (yeni rutin = id yok). Egzersiz seç (§5 seçici), **sürükle-bırak** ile sırala; VoiceOver için "yukarı/aşağı taşı" eylemleri.
- Değer aralıkları: hedef set **1..10 (varsayılan 3)**; tekrar boş veya **1..100** (DURATION egzersizlerinde tekrar alanı yok); dinlenme boş veya **0..600 sn** (0 = dinlenme yok).
- Ad: kırpılmış, boş değil, ≤ 50 karakter; aynı ad serbest. Kaydedilmemiş değişiklik varken geri çıkışta onay.
- Sıralama kalıcı.
- **Rutinden başlat**: rutinin **adı**, egzersizleri, set sayısı kadar boş set, hedef tekrar ve dinlenme antrenmana **kopyalanır** (antrenman rutine bağlı tutulmaz — `routineId` yok). Tek transaction. Rutin bulunamazsa sessizce hiçbir şey yapılmaz.
- **Rutin olarak kaydet**: antrenman bitince "Antrenman kaydedildi" mesajındaki eylemle → ad diyaloğu; `targetSets` = set sayısı, `targetReps` = ilk setin tekrarı. Geçmiş detay menüsünde de var. (Android'de iki diyalog neredeyse aynıydı → iOS'ta baştan tek bileşen.)

## §7 Geçmiş ve detay
- Aylık **takvim** (antrenman olan günler işaretli) + liste. Haftanın ilk günü locale'den. Ay sınırları yerel saat diliminde yarı açık aralık `[ayın 1'i 00:00, sonraki ayın 1'i 00:00)`. Takvim özel yazılır.
- Liste sırası: başlangıç zamanı azalan, eşitlikte id azalan (Android'de eksik kalan ikincil sıralama iOS'ta baştan).
- Detay: egzersizler, setler, **süre**, **toplam hacim**.
- **Hacim** = Σ(ağırlık × tekrar), yalnızca **tamamlanmış** ve iki değeri de dolu setler (BODYWEIGHT'te ek ağırlıkla; DURATION 0). Hacim 0 ise listede gizli, detayda "—".
- **Sil → geri al**: hemen silinir; Geçmiş ViewModel'i silinen antrenmanın kopyasını tutar; "Geri al" aynı id'lerle tek transaction'da geri yükler. Geri alma **yalnızca Geçmiş ekranı görünürken** geçerli: ekrandan ayrılınca (başka sekme, detay, arka plan) silme kalıcı olur. Mesaj olayları ait oldukları mesajı taşır. Detay ekranı kendisi silmez; silme isteğini Geçmiş'e iletir.
  - `[iOS]` Snackbar yerine eylemli alt "toast"/banner bileşeni; "ekran görünmez oldu" = `onDisappear` + `scenePhase != .active`.
- **Düzenleme**: ad, not ve setler (değer, set ekle/sil, egzersiz çıkar). **Egzersiz ekleme ve tarih/saat değiştirme yok** (BACKLOG). Kaydet/İptal; değerler kaydedilene kadar yalnızca ViewModel'de (aktif antrenmandan farklı olarak her tuşta yazılmaz). Kaydederken setsiz egzersizler çıkarılır, sıralar yeniden numaralanır, ad/not kırpılır (boş → `nil`).
- ViewModel yazma hataları genel hata mesajına çevrilir.

## §8 İlerleme ve kişisel rekorlar
- **Özet kartları**: bu hafta antrenman sayısı, bu hafta hacim, haftalık seri.
- **Haftalık seri** = arka arkaya en az **N farklı günde** antrenman yapılan hafta sayısı (N = ayar, varsayılan **4**, aralık 1–7). Aynı gün iki antrenman tek gün sayılır; içinde bulunulan hafta henüz N'e ulaşmadıysa seriyi bozmaz.
- **Tahmini 1RM** (Epley): `w × (1 + r/30)`; `r == 1` ise `w`.
- **Rekorlar** (yalnız WEIGHT_REPS, tüm zamanlar): en ağır set (HEAVIEST_WEIGHT), tahmini 1RM (ESTIMATED_ONE_REP_MAX), tek antrenmandaki en yüksek egzersiz hacmi (WORKOUT_VOLUME). İlk kez yapılan egzersiz ve **eşitlik rekor değildir**; karşılaştırma epsilon toleranslı (`RECORD_EPSILON_KG`; kayan nokta eşitliği Android'de kritik bulguydu).
- Antrenman bitince yeni rekor tespiti: **kutlama animasyonu yalnızca 1RM rekorunda**; rozetler kırılan tüm rekorları listeler; önce kutlama, sonra "Antrenman kaydedildi" mesajı. Konfeti özel çizim; Reduce Motion açıksa yok.
- **Grafikler**: son **12 hafta** haftalık hacim (bar); egzersiz seçip **1RM serisi** (çizgi; antrenman başına en iyi set), aralık **1A / 3A / 1Y / Tümü** (`startDate(today)`: 1 ay, 3 ay, 1 yıl önce; Tümü = sınırsız).
- Hesaplar **domain'de, saf kodla, bellekte** (bitmiş antrenmanların gözlenen listesi üzerinden; kişisel ölçek yeterli).
- Boş veriyle çökme yok, anlamlı boş durum.
- **Sayı biçimi tek kaynaktan**: ağırlık ≤ 2 ondalık, tahmini 1RM ≤ 1 ondalık, hacim tam sayı; yuvarlama HALF_UP. Rekor etiketleri tek eşleme fonksiyonundan.
- **Debug örnek veri** (yalnızca debug build, Ayarlar'da): "Örnek veri üret" mevcut antrenman ve rutinleri silip **sabit seed'li 12 haftalık** veri yazar (**40 antrenman, Push/Pull/Legs** rutinleri); "Tüm verileri sil". README ekran görüntüleri bununla alınır. `[iOS]` `#if DEBUG` ile; release derlemesinde kod yok.

## §9 Sağlık senkronu (Android: Health Connect → `[iOS]` HealthKit)
- Varsayılan **kapalı**; Ayarlar'daki anahtarla açılır. Açılınca **tüm bitmiş antrenmanlar** gönderilir. Kapatınca sağlık uygulamasındaki kayıtlar **silinmez**.
- Geçmişteki **düzenleme, silme ve geri alma** sağlık verisine yansır.
- Yalnızca **yazma** izni; okuma yok.
- **Eşleme**: antrenman başına tek oturum. Android: `ExerciseSessionRecord` (STRENGTH_TRAINING, title = ad (boşsa null), notes = not, manual entry, `clientRecordId = "workout-<id>"`, `clientRecordVersion` = kuyruk version'ı). Set/segment yazılmaz.
  - `[iOS]` `HKWorkout` (`.traditionalStrengthTraining`), `HKMetadataKeySyncIdentifier = "workout-<id>"`, `HKMetadataKeySyncVersion` = kuyruk version'ı (HealthKit aynı sync id'li eski kaydı daha yüksek version'la kendisi değiştirir), `HKMetadataKeyWasUserEntered = true`, `HKMetadataKeyTimeZone` = senkron anındaki sistem saat dilimi; ad ve not uygulamaya özel metadata anahtarlarında. Silme: aynı sync id'li kendi örneklerimizi silme.
- Saat dilimi saklanmaz, senkron anındaki sistem saat diliminden alınır. `finishedAt <= startedAt` ise oturum bitişi `startedAt + 1 sn`.
- **Kalıcı kuyruk (outbox)**: `health_sync_queue(workout_id PK, version)`, workout'a FK **yok** (silinenin satırı kalır). Repository bitir / düzenle / sil (bitmişse) / geri yükle yollarında **aynı transaction'da** kuyruğa ekler — **senkron kapalıyken de** (sonradan açılınca silmeler de yansısın). Aktif antrenmanın set işlemleri ve iptali kuyruğa girmez.
- **İşleyici**: kuyruğu okur; antrenman yoksa sağlıktan siler, bitmişse upsert eder; başarıda `deleteIfVersion` (işlem sırasında yeniden eklenmiş satır kalır). Version = `max(şimdi ms, eski + 1)`. Sistem saati geri alınırsa senkronlanmış antrenmanın sonraki düzenlemesi yok sayılabilir — **bilerek kabul edildi**. Senkronu açmak tüm bitmişleri yeniden kuyruğa alır (uygulama içi "İzin ver" de bunu çağırır → tam yeniden senkron, idempotent).
- **Tetik**: uygulama düzeyinde tek çalıştırıcı; açılışta (senkron açıksa), kapalı→açık geçişinde ve kuyruğa yeni giriş gelince çalışır. "Senkronlandı" işaretlemesi tetik değildir (döngü yok). Başarısız giriş bir sonraki tetikte denenir. Sağlık hataları kullanıcıya gösterilmez, loglanır (`[iOS]` `os.Logger`).
- **Ayarlar UI**: sağlık verisi cihazda desteklenmiyorsa bölüm **gizli**; açık ama izin yoksa "İzin gerekli" kartı; izin durumu uygulama her öne geldiğinde yenilenir. Açıklama metni ve izin gerekçesi.
  - Android'deki "Health Connect yüklü değil → Play Store'dan yükle" durumu `[iOS]`'ta yok (Sağlık sistemle gelir; desteklenmiyorsa bölüm gizli). Android'in izin gerekçesi aktivitesi `[iOS]`'ta `Info.plist` `NSHealthUpdateUsageDescription` metni.
  - `[iOS]` iOS yazma iznini sorgulatır (`authorizationStatus(for:)`: notDetermined / sharingDenied / sharingAuthorized); reddedilince kart Ayarlar > Sağlık'a yönlendirir.
- İzin reddedilince uygulama çalışmaya devam eder.

## §10 Ayarlar
- **Ayar modeli** domain'de (`UserSettings` + `SettingsRepository`); bozuk/eksik alan tek tek varsayılana düşer, aralık dışı değerler sınırlara çekilir (coerce). Sağlık senkron anahtarı ayrı depoda.
- **Birim** kg/lb (varsayılan kg; bölgeye göre otomatik lb yok). `1 lb = 0.45359237 kg` (tam). Girişte değer seçili birimde ayrıştırılıp kg saklanır. Birim/dil değişimi yalnızca alan metnini yeniden yazar, DB'ye yazmaz (**kayma yok**: 135 lb → 61.23496995 kg → "135"). Geçmiş düzenlemede metin, saklanan değerin biçimine eşitse kg aynen korunur. lb seçilince **tüm ekranlar** lb gösterir.
- **Tema**: Sistem / Açık / Koyu. Android'de ek olarak dinamik renk (Android 12+, varsayılan açık) vardı → `[iOS]` karşılığı yok, ayar gösterilmez. Ayarlar okunana kadar yanlış temada çizim yok (açılışta tema yanıp sönmez).
- **Uygulama dili**: Sistem / Türkçe / English. Dil değişince adlar, sıralama, tarih/hafta başlangıcı ve sayılar **uygulama yeniden başlamadan** güncellenir (tek reaktif locale kaynağı).
  - `[iOS]` Karar (2026-12-06): iOS'un uygulama başına dil ayarı (Ayarlar > Fitness Log > Dil); uygulama içindeki satır oraya götürür, uygulama içi seçici yok. Dil değişince iOS uygulamayı yeniden başlatır; "yeniden başlatmadan güncelleme" kuralı bu yüzden iOS'ta kendiliğinden sağlanır, yine de tüm metin/sıralama/tarih tek locale kaynağından okunur.
- **Varsayılan dinlenme**: Kapalı / 30 / 45 / 60 / 90 / 120 / 150 / 180 / 240 / 300 sn (varsayılan 90). Rutindeki egzersiz dinlenmesi önceliklidir.
- **Haftalık seri hedefi**: 1–7 gün (varsayılan 4).
- **Hatırlatıcı**: seçilen günlerde, varsayılan **18:00**; gün seçilmeden açılırsa bugün seçilir. O gün antrenman **başlatıldıysa** bildirim atlanır. Saat dilimi/saat değişince yeniden planlanır; DST'ye dayanıklı saf `nextReminderAt(now, zone, settings)` hesabı. Ayrı bildirim kategorisi. Açarken bildirim izni istenir; izin yoksa sessizce atlanır.
  - `[iOS]` Kod bildirim anında çalışamaz; bu yüzden önümüzdeki günler için tekil (tekrarsız) bildirimler planlanır ve uygulama açılışında / ayar değişiminde / saat dilimi değişiminde (`NSSystemTimeZoneDidChange`) yeniden kurulur; antrenman başlatılınca **o günün** bekleyen hatırlatıcısı kaldırılır. Planlama penceresi Adım 09'da kararlaştırılır (iOS bekleyen bildirim sınırı 64).
- **CSV dışa aktarma**: standart — UTF-8 BOM, `,` ayraç, `.` ondalık, CRLF, RFC 4180 tırnaklama, **set başına satır**, ağırlık kg, İngilizce sabit başlık. Yalnızca bitmiş antrenman + tamamlanmış set; sıra başlangıç zamanı sonra id. Egzersiz adı uygulama dilinde (§2 görünen ad kuralı). Sayılar locale'siz, gruplamasız, ≤ 3 ondalık. **Formül enjeksiyonu koruması**: `= + - @ tab CR` ile başlayan metin hücresine `'` öneki. 0 antrenmanda yalnızca başlık yazılır ve kullanıcıya bilgi verilir. Türkçe bölge ayarlı Excel'de çift tıklayınca tek sütun açılabilir → README'de "Veri > Metinden/CSV'den" notu.
  - `[iOS]` Dosya `fileExporter` (veya `ShareLink`) ile kullanıcıya kaydettirilir; yazma arka planda.
- **Hakkında**: sürüm, GitHub linki, açık kaynak lisansları. Android: AboutLibraries. `[iOS]` Kullanılan SPM paketlerinin lisansları uygulama içi ekranda (Adım 09'da yöntem kararı).

## §11 UI kalitesi ve cila
- Boş durumlar, yükleme durumları, ekran geçiş animasyonları; uygulama ikonu ve açılış ekranı (Android: adaptive ikon + splash; hatırlatıcı için ayrı bildirim ikonu).
- Geniş ekranda (iPad / yatay) içerik **en fazla 720 pt genişlikte ve ortalı**; geniş önizlemeler (tablet + yatay telefon).
- Yazma hataları genel hata mesajına döner.
- Birden fazla özelliğin kullandığı parçalar ortak bileşen modülünde (Android'de sonradan taşındı: set tablosu, set girişi ve biçimi, rutin adı doğrulaması, ağırlık etiketleri, içerik düzeni, içerik durumları) → `[iOS]` baştan `UI/Components`.
- Metin alanının sahibi ViewModel'dir ve **senkron** tutulur; değer asenkron bir akıştan geri beslenmez (Android'de hızlı yazımda harf karışması hatası: "press" → "pessr"). Birim/dil değişimi alan metnini yeniden yazar ama bu yazım kullanıcı düzenlemesi olarak geri bildirilmez; imleç korunur. Alan filtreleri (sayı alanı, ad/not uzunluğu) girişte uygulanır.
- Erişilebilirlik ve 8 pt grid; her ekranda light + dark önizleme.
- Ekran görüntüleri **İngilizce**, `docs/media/NN-*.png` adlandırması, 1200 px yüksekliğe küçültülmüş; README'de en az 4 görüntü + 1 GIF (kayıt → set → bitir → kutlama akışı).
- README **İngilizce**.
