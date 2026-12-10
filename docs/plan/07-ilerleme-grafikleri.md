# Adım 07 — İlerleme grafikleri ve kişisel rekorlar

**Proje:** Fitness Log iOS · **Bağımlılık:** Adım 06 · **Tahmini süre:** 1.5 gün
**Android karşılığı:** `docs/reference/android/plan/07-ilerleme-grafikleri.md` · **Spec:** §8

## Hedef
Portfolyonun en göz alıcı ekranı: egzersiz bazlı ilerleme grafikleri ve kişisel rekorlar.

## Görevler
Gruplar sırayla yürür (A → B → C). Aynı gruptaki görevler paralel ajanlara verilebilir.

### Grup A (tek görev)
- [x] **T1** · `ios-architect` — Domain hesapları (saf Swift, bellekte): tahmini 1RM (Epley, `r == 1 → w`), egzersiz başına rekorlar (en ağır set / en yüksek 1RM / tek antrenmanda en yüksek hacim; epsilon toleranslı, ilk kez ve eşitlik rekor değil), yeni rekor tespiti, son 12 hafta haftalık hacim, haftalık seri (N gün hedefi, varsayılan 4), 1RM serisi (antrenman başına en iyi; `ProgressRange` 1A/3A/1Y/Tümü). Ortak sayı biçimleyici (ağırlık ≤2, e1RM ≤1, hacim tam; HALF_UP).

### Grup B (paralel çalışabilir)
- [x] **T2** · `swiftui-ui` — İlerleme ekranı: özet kartları (bu hafta antrenman, hacim, seri), Swift Charts haftalık hacim bar grafiği, egzersiz seçip 1RM çizgi grafiği (**gerçek zaman ekseni** — Android'de index tabanlıydı, backlog'daydı; Swift Charts'ta doğal), rekorlar listesi, boş durumlar.
- [x] **T3** · `swiftui-ui` — Antrenman bitince: yalnızca 1RM rekorunda kutlama (özel konfeti çizimi, Reduce Motion'da yok), kırılan tüm rekorlar için rozetler, ardından "Antrenman kaydedildi" mesajı.
- [x] **T4** · `ios-test` — 1RM, rekor tespiti (epsilon, ilk kez, eşitlik), seri (boş veri, aynı gün iki antrenman, içinde bulunulan hafta), haftalık hacim, aralık başlangıçları ve boş veri ekran testleri.

### Grup C (tek görev)
- [x] **T5** · `data-layer` — Debug örnek veri üretici (`#if DEBUG`, Ayarlar'da "Örnek veri üret / Tüm verileri sil"): mevcut antrenman ve rutinleri silip sabit seed'li 12 haftalık veri (40 antrenman, Push/Pull/Legs) yazar. CI'da release derlemesi de koşar (debug kodu release'e sızmasın).

### Kapanış
- [x] **T6** · `code-reviewer` — Adımın diff'ini incele; kritik bulgular ilgili ajana düzelttirilir.

## Kabul kriterleri
- [x] Grafikler boş veri ile çökmüyor ve anlamlı boş durum gösteriyor
- [x] Rekor tespiti testlerle doğrulanmış (kayan nokta eşitliği dahil)
- [x] Ekran görüntüsü/GIF `docs/media/07-*` altında (örnek veriyle)
- [x] Lint, test ve build yeşil (yerelde ve CI'da)
- [x] `docs/PROGRESS.md` güncellendi

## Şefe notlar
- Android review bulguları: kayan nokta eşitliği (kritik), rekor kartında yanlış yuvarlama, boş veri ekran testleri.
