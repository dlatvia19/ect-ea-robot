# EnigmaSMC EA v1.28 — SUPER (SMC + Supply & Demand + JPN225 ideas + audit fixes)

Smart Money Concept + Supply & Demand + Volume Profile EA for a **$10 cent account** (balance ≈ 1,000 USC), controlled from Telegram, with an on-chart dashboard.

> **Honest warning first.** No EA guarantees profit — and no EA guarantees DAILY profit. This EA is deliberately picky: it only trades on a confluence score ≥ 6/8 (5/7 when Supply & Demand is off), and **taking zero trades on a day with no setup is correct behaviour**. Its target is positive expectancy over MANY trades, proven only by backtest — never a promise. Test it on demo, then on cent with the smallest risk, and backtest it in the Strategy Tester before you let it trade real money. Past signals from the Telegram bot do not predict this EA's results.

## What it does

- **Timeframes (per mode, v1.12 — tidak berubah di v1.13):** Intraday (default) = H1 bias, M15 entries; Scalping = M15 bias, M5 entries; Santai (v1.26) = M15 bias + M5 setup + M1 retest. Attach it to any chart — it trades that chart's symbol (`_Symbol`), so it works on EURUSD and XAUUSD. All distances use ATR/points, never hard-coded pip values (gold would break otherwise). Mode dipilih manual di website (/ea) dan dikirim ke EA lewat bridge — 1 mode per member, berlaku untuk semua instance EA-nya.
- **Modes (v1.12; jadi 4 mode di v1.26) — parameter per mode** (logika SMC + semua guard tetap sama di semua mode skor; Santai tanpa skor — lihat v1.26):

  | Mode | Bias + entry | SL | TP | Breakeven | Maks trade/hari |
  |---|---|---|---|---|---|
  | Intraday (default = v1.11) | H1 + M15 | 1.5× ATR (cap 3×) | SL × 1.5R | +1R | 3 |
  | Scalping | M15 + M5 | 0.7× ATR (cap 1.5×) | 1.0× ATR (= SL × 1.43R) | +0.7R | 10 |
  | Intraday Quick (v1.25) | H1 + M15 | 1.5× ATR (cap 3×) | SL × 1.5R | +1R | 3 |
  | Santai (v1.26) | M15 + M5 + retest M1 | 0.7× ATR (cap 1.5×) | 1.0× ATR (= SL × 1.43R) | +0.7R | 10 |

  **Swing DITUNDA (v1.19, permintaan user 2026-12-04):** EA punya 4 mode — Scalping + Intraday + Intraday Quick + Santai. Mode Swing (bias H4 + entry H1, SL 1.0× ATR, TP 2.5R, maks 2 trade/hari) dihapus dari tabel mode, validasi mode, dan picker website. Perintah bridge `{"action":"mode","mode":"swing"}` diabaikan + dicatat di log Experts (mode aktif tidak berubah, EA tidak crash). Swing bisa kembali nanti kalau user minta.

  SL selalu dilebarkan oleh struktur (sweep/order block) bila itu lebih lebar, sampai cap. Mode awal saat EA dipasang diatur input `InpDefaultMode` (default `intraday`); ganti mode dari website kapan saja — EA menerapkannya saat polling berikutnya (maks ~30 detik), membuang setup lama dari timeframe sebelumnya, dan memberitahu lewat Telegram. **Catatan jujur:** brief awal menulis intraday "SL 1×ATR", tapi kode v1.11 memakai SL dasar 1.5×ATR — v1.12 mempertahankan 1.5×ATR untuk intraday supaya perilaku default identik dengan v1.11.
