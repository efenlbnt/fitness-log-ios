# Fitness Log iOS — Backlog

Kapsam dışı ama ileride yapılabilecek fikirler. Android backlog'undan taşınanlar **(A)** ile işaretli; Android'e özgü olup iOS'ta geçersiz olanlar ve baştan uygulananlar `ANDROID-PARITY.md` §4'te.

## Ürün
- Apple Watch eşlik uygulaması (Android: Wear OS) (A)
- iCloud/CloudKit ile yedekleme ve cihazlar arası senkron (Android: Firebase/Supabase) (A)
- Plaka hesaplayıcı (barbell plate calculator) (A)
- Süperset ve drop set desteği (A)
- RESISTANCE_BAND ekipmanlı hazır egzersizler (seed'de yok) (A)
- Süre girişi için dk/sn ayrı alanlar (A)
- Tamamlanmış seti olan egzersizi antrenmandan çıkarırken onay (A)
- Rutin egzersizi için hedef süre (DURATION egzersizleri; şu an yalnızca set sayısı) (A)
- Rutin editöründe kaydedilmemiş değişikliklerin süreç ölümünde korunması (state restoration) (A)
- Geçmişte düzenlemede egzersiz ekleme ve antrenman tarih/saatini değiştirme (A)
- BODYWEIGHT_REPS (en çok tekrar) ve DURATION (en uzun süre) egzersizleri için rekorlar ve ilerleme grafiği (A)
- 1RM grafiğinde veri değişince animasyon (A)
- Rekor rozetinde yeni ve önceki değer biçimlenince aynı görünüyorsa (ör. 1RM 1 ondalıkta eşit) rozeti gizleme veya daha fazla ondalık gösterme
- Kutlamada başarı titreşimi (`sensoryFeedback(.success)`)
- İlerleme özetinde "bugün"ün gece yarısı/hafta dönümünde yeniden hesaplanması (A)
- Antrenmanın yapıldığı saat dilimini saklama (sağlık verisindeki offset ve seyahat için) (A)
- CSV'de gece yarısını geçen antrenman için bitiş tarihi sütunu (A)
- Hatırlatıcı açıkken bildirim izni sistemden kaldırılırsa Ayarlar'da uyarı (A)
- Hatırlatıcıyı uygulama öne geldiğinde de yeniden kurma (14 günlük pencere daha sık tazelensin; izin sistem Ayarları'ndan sonradan verilirse hemen planlansın)
- Bugünün bitmiş antrenmanı Geçmiş'ten silinince bugünün hatırlatıcısını hemen geri getirme (şimdi bir sonraki tetikte: açılış, ayar veya saat değişimi; Android bildirim anında kontrol ediyordu)
- Aktif antrenmanda yazma hatası olursa iyimser set durumunun geri döndürülmesi (A)
- iPad'de kenar çubuğuna dönüşen sekmeler (`sidebarAdaptable`), detayda sekme çubuğunu gizleme (Android: NavigationRail) (A)
- Dinlenme sayacının bitiş zamanını kalıcılaştırma (uygulama öldürülse de sürsün)

- İncelenecek (Adım 08'de elle denemede görüldü, kök neden bulunmadı): Ayarlar'da örnek veri üretip Sağlık uygulamasına gidip dönünce Antrenman sekmesinde bir kez "Henüz rutin yok" görüldü; antrenman bitirince rutinler göründü. Gözlem kodu (`observeRoutines`, `.task`) doğru görünüyor. Adım 10'da yeniden üretilemedi (bellek içi DB ile 5 senaryo: arka plana alma, Sağlık'a gidip dönme, iki kez üretme). Aday neden (kanıtsız): gözlem okuma hatasında sessizce bitiyor ve liste `.task` yeniden başlayana kadar eskimiş kalıyor; gerçek uygulama `DatabasePool`, testler `DatabaseQueue` kullanıyor. Adım 10'da bu dala `Logger` hata logu eklendi (kategori `WorkoutStart`); tekrar görülürse Console'dan neden okunup gerekirse ReminderRunner'daki gibi yeniden deneme eklenecek

## HealthKit
- Uygulama ön plana dönünce senkron tetiği (A)
- Ayarlar'da "Sağlık'ta verileri yönet" bağlantısı (A)
- Set/egzersiz ayrıntıları (workout events/activities), kalori ve hacim gibi ek veriler (A)
- İzin Sağlık uygulamasından verilip Ayarlar dışında bir sekmeye dönülünce kuyruğun hemen senkronlanması (şu an Ayarlar açılınca veya sonraki kuyruk girişinde) — ön plana dönüş tetiğiyle birlikte çözülür
- Ayarlar'daki Sağlık bölümü için XCUITest (izin kartı dahil; şimdilik ViewModel testleri + elle uçtan uca)
- `SyncHealth` tek değerlik okumaları için gözlem yerine tek seferlik `isEnabled()` / `workout(id:)` (sadeleştirme); aynı desen `HasWorkoutOnDate` ve `ExportWorkoutsCsv`'de
- CSV'nin `Data`'sının da arka planda üretilmesi ve `WorkoutCsvExport`'ta metin + veri çift kopyasının kaldırılması (kişisel ölçekte etkisiz)

## iOS'a özgü fikirler
- Erişilebilirlik boyutlarında set satırında VoiceOver sırası "önceki, tamamla, ağırlık, tekrar" (tik ilk satırda); alanlar önce okunacak şekilde sıralama
- Erişilebilirlik boyutlarında set tablosu başlığında "Önceki" sütun başlığı yok
- Dinlenme sayacı için Live Activity + Dynamic Island
- Widget'lar (haftalık seri, son antrenman) ve Kontrol Merkezi kontrolü
- App Intents / Siri Kısayolları ("antrenman başlat", "rutin başlat")
- Spotlight'ta egzersiz/rutin arama

## Altyapı
- CI'da hata durumunda `.xcresult` paketini artifact olarak yükleme (A)
- `(parent_id, position)` unique index'i (migration ile) (A)
- CI'a `actionlint` (A)
- XCUITest ortak yardımcı dosyası (`waitFor`, `selectInPicker`, `typeNumber` üç test sınıfında kopya)
- Preview örnek verisinde sabit egzersiz indeksleri yerine ada göre arama
- Üçüncü taraf GitHub Action'larını commit SHA ile sabitleme (A)
- Release zip'indeki entitlement kontrolü `lipo -thin arm64` ile fat ikili varsayıyor; tek mimariye geçilirse `lipo -archs` ile dallan
- `ScriptedRoutineRepository` test yardımcısını `WorkoutTestSupport.swift`'e taşı (iki test dosyası kullanıyor)
- Release iş akışı: tag'in main üzerinde olması şartı, aynı tag yeniden çalışınca `--clobber`, build numarası artış kontrolü (A)