- **Strategy (confluence score, 8 points):** Bias (EMA50, timeframe mode) +1, BOS +1, liquidity sweep +1, order-block retest +1, FVG +1, volume confirmation +1, Volume Profile POC/Value Area confluence +1, **fresh Supply & Demand zone +1**. **Enter only at score ≥ 6/8, in the bias direction.** Long and short are symmetric. (v1.20: klaim "CHoCH" dihapus — hanya BOS yang diimplementasikan; skor tidak berubah.)
- **Supply & Demand (v1.13) — kualitas di atas kuantitas:** zona demand = rally-base-rally, zona supply = drop-base-drop, dihitung dari bar tertutup saja (no repaint). Base = 3 bar rapat (range ≤ 0.6× ATR); bar rally menembus base dan harga menjauh ≥ 1.0× ATR. Zona SEGAR = harga belum pernah kembali ke zona sejak terbentuk (belum dites). **+1 skor** bila entry di dalam zona segar searah; **VETO** — setup gugur bila ada zona segar lawan di antara entry dan TP (long ke supply segar, short ke demand segar). Tujuannya: lebih sedikit entry, tapi yang masuk lebih berkualitas — memotong reversal yang kena SL. Order Block yang sudah ada TIDAK diduplikasi (OB adalah bentuk S&D versi SMC). Bila S&D dimatikan (`InpUseSupplyDemand=false`), skor kembali /7 dan ambang 5 — sama persis seperti v1.12.
- **Risk:** target 1% of balance per trade, lot computed from SL distance, min 0.01 / max 0.30 lots on cent (v1.27 — dulu max 0.05, menahan sizing di bawah target 1%). SL = structure beyond the sweep/order block, or the mode's SL-ATR multiple (intraday 1.5×, scalping 0.7×), whichever is wider, capped at the mode's cap. TP = mode's multiple of risk (intraday 1.5R, scalping 1.0× ATR). Optional breakeven at +R of the mode. Max 1 open position per symbol, max trades/day per mode (intraday 3, scalping 10), daily loss limit 3% of equity — the EA stops for the day and tells you on Telegram. **No martingale, no grid, no hedging, no averaging down.**
- **Filters:** max spread, London/New York session hours (GMT, configurable). **Plus adaptive filters (v1.10):** ADX (timeframe bias) — skip kalau pasar ranging/choppy (ADX < 20); ATR vs rata-ratanya — skip kalau pasar terlalu mati (ATR < 0,6× rata-rata) atau meledak (ATR > 1,8× rata-rata); **veto bias** — setup yang melawan bias tidak pernah lolos, berapa pun skornya; **no-chase** — skip kalau harga sudah lari > 0,5 ATR dari close bar sinyal; dan setup harus **re-validasi di bar tertutup terakhir** — sinyal dari bar lama yang sudah tidak valid tidak bisa di-entry. Setiap penolakan entry ditulis alasannya di dashboard ("SKIP: ...") dan di log Experts, jadi lu tahu kenapa EA diam. No news API is used, and the EA evaluates on every tick but only ever uses closed bars for signals.
- **Telegram:** `/start` enables trading, `/stop` disables new entries (open positions are kept and still managed), `/status` sends a dashboard snapshot, `/close` closes the EA's open position. It messages you on start/stop, setup found, entry, TP hit, SL hit, and daily-limit reached. It only manages its own trades (magic number `20261123`).
- **Dashboard (panel TW-style, v1.18 — jarak dilebarin lagi + label " :" + spread pips + BUY/SELL):** panel slate terang di kiri atas chart (380×758 px, warna `C'30,41,59'` — jelas lebih terang dari chart hitam — + border `C'100,116,139'`, semua objek ber-prefix `ENIGMA_DASH_*`, dihapus saat EA dilepas): header emas `E.C.T Engine V3` (font 10 **bold** `"Arial Bold"`), sub-header `<symbol> · <mode> (<bias>/<entry>)` (font 9), badge `TRADING ON` (hijau) / `TRADING OFF` (merah, font 9 **bold**), lalu 5 strip section biru gaya TW SNIPER HUNTER V2 (font 9 **bold**) — **STATUS** (State, Bias, Score sisi aktif saja), **ACCOUNT** (Balance, Equity, Free Margin, Floating P/L, Daily P/L), **TRADING** (Position, Trades Today x/max, Spread), **STATISTICS (SESSION)** (Total Trades, Wins, Win Rate — dihitung nyata dari deal yang tutup sejak EA dipasang, reset saat EA di-restart), **LAST EVENT** (2 baris) — plus baris pipeline di bawah (`ANALISA>EKSEKUSI>ENTRY>TP`, tahap aktif dalam `[brackets]`). Grid 2 kolom (label kiri | nilai kanan, font 8, jarak baris 30 px, nilai di x=180 — label panjang tidak nempel nilai; jarak vertikal dilebarin — header Y=10, sub Y=42, badge Y=68, strip pertama Y=102, celah antar-section +6 px vs v1.17 — supaya tidak ada teks yang kehimpit baris di atasnya walau di RDP display scaling ~200%, dihitung dengan model tinggi teks = font × 2,0 dan lebar kapital/angka 12 px/karakter di font 8); semua label pakai pemisah " :" (`Balance :`, `Spread :`, dst — sama di teks `/status` Telegram); nilai dipendekin (Score sisi aktif saja — tampil **BUY 5/8 / SELL 2/8**, bukan LONG/SHORT — Bias tanpa suffix, Balance tanpa USD, event max 30 karakter/baris); Spread tampil **live dalam pips** (`Melebar %.1f pips` — pip = 10 point di simbol 3/5 digit, jadi 6 pts EURUSD = 0.6 pips; bukan angka hardcode); angka P/L hijau/merah. Posisi panel diatur input `InpDashX` / `InpDashY` (default 6/6). Semua nilai nyata dari state EA/akun; nilai hanya ditulis ulang bila berubah (snapshot string — hemat CPU, tanpa flicker). `CreateDashboard()` selalu hapus dulu semua objek lama, jadi geometri v1.17/v1.16/v1.15/v1.14/v1.13 tidak pernah tertinggal. Teks `/status` di Telegram tetap ada (fungsi `DashboardText()` — label " :" dan BUY/SELL yang sama).
- **v1.18 = v1.17 trading logic unchanged — dashboard spacing/labels/spread-format change only.** Logika SMC + S&D, skor /8 ambang 6 (/7 ambang 5 bila S&D off), veto zona lawan, tabel mode, dan semua guard SAMA PERSIS dengan v1.13/v1.14/v1.15/v1.16/v1.17 — jadi hasil backtest v1.18 IDENTIK dengan v1.13/v1.14/v1.15/v1.16/v1.17, dan perbandingan v1.12-vs-v1.13 tetap berlaku (tes v1.18 di periode yang sama).
- **v1.20 — audit fixes (correctness release, bukan fitur baru).** Audit independen atas v1.19 menemukan 17 temuan + 4 low; setelah verifikasi baris-per-baris ke kode: **14 terkonfirmasi, 3 partial (dengan koreksi), 1 ditolak** (race `g_flatClosed` — trade call MQL5 sinkron, re-check sudah benar, TIDAK diubah), 4 low semua terkonfirmasi, + 6 temuan tambahan (M1–M6). **Semua yang terkonfirmasi diperbaiki di v1.20.** Yang paling fatal:
  - **#1 (KRITIS): array harga tidak series.** `CopyRates` ke array non-series menaruh bar TERTUA di indeks 0, padahal seluruh kode mengasumsikan `[0]`=bar berjalan, `[1]`=bar tertutup terakhir — bias/BOS/sweep/OB/FVG/S&D/ChaseOK/volume semua membaca bar kuno terbalik. **Semua angka backtest v1.11–v1.19 TIDAK mewakili strategi yang dimaksud** (menjelaskan backtest v1.12 yang "acak-acakan"). Fix: `ArraySetAsSeries(g_m15/g_h1, true)` di `OnInit` + `ArraySetAsSeries(bars, true)` di `RelVolumeEntry`. (Buffer indikator ATR/ADX/EMA via `CopyBuffer` sudah benar, tidak diubah.)
  - **#2 anggaran loss harian:** sebelumnya limit 3% hanya dicek SETELAH loss terealisasi — satu trade 0.01 lot di akun $10 bisa SL 20% sebelum limit "terdeteksi", dan posisi terbuka dibiarkan jalan. Sekarang TryEntry menolak trade bila risikonya melebihi sisa jatah loss hari ini, dan DailyCheck menutup posisi terbuka saat limit kena. **Koreksi v1.27:** klaim lama "cek anggaran ini bisa memblokir hampir semua trade di akun 1.000 USC" itu SALAH — matematika cent-nya 100× kebesaran. Risiko 1% tercapai di lot ~0,05 EURUSD, jadi cek anggaran hanya memblokir bila sisa jatah loss hari itu < risiko trade — itu memang fungsinya.
  - **#3 limit harian tidak lagi mematikan EA permanen:** `g_tradingEnabled = false` di DailyCheck dihapus — rollover hanya mereset `g_dailyLimitHit`, jadi di Strategy Tester EA tidak mati selamanya setelah hari pertama kena limit.
  - **#4 offset GMT eksplisit:** input baru `InpServerGMTOffset = 2` (Exness GMT+2 winter) + helper `GmtNow()`; sesi, flat, dan batas hari semua pakai jam yang sama. **WAJIB verifikasi di VPS** dengan Print `TimeCurrent` vs `TimeGMT`, sesuaikan bila beda.
  - **#5 OnTick diurut ulang:** DailyCheck/CheckClose/ManagePosition/ManageFlatRule jalan DULU sebelum `RefreshData()` — sebelumnya return dini saat data gagal membuat rollover, close, breakeven, dan flat ikut terlewat; + gerbang entry setelah jam flat + flat rule wrap-safe (momen flat = tengah malam GMT + jam flat; hanya posisi yang dibuka SEBELUM momen itu yang ditutup).
  - **#6/#7d volume sepi:** guard pembagi-nol di `RelVolumeEntry`; cache zona/volume di-reset saat ganti mode; **keputusan desain: bila filter volume sepi ON dan lolos, Vol point diberikan oleh filter itu sendiri** (RelVolume < maks = konfirmasi volume) — bukan volume di atas rata-rata yang justru bertabrakan dengan arti "sepi".
  - **#7 satu entry per bar + cooldown + cek broker:** `g_lastEntryBar`/`g_nextTry` — 1 entry per bar sinyal, jeda 30 detik setelah order gagal (sebelumnya re-entry tiap tick, sampai 10x di Scalping setelah SL); sebelum order dicek stops level broker, spread ≤ 20% SL, dan margin bebas via `OrderCalcMargin`; `trade.SetTypeFillingBySymbol(_Symbol)` di OnInit.
  - **#8 fraktal dari bar tertutup:** loop `LastSwingHigh/Low` mulai dari bar 3 (bukan 2 — bar 2 belum tentu tertutup penuh saat fraktal dibaca).
  - **#9 OB dari bar BOS:** cari dulu bar BOS (bar tertutup paling awal yang close-nya menembus swing), lalu OB = candle lawan terakhir SEBELUM bar BOS itu (bukan sebelum swing — itu zona basi).
  - **#10 FVG belum terisi + POC diskon/premium:** FVG hanya dihitung bila gap belum terisi (tidak ada bar lebih baru yang menembus batas jauh gap); POC long = harga di antara VAL–POC, short = POC–VAH (sebelumnya keduanya true setiap kali harga di VA). **Ambang skor tetap 6/8 untuk sekarang — perlu re-validasi lewat backtest (coba 5/8 vs 6/8) setelah fix ini.**
  - **#11 sweep vs swing lama:** swing acuan harus sudah ada SEBELUM bar penyapu (`from = i+3`); toleransi 2 point → 0.1 ATR.
  - **#12 SL dari sisi entry + buffer 0.1 ATR:** sebelumnya SL long diukur dari bid sehingga jatuh DI ATAS swing low sebesar spread (mudah kena stop hunt).
  - **#13 S&D:** (a) **leg-in diimplementasi** — kaki pertama rally/drop harus ada (bar di r+4..r+10 yang close ≥ min departure di luar base), jadi klaim "rally-base-rally" sekarang benar; (b) freshness: bar [1] dikecualikan dari cek sumbu, tapi bila bar [1] CLOSE menembus zona → zona tidak segar; (c) veto overlap — zona lawan yang MENUTUPI sebagian jalur entry→TP (bukan hanya yang dimulai di atas entry); (d) `ChaseOK` dua arah (`MathAbs`) — gerakan melawan arah juga dibatasi.
  - **#14 lot:** `MathFloor(lot / lotStep + 1e-9)` (epsilon lawan pembulatan float 0.03/0.01 = 2.9999); sisi rugi pakai `SYMBOL_TRADE_TICK_VALUE_LOSS`; bila maxLot < minLot → Print config error + return 0.0 (tidak pernah kirim lot di bawah minimum broker).
  - **#15 HasOwnPosition iterasi semua posisi** (simbol + magic) — sebelumnya `PositionSelect(_Symbol)` hanya memilih SATU posisi di akun hedging.
  - **#16 akuntansi tutup:** P/L dari SEMUA deal posisi itu via `POSITION_IDENTIFIER` (PROFIT + COMMISSION + SWAP), bukan deal OUT terakhir; label breakeven exit **"BE HIT"** (bukan "SL HIT") bila SL sudah di entry dan P/L ≈ 0; state posisi terbuka dipulihkan saat EA restart supaya close pasca-restart tetap tercatat.
  - **#17 mode hygiene:** mode input case-insensitive (`StringToLower`) + Print saat fallback ke intraday; cek return `RecreateIndicators()` saat rollback ganti mode — bila gagal, trading dimatikan (jangan jalan dengan handle rusak).
  - **LOW:** cek return `PositionModify` sebelum klaim breakeven (2 call site); timeout WebRequest dipendek (SendTelegram 5000→2000, poll timeout=2→0, HTTP 5000→3000) + pesan Telegram dari jalur OnTick (TryEntry/CheckClose/ManageFlatRule/DailyCheck) diantre dan dikirim dari OnTimer (maks 3 per timer) — tidak ada lagi WebRequest sinkron di jalur trade; skip chatId<0 (grup) didokumentasikan sebagai perilaku single-owner yang disengaja; klaim "CHoCH" dihapus dari header/komentar (hanya BOS yang diimplementasi).
  - **M1–M6:** `/start` TIDAK lagi mereset `g_dailyLimitHit` (limit berlaku sampai rollover); batas hari pakai `GmtNow()` (M2); input baru `InpMaxSpreadPointsBTC = 5000` untuk BTCUSD (`_Digits <= 2`) — 30 points = $0,30 akan memblokir hampir semua entry BTC, **verifikasi spread live di VPS dan sesuaikan** (M3); label flat-exit pakai jam KONFIGURASI di semua tempat (M5). (M4 = timeout WebRequest, tercakup di LOW; M6 = rollover ikut terlewat saat RefreshData gagal, tercakup di #5.)
  - **Tidak berubah:** dashboard v1.18 byte-identik (geometri/label/font), kedua fitur JPN225 tetap default OFF, hanya 2 mode (Scalping + Intraday), tanpa martingale/grid/hedging. **Baseline HARUS diulang dari nol — angka pasca-fix TIDAK bisa dibandingkan dengan angka pra-fix.**
- **v1.19 — ide JPN225 (default OFF) + hanya 2 mode.** Dua fitur baru dari studi JPN225 Quiet Drift (MQL5 Code Base, gratis — laporan studi: `~/workspace/ea-study/jpn225/STUDY-ID.md`), **keduanya default MATI (`false`)**, jadi v1.19 dengan input default trading PERSIS seperti v1.18 (nol regresi). Dashboard v1.18 TIDAK disentuh. (1) **Filter volume sepi** — `InpUseQuietVolume` (default `false`), `InpRelVolumeMax = 0.6`, `InpRelVolumeDays = 20`, `InpRelVolumeMinDays = 7`: entry hanya bila tick volume bar sinyal < 60% dari rata-rata tick volume DI JAM YANG SAMA selama 20 hari trading sebelumnya (satu bar per hari, akhir pekan/libur dilewati); kalau data kurang dari 7 hari → tidak ada trade. Dihitung dari bar tertutup saja (no repaint), di timeframe entry, cache per bar baru — murah di Strategy Tester. Tick volume BERGANTUNG feed broker — ambang 0,6 di Exness cent harus divalidasi ulang lewat backtest, bukan angka universal. (2) **Flat exit per jam** — `InpUseFlatHour` (default `false`), `InpFlatHourGMT = 20`: tutup semua posisi terbuka saat jam GMT mencapai 20:00 (default = akhir sesi London+NY), dicek tiap tick, pakai `TimeGMT()` agar konsisten dengan `SessionOK()`. **Jam adalah GMT** — sesuaikan bila server broker beda zona waktu. Flat close dicatat sebagai `FLAT EXIT` (bukan TP/SL) di Last Event + Telegram, dan tidak dihitung sebagai win di statistik sesi. **Mode Swing dihapus di v1.19** (ditunda atas permintaan user) — EA hanya Scalping + Intraday; perintah bridge mode "swing" diabaikan + dicatat di log. **Jujur:** kedua ide ini hipotesis yang harus dibuktikan backtest — backtest ≠ profit masa depan.

## Pipeline ANALISA > EKSEKUSI > ENTRY > TP (v1.13)

EA bekerja sebagai pipeline ketat — tidak ada lompat tahap, dan setiap transisi tahap ditulis di log Experts (`PIPELINE: ... -> ...`) plus terlihat di dashboard.

1. **ANALISA** — EA scan struktur dan hitung skor confluence /8 (bias timeframe mode, BOS/CHoCH, liquidity sweep, order-block retest, FVG, volume, POC/Value Area, zona S&D segar). Semua sinyal hanya dari **bar tertutup** — bar yang masih berjalan tidak pernah menghasilkan sinyal. Skor 3–5 = setup sedang terbentuk; skor < 3 = `SCAN`.
2. **EKSEKUSI** — setup **valid**: skor ≥ 6 **dan** searah bias (veto: melawan bias = gugur, berapa pun skornya) **dan** semua filter adaptif lolos: ADX (timeframe bias) ≥ 20 (tidak ranging), ATR dalam 0,6×–1,8× rata-ratanya (tidak mati, tidak meledak), setup masih valid di bar tertutup terakhir. Di tahap ini EA menunggu kondisi entry (spread, jam sesi, no-chase, risiko lot, veto zona lawan). Kalau ada yang belum lolos, EA diam dan menulis alasannya (`SKIP: ...`) — diam itu benar, bukan error.
3. **ENTRY** — posisi terbuka dengan SL/TP terpasang. SL = struktur di balik sweep/order block atau SL-ATR mode (mana yang lebih lebar, maks cap mode); TP = kelipatan risiko mode (lihat tabel Modes di atas). SL pindah ke breakeven saat harga +R mode. Maks 1 posisi, maks trade/hari sesuai mode, stop harian kalau rugi 3%.
4. **TP** — hasil: `TP HIT` atau `SL HIT` (keduanya ditampilkan 60 detik, lalu EA kembali ke ANALISA). SL kena itu hasil yang normal, bukan kegagalan sistem.

**Jujur:** filter-filter ini membuat EA lebih selektif — lebih sedikit trade, lebih sedikit loss ngawur — tapi **tidak menjanjikan profit dan tidak menghilangkan loss**. Loss pasti terjadi. Yang dicari EA adalah setup dengan expectancy positif selama banyak trade, dan itu **hanya terbukti lewat backtest**, bukan janji. Kalau EA tidak trade seharian, itu bisa jadi karena tidak ada setup yang lolos filter — dan itu perilaku yang benar.

**Pipeline mode Santai (v1.26) — TANPA skor /8:** ANALISA = bias M15 OK, scan setup M5 → EKSEKUSI = setup M5 tersimpan, menunggu retest M1 → ENTRY = retest M1 terkonfirmasi (bar M1 tertutup sentuh zona lalu close kembali searah bias). Dashboard baris Score menampilkan tahap (`WAIT` / `SETUP OB` / `SETUP FVG` / `SETUP SD` / `SETUP SWEEP`), Telegram `/status` menampilkan baris `Santai : <tahap>` — bukan skor. Log `PIPELINE:` juga menulis tahap Santai, bukan LONG/SHORT x/8 (v1.27 L1). Yang **tidak** dipakai di Santai: `QualSetup`/`SetupFresh`/`ChaseOK`; guard spread, sesi, ADX/ATR, volume sepi, anggaran loss harian, veto zona lawan, dan cek broker tetap aktif.

## The $10 cent-account math (read this)

On a cent account $10 = 1,000 USC. **KOREKSI v1.27: bagian ini sebelumnya 100× kebesaran — angka lama SALAH, jangan pakai.** Yang benar (Exness Standard Cent): **1 cent lot = 1.000 unit = 0,01 standard lot.**

**Worked example — EURUSD, SL 20 pips:**
- Risk budget at 1% = 10 USC.
- 0.01 lot EURUSD = 10 unit → 1 pip ≈ **0,1 USC** → loss at 0.01 lot with a 20-pip SL ≈ **2 USC ($0,02 = 0,2% akun)**, BUKAN $2,00 = 200 USC.
- Lot needed for 10 USC risk at 20-pip SL = **0.05** — tercapai persis di cap lama `InpMaxLot = 0.05`.
- XAUUSD: 0.01 lot = 1 oz → $1 gerak = $1,00 = 100 USC per lot. Intraday (SL 1,5×ATR H1 ≈ $12–22): lot yang dibutuhkan 0,004–0,008 < minimum 0,01 → risiko riil **1,2–2,2%** (sedikit di atas target — yang membatasi di sini **floor lot minimum**, bukan cap). Scalping (SL 0,7×ATR M5 ≈ $1–2): lot yang dibutuhkan 0,05–0,10 → cap lama 0,05 ikut membatasi.
- BTCUSD: 0.01 lot = 0,0001 BTC → SL $600–1.200 (1,5×ATR H1) → risiko di 0.01 lot ≈ $0,06–0,12 = 6–12 USC (0,6–1,2%).

**Yang benar-benar membatasi sizing (bukan lot minimum):**
- **Cap `InpMaxLot` (v1.26: 0.05):** Scalping/Santai butuh lot besar karena SL-nya pendek — EURUSD scalping butuh 0,36–0,71 lot untuk risiko 1%, USDJPY 0,46–0,77 lot. Cap 0.05 menahan risiko riil ke **0,07–0,14%** (EURUSD) — jauh di bawah target 1%. **v1.27 menaikkan cap ke 0.30** (risiko riil scalping jadi 0,4–0,8% di ATR normal; CalcLot tetap menarget 1%, cap hanya batas atas — risiko per trade TIDAK naik karena cap naik).
- **Floor lot minimum 0.01:** XAUUSD/BTCUSD Intraday — SL panjang (ATR H1 besar) membuat lot yang dibutuhkan < 0.01, jadi risiko riil **1,0–2,2%** (sedikit di atas target 1%, masih jauh di bawah guard 20%).

So the EA has `InpMaxRiskPercent = 20` (default): if the minimum-lot real risk is above that, it **skips the trade and says so on the dashboard** instead of silently risking 30–40%. The dashboard always shows the real risk of the lot it would use. `CalcLot` membaca tick value asli broker — EA-nya **tidak pernah salah hitung**; yang salah hanya penjelasan di dokumen ini (dan di header EA v1.26 ke bawah).

## Broker (parent's recommendation — verify it yourself)

**Exness Standard Cent** — $10 minimum, MT5, instant withdrawals on most methods. That is a recommendation, not a guarantee: **withdrawals are never guaranteed by any broker or by this EA.**

Before funding, verify: (1) which Exness entity your account is under and its regulation, (2) use the **same payment method in and out**, (3) **test a small withdrawal first** (e.g. $1–2) before you scale anything, (4) check the cent account's symbol names (some brokers suffix symbols, e.g. `EURUSDc` — attach the EA to that chart and it will trade it).

## Install

1. In MT5: **File → Open Data Folder → MQL5 → Experts**. Copy `EnigmaSMC_EA.mq5` there.
2. Open MetaEditor (F4), open the file, press **Compile (F7)**. Fix any errors it reports — do not run an EA that failed to compile.
3. **Tools → Options → Expert Advisors:** tick *Allow Algo Trading* and *Allow WebRequest for listed URL*, add `https://api.telegram.org`.
4. Create your Telegram bot (see `TELEGRAM_SETUP.md`), put the token and your chat id in the EA inputs.
5. Drag the EA onto an **M15 chart** of EURUSD (or XAUUSD) — **M5 chart untuk mode Santai** (EA membaca M15/M5/M1 sendiri; timeframe chart hanya konteks dashboard). In the dialog, tick *Allow Algo Trading*, set inputs (defaults are for a $10 cent account), click OK.
6. Make sure the **Algo Trading** button in the MT5 toolbar is ON (green). The dashboard appears top-left; STATE starts `STOPPED`.
7. In Telegram send **/start** to the bot. STATE becomes `SCAN`.
8. **Test first:** run it in the Strategy Tester (see below) and on a demo/cent account for at least a week before judging it. MT5 must stay running (your PC or a VPS) — if MT5 closes, the EA stops.

## Backtest (Strategy Tester)

- MT5 → **View → Strategy Tester**, select `EnigmaSMC_EA`, symbol EURUSD (or XAUUSD), **M15** (M5 untuk Santai), model *Every tick based on real ticks*, a date range of at least 3–6 months, deposit **1000 USC** on a cent/demo account type if your broker offers it in the tester (otherwise note the deposit currency — results scale).
- Telegram is disabled in the tester (no network), so the EA cannot receive `/start` there. For backtests only, set the input **`InpStartEnabled = true`** in the tester's Inputs tab — the EA then trades without waiting for Telegram. **Leave it `false` on any live/demo chart** so the EA starts STOPPED and only you can enable it from Telegram.

### Membandingkan v1.18 (SUPER) vs baseline v1.12

1. Selesaikan dulu backtest **v1.12** pada periode Jun–Des 2026 EURUSD (baseline) dan catat: profit factor, max drawdown, win rate, total trade.
2. Compile **v1.18** (F7), backtest periode **yang sama persis** (simbol, tanggal, model *Every tick based on real ticks*, deposit sama) dengan `InpUseSupplyDemand = true` (default). v1.18 = v1.17 logika tradingnya (sama dengan v1.13) — jadi ini sekaligus tes v1.13.
3. Bandingkan keempat angka itu. v1.18 "menang" bila profit factor naik dan/atau max drawdown turun dengan total trade yang tidak anjlok — lebih sedikit trade tapi lebih berkualitas adalah hasil yang diharapkan (kualitas di atas kuantitas). Kalau v1.18 lebih buruk, jangan dipakai — laporkan angkanya, nanti diperbaiki.

### Membandingkan v1.19 (ide JPN225) vs baseline v1.18

**Aturan emas: satu variabel dalam satu waktu.** v1.19 dengan kedua fitur OFF = v1.18 persis, jadi baseline-nya adalah angka v1.18 di atas (periode Jun–Des 2026, simbol dan deposit yang sama).

1. **Filter volume sepi saja:** compile v1.19 (F7), backtest EURUSD + XAUUSD mode Intraday, periode Jun–Des 2026, dengan `InpUseQuietVolume = true` (yang lain default). Catat keempat angka + jumlah trade.
2. **Flat exit saja:** backtest yang sama dengan `InpUseFlatHour = true`, `InpFlatHourGMT = 20` (volume sepi OFF). Catat keempat angka + **berapa trade yang ditutup FLAT EXIT vs TP/SL** (lihat tab Results/Journal + Last Event) + perkiraan swap yang dihemat.
3. **Out-of-sample:** ulangi tes yang lolos di atas pada periode **Jan–Mei 2026** (belum pernah dipakai untuk mengembangkan EA). Ide yang hanya bagus di Jun–Des tapi jelek di Jan–Mei = overfit, jangan dipakai.
4. **Keputusan:** ide "menang" bila profit factor naik dan/atau max drawdown turun **tanpa jumlah trade anjlok** (filter yang membunuh 80% trade bukan perbaikan). Hanya ide yang menang di kedua periode yang dipertahankan ON. Kalau keduanya kalah, tetap pakai v1.19 dengan keduanya OFF (= v1.18) — tidak ada ruginya.

### Membandingkan v1.20 (audit fixes) — baseline DIULANG DARI NOL

**JANGAN compile/backtest v1.19 (dan jangan pakai angka v1.11–v1.19 sebagai pembanding).** Bug #1 berarti strategi yang dijalankan sebelum v1.20 BUKAN strategi yang dimaksud — angka lama tidak mewakili apa pun. Baseline baru:

1. **Compile v1.20 dulu (F7, 0 errors, 0 warnings yang relevan).** Bila MetaEditor melaporkan error, JANGAN backtest — laporkan errornya, nanti diperbaiki.
2. **Baseline v1.20:** backtest EURUSD + XAUUSD, mode Intraday, periode **Jun–Des 2026**, model *Every tick based on real ticks*, deposit 1000 USC, `InpStartEnabled = true` (backtest-only), **kedua fitur JPN225 OFF** (default). Catat: profit factor, max drawdown, win rate, total trade. **Verifikasi dulu offset GMT** sebelum backtest: di VPS, Print `TimeCurrent` vs `TimeGMT` — bila selisihnya bukan 2 jam, sesuaikan `InpServerGMTOffset` (default 2 = Exness winter).
3. **Satu variabel dalam satu waktu** (aturan emas, sama seperti v1.19): (a) filter volume sepi saja (`InpUseQuietVolume = true`); (b) flat exit saja (`InpUseFlatHour = true`, jam 20); (c) **re-validasi ambang skor** — bandingkan `InpMinScore` 5/8 vs 6/8 (fix #10 mengubah arti POC/FVG, ambang lama belum tentu optimal).
4. **Out-of-sample:** ulangi yang lolos di **Jan–Mei 2026**. Ide yang hanya bagus di Jun–Des = overfit, jangan dipakai.
5. **Catatan jujur yang diharapkan:** cek anggaran #2 hanya memblokir trade bila sisa jatah loss hari itu < risiko trade — dengan sizing cent yang benar (risiko 1% tercapai di lot ~0,05 EURUSD) baseline seharusnya tetap menghasilkan trade. Bila baseline 0 trade, itu BUKAN bug EA — laporkan, lalu diskusikan (opsi: naikkan modal cent, atau terima trade jarang). Jangan "memperbaiki" dengan mematikan cek anggaran diam-diam. (Koreksi v1.27: klaim lama "cek anggaran bisa membuat total trade baseline SANGAT kecil" itu salah — matematika cent-nya 100× kebesaran.)

> Note: the EA was written and reviewed without an MT5 terminal available, so it has **not been compiled or backtested here**. Compile it in MetaEditor first; if MetaEditor reports an error, do not trade with it — report the error back and it will be fixed.

### v1.21 (compile fix — NOL perubahan logika)

v1.20 gagal compile di MetaEditor (1 error, 4 warnings). Penyebabnya ketemu dari screenshot Toolbox user:

- **Error:** `StringToLower(InpDefaultMode)` — `StringToLower` butuh referensi yang bisa diubah, sementara variabel `input` adalah konstanta di MQL5. Fix: salin ke variabel lokal dulu, baru `StringToLower` di situ.
- **3 warning "implicit conversion from 'ushort' to 'string'":** `json[i]` mengembalikan `ushort` (index string di MQL5 = kode karakter), dan `num += json[i]` / `out += json[i]` di `JsonLong`/`JsonTextAfter` menempelkannya ke string tanpa cast. Fix: `CharToString(json[i])` — hasil sama persis, tanpa warning.
- **1 warning "implicit conversion from 'unknown' to 'string'":** tidak bisa dipastikan barisnya dari screenshot (kolom Line terpotong) — kemungkinan dari `StringFormat` dengan argumen ternary string. Setelah error + 3 warning di atas diperbaiki, compile ulang: bila 1 warning tersisa, catat nomor barisnya dari Toolbox dan laporkan — akan diperbaiki tepat di baris itu. Warning tidak memblokir compile/backtest.

v1.21 = v1.20 persis secara logika (diff hanya 7 baris: 3 cast + 2 baris fix StringToLower + bump versi). Rencana backtest v1.20 di atas berlaku penuh untuk v1.21 — **JANGAN compile/backtest v1.20 lagi, pakai v1.21**.

### v1.22 (quick profit — tutup cepat saat biru, jangan tunggu TP)

Permintaan owner: begitu floating profit menyentuh **$0.20** (atau lebih), tutup langsung — jangan tunggu TP. Input baru (default ON, sesuai permintaan):

- `InpUseQuickProfit = true` — tutup cepat ON/OFF.
- `InpQuickProfitUSD = 0.20` — ambang profit dalam USD (0.20 = $0.20). Akun cent: 1 USD = 100 USC, jadi ambang = 20 USC. `POSITION_PROFIT` sudah bersih spread, jadi +$0.20 floating = +$0.20 bersih.
- Cara kerja: tiap tick, bila ada posisi sendiri dan floating profit >= ambang → `CloseOwnPosition("quick profit +$X.XX")`. Dicatat sebagai **CLOSED: QUICK PROFIT** (dihitung win, P/L masuk daily P/L) + Telegram. Berjalan sebelum RefreshData (tidak butuh indikator). Bila close gagal, flag direset supaya tidak salah label. Flat exit (jam 20 GMT) tetap jalan duluan bila keduanya kena di tick yang sama.

**Hitungan jujur — baca sebelum backtest (DIKOREKSI v1.27 — hitungan lama di bawah ini SALAH karena pakai matematika lot standar, 100× kebesaran):** klaim lama "SL Intraday ≈ $1,50–2,50 per 0,01 lot, quick $0,20 → butuh win rate >90%" itu **salah**. Yang benar di skala cent: risiko 1% = 10 USC ($0,10); TP maks = risiko × RR = **$0,143 (Scalping/Santai, RR 1,43)** dan **$0,15 (Intraday, RR 1,5)**. Ambang lama $0,20/$1,00 **lebih besar dari TP maks itu sendiri** — quick profit **tidak pernah bisa kena sebelum TP**, di sizing berapa pun (di cap lama 0,05 lot TP maks Scalping EURUSD cuma $0,02). Jadi v1.22–v1.26 quick profit praktis **mati suri**: fitur ada, tapi tidak pernah jalan. **v1.27 memperbaiki:** ambang Scalping/Santai **$0,05**, Intraday Quick **$0,10**, dan cap lot naik ke **0,30** — di ATR normal TP maks jadi $0,06–0,14 (Scalping) dan $0,15–0,34 (Intraday), jadi ambang baru **bisa** kena sebelum TP. Ekspektasi tetap harus dibuktikan backtest: bandingkan quick ON vs `InpUseQuickProfit = false` di periode dan simbol yang sama — bila PF quick-ON lebih rendah, matikan fiturnya. Jangan pakai live sebelum perbandingan ini jelas.

### v1.23 (quick profit HANYA mode Scalping)

Klarifikasi owner: tutup cepat $0,20 itu untuk **mode Scalping**; Intraday beda (pakai TP normal). Perubahan: `ManageQuickProfit()` langsung return bila `g_mode != "scalping"` — di Intraday, quick profit tidak aktif walau `InpUseQuickProfit = true`. Logika lain tidak berubah. Backtest: baseline Scalping pakai v1.23 (quick ON) vs `InpUseQuickProfit = false`; baseline Intraday pakai v1.23 sama dengan v1.22/v1.21 (quick tidak berpengaruh di Intraday).

### v1.24 (quick profit ambang per mode)

Owner setuju Intraday punya ambang sendiri: **Scalping $0,20, Intraday $1,00** (input baru `InpQuickProfitUSDIntraday = 1.00`). `ManageQuickProfit()` sekarang memilih ambang dari `g_mode` (bukan lagi gate Scalping saja). **Koreksi v1.27:** hitungan jujur lama di sini ("SL ~$1,50–2,50 vs ambang $1,00 → butuh win rate ~60–70%") itu **salah** — matematika lot standar, 100× kebesaran. Yang benar: TP maks Intraday di risiko 1% cuma **$0,15**, jadi ambang $1,00 **tidak pernah bisa kena sebelum TP** (lihat koreksi v1.22 di atas). Ambang dikoreksi ke **$0,10** di v1.27; backtest yang menentukan (bandingkan ambang $0,10 vs TP normal di Intraday).

### v1.25 (mode ke-3: Intraday Quick — pilih lewat mode, bukan ubah input)

Owner (2026-12-04): "INTRADAY NORMAL DAN INTRADAY QUICK PROFIT. Jadi ga perlu ubah-ubah lagi manual." Sekarang ada **3 mode** — pilih di website (/ea) atau `InpDefaultMode`, EA mengikuti:

| Mode | Parameter | Quick profit |
|---|---|---|
| `scalping` | Bias M15 + entry M5, SL 0.7xATR (cap 1.5x), TP 1.0xATR (1.43R), BE +0.7R, maks 10/hari | **ON $0,20** (`InpQuickProfitUSD`) |
| `intraday` (default) | Bias H1 + entry M15, SL 1.5xATR (cap 3x), TP SL x 1.5R, BE +1R, maks 3/hari | **MATI** — TP normal |
| `intraday_quick` (BARU) | **IDENTIK `intraday`** (semua parameter sama) | **ON $1,00** (`InpQuickProfitUSDIntraday`) |

`ManageQuickProfit()` aktif hanya bila `g_mode` = `scalping` atau `intraday_quick`; di `intraday` quick profit MATI walau `InpUseQuickProfit = true`. Input `InpUseQuickProfit` / `InpQuickProfitUSD` / `InpQuickProfitUSDIntraday` tetap ada sebagai override lanjutan (default tidak perlu diubah). `IsValidMode` menerima ketiga mode; perintah bridge `{"action":"mode","mode":"intraday_quick"}` diterima lewat jalur yang sama seperti `scalping`/`intraday`; `swing` tetap diabaikan + log. Label dashboard: "Intraday Quick" (sub-header tidak berubah geometrinya). **Backtest:** baseline `intraday` (Normal) = sama dengan v1.24 Intraday quick-OFF; baseline `intraday_quick` = sama dengan v1.24 Intraday quick-$1,00; Scalping tidak berubah dari v1.24. Bandingkan ketiganya di periode/simbol yang sama (EURUSD + XAUUSD, Jun–Des 2026, real ticks, `InpStartEnabled = true`) — mode yang menang dilihat dari Profit Factor + Max Drawdown, bukan dari jumlah win saja.

### v1.26 (mode ke-4: Santai — scalping retest OB/FVG/sweep/SNR, tanpa skor /8 + URL bridge default)

Owner (2026-12-04): mode baru **Santai** untuk scalping M15/M5/M1 dari Orderblock + FVG + Retest + SNR + Sweep — dan member cukup pilih mode + Start, tanpa input manual. Sekarang ada **4 mode**:

| Mode | Parameter | Quick profit |
|---|---|---|
| `scalping` | Bias M15 + entry M5, SL 0.7xATR (cap 1.5x), TP 1.0xATR (1.43R), BE +0.7R, maks 10/hari | **ON $0,20** (`InpQuickProfitUSD`) |
| `intraday` (default) | Bias H1 + entry M15, SL 1.5xATR (cap 3x), TP SL x 1.5R, BE +1R, maks 3/hari | **MATI** — TP normal |
| `intraday_quick` | **IDENTIK `intraday`** (semua parameter sama) | **ON $1,00** (`InpQuickProfitUSDIntraday`) |
| `santai` (BARU) | Bias M15 + setup M5 + **retest M1**, SL 0.7xATR (cap 1.5x), TP 1.0xATR (1.43R), BE +0.7R, maks 10/hari | **ON $0,20** (`InpQuickProfitUSD`) |

**Cara kerja Santai (3 gerbang, TANPA skor /8):**
1. **Bias M15** — close M15 vs EMA50 + ADX(14) M15 ≥ 20 (filter `RegimeOK` yang sama).
2. **Setup M5** — searah bias, salah satu: zona **OB** (dari bar BOS) / **FVG** belum terisi / **sweep** swing M5 / harga di zona **S&D/SNR** segar. Prioritas OB → FVG → SD → sweep. Zona disimpan (harga + arah + jam bar M5) dan berlaku **maks 12 bar M5**; setup yang sedang menunggu retest tidak diganti setup baru.
3. **Retest M1** — bar M1 **tertutup** menyentuh zona (sumbu) lalu close kembali searah bias. Close M1 menembus zona melawan bias = setup **GUGUR**. Tanpa retest, **TIDAK ADA entry**.

Detektor OB/FVG/sweep/S&D dipakai ulang dari `ComputeScores()` (bar tertutup saja, no repaint); hanya M1 yang baru (`g_m1ret[]`, dimuat **hanya** di mode Santai). Guard yang sama dengan mode lain tetap aktif: spread, sesi, gerbang jam flat, `VolatilityOK`, volume sepi (bila ON), anggaran loss harian 3%, veto zona lawan, cek broker, 1 entry per bar M1, cooldown 30 detik. Yang **tidak** dipakai di Santai: `QualSetup`/`SetupFresh`/`ChaseOK` (tidak ada skor — harga entry dibatasi zona retest itu sendiri). Dashboard baris Score menampilkan tahap setup (`WAIT` / `SETUP OB` / `SETUP FVG` / `SETUP SD` / `SETUP SWEEP`), dan Telegram `/status` menampilkan baris `Santai : <tahap>` — bukan skor /8. Pipeline dashboard: setup tersimpan = `EKSEKUSI` (menunggu retest), bias OK tapi belum ada setup = `ANALISA`.

**Auto-config (tanpa secret):** `InpBridgeUrl` default sekarang `https://ect-terminal.vercel.app` — member hanya menempel **token bridge** sekali (dari halaman /ea) dan EA langsung terhubung ke website. **Masih manual sekali saat attach:** token Telegram + chat ID (diisi di input seperti biasa) — penghapusan tempelan ini butuh endpoint config di website + token bot EA dari owner, itu fase berikutnya (bukan v1.26; **jangan** hardcode token apa pun di file).

**Backtest Santai:** attach di chart **M5** (EA membaca M15/M5/M1 sendiri — timeframe chart hanya konteks dashboard), periode **Jun–Des 2026**, model **"Every tick based on real ticks"**, deposit 1000 USC, `InpStartEnabled = true`, JPN225 OFF. Satu mode sekali; nilai dari Profit Factor + Max Drawdown. Catatan jujur: Santai menunggu retest, jadi jumlah trade-nya akan **lebih sedikit** dari Scalping biasa — itu desainnya (kualitas di atas kuantitas), bukan bug. Bila 0 trade: cek dashboard "Last" (bias / setup / retest) dan Experts-Journal; kemungkinan besar belum ada setup M5 + retest M1 yang lolos di periode itu.

### v1.27 (audit fixes — H1 + M4 + M6 + L1/L2/L8/L9; NOL perubahan logika strategi)

Audit pra-launch atas v1.26 (0 Critical, 1 launch-blocker H1, 1 High H2, 6 Medium, 11 Low). Yang diperbaiki di v1.27 — **H1 (launch-blocker) + M4 + M6 + L1/L2/L8/L9 saja**:

- **H1 — ambang quick profit ke skala cent + cap lot naik.** Bukti audit (diverifikasi ulang ke kode sebelum diperbaiki): TP maks di risiko 1% = 10 USC × RR = **$0,143 (Scalping/Santai)** dan **$0,15 (Intraday)** — ambang lama $0,20/$1,00 **lebih besar dari TP maks itu sendiri**, jadi quick profit **tidak pernah bisa kena sebelum TP** (di cap lama 0,05 lot, TP maks Scalping EURUSD cuma $0,02). Cap `InpMaxLot` 0,05 juga menahan sizing di bawah target 1% di 6 dari 8 sel simbol/mode (Scalping/Santai semua simbol + Intraday EURUSD/USDJPY; di XAU/BTC Intraday yang membatasi justru floor lot minimum, risiko riil 1,0–2,2%). Perbaikan: `InpQuickProfitUSD` 0,20 → **0,05**, `InpQuickProfitUSDIntraday` 1,00 → **0,10**, `InpMaxLot` 0,05 → **0,30**. Di ATR normal TP maks jadi $0,06–0,14 (Scalping/Santai) dan $0,15–0,34 (Intraday) — ambang baru **bisa** kena sebelum TP. Cap 0,30 hanya batas atas — `CalcLot` tetap menarget risiko 1%, jadi risiko per trade **tidak naik** karena cap naik; guard `InpMaxRiskPercent` 20% tetap aktif.
- **M4 — matematika cent dikoreksi (dokumen saja, kode tidak berubah).** Bagian "The $10 cent-account math", hitungan jujur v1.22/v1.24, catatan backtest v1.20, dan header EA — semuanya membawa angka 100× kebesaran (0,01 lot SL 20 pip = $2 = 20%). Yang benar: 0,01 lot EURUSD = 10 unit, 1 pip ≈ 0,1 USC, SL 20 pip = **2 USC ($0,02 = 0,2%)**; lot untuk risiko 1% di SL 20 pip = **0,05**. Klaim "SL ~$1,50–2,50 vs ambang $0,20 → butuh WR >90%" (v1.22) dan "butuh WR ~60–70%" (v1.24) **salah** — itu matematika lot standar. EA-nya tidak pernah salah hitung (`CalcLot` membaca tick value asli broker); yang salah hanya penjelasan asisten.
- **M6 — mode saat entry dibekukan untuk exit.** Dulu: ganti mode saat posisi terbuka diam-diam mengubah aturan exit posisi itu (breakeven R + ambang quick profit ikut `g_mode` yang live). Sekarang: `g_entryMode`/`g_entryBeR` disimpan saat entry; `ManagePosition` (breakeven) dan `ManageQuickProfit` memakai mode **saat entry**, bukan mode live. Ganti mode tetap berlaku untuk trade **berikutnya**. Pasca-restart EA (mode entry tidak diketahui) exit mengikuti mode aktif — didokumentasikan di kode.
- **L1 — Santai tidak lagi disebut "skor".** Balasan `/start` dan log `PIPELINE:` di mode Santai menampilkan tahap setup (`WAIT` / `SETUP OB` / dst), bukan "score >= 6/8" / "LONG x/8 SHORT y/8" (skor tidak ada di mode itu; baris Score dashboard sudah benar sejak v1.26).
- **L2 — spread BTC tampil dolar.** `SpreadText()`: simbol 2 digit (BTCUSD) menampilkan `Melebar $10.00`, bukan `Melebar 1000.0 pips` (1000 pts = $10,00). Simbol lain tetap pips. Dipakai dashboard + teks `/status`.
- **L8/L9 — konsistensi dokumen.** Tabel mode di atas sekarang 4 mode; tabel input mencantumkan semua 4 mode untuk `InpDefaultMode` + baris quick profit yang selama ini hilang; deposit backtest ditulis **1000 USC** di semua tempat (bukan "10 USD" di satu tempat); install menyebut chart **M5 untuk Santai**; pipeline Santai dijelaskan di atas. **L4:** `InpServerGMTOffset = 2` itu winter — Exness pindah ke **GMT+3 saat summer** (sesi bergeser 1 jam bila offset tidak diubah ke 3).

**TIDAK diubah di v1.27:** H2 (guard spread ≤20% SL — diputuskan backtest), M1–M3 (logika retest Santai — variabel backtest, satu demi satu setelah baseline), M5 (selain perubahan `InpMaxLot` di H1), bridge/antrean perintah/heartbeat/Telegram (itu v1.28), L3/L5/L6/L7/L10/L11 (ditunda), semua konstanta strategi, skor, dan lot math selain H1.

**Backtest — baseline sekarang v1.27 (JANGAN compile/backtest v1.26 lagi):** compile v1.27 di MetaEditor (F7, 0 errors; laporkan bila warning 'unknown to string' dari v1.20 masih ada + nomor barisnya). Satu mode sekali: EURUSD lalu XAUUSD, **Jun–Des 2026**, model *Every tick based on real ticks*, deposit **1000 USC**, `InpStartEnabled = true` (backtest-only), JPN225 OFF. Catat per mode: profit factor, max drawdown, win rate, total trade — nilai mode pemenang dari PF + Max DD, bukan jumlah win. Lalu out-of-sample **Jan–Mei 2026**. Perbandingan quick profit yang menentukan: baseline v1.27 (quick ON) vs `InpUseQuickProfit = false` di periode/simbol yang sama.

### v1.28 (Blocker 2 — antrean perintah multi-instance; NOL perubahan logika strategi)

Audit pra-launch atas website menemukan Blocker 2: `GET /api/ea/command` menandai perintah `delivered` sejak **dibaca instance pertama** — dari 4 chart (USDJPY, EURUSD, BTCUSD, XAUUSD) hanya chart pertama yang ganti mode / start / stop / close, tiga lainnya tetap trading mode lama, sementara panel mengklaim perintah sudah dikonfirmasi. v1.28 memperbaiki ini **di kedua sisi (EA + website) sekaligus**:

**Website:**
- Member kini menyimpan `eaKnownInstances: string[]` (simbol yang pernah heartbeat, maks 8) dan tiap perintah menyimpan `deliveredTo: string[]` (simbol yang sudah mengambil perintah itu).
- Heartbeat mencatat simbolnya ke `eaKnownInstances` (simbol baru yang bergabung membuat perintah yang sudah "terkirim" jadi tertunda lagi — instance baru itu belum mengambilnya).
- `GET /api/ea/command?instance=<simbol>`: perintah **tidak** ditandai terkirim sekali baca — ack dicatat per simbol; perintah baru dianggap terkirim bila `deliveredTo` mencakup semua simbol di `eaKnownInstances` (atau ≥ 1 ack bila belum ada instance yang dikenal — member 1 instance terkirim setelah 1 ack). Perintah baru (POST) mengosongkan `deliveredTo` (ack baru). Token-regen tetap membersihkan antrean.
- **Perintah close kedaluwarsa 10 menit** (server): close yang lebih tua dari itu tidak lagi dikembalikan dan dibersihkan — close basi tidak boleh menutup posisi **baru** yang dibuka setelah perintah dikirim. Mode/start/stop tidak kedaluwarsa (itu state, bukan peristiwa).
- `GET /api/ea/status` kini mengembalikan `pendingCommand` (`{action, mode?, createdAt, deliveredTo, knownInstances, fullyDelivered}` atau `null`) — panel `/ea` menampilkan **"Dikonfirmasi X/Y instance"** saat perintah masih tertunda, bukan klaim konfirmasi penuh. Mode yang ditampilkan tetap mode pilihan member (`eaMode`), bukan mode runtime satu instance.
- EA lama (sebelum v1.28, tanpa `?instance`) tetap menerima perintah tapi tidak pernah ack — close dibatasi kedaluwarsa 10 menit di atas; mode/start/stop idempotent sehingga pengiriman ulang tidak berbahaya.

**EA:**
- `PollBridgeCommand` polling dengan `?instance=<simbol chart ini>` (`_Symbol`, mis. `EURUSDc` — alfanumerik, aman di query). Token bridge dikirim persis seperti sebelumnya.
- **Pengaman EA terhadap close basi (70 menit):** `createdAt` perintah close dibaca dari JSON; bila umurnya (jam GMT via `GmtNow()`) > 4200 detik, perintah diabaikan. Ambang 70 menit — bukan 10 — supaya salah offset GMT 1 jam (`InpServerGMTOffset`) **tidak pernah** membuat close segar ikut terbuang; kedaluwarsa 10 menit di server adalah penjaga utama.
- **Idempotensi penuh (temuan saat membangun v1.28):** pengiriman ulang kini nyata (perintah kembali tiap polling sampai semua ack), jadi `HandleCommand` harus idempotent **termasuk efek sampingnya** — sebelumnya cuma set-state-nya yang idempotent. `/start` dan `/stop` kini hanya bereaksi bila state **berubah** (sudah enabled → no-op; sudah berhenti → no-op) — tanpa ini, pengiriman ulang tiap 30 detik = spam Telegram "STARTED/STOPPED" + reset `g_state` sia-sia. `/close` sudah no-op saat flat (`CloseOwnPosition` kembali bila tidak ada posisi) — dan pengiriman ulang justru berguna bila close pertama gagal (retry sampai berhasil). Mode sudah idempotent (`ApplyMode` kembali bila mode sama, tanpa Telegram).
- Versi: `#property "1.28"`, heartbeat `"1.28"`, `Print "v1.28 loaded"`.

**TIDAK diubah di v1.28:** H2 (guard spread ≤20% SL — diputuskan backtest), M1–M3 (logika retest Santai — variabel backtest), semua konstanta strategi, skor, lot math, ambang quick profit, Telegram/heartbeat selain pencatatan simbol di atas. **Follow-up yang diketahui (bukan scope v1.28):** tiap heartbeat menimpa single-record `eaStatus` member, jadi panel/Kantor AI masih bisa flap antar-simbol (simbol/status/saldo terakhir yang tampil = instance yang paling akhir melapor) — perlu desain terpisah (status per instance).

**Backtest — baseline sekarang v1.28 (JANGAN compile/backtest v1.27 lagi):** compile v1.28 di MetaEditor (F7, 0 errors; laporkan bila warning 'unknown to string' dari v1.20 masih ada + nomor barisnya). Satu mode sekali: EURUSD lalu XAUUSD, **Jun–Des 2026**, model *Every tick based on real ticks*, deposit **1000 USC**, `InpStartEnabled = true` (backtest-only), JPN225 OFF. Backtest tidak memakai bridge (tidak ada jaringan di Strategy Tester) — perubahan v1.28 tidak mengubah hasil backtest vs v1.27; baseline diulang ke v1.28 supaya file yang dites = file yang akan live.

### v1.29 (Dow formal + CRT + news-lock veto + misi harian + scale-in piramida)

Tiga strategi baru dari paket multi-agent Gemini + sistem misi harian. Semua fitur baru di belakang input default-ON — matikan satu per satu untuk isolasi di backtest (`InpUseDowFilter=false` / `InpUseCrt=false` / `InpDailyProfitTargetUSC=0` / `InpScaleInEntries=1` = perilaku v1.28 persis).

**Dow formal** — `ComputeDow()` di TF bias (H1): dua swing high + dua swing low terakhir (fraktal 2 bar tiap sisi + `InpDowConfirmBars` bar tertutup konfirmasi). HH+HL = BULLISH, LH+LL = BEARISH, pasangan tidak lengkap atau tidak searah = RANGE_CHOP. Integrasi: mode skor butuh tren Dow searah entry (tren berlawanan = veto); saat RANGE, ambang skor naik +1 (7/8 dengan S&D, 6/7 tanpa S&D). Santai Gate 1 = Dow + EMA + ADX harus sepakat. Dashboard baris "Dow: BULLISH HH/HL / BEARISH LH/LL / RANGE kurang data / RANGE campur / OFF".

**CRT (Candle Range Theory)** — `ComputeCrt()` di TF entry: candle acuan (mother) = range terbesar di `InpCrtLookback` bar tertutup terakhir. Bar 1 menyapu batas lalu close kembali ke dalam = REJECT (bullish di low, bearish di high); bar 2–4 dengan pola sama = SWEEP; selebihnya INSIDE. Rejection valid searah bias = **+1 skor** (cap 8/7). CRT tidak pernah membuka trade sendiri — hanya konfirmasi. Dashboard baris "CRT: REJECT LOW / REJECT HIGH / SWEEP LOW / SWEEP HIGH / INSIDE / OFF".

**News-lock veto (Fundamental Guard)** — website menyimpan `newsLockUntil` global (ms epoch) dan mengesetnya ke waktu alert + 60 menit setiap kali alert fundamental disimpan (`POST /api/alerts`, source='fundamental'). EA membaca nilai itu dari jawaban heartbeat (`POST /api/ea/heartbeat` kini membalas `newsLockUntil`). Selama lock aktif, **tidak ada entry baru** (posisi terbuka tetap dikelola normal: SL/TP/BE/quick profit). `GET /api/ea/status` mengembalikan `newsLock: {active, until}`; panel `/ea` menampilkan "News Lock AKTIF s/d HH:MM WIB" saat aktif. Dashboard EA baris "News Lock: OFF / AKTIF s/d HH:MM GMT".

**Misi harian** — target `InpDailyProfitTargetUSC` (default 1000 USC = $10). Total misi = P/L terealisasi hari ini + floating semua posisi. Tercapai = latch "MISI SELESAI": tidak ada entry baru sampai rollover hari GMT (posisi terbuka tetap dikelola). Panel `/ea` menampilkan bar progres misi (P/L hari ini vs 1000 USC). Dashboard EA baris "Misi: +123/1000 [###---]" (bar 6 segmen, hijau saat tercapai).

**Scale-in piramida** — entry 2–3 satu setup, lot **tetap** `InpScaleInLot` (default 0.05), **hanya** bila entry sebelumnya sudah **+0.5R** (piramida, bukan martingale — tidak ada penambahan saat posisi rugi). Total risiko setup dibatasi **3% ekuitas** (lebih sedikit entry bila tidak muat). Quick profit tetap **per posisi** ($0.05/$0.10 tiap entry) dan `ManageQuickProfit()` dipindah ke **setelah** upaya entry di `OnTick` — supaya scale-in pada tick yang sama sempat dibuka sebelum quick profit menutup entry 1. Posisi dilacak per slot (maks 3, by POSITION_IDENTIFIER) dengan breakeven + quick profit + akuntansi tutup per slot; `CloseOwnPosition` menutup semua slot. Bila satu entry tutup, piramida berhenti (tidak ada scale-in lagi untuk setup itu). Santai scale-in butuh bias masih searah + harga masih di zona setup entry 1 (±0.5 ATR). Catatan: audit #7 (1 entry per bar sinyal) masih berlaku — scale-in mode skor butuh bar M15 tertutup baru setelah entry 1; Santai butuh bar M1 baru.

**Dashboard baru: 18 baris, panel 420×878** (dulu 14 baris, 380×758). Baris baru: Dow + CRT (STATUS), News Lock + Misi (TRADING). `/status` Telegram menampilkan keempat baris baru di kedua format (Santai + mode skor).

**MATEMATIKA JUJUR — baca sebelum berharap (dihitung dari tick value broker + TP berbasis ATR, lot 0.05 tetap, modal 1000 USC):**

| Simbol | 1 pip/gerak @ 0.05 lot | Scalping TP maks (1.0×ATR) | Intraday TP maks (2.25×ATR) | 50 USC butuh |
|---|---|---|---|---|
| EURUSD | 0.5 USC/pip | ~4.0 USC (TP 8 pip) | ~13.5 USC (TP 27 pip) | **100 pip** |
| USDJPY | ~0.31 USC/pip | ~2.5 USC (TP 8 pip) | ~8.4 USC (TP 27 pip) | **~161 pip** |
| XAUUSD | 5 USC per $1 | ~17.5 USC (TP $3.50) | ~78.8 USC (TP $15.75) — TEORI SAJA, lihat bawah | **$10.00** |
| BTCUSD | 0.05 USC per $100 | ~10.0 USC (TP $200) | ~45.0 USC (TP $900) | **$1.000** |

Asumsi ATR (tipikal, berubah dengan volatilitas): EURUSD/USDJPY M5 ≈ 8 pip, M15 ≈ 12 pip; XAUUSD M5 ≈ $3.50, M15 ≈ $7.00; BTCUSD M5 ≈ $200, M15 ≈ $400. Risiko SL di lot 0.05: Scalping EURUSD 2.8 USC / USDJPY 1.7 / XAU 12.25 / BTC 7.0; Intraday EURUSD 9.0 / USDJPY 5.6 / XAU **52.5 (5.25% — di atas guard 3%)** / BTC **30.0 (tepat 3.0%)**.

**Yang artinya "quick TP 50–200 USC" itu TIDAK cepat:** 50 USC butuh 100 pip EURUSD / 161 pip USDJPY / $10 emas / $1.000 BTC — itu pergerakan berjam-jam sampai berhari-hari, bukan TP cepat. 200 USC butuh 400 pip / ~645 pip / $40 / $4.000. **Tutup cepat yang nyata tetap quick profit $0.05/$0.10 per entry** — bukan TP 50 USC.

**Scale-in di modal $10 — batas nyata guard 3% (30 USC):** entry 1 via CalcLot menarget risiko 1% (10 USC). Scale-in 0.05 lot menambah risiko: EURUSD scalping +2.8 (total 12.8 → 15.6, 3 entry muat), USDJPY scalping +1.7 (muat 3), XAU scalping +12.25 (entry ke-2 muat, ke-3 tidak: 34.5 > 30), BTC scalping +7.0 (muat 3), EURUSD intraday +9.0 (muat 3: 19 → 28), USDJPY intraday +5.6 (muat 3), **XAU intraday +52.5 (TIDAK PERNAH muat: 10.5+52.5=63 > 30)**, **BTC intraday +30.0 (TIDAK PERNAH muat: 10+30=40 > 30)**. Jadi "3× lot 0.05" hanya penuh di scalping + intraday EURUSD/USDJPY; intraday XAU/BTC tidak pernah scale-in di $10 — guard bekerja sesuai desain (lebih sedikit entry, bukan martingale), tapi ekspektasi harus disesuaikan.

**Misi 1000 USC/hari — batas langit-langit (ceiling):** quick profit saja maksimal 200 USC/hari (scalping: 40 entry × 5 USC) atau 120 USC/hari (intraday quick: 12 × 10 USC). Bahkan dengan win rate **100%** dan semua trade kena TP penuh: entry 1 via CalcLot 1% memberi TP 14.3 USC (scalping, RR 1.43) / 15 USC (intraday, RR 1.5) per trade → langit-langit ≈ 572 USC/hari (semua scalping, 40 trade) atau ≈ 224 USC/hari (semua intraday + scale-in yang muat). **1000 USC/hari tidak tercapai di modal $10 dengan parameter ini, bahkan di skenario fantasi.** Misi adalah stop "mission complete" + bar progres jujur — bukan janji. Backtest yang akan menunjukkan angka harian sebenarnya (kemungkinan jauh di bawah 1000).

**TIDAK diubah di v1.29:** H2 (guard spread ≤20% SL — diputuskan backtest), M1–M3 (logika retest Santai — variabel backtest), semua konstanta strategi, bobot skor (selain +1 CRT), lot math selain guard scale-in, ambang quick profit, bridge/antrean perintah/multi-instance, Telegram/heartbeat selain pembacaan `newsLockUntil` di atas.

**Backtest — baseline sekarang v1.29 (SEMUA hasil pra-v1.29 TIDAK BERLAKU — JANGAN compile/backtest v1.28 atau lebih lama):** compile v1.29 di MetaEditor (F7, 0 errors; laporkan bila warning 'unknown to string' dari v1.20 masih ada + nomor barisnya). Satu mode sekali: EURUSD lalu XAUUSD, **Jun–Des 2026**, model *Every tick based on real ticks*, deposit **1000 USC**, `InpStartEnabled = true` (backtest-only), JPN225 OFF. Catat per mode: profit factor, max drawdown, win rate, total trade — nilai mode pemenang dari PF + Max DD, bukan jumlah win. Lalu out-of-sample **Jan–Mei 2026**. Setelah baseline: satu variabel sekali — Dow ON/OFF, CRT ON/OFF, news-lock ON/OFF (tidak bisa diuji di tester tanpa bridge — uji live/paper), scale-in ON/OFF (`InpScaleInEntries=1` vs 3), H2 spread guard, Santai M1/M2/M3, quiet-volume, flat-exit, ambang skor 5 vs 6.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| InpTelegramToken | (empty) | Bot token from BotFather |
| InpTelegramChatId | (empty) | Your Telegram user/chat id |
| InpTelegramPollSec | 5 | Telegram poll interval, seconds |
| InpStartEnabled | false | Start trading enabled — set `true` ONLY for backtests |
| InpRiskPercent | 1.0 | Target risk % of balance per trade |
| InpMaxRiskPercent | 20.0 | Max REAL risk % (min-lot floor) — skip trade if above |
| InpMinLot / InpMaxLot | 0.01 / 0.30 | Lot clamp for cent account (v1.27 — dulu max 0.05, menahan sizing di bawah target 1%) |
| InpMagic | 20261123 | Magic number — EA manages only its own trades |
| InpDailyLossPct | 3.0 | Daily loss limit % of equity |
| InpUseBreakeven | true | Move SL to entry at +R (per mode: +1R intraday, +0.7R scalping) |
| InpUseQuickProfit | true | Tutup cepat ON/OFF (v1.22; aktif hanya Scalping + Santai + Intraday Quick) |
| InpQuickProfitUSD | 0.05 | Ambang tutup cepat Scalping + Santai, USD (v1.27 — dulu 0.20) |
| InpQuickProfitUSDIntraday | 0.10 | Ambang tutup cepat Intraday Quick, USD (v1.27 — dulu 1.00) |
| InpDefaultMode | "intraday" | Mode saat EA pertama dipasang: "scalping" \| "intraday" \| "intraday_quick" \| "santai" (v1.26: 4 mode; "swing" ditunda) |
| InpUseQuietVolume | false | Filter volume sepi ON/OFF (v1.19, ide JPN225) — entry hanya bila RelVolume < InpRelVolumeMax |
| InpRelVolumeMax | 0.6 | Volume bar / normal jam yang sama: harus DI BAWAH |
| InpRelVolumeDays | 20 | Hari trading untuk baseline volume |
| InpRelVolumeMinDays | 7 | Minimal hari data, kalau kurang -> tidak ada trade |
| InpUseFlatHour | false | Tutup semua posisi di jam tertentu (GMT) ON/OFF (v1.19, ide JPN225) |
| InpFlatHourGMT | 20 | Jam tutup (GMT) — default = akhir sesi London+NY (0-23) |
| InpMinScore | 5 | Minimum confluence score (of 7; +1 bila S&D aktif → ambang efektif 6/8) |
| InpUseSupplyDemand | true | Supply & Demand ON/OFF (v1.13) — zona segar +1 skor, veto zona lawan; false = perilaku v1.12 persis |
| InpZoneBaseATR | 0.6 | Maks range base 3 bar (x ATR entry-TF) — base harus kecil/rapat |
| InpMinZoneStrength | 1.0 | Min gerakan menjauh dari zona (x ATR) — zona harus kuat |
| InpZoneLookback | 60 | Bar ke belakang untuk mencari zona (bar tertutup) |
| InpZoneTolATR | 0.2 | Toleransi harga di dalam zona (x ATR) untuk +1 skor |
| InpDashX | 6 | Posisi panel dashboard X (pixel dari kiri chart, v1.14) |
| InpDashY | 6 | Posisi panel dashboard Y (pixel dari atas chart, v1.14) |
| InpATRPeriod | 14 | ATR period (entry TF) |
| InpProfileBars | 100 | Volume Profile lookback (entry-TF bars) |
| InpEMAPeriod | 50 | Bias EMA period (bias TF) |
| InpServerGMTOffset | 2 | Selisih jam server broker terhadap GMT (Exness GMT+2 winter) — VERIFIKASI di VPS dengan Print TimeCurrent vs TimeGMT (v1.20, audit #4). **Perhatian musim:** Exness pindah ke **GMT+3 saat summer** — sesi bergeser 1 jam bila offset tidak diubah ke 3 (v1.27, L4). |
| InpMaxSpreadPointsBTC | 5000 | Max spread (points) bila _Digits <= 2 (BTCUSD) — 30 pts = $0,30 akan memblokir hampir semua entry BTC; verifikasi spread live di VPS (v1.20, M3) |
| InpMaxSpreadPoints | 30 | Max spread in points (0 = no limit) |
| InpUseSession | true | Trade only in session hours |
| InpSessionStartGMT / InpSessionEndGMT | 7 / 20 | London + New York hours (GMT) |
| InpMinADX | 20 | Min ADX (bias TF) untuk entry (0 = filter mati) — skip saat ranging |
| InpADXPeriod | 14 | ADX period (bias TF) |
| InpATRMinRatio | 0.6 | Min ATR / rata-rata ATR — skip kalau pasar mati |
| InpATRMaxRatio | 1.8 | Max ATR / rata-rata ATR — skip kalau pasar meledak |
| InpATRSMAPeriod | 50 | Bar untuk rata-rata ATR |
| InpMaxChaseATR | 0.5 | Max jarak entry dari close bar sinyal, dalam ATR (0 = no-chase mati) |
| InpUseDowFilter | true | Filter Dow ON/OFF (v1.29) — tren harus searah entry; RANGE = ambang skor +1 |
| InpDowLookback | 5 | Bar ke belakang untuk swing Dow (fraktal 2 bar tiap sisi) |
| InpDowConfirmBars | 2 | Bar tertutup konfirmasi setelah swing Dow |
| InpUseCrt | true | CRT ON/OFF (v1.29) — rejection valid searah bias = +1 skor (cap 8/7) |
| InpCrtLookback | 10 | Bar ke belakang untuk candle acuan CRT (range terbesar) |
| InpDailyProfitTargetUSC | 1000.0 | Target profit harian misi (USC, v1.29) — tercapai = tidak ada entry baru hari itu (0 = misi mati) |
| InpScaleInEntries | 3 | Maks entry per setup (v1.29; 1 = tanpa scale-in; maks 3) |
| InpScaleInLot | 0.05 | Lot TETAP tiap entry scale-in (v1.29; bukan hasil CalcLot) |
| InpBridgeUrl | "https://ect-terminal.vercel.app" (default v1.26) | URL dasar website E.C.T (kosongkan hanya bila pakai server sendiri; tanpa token, bridge tetap mati) |
| InpBridgeToken | "" (kosong = bridge mati) | Token bridge PRIBADI member (dibuat di halaman /ea website) |
| InpHeartbeatSec | 30 | Interval heartbeat ke website (detik) |

## Jembatan Website ↔ EA (v1.12) — kontrol Start/Stop + Mode dari website

MT5 tidak punya API inbound — EA tidak bisa dipanggil dari luar. Karena itu
jembatan ini bekerja sebaliknya: **EA yang menjangkau keluar** ke website.

**Cara kerja:**
1. **Heartbeat** — EA mengirim statusnya ke website tiap `InpHeartbeatSec`
   (default 30 detik): `POST {InpBridgeUrl}/api/ea/heartbeat` dengan header
   `X-EA-TOKEN`. Isinya: magic, versi, simbol, **mode aktif**, running/stopped, tahap pipeline,
   **saldo, ekuitas, margin, margin bebas, level margin, floating P/L**,
   trade hari ini, PnL harian, **trade terakhir yang tertutup** (tiket, simbol,
   arah, lot, profit, waktu tutup), posisi terbuka (simbol, arah, lot, entry,
   SL/TP, profit berjalan), dan kejadian terakhir.
2. **Perintah** — EA mengambil perintah lewat polling:
   `GET {InpBridgeUrl}/api/ea/command` (header yang sama). Perintah yang
   tersedia: `start` (aktifkan trading), `stop` (berhenti buka entry baru,
   posisi terbuka tetap dikelola), `close` (tutup posisi terbuka), dan `mode`
   (`{"action":"mode","mode":"scalping"|"intraday"}` — ganti mode
   trading; 1 mode per member, berlaku untuk semua instance EA-nya; EA
   membuang setup lama dari timeframe sebelumnya dan memberitahu lewat
   Telegram; **v1.19: perintah mode "swing" diabaikan + dicatat di log** — Swing ditunda). Perintah dieksekusi lewat jalur yang sama dengan perintah Telegram (`/start`, `/stop`,
   `/close`), jadi perilakunya identik. Satu perintah hanya dieksekusi sekali.
3. **Website** — status EA tampil live di halaman `/ea` (panel Kontrol EA),
   di divisi EA pada Kantor AI (`/kantor-ai`), dan di `/robot`. Member VIP
   aktif menekan tombol Mulai / Hentikan / Tutup Posisi dari `/ea` tanpa
   membuka MetaTrader.

**Monitoring P&L (ala MT5, tanpa buka MT5):**
- Website menyimpan, per member: snapshot terakhir + **riwayat trade tertutup**
  (maks 100 terakhir, didedup berdasarkan nomor tiket) + **riwayat ekuitas**
  (satu titik per 5 menit, maks 48 jam). Semua angka berasal dari heartbeat EA —
  website **tidak pernah** memakai API broker dan **tidak pernah** meminta
  password MT5 member (broker retail memang tidak menyediakan API publik untuk
  saldo member).
- **P&L hari ini** = jumlah profit trade yang tertutup hari ini (tanggal WIB) +
  floating P/L berjalan. **P&L kemarin** = jumlah profit trade yang tertutup
  kemarin. Bila tidak ada data sama sekali pada hari itu (EA tidak melapor),
  nilainya ditampilkan "Belum ada data" — bukan 0.
- Bila heartbeat terakhir sudah lebih dari 120 detik, panel menampilkan
  peringatan "Data terakhir jam X — EA mungkin offline" dan angka-angka
  ditampilkan redup sebagai data terakhir, bukan data live.
- Keterbatasan: EA hanya melaporkan SATU trade tertutup terakhir per heartbeat.
  Dengan maks 1 posisi dan maks 3 trade/hari (intraday), trade yang terlewat praktis tidak
  terjadi; di mode Scalping (maks 10/hari) peluang dua trade tertutup dalam satu interval 30 detik sedikit lebih besar — bila terjadi, yang pertama
  bisa tidak tercatat di riwayat website (PnL hariannya tetap benar karena
  `g_dailyPnL` EA diakumulasi sendiri di `CheckClose`).

**Token per member (bukan satu token global):**
- Setiap member VIP punya token bridge sendiri. Token dibuat di halaman `/ea`
  (tombol "Buat Token Bridge") — yang disimpan server hanya **hash SHA-256**-nya.
  Token mentah hanya ditampilkan **sekali** saat dibuat; salin ke input
  `InpBridgeToken` di EA. Token yang hilang hanya bisa diganti lewat
  "Regenerasi Token" (token lama langsung tidak berlaku).
- EA member A yang polling dengan token A hanya menerima perintah member A dan
  hanya terlihat status EA-nya sendiri. Member Pro, kedaluwarsa, atau suspend
  tidak bisa memerintah (ditolak 403). Token tidak pernah dicatat di log.

**Setup (sekali saja, di MT5 member):**
1. Unduh file EA dari halaman `/ea` website, salin ke `MQL5/Experts`.
2. MT5 → Tools → Options → Expert Advisors → centang "Allow WebRequest for
   listed URL", tambahkan URL website (`https://ect-terminal.vercel.app`).
3. Pasang EA ke chart, isi `InpBridgeToken` (token pribadi dari `/ea`) —
   `InpBridgeUrl` sudah default terminal produksi (v1.26). Compile (F7),
   backtest 3–6 bulan, aktifkan Algo Trading.
4. Setelah EA jalan, statusnya muncul di `/ea` — tombol Start/Stop di website
   baru berpengaruh.

**Batas jujur — baca dulu:**
- Website hanya menghidupkan/mematikan trading di EA yang **sudah terpasang
  dan berjalan di MT5** (VPS/PC member). Website **tidak bisa** menginstal atau
  meluncurkan MT5 sendiri.
- Kegagalan WebRequest (internet putus, server tidak merespons) tidak pernah
  memblokir logika trading EA — hanya satu baris di log, tanpa retry storm.
- Di Strategy Tester, bridge mati total (tidak ada jaringan di tester).
- Bridge baru aktif setelah EA dicompile dan jalan di Windows (VPS/PC). Uji
  live end-to-end belum bisa dilakukan dari VM ini.

## E.C.T SNIPER ENTRY V3 — indikator sinyal (bukan EA)

`ECT_SniperEntry_V3.mq5` adalah indikator dashboard gaya "E.C.T SNIPER ENTRY V3" dari screenshot: garis HalfTrend di chart, panah BUY/SELL, panel gelap berisi sinyal terakhir (entry, SL, TP1/TP2/TP3), statistik sinyal dari histori chart, dan info market (tren, garis HalfTrend, efisiensi tren, ATR, spread live).

**Yang penting, dibaca dulu:**
- Ini indikator saja — **tidak pernah buka trade**. Sinyal hanya tampil di chart + Alert/push kalau diaktifkan.
- **Belum di-compile dan belum di-backtest di sini** — VM ini tidak punya MT5/MetaEditor. Harus compile dulu dengan F7 di MetaEditor (Windows). Kalau compiler menampilkan error, kirim teks errornya, nanti diperbaiki.
- **MT5 di HP tidak bisa menjalankan indikator custom.** Sama seperti EA, indikator ini butuh MT5 desktop di Windows (VPS).
- **NO REPAINT:** sinyal hanya dihitung dari bar yang sudah tutup (bar [1]), bukan bar yang sedang berjalan. Sinyal yang sudah muncul tidak akan pindah/hilang.
- **Arah TP/SL sudah benar** (tidak meniru bug di screenshot): BUY → TP di atas entry, SL di bawah; SELL → TP di bawah entry, SL di atas. SL = garis HalfTrend di bar sinyal, dilebarkan minimal 1× ATR kalau terlalu rapat. TP1/TP2/TP3 = 1×/2×/3× jarak entry–SL (bisa diubah di input).
- Statistik di panel itu **histori in-sample dari chart yang terlihat, bukan backtest** — angka TP-hit di masa lalu tidak menjamin hasil ke depan. Kalau satu bar menyentuh SL dan TP sekaligus, dihitung SL (konservatif).

**Cara install:** copy file ke `MQL5/Indicators/` di folder data MT5 → buka di MetaEditor (F4) → tekan F7 untuk compile → di MT5, drag `ECT_SniperEntry_V3` dari Navigator > Indicators ke chart XAUUSD M30 (bisa dipakai di pair/timeframe lain). Alert sinyal: `InpAlertSignal = true`; push ke HP: `InpPushSignal = true` + aktifkan Tools > Options > Notifications di MT5.

**Input utama:** `InpAmplitude` (2), `InpATRPeriod` (100), `InpHistoryBars` (500), `InpTP1Mult`/`InpTP2Mult`/`InpTP3Mult` (1/2/3), `InpMinR_ATR` (1.0), posisi panel (`InpPanelCorner`, `InpPanelX`, `InpPanelY`), warna, `InpShowArrows`, `InpAlertSignal`, `InpPushSignal`.

## Files

- `EnigmaSMC_EA.mq5` — the EA
- `ECT_SniperEntry_V3.mq5` — the sniper dashboard indicator (signals only, no trading)
- `README.md` — this file
- `TELEGRAM_SETUP.md` — BotFather + chat id + commands
