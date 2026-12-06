//+------------------------------------------------------------------+
//|                                              EnigmaSMC_EA.mq5    |
//|  EnigmaSMC EA v1.30 — SUPER (Dow + CRT + news-lock + misi harian)  |
//|  Smart Money Concept + Supply & Demand + Volume Profile EA (MT5)  |
//|  Cent account $10 (= 1,000 USC). Telegram controlled.             |
//|  v1.30 (2026-12-06): FIX bug spread emas — cap 30 points forex     |
//|   (5 digit) memblokir SEMUA entry XAUUSD (3 digit, spread normal   |
//|   ~200 pts = $0,20; backtest emas 0 trade di semua mode). Cap      |
//|   sekarang per digit: >=4 digit 30, 3 digit (emas) 600, <=2 digit  |
//|   5000. Cek broker yang tadinya diam (stops level, spread>20% SL,  |
//|   margin) kini menulis alasan blokir. Logika strategi TIDAK berubah.|
//|                                                                    |
//|  PIPELINE (ketat, 4 tahap):                                          |
//|   ANALISA   — scan struktur + skor confluence /8 (bar tertutup saja) |
//|   EKSEKUSI  — setup valid (skor >= 6 + searah bias mode + filter     |
//|               rezim & volatilitas lolos), menunggu kondisi entry     |
//|   ENTRY     — posisi terbuka, SL/TP terpasang, breakeven di +R mode  |
//|   TP        — hasil: TP kena (atau SL kena — itu juga hasil)          |
//|   QUICK (v1.22, ambang dikoreksi ke skala cent di v1.27): tutup     |
//|   cepat saat floating profit >= ambang USD, jangan tunggu TP —      |
//|   Scalping $0.05, Santai $0.05, Intraday Quick $0.10. Intraday      |
//|   Normal: quick profit MATI, pakai TP normal.                       |
//|  Filter adaptif: ADX timeframe bias (skip saat ranging), ATR vs      |
//|  rata-ratanya (skip saat pasar mati atau meledak), veto bias,         |
//|  no-chase (skip kalau harga sudah lari > 0.5 ATR dari bar sinyal,     |
//|  dua arah sejak v1.20).                                               |
//|  Skor /8: bias (EMA50, timeframe mode) + BOS + sweep + OB             |
//|  + volume + POC/Value Area + S&D zona segar. Masuk hanya skor >= 6,  |
//|  searah bias (bila S&D dimatikan, skor /7 dan ambang 5 = v1.12).    |
//|  JUJUR: EA ini TIDAK menjanjikan profit dan TIDAK bisa               |
//|  menghilangkan loss. Loss pasti terjadi. EA ini juga TIDAK          |
//|  menjamin profit HARIAN — tidak ada EA yang bisa. Tugas EA hanya    |
//|  mencari setup dengan expectancy positif selama BANYAK trade —       |
//|  itu pun baru terbukti lewat backtest, bukan janji. Jangan pakai    |
//|  uang yang tidak siap hilang.
//|   - Risk 1% per trade (lot computed from SL distance), NO          |
//|     martingale / grid / hedging / averaging down                   |
//|  HONEST LIMIT (v1.27 — matematika cent DIKOREKSI; versi lama       |
//|  100x kebesaran): 1 cent lot = 1.000 unit = 0,01 standard lot.     |
//|  0,01 lot EURUSD = 10 unit, 1 pip ≈ 0,1 USC — SL 20 pip = 2 USC    |
//|  ($0,02 = 0,2% akun $10), BUKAN $2 = 20%. Risiko 1% (10 USC) di   |
//|  SL 20 pip tercapai di lot 0,05. Yang membatasi sizing adalah cap  |
//|  InpMaxLot (scalping butuh lot besar karena SL-nya pendek) dan     |
//|  floor lot minimum (XAU/BTC intraday: risiko riil 1–2,2%). Bila    |
//|  risiko riil lot minimum melebihi InpMaxRiskPercent, EA skip       |
//|  trade dan menulisnya di dashboard. (Lihat README.)                |
//|  v1.20: anggaran loss harian juga dicek SEBELUM entry. (Koreksi    |
//|  v1.27: klaim lama "aturan 1%/3% tidak bisa dipenuhi dengan lot    |
//|  minimum" itu SALAH — matematika cent-nya 100x kebesaran. Risiko   |
//|  1% tercapai di lot ~0,05 EURUSD; cek anggaran hanya memblokir     |
//|  bila sisa jatah loss hari itu < risiko trade — itu memang          |
//|  fungsinya, bukan bug.)                                            |
//|  News lock (v1.29): website mengunci entry 60 menit setiap alert     |
//|  fundamental (POST /api/alerts) — EA membaca newsLockUntil dari      |
//|  jawaban heartbeat. Telegram via WebRequest to api.telegram.org      |
//|  (add it to MT5 Tools > Options > Expert Advisors > WebRequest).    |
//|  BRIDGE WEBSITE <-> EA (v1.11): EA melaporkan status ke website     |
//|  (POST /api/ea/heartbeat tiap InpHeartbeatSec) dan mengambil         |
//|  perintah Start/Stop/Close dari website (GET /api/ea/command).      |
//|  Aktif hanya bila InpBridgeToken diisi (v1.26: InpBridgeUrl         |
//|  default = terminal produksi). Token = token bridge PRIBADI member  |
//|  (dibuat di halaman /ea website, hanya hash-nya disimpan server).   |
//|  Website tidak bisa menjalankan MT5; EA harus sudah jalan di        |
//|  VPS/PC member. Token Telegram + chat ID masih diisi sekali saat    |
//|  attach (sampai endpoint config jadi — lihat README).               |
//|  MULTI-INSTANCE (v1.28, Blocker 2): tiap instance polling dengan    |
//|  ?instance=<simbol chart ini>. Perintah TIDAK dikonsumsi sekali     |
//|  baca — server mencatat ack per simbol (deliveredTo) dan baru       |
//|  menandai terkirim bila SEMUA instance yang pernah heartbeat sudah  |
//|  mengambilnya; panel /ea menampilkan "Dikonfirmasi X/Y instance".   |
//|  Perintah close kedaluwarsa 10 menit di server (pengaman EA: 70     |
//|  menit, toleransi salah offset GMT 1 jam) supaya close basi tidak   |
//|  menutup posisi baru yang dibuka setelahnya. Mode/start/stop        |
//|  adalah state (idempotent) — pengiriman ulang tidak mengubah apa-   |
//|  apa; close saat flat adalah no-op. HandleCommand /start & /stop    |
//|  hanya bereaksi bila state BERUBAH (tanpa itu, pengiriman ulang     |
//|  tiap 30 detik = spam Telegram + reset g_state sia-sia).            |
//|  DOW + CRT + NEWS-LOCK + MISI (v1.29 — 3 strategi baru Gemini):      |
//|   Dow formal: swing HH/HL/LH/LL di TF bias (fraktal + konfirmasi    |
//|   close). Tren searah = syarat entry mode skor; RANGE_CHOP = ambang  |
//|   skor +1 (7/8); tren berlawanan = veto. Santai Gate 1 = Dow + EMA  |
//|   + ADX sepakat. CRT: candle acuan = range terbesar N bar terakhir  |
//|   di TF entry; rejection valid searah bias = +1 skor (cap 8). CRT   |
//|   tidak pernah membuka trade sendiri. News lock: alert fundamental  |
//|   mengunci entry 60 menit (EA baca newsLockUntil dari heartbeat) —  |
//|   posisi terbuka tetap dikelola normal (SL/TP/BE/quick). Misi       |
//|   harian: target InpDailyProfitTargetUSC (default 1000 USC = $10) — |
//|   tercapai = tidak ada entry baru hari itu ("MISI SELESAI").        |
//|   Scale-in piramida: entry 2-3 (lot tetap InpScaleInLot) hanya bila  |
//|   entry sebelumnya sudah +0.5R; total risiko setup dibatasi 3%       |
//|   ekuitas (lebih sedikit entry bila tidak muat — bukan martingale).  |
//|   Quick profit tetap PER POSISI (bukan total) supaya piramida bisa  |
//|   tumbuh: entry 1 ditutup quick saat +$0.05, entry 2/3 tetap jalan. |
//|   JUJUR (v1.29): target 1000 USC/hari = 100% modal/hari — BUKAN     |
//|   janji. Di lot 0.05, TP maks per entry cuma ~2,5 USC (USDJPY       |
//|   scalping) sampai ~45 USC (BTCUSD intraday); XAUUSD intraday       |
//|   ~79 USC hanya teori — di lot 0.05 risiko SL-nya 52,50 USC         |
//|   (5,25%) sehingga scale-in diblokir guard 3% (lihat README).       |
//|   Misi adalah stop "mission complete" + bar progres jujur; angka     |
//|   harian sebenarnya hanya dibuktikan backtest. Semua hasil           |
//|   backtest pra-v1.29 TIDAK BERLAKU lagi — baseline diulang dari nol. |
//|  MODES (v1.12) — 1 mode per member, dipilih manual di website       |
//|  (/ea) dan dikirim ke EA lewat perintah bridge {"action":"mode"}.    |
//|  Mode HANYA mengganti parameter di bawah. Mode skor (Scalping,     |
//|  Intraday, Intraday Quick) memakai logika SMC + skor /8 + SEMUA     |
//|  guard (daily loss 3%, max real-risk 20% skip, spread, sesi,        |
//|  ADX/ATR/no-chase, re-validasi setup). Santai TIDAK punya skor —    |
//|  3 gerbang (bias M15 + setup M5 + retest M1) tanpa QualSetup /      |
//|  SetupFresh / ChaseOK; guard spread, sesi, ADX/ATR, volume sepi,    |
//|  anggaran loss harian, veto zona lawan, dan cek broker tetap        |
//|  aktif. InpDefaultMode = mode saat EA pertama dipasang.             |
//|    intraday (default, = perilaku v1.11 persis): bias H1 + entry     |
//|      M15, SL 1.5xATR (struktur, cap 3xATR), TP = SL x 1.5R,         |
//|      breakeven +1R, maks 3 trade/hari. QUICK PROFIT MATI.           |
//|    intraday_quick (v1.25): parameter IDENTIK dengan intraday,       |
//|      tapi quick profit NYALA $0.10 (tutup cepat, jangan tunggu TP;   |
//|      v1.27: dulu $1.00 — tidak pernah bisa kena sebelum TP).         |
//|    scalping: bias M15 + entry M5, SL 0.7xATR (cap 1.5xATR),         |
//|      TP 1.0xATR (= SL x 1.43R), breakeven +0.7R, maks 10/hari.       |
//|      Quick profit NYALA $0.05 (v1.27: dulu $0.20 — tidak pernah     |
//|      bisa kena sebelum TP di sizing cent).                          |
//|    santai (v1.26): bias M15 + setup M5 (OB/FVG/sweep/SNR) +        |
//|      retest M1, SL 0.7xATR (cap 1.5xATR), TP 1.0xATR, breakeven     |
//|      +0.7R, maks 10/hari. Quick profit NYALA $0.05 (v1.27). TANPA skor /8. |
//|  SWING DITUNDA (v1.19, permintaan user 2026-12-04): EA punya 4      |
//|  mode — Scalping + Intraday + Intraday Quick + Santai. Perintah     |
//|  bridge mode "swing" diabaikan + dicatat di log (mode aktif tidak   |
//|  berubah). Swing bisa kembali nanti kalau user minta.               |
//|  SANTAI MODE (v1.26) — scalping retest, TANPA skor /8:              |
//|   Gerbang 1 — BIAS M15: close M15 vs EMA50 + ADX(14) M15 >= 20.    |
//|   Gerbang 2 — SETUP M5 (searah bias): zona OB / FVG belum terisi,  |
//|   sweep swing M5, atau harga di zona S&D/SNR segar. Zona disimpan  |
//|   (harga + arah + jam bar M5), berlaku maks 12 bar M5.             |
//|   Gerbang 3 — RETEST M1: bar M1 tertutup menyentuh zona (sumbu)    |
//|   lalu close kembali searah bias. Close M1 menembus zona melawan   |
//|   bias = setup GUGUR. Tanpa retest, TIDAK ADA entry.                |
//|   SL/TP/breakeven/maks trade = Scalping (0.7xATR / 1.0xATR /       |
//|   +0.7R / 10 per hari), quick profit $0.05 (v1.27). Dashboard baris Score  |
//|   menampilkan tahap setup ("WAIT" / "SETUP OB" / dst), bukan /8.   |
//|   Backtest: attach di chart M5 (EA baca M15/M5/M1 sendiri).        |
//|  CATATAN JUJUR: brief awal menulis intraday "SL 1xATR", tapi kode    |
//|  v1.11 memakai SL dasar 1.5xATR — v1.12 MEMPERTAHANKAN 1.5xATR       |
//|  untuk intraday supaya perilaku default IDENTIK dengan v1.11.        |
//|  SUPPLY & DEMAND (v1.13) — zona segar +1 skor, veto zona lawan:      |
//|   Zona demand = rally-base-rally, zona supply = drop-base-drop,      |
//|   dihitung dari BAR TERTUTUP saja (no repaint). Base = 3 bar         |
//|   rapat (range <= InpZoneBaseATR x ATR entry-TF); bar rally          |
//|   menembus base dan harga menjauh >= InpMinZoneStrength x ATR.       |
//|   Leg-in (v1.20): sebelum base, harga pernah bergerak >= minDep      |
//|   dari sisi datangnya (demand: ada bar yang close di bawah baseLow   |
//|   - minDep; supply: sebaliknya) — tanpa ini zona hanya base-rally.  |
//|   Zona SEGAR = harga belum pernah kembali ke zona sejak terbentuk    |
//|   (belum dites / unmitigated). +1 skor bila entry di dalam zona      |
//|   segar searah — skor jadi /8, ambang efektif 6/8 (75%, setara      |
//|   ketatnya dengan 5/7 dulu; bila S&D dimatikan skor kembali /7      |
//|   dan ambang 5, sama persis seperti v1.12 — nol regresi). VETO:      |
//|   setup GUGUR bila ada zona segar LAWAN di antara entry dan TP       |
//|   (long ke supply segar, short ke demand segar) — harga harus        |
//|   menembus zona itu dulu sebelum TP. Order Block yang sudah ada      |
//|   TIDAK diduplikasi: OB adalah bentuk S&D versi SMC; S&D di sini    |
//|   menambah zona fresh + veto, bukan OB kedua.                        |
//|  JPN225 IDEAS (v1.19) — filter volume sepi + flat exit per jam:     |
//|   Ide dari studi JPN225 Quiet Drift (MQL5 Code Base, gratis, baca   |
//|   ~/workspace/ea-study/jpn225/STUDY-ID.md). KEDUA fitur default     |
//|   MATI (false) — v1.19 dengan input default trading PERSIS seperti  |
//|   v1.18 (nol regresi). Nyalakan satu-satu saat backtest untuk        |
//|   mengukur efeknya (lihat README).                                  |
//|   (1) Filter volume sepi: tick volume bar sinyal < 60% dari         |
//|   rata-rata tick volume DI JAM YANG SAMA selama 20 hari trading      |
//|   sebelumnya (min 7 hari data, kalau kurang -> tidak ada trade).     |
//|   Dihitung dari BAR TERTUTUP saja (no repaint), di timeframe        |
//|   entry, cache per bar baru — murah di Strategy Tester. Tick        |
//|   volume BERGANTUNG feed broker — ambang 0,6 di Exness cent harus   |
//|   divalidasi ulang lewat backtest, bukan angka universal.           |
//|   (2) Flat exit per jam: tutup semua posisi saat jam GMT mencapai   |
//|   InpFlatHourGMT (default 20 = akhir sesi London+NY). Dicek tiap   |
//|   tick, pakai GmtNow() (TimeCurrent - InpServerGMTOffset, v1.20)    |
//|   agar konsisten dengan SessionOK(). JAM ADALAH GMT — verifikasi    |
//|   offset server broker di VPS (Print TimeCurrent vs TimeGMT).       |
//|   Flat close dicatat sebagai "FLAT EXIT" (bukan TP/SL) di Last      |
//|   Event + statistik sesi. v1.19 default OFF = logika trading       |
//|   v1.18 persis — backtest baseline v1.18 tetap berlaku.             |
//|  AUDIT FIXES (v1.20) — temuan audit Claude atas v1.19, semua        |
//|  terkonfirmasi + diperbaiki (detail di README): (1) ArraySetAsSeries|
//|  — array harga HARUS series ([0]=bar berjalan); (2) anggaran loss   |
//|  harian sebelum entry + tutup posisi saat limit kena; (3) limit      |
//|  harian tidak lagi mematikan EA permanen; (4) offset GMT eksplisit   |
//|  InpServerGMTOffset (default 2 = Exness winter); (5) OnTick          |
//|  diurut ulang (DailyCheck/close/BE/flat dulu) + gerbang entry        |
//|  setelah jam flat + flat wrap-safe; (6) guard volume sepi + Vol      |
//|  point dari filter sepi saat ON; (7) 1 entry per bar + cooldown      |
//|  30 dtk + cek broker (stops level, spread, margin); (8) fraktal     |
//|  dari bar tertutup; (9) OB dari bar BOS; (10) FVG belum terisi +     |
//|  POC diskon/premium; (11) sweep vs swing lama; (12) SL dari sisi     |
//|  entry + buffer 0.1 ATR; (13) S&D leg-in + freshness bar [1] +       |
//|  veto overlap + ChaseOK dua arah; (14) lot MathFloor + epsilon +     |
//|  TICK_VALUE_LOSS + guard maxLot<minLot; (15) HasOwnPosition iterasi  |
//|  semua posisi (magic); (16) P/L tutup via POSITION_IDENTIFIER +      |
//|  komisi/swap + label BE HIT + pulih posisi saat restart; (17) mode   |
//|  case-insensitive + cek rollback indikator; LOW: cek PositionModify, |
//|  timeout WebRequest dipendek + antrean Telegram OnTick, CHoCH        |
//|  dihapus dari klaim (hanya BOS yang diimplementasi). BASELINE        |
//|  HARUS DIULANG DARI NOL — angka pra-fix tidak bisa dibanding         |
//|  angka pasca-fix (strategi yang dijalankan sebelumnya bukan yang     |
//|  dimaksud karena bug #1).                                            |
//|  DASHBOARD v1.18 — jarak vertikal dilebarin lagi + label " :" +    |
//|   spread pips + BUY/SELL, logika trading TIDAK berubah: header      |
//|   Y=10, sub Y=42, badge Y=68, strip pertama Y=102, baris 30px,     |
//|   VAL_X=180 (label " :" tetap tidak nempel nilai), panel 380x758,  |
//|   event max 30 karakter/baris. Label semua pakai " :" ("Balance :", |
//|   "Spread :" dst, juga di teks /status Telegram). Spread tampil    |
//|   live dalam pips ("Melebar %.1f pips", pip = 10 point di simbol    |
//|   3/5 digit; simbol 2 digit seperti BTC tampil dolar, "Melebar      |
//|   $10.00" — bukan "1000.0 pips" (v1.27 L2)) — bukan angka hardcode.  |
//|   Score tampil BUY/SELL, bukan LONG/SHORT (juga di /status).        |
//|   Dihitung dengan model scaling 200%: tinggi teks = font x 2,0,     |
//|   kapital/angka 12px/karakter di font 8.                            |
//|   Panel slate terang C'30,41,59' + border C'100,116,139', strip     |
//|   section biru gaya TW, badge ON/OFF, grid 2 kolom, statistik sesi  |
//|   nyata, posisi panel diatur InpDashX / InpDashY. v1.18 = v1.17     |
//|   trading logic unchanged — hasil backtest IDENTIK dengan           |
//|   v1.13/v1.14/v1.15/v1.16/v1.17, jadi perbandingan v1.12-vs-v1.13    |
//|   tetap berlaku (tes v1.18 di periode yang sama).                   |
//+------------------------------------------------------------------+
#property copyright "EnigmaSMC_EA — paper/demo first, no profit promise"
#property version   "1.30"
#property strict

#include <Trade\Trade.mqh>

//--- inputs: Telegram
input string InpTelegramToken   = "";          // Telegram bot token (from BotFather)
input string InpTelegramChatId  = "";          // Telegram chat id (your user id)
input int    InpTelegramPollSec = 5;           // Telegram poll interval (seconds)
input bool   InpStartEnabled    = false;       // Start trading enabled (true = trade without waiting for /start; use true ONLY for backtests)
//--- inputs: bridge website <-> EA (jembatan ke terminal E.C.T)
//   URL default = terminal produksi (v1.26) — member hanya perlu
//   menempel token bridge PRIBADI (dibuat di halaman /ea) agar EA
//   melaporkan status ke website dan menerima perintah Start/Stop/
//   mode dari halaman /ea. Kosongkan URL hanya bila pakai server
//   sendiri; tanpa token, bridge tetap MATI (Telegram saja).
input string InpBridgeUrl    = "https://ect-terminal.vercel.app";  // URL dasar website (default = terminal produksi; tanpa / di akhir)
input string InpBridgeToken  = "";          // Token bridge pribadi member (dari halaman /ea)
input int    InpHeartbeatSec = 30;          // Interval heartbeat ke website (detik)
//--- inputs: risk (cent account, balance ~1,000 USC)
input double InpRiskPercent     = 1.0;         // Risk % of balance per trade (target)
input double InpMaxRiskPercent  = 20.0;        // Max REAL risk % allowed (min-lot floor) — skip trade if above
input double InpMinLot          = 0.01;        // Minimum lot
input double InpMaxLot          = 0.30;        // Maximum lot (cent account cap — v1.27: 0.30 agar sizing risiko 1% tercapai; CalcLot tetap menarget 1%, cap hanya batas atas)
input ulong  InpMagic           = 20261123;    // Magic number (EA manages only its own trades)
input double InpDailyLossPct    = 3.0;         // Daily loss limit % of equity — stops trading for the day
input bool   InpUseBreakeven    = true;        // Move SL to breakeven at +g_beR (per mode)
//--- inputs: mode trading (v1.12 — satu mode per member, dipilih di website)
//   Parameter RR / maks trade/hari / SL-ATR / breakeven TIDAK lagi input
//   terpisah — semuanya diatur tabel mode (lihat header). Intraday =
//   nilai v1.11 persis (RR 1.5, maks 3/hari).
input string InpDefaultMode     = "intraday";  // Mode saat EA pertama dipasang: "scalping" | "intraday" | "intraday_quick" | "santai"
//--- inputs: strategy
input int    InpMinScore        = 5;           // Minimum confluence score to enter (of 7; +1 bila S&D aktif → ambang efektif 6/8)
input int    InpATRPeriod       = 14;          // ATR period (entry TF)
input int    InpProfileBars     = 100;         // Volume Profile lookback (entry-TF bars)
input int    InpEMAPeriod       = 50;          // Bias EMA period (bias TF)
//--- inputs: supply & demand (v1.13 — zona segar +1 skor, veto zona lawan)
//   ON default (user minta S&D di strategi). Matikan (false) = perilaku
//   v1.12 persis (skor /7, ambang 5). Zona dihitung dari bar tertutup
//   saja (no repaint); Order Block yang sudah ada TIDAK diduplikasi.
input bool   InpUseSupplyDemand = true;        // Supply & Demand ON/OFF
input double InpZoneBaseATR     = 0.6;         // Maks range base 3 bar (x ATR entry-TF) — base harus kecil/rapat
input double InpMinZoneStrength = 1.0;         // Min gerakan menjauh dari zona (x ATR) — zona harus kuat
input int    InpZoneLookback    = 60;          // Bar ke belakang untuk mencari zona (bar tertutup)
input double InpZoneTolATR      = 0.2;         // Toleransi harga di dalam zona (x ATR) untuk +1 skor
//--- inputs: JPN225 ideas (v1.19 — filter volume sepi + flat exit per jam)
//   Default MATI (false) — v1.19 dengan input default trading PERSIS
//   seperti v1.18 (nol regresi). Nyalakan satu-satu saat backtest
//   untuk mengukur efeknya (lihat README). Jam flat exit adalah GMT,
//   sama seperti SessionOK() — sesuaikan bila server broker beda zona.
input bool   InpUseQuietVolume  = false;       // Filter volume sepi ON/OFF (JPN225)
input double InpRelVolumeMax    = 0.6;         // Volume bar / normal jam yang sama: harus DI BAWAH
input int    InpRelVolumeDays   = 20;          // Hari trading untuk baseline volume
input int    InpRelVolumeMinDays = 7;          // Minimal hari data, kalau kurang -> tidak ada trade
input bool   InpUseFlatHour     = false;       // Tutup semua posisi di jam tertentu (GMT) ON/OFF
input int    InpFlatHourGMT     = 20;          // Jam tutup (GMT) — default = akhir sesi London+NY (0-23)
input bool   InpUseQuickProfit  = true;        // Tutup cepat saat floating profit >= ambang (USD) — jangan tunggu TP (v1.22; aktif hanya Scalping + Santai + Intraday Quick sejak v1.26)
input double InpQuickProfitUSD  = 0.05;        // Ambang profit (USD) tutup cepat mode Scalping + Santai — 0.05 = $0.05 (v1.27; dulu 0.20 — TIDAK PERNAH bisa kena sebelum TP di sizing cent, lihat README)
input double InpQuickProfitUSDIntraday = 0.10;  // Ambang profit (USD) tutup cepat mode Intraday Quick — 0.10 = $0.10 (v1.27; dulu 1.00 — TIDAK PERNAH bisa kena sebelum TP, lihat README)
//--- inputs: filters
input int    InpMaxSpreadPoints = 30;          // Max spread in points (0 = no limit)
input int    InpMaxSpreadPointsBTC = 5000;     // Max spread (points) bila _Digits <= 2 (BTCUSD) — 30 pts = $0,30 akan memblokir hampir semua entry BTC; verifikasi spread live di VPS dan sesuaikan (v1.20 M3)
input int    InpMaxSpreadPointsGold = 600;     // Max spread (points) bila _Digits == 3 (XAUUSD: spread normal ~200 pts = $0,20; cap 30 pts forex memblokir semua entry emas — v1.30)
input bool   InpUseSession      = true;        // Trade only in session hours
input int    InpSessionStartGMT = 7;           // Session start hour (GMT)
input int    InpSessionEndGMT   = 20;          // Session end hour (GMT)
input int    InpServerGMTOffset = 2;           // Selisih jam server broker terhadap GMT (Exness GMT+2 winter; VERIFIKASI di VPS dengan Print TimeCurrent vs TimeGMT, sesuaikan — v1.20 audit #4)
//--- inputs: adaptive filters (ANALISA > EKSEKUSI — jangan entry ngawur)
input int    InpMinADX          = 20;          // Min ADX (bias TF) untuk entry (0 = filter mati; < 20 = ranging/choppy, skip)
input int    InpADXPeriod       = 14;          // ADX period (bias TF)
input double InpATRMinRatio     = 0.6;         // Min ATR / rata-rata ATR (di bawah ini pasar mati, skip)
input double InpATRMaxRatio     = 1.8;         // Max ATR / rata-rata ATR (di atas ini pasar meledak, skip)
input int    InpATRSMAPeriod    = 50;          // Bar untuk rata-rata ATR
input double InpMaxChaseATR     = 0.5;         // Max jarak entry dari close bar sinyal, dalam ATR (0 = no-chase mati)
//--- inputs: Dow Theory formal (v1.29 — tren HH/HL/LH/LL di TF bias)
//   Default ON. Matikan (false) = perilaku v1.28 persis (bias EMA saja).
input bool   InpUseDowFilter   = true;       // Filter Dow ON/OFF (tren harus searah entry; RANGE = ambang +1)
input int    InpDowLookback    = 5;          // Bar ke belakang untuk swing Dow (fraktal 2 bar tiap sisi)
input int    InpDowConfirmBars = 2;          // Bar tertutup konfirmasi setelah swing (tambahan di atas 2 bar fraktal)
//--- inputs: CRT — Candle Range Theory (v1.29 — candle acuan + rejection)
//   Default ON. Matikan (false) = tanpa +1 skor CRT (perilaku v1.28).
input bool   InpUseCrt         = true;       // CRT ON/OFF (rejection valid searah bias = +1 skor, cap 8)
input int    InpCrtLookback    = 10;         // Bar ke belakang untuk candle acuan (range terbesar)
//--- inputs: misi harian + scale-in piramida (v1.29)
//   Target = stop "mission complete" (bukan janji profit). Scale-in
//   HANYA bila entry sebelumnya sudah +0.5R (piramida, bukan martingale);
//   total risiko setup dibatasi 3% ekuitas. Piramida muat maks 3 entry.
input double InpDailyProfitTargetUSC = 1000.0;  // Target profit harian (USC) — tercapai = tidak ada entry baru hari itu (0 = misi mati)
input int    InpScaleInEntries = 3;          // Maks entry per setup (1 = tanpa scale-in; maks 3)
input double InpScaleInLot     = 0.05;       // Lot TETAP tiap entry scale-in (bukan hasil CalcLot)
//--- inputs: dashboard (posisi panel di chart, kiri atas)
input int    InpDashX           = 6;           // Posisi panel X (pixel dari kiri chart)
input int    InpDashY           = 6;           // Posisi panel Y (pixel dari atas chart)

//--- dashboard states
enum EnigmaState
{
   STATE_SCAN,      // looking for structure
   STATE_ANALISA,   // setup forming (score 1-4) or blocked by a filter
   STATE_EKSEKUSI,  // setup VALIDATED (score + bias + filters OK), waiting for entry conditions
   STATE_ENTRY,     // position open
   STATE_TP,        // last close was TP
   STATE_SL,        // last close was SL
   STATE_STOPPED    // /stop or daily limit
};

//--- globals
CTrade   trade;
int      hATR = INVALID_HANDLE;
int      hEMA = INVALID_HANDLE;
int      hADX = INVALID_HANDLE;
bool     g_tradingEnabled = false;   // starts STOPPED until /start (safe default)
EnigmaState g_state = STATE_STOPPED;
MqlRates g_m15[];
MqlRates g_h1[];
MqlRates g_m1ret[];   // bar M1 — HANYA mode Santai (pemicu retest v1.26)
int      g_m15Count = 0;
int      g_h1Count  = 0;
int      g_m1retCount = 0;
long     g_lastUpdateId = 0;
ulong    g_openTicket = 0;
double   g_openEntry = 0.0;
double   g_openSL = 0.0;
double   g_openTP = 0.0;
int      g_openDir = 0;              // +1 long, -1 short
int      g_tradesToday = 0;
double   g_dailyPnL = 0.0;           // in account currency (USC on cent)
int      g_statClosed = 0;           // closed trades SESI ini (nyata, dari CheckClose)
int      g_statWins = 0;             // of which TP hit (nyata)
int      g_currentDay = -1;
bool     g_dailyLimitHit = false;
double   g_dayStartEquity = 0.0;
string   g_lastEvent = "EA loaded — send /start in Telegram";
string   g_dashSnapshot = "";   // cache nilai dashboard terakhir (update hanya bila berubah)
int      g_scoreLong = 0;
int      g_scoreShort = 0;
string   g_scoreTextLong = "";
string   g_scoreTextShort = "";
double   g_atr = 0.0;
double   g_adx = 0.0;            // H1 ADX (last closed bar) — regime filter
double   g_atrSMA = 0.0;         // ATR average over InpATRSMAPeriod closed bars
double   g_atrRatio = 0.0;       // g_atr / g_atrSMA — volatility filter
datetime g_signalBarTime = 0;    // time of the M15 bar where the current setup last validated
int      g_signalDir = 0;        // +1 long, -1 short (of the validated setup)
int      g_signalScore = 0;      // score of the validated setup
int      g_bias = 0;                 // +1 bullish, -1 bearish, 0 none
double   g_poc = 0.0, g_vah = 0.0, g_val = 0.0;
datetime g_resultTime = 0;        // when the last TP/SL was recorded (shown for 60s)
datetime g_lastBridgeBeat = 0;    // last heartbeat sent to the website (bridge)
//--- mode runtime (v1.12 — dipilih dari website, 1 mode per member)
//   g_m15[] / g_h1[] NAMANYA dipertahankan dari v1.11 agar diff kecil,
//   tapi isinya mengikuti mode aktif: g_m15[] = bar timeframe ENTRY
//   (M5/M15/H1), g_h1[] = bar timeframe BIAS (M15/H1/H4). Jangan baca
//   nama variabel sebagai timeframe literal.
string   g_mode = "intraday";     // mode aktif EA ini ("scalping"|"intraday"|"intraday_quick"|"santai")
ENUM_TIMEFRAMES g_tfBias  = PERIOD_H1;   // timeframe bias (per mode)
ENUM_TIMEFRAMES g_tfEntry = PERIOD_M15;  // timeframe entry/struktur (per mode)
double   g_slAtrMult = 1.5;       // SL dasar (x ATR entry-TF)
double   g_slAtrCap  = 3.0;       // batas SL (x ATR)
double   g_rrMult    = 1.5;       // TP = SL x RR
double   g_beR       = 1.0;       // breakeven saat harga mencapai +g_beR x risiko
int      g_maxTrades = 3;         // max trade/hari (per instance)
//--- Santai mode runtime (v1.26 — zona setup dari ComputeScores, disimpan sampai retest/kadaluarsa/gugur)
//   OB/FVG/sweep di bawah diisi ComputeScores() tiap tick (dari bar
//   TERTUTUP saja, sama seperti skor); zona S&D sudah ada di g_sdDem*/g_sdSup*.
double   g_obHiL = 0, g_obLoL = 0, g_obHiS = 0, g_obLoS = 0;   // zona OB terakhir (entry-TF)
bool     g_hasObL = false, g_hasObS = false;
double   g_fvgHiL = 0, g_fvgLoL = 0, g_fvgHiS = 0, g_fvgLoS = 0; // FVG belum terisi terdekat (entry-TF)
bool     g_hasFvgL = false, g_hasFvgS = false;
double   g_sweepLvlL = 0, g_sweepLvlS = 0;                     // level swing yang baru disapu
bool     g_hasSweepL = false, g_hasSweepS = false;
int      g_sanDir = 0;             // +1 long, -1 short — setup M5 tersimpan (0 = tidak ada)
double   g_sanZoneLo = 0, g_sanZoneHi = 0;   // zona setup yang ditunggu retest-nya
datetime g_sanBarTime = 0;         // waktu bar M5 tertutup saat setup disimpan
string   g_sanKind = "";           // "OB" / "FVG" / "SD" / "SWEEP"
//--- supply & demand runtime (v1.13 — zona segar, bar tertutup saja)
//   Zona disimpan per sisi (demand/supply), terurut dari yang terbaru.
//   Scan ulang HANYA saat bar tertutup baru muncul (zona tidak berubah
//   di dalam satu bar) — murah di Strategy Tester "every tick".
#define MAX_SD_ZONES 8
double   g_sdDemHigh[MAX_SD_ZONES];   // zona demand segar (rally-base-rally)
double   g_sdDemLow[MAX_SD_ZONES];
double   g_sdDemStr[MAX_SD_ZONES];    // kekuatan zona (gerakan menjauh, x ATR)
int      g_sdDemCount = 0;
double   g_sdSupHigh[MAX_SD_ZONES];   // zona supply segar (drop-base-drop)
double   g_sdSupLow[MAX_SD_ZONES];
double   g_sdSupStr[MAX_SD_ZONES];
int      g_sdSupCount = 0;
datetime g_sdScanBarTime = 0;         // waktu bar tertutup terakhir saat scan zona
//--- JPN225 ideas runtime (v1.19 — cache volume sepi + status flat exit)
datetime g_qvBarTime = 0;              // waktu bar tertutup terakhir saat RelVolume dihitung
double   g_qvRelVol = -1.0;            // RelVolume terakhir (cache, -1 = data kurang)
bool     g_flatClosed = false;         // true bila posisi terakhir ditutup flat exit
bool     g_quickClosed = false;        // true bila posisi terakhir ditutup quick profit (v1.22)
int      g_flatHour = -1;              // jam GMT saat flat exit terjadi
//--- v1.20 audit fixes runtime
datetime g_lastEntryBar = 0;           // waktu bar sinyal entry terakhir (audit #7: 1 entry per bar)
datetime g_nextTry = 0;                // cooldown setelah order gagal (audit #7: 30 detik)
ulong    g_openPosId = 0;              // POSITION_IDENTIFIER posisi terbuka (audit #16: akuntansi tutup)
bool     g_beMoved = false;            // true bila SL sudah dipindah ke breakeven (audit #16: label BE HIT)
double   g_openRiskUSC = 0.0;          // risiko uang trade yang sedang terbuka, USC (audit #16)
string   g_entryMode = "";             // v1.27 M6: mode SAAT entry — aturan exit (breakeven + quick profit) mengikuti mode INI, bukan mode live (ganti mode di tengah trade tidak mengubah exit trade itu)
double   g_entryBeR = 1.0;             // v1.27 M6: breakeven R saat entry (g_beR berubah bila mode diganti)
string   g_tgQueue[];                  // antrean pesan Telegram dari jalur OnTick (audit LOW: dikirim OnTimer)
//--- v1.29 runtime: Dow formal + CRT + news lock + misi/scale-in
//   Piramida muat maks 3 entry (slot 0 = entry 1, slot 1-2 = scale-in).
//   Slot kosong = g_pyId == 0. Semua slot satu setup yang sama (satu
//   arah, satu zona/sinyal); bila satu entry tutup, piramida berhenti
//   (tidak ada scale-in lagi untuk setup itu).
#define MAX_PYRAMID 3
int      g_dowTrend = 0;             // Dow: +1 BULLISH, -1 BEARISH, 0 RANGE_CHOP (0 juga saat filter OFF)
string   g_dowReason = "—";          // "HH/HL" / "LH/LL" / "campur" / "kurang data" / "OFF"
int      g_crtState = 0;             // CRT: 0 INSIDE, 1 REJECT LOW (bullish), -1 REJECT HIGH (bearish), 2 SWEEP LOW, -2 SWEEP HIGH
double   g_crtHi = 0, g_crtLo = 0;   // range candle acuan (mother)
datetime g_crtBarTime = 0;           // bar tertutup terakhir saat candle acuan dihitung
string   g_crtReason = "—";          // "INSIDE" / "REJECT LOW" / "REJECT HIGH" / "SWEEP LOW" / "SWEEP HIGH" / "OFF"
long     g_newsLockUntilMs = 0;      // ms epoch dari jawaban heartbeat (0 = tidak ada lock)
ulong    g_pyTicket[MAX_PYRAMID];    // ticket posisi tiap slot piramida
ulong    g_pyId[MAX_PYRAMID];        // POSITION_IDENTIFIER tiap slot (0 = kosong)
double   g_pyEntry[MAX_PYRAMID];     // harga entry tiap slot
double   g_pySL[MAX_PYRAMID];        // SL tiap slot (awal; BE bisa menggeser SL live)
double   g_pyTP[MAX_PYRAMID];        // TP tiap slot
double   g_pyRisk[MAX_PYRAMID];      // risiko uang tiap slot, USC
int      g_pyDir[MAX_PYRAMID];       // arah tiap slot (+1/-1)
bool     g_pyBe[MAX_PYRAMID];        // SL sudah dipindah ke breakeven (per slot)
string   g_pyMode[MAX_PYRAMID];      // mode saat entry tiap slot (aturan exit mengikuti ini)
double   g_pyBeR[MAX_PYRAMID];       // breakeven R tiap slot
int      g_pyCount = 0;              // slot terisi (posisi piramida yang masih live)
int      g_scaleOpen = 0;            // entry yang sudah dibuka untuk setup ini (1..3)
int      g_scaleDir = 0;             // arah setup yang sedang dipiramida (+1/-1)
double   g_scaleRiskUSC = 0.0;       // total risiko setup yang sedang berjalan, USC
double   g_scaleLastEntry = 0.0;     // harga entry TERAKHIR (untuk cek +0.5R)
double   g_scaleLastSL = 0.0;        // SL entry TERAKHIR
double   g_scaleZoneLo = 0.0;        // zona setup Santai saat entry 1 (untuk scale-in Santai)
double   g_scaleZoneHi = 0.0;
bool     g_missionDone = false;      // target harian tercapai — tidak ada entry baru (latch sampai rollover)

//+------------------------------------------------------------------+
//| Helpers                                                          |
//+------------------------------------------------------------------+
string StateText(EnigmaState st)
{
   switch(st)
   {
      case STATE_SCAN:     return "SCAN";
      case STATE_ANALISA:  return "ANALISA";
      case STATE_EKSEKUSI: return "EKSEKUSI";
      case STATE_ENTRY:    return "ENTRY";
      case STATE_TP:       return "TP HIT";
      case STATE_SL:       return "SL HIT";
      case STATE_STOPPED:  return "STOPPED";
   }
   return "?";
}

color StateColor(EnigmaState st)
{
   switch(st)
   {
      case STATE_SCAN:     return clrGray;
      case STATE_ANALISA:  return clrYellow;
      case STATE_EKSEKUSI: return clrOrange;
      case STATE_ENTRY:    return clrDodgerBlue;
      case STATE_TP:       return clrLime;
      case STATE_SL:       return clrRed;
      case STATE_STOPPED:  return clrGray;
   }
   return clrWhite;
}

string UrlEncode(const string s)
{
   string r = s;
   StringReplace(r, "%", "%25");
   StringReplace(r, " ", "%20");
   StringReplace(r, "\n", "%0A");
   StringReplace(r, "\r", "");
   StringReplace(r, "&", "%26");
   StringReplace(r, "?", "%3F");
   StringReplace(r, "=", "%3D");
   StringReplace(r, "+", "%2B");
   StringReplace(r, "#", "%23");
   StringReplace(r, "/", "%2F");
   StringReplace(r, ":", "%3A");
   StringReplace(r, "\"", "%22");
   StringReplace(r, "'", "%27");
   return r;
}

bool TelegramEnabled()
{
   if(MQLInfoInteger(MQL_TESTER)) return false;   // no network in Strategy Tester
   return (InpTelegramToken != "" && InpTelegramChatId != "");
}

void SendTelegram(const string msg)
{
   if(!TelegramEnabled()) return;
   string url = "https://api.telegram.org/bot" + InpTelegramToken +
                "/sendMessage?chat_id=" + InpTelegramChatId +
                "&text=" + UrlEncode(msg);
   char data[];
   char result[];
   string headers;
   int res = WebRequest("GET", url, "", 2000, data, result, headers);
   if(res != 200)
      Print("Telegram send failed, HTTP ", res);
}

// Antrean Telegram (v1.20, audit LOW): WebRequest sinkron dari jalur
// OnTick (TryEntry/CheckClose/ManageFlatRule/DailyCheck) bisa menunda
// breakeven / flat exit beberapa detik. Pesan dari jalur OnTick masuk
// antrean dan dikirim dari OnTimer (maks 3 per tick timer).
void QueueTelegram(const string msg)
{
   if(!TelegramEnabled()) return;
   int n = ArraySize(g_tgQueue);
   if(n >= 20)
   {
      for(int i = 1; i < n; i++) g_tgQueue[i - 1] = g_tgQueue[i];
      ArrayResize(g_tgQueue, 19);
      n = 19;
   }
   ArrayResize(g_tgQueue, n + 1);
   g_tgQueue[n] = msg;
}

void FlushTelegramQueue()
{
   int n = ArraySize(g_tgQueue);
   if(n <= 0) return;
   int send = (int)MathMin(3, n);
   for(int i = 0; i < send; i++) SendTelegram(g_tgQueue[i]);
   for(int i = send; i < n; i++) g_tgQueue[i - send] = g_tgQueue[i];
   ArrayResize(g_tgQueue, n - send);
}

// Extract a long integer after a key in a JSON string; -1 if not found
long JsonLong(const string json, const string key)
{
   int p = StringFind(json, key);
   if(p < 0) return -1;
   int i = p + StringLen(key);
   while(i < StringLen(json) && (json[i] == ' ' || json[i] == ':')) i++;
   string num = "";
   while(i < StringLen(json) && ((json[i] >= '0' && json[i] <= '9') || json[i] == '-'))
   {
      num += CharToString(json[i]);   // v1.21: json[i] itu ushort — tanpa cast eksplisit jadi warning
      i++;
   }
   if(num == "") return -1;
   return StringToInteger(num);
}

string JsonTextAfter(const string json, const string key)
{
   int p = StringFind(json, key);
   if(p < 0) return "";
   int i = p + StringLen(key);
   string out = "";
   while(i < StringLen(json) && json[i] != '"')
   {
      if(json[i] == '\\' && i + 1 < StringLen(json))
      {
         i++;
         if(json[i] == 'n') out += "\n";
         else out += CharToString(json[i]);   // v1.21: json[i] itu ushort — cast eksplisit
      }
      else out += CharToString(json[i]);   // v1.21: json[i] itu ushort — cast eksplisit
      i++;
   }
   return out;
}

//+------------------------------------------------------------------+
//| Telegram polling (OnTimer)                                       |
//+------------------------------------------------------------------+
void PollTelegram()
{
   if(!TelegramEnabled()) return;
   string url = "https://api.telegram.org/bot" + InpTelegramToken +
                "/getUpdates?offset=" + IntegerToString(g_lastUpdateId + 1) +
                "&timeout=0";
   char data[];
   char result[];
   string headers;
   int res = WebRequest("GET", url, "", 3000, data, result, headers);
   if(res != 200) return;
   string body = CharArrayToString(result);
   // Process each update_id in the batch (simple scan, newest last wins)
   int pos = 0;
   while(true)
   {
      int p = StringFind(body, "\"update_id\":", pos);
      if(p < 0) break;
      long uid = JsonLong(StringSubstr(body, p, 200), "\"update_id\":");
      if(uid > g_lastUpdateId) g_lastUpdateId = uid;
      // text of this update (search forward from p)
      string chunk = StringSubstr(body, p, 2000);
      string text = JsonTextAfter(chunk, "\"text\":\"");
      long chatId = JsonLong(chunk, "\"chat\":{\"id\":");
      pos = p + 12;
      // chatId < 0 = grup Telegram — SENGAJA diabaikan (bot single-owner,
      // hanya chat pribadi owner yang dilayani; bukan bug).
      if(text == "" || chatId < 0) continue;
      if(InpTelegramChatId != "" && chatId != StringToInteger(InpTelegramChatId))
         continue;   // ignore messages from other chats
      HandleCommand(text);
   }
}

void HandleCommand(const string cmd)
{
   if(cmd == "/start")
   {
      // v1.28: perintah bridge kini dikirim ULANG ke tiap instance sampai
      // semua ack — /start harus idempotent PENUH (bukan cuma set-state):
      // bila trading SUDAH enabled, jangan reset state / jangan kirim
      // Telegram lagi (spam tiap 30 detik + reset g_state sia-sia).
      // g_state dihitung ulang tiap OnTick dari kondisi nyata, jadi
      // no-op di sini tidak bisa membuat state nyangkut.
      if(g_tradingEnabled) return;
      g_tradingEnabled = true;
      // v1.20 M1: /start TIDAK mereset g_dailyLimitHit — limit harian
      // tetap berlaku sampai rollover hari (sebelumnya /start setelah
      // limit kena lalu DailyCheck trip lagi tick berikutnya = sia-sia).
      g_state = STATE_SCAN;
      g_lastEvent = "Telegram /start — trading ENABLED";
      Print(g_lastEvent);
      // v1.27 L1: Santai TIDAK punya skor /8 — jangan janjikan "score >= 6/8" di mode itu.
      if(g_mode == "santai")
         SendTelegram("EnigmaSMC EA: STARTED\nSymbol: " + _Symbol +
                      "\nTrading enabled. Santai mode: menunggu setup M5 + retest M1 (tanpa skor /8).");
      else
         SendTelegram("EnigmaSMC EA: STARTED\nSymbol: " + _Symbol +
                      "\nTrading enabled. Looking for setups (score >= " +
                      IntegerToString(ScoreNeed()) + "/" + IntegerToString(ScoreMax()) + ").");
   }
   else if(cmd == "/stop")
   {
      // v1.28: sama — bila SUDAH berhenti, pengiriman ulang = no-op
      // (posisi terbuka tetap dikelola OnTick seperti biasa).
      if(!g_tradingEnabled) return;
      g_tradingEnabled = false;
      g_state = STATE_STOPPED;
      g_lastEvent = "Telegram /stop — trading DISABLED (open positions kept)";
      Print(g_lastEvent);
      SendTelegram("EnigmaSMC EA: STOPPED\nNo new entries. Open positions are kept and still managed (breakeven / TP / SL).");
   }
   else if(cmd == "/close")
   {
      CloseOwnPosition("Telegram /close");
   }
   else if(cmd == "/status")
   {
      SendTelegram(DashboardText());
   }
}

//+------------------------------------------------------------------+
//| Mode trading (v1.12)                                             |
//| Mode HANYA mengganti parameter — logika SMC + semua guard tetap.  |
//| Intraday = nilai v1.11 persis (nol regresi).                      |
//+------------------------------------------------------------------+
string TfText(ENUM_TIMEFRAMES tf)
{
   switch(tf)
   {
      case PERIOD_M1:  return "M1";
      case PERIOD_M5:  return "M5";
      case PERIOD_M15: return "M15";
      case PERIOD_M30: return "M30";
      case PERIOD_H1:  return "H1";
      case PERIOD_H4:  return "H4";
      case PERIOD_D1:  return "D1";
   }
   return "?";
}

bool IsValidMode(const string mode)
{
   // v1.26: 4 mode — Scalping + Intraday + Intraday Quick + Santai.
   // Swing DITUNDA (v1.19, permintaan user 2026-12-04), bisa kembali nanti.
   return (mode == "scalping" || mode == "intraday" || mode == "intraday_quick" || mode == "santai");
}

string ModeLabel(const string mode)
{
   if(mode == "scalping") return "Scalping";
   if(mode == "intraday_quick") return "Intraday Quick";
   if(mode == "santai") return "Santai";
   return "Intraday";
}

string ModeDesc(const string mode)
{
   if(mode == "scalping") return "Bias M15 + entry M5 · SL 0.7xATR / TP 1.0xATR · maks 10 trade/hari · Quick $0.05";
   if(mode == "intraday_quick") return "Bias H1 + entry M15 · SL 1.5xATR / TP 1.5R · maks 3 trade/hari · Quick $0.10";
   if(mode == "santai") return "M15 bias + M5 OB/FVG/sweep/SNR + M1 retest · SL 0.7xATR / TP 1.0xATR · maks 10 trade/hari · Quick $0.05";
   return "Bias H1 + entry M15 · SL 1.5xATR / TP 1.5R · maks 3 trade/hari · Quick MATI";
}

// Isi parameter mode ke variabel runtime (tanpa menyentuh indikator).
// Mode tidak valid → intraday (default aman).
void SetModeParams(const string mode)
{
   if(mode == "scalping")
   {
      g_tfBias = PERIOD_M15; g_tfEntry = PERIOD_M5;
      g_slAtrMult = 0.7; g_slAtrCap = 1.5; g_rrMult = 1.43; g_beR = 0.7; g_maxTrades = 10;
   }
   else if(mode == "intraday_quick") // v1.25 — IDENTIK intraday, beda hanya quick profit ($0.10 sejak v1.27)
   {
      g_tfBias = PERIOD_H1; g_tfEntry = PERIOD_M15;
      g_slAtrMult = 1.5; g_slAtrCap = 3.0; g_rrMult = 1.5; g_beR = 1.0; g_maxTrades = 3;
   }
   else if(mode == "santai") // v1.26 — scalping retest: bias M15, setup M5, retest M1 (parameter = Scalping)
   {
      g_tfBias = PERIOD_M15; g_tfEntry = PERIOD_M5;
      g_slAtrMult = 0.7; g_slAtrCap = 1.5; g_rrMult = 1.43; g_beR = 0.7; g_maxTrades = 10;
   }
   else // "intraday" — nilai v1.11 persis
   {
      g_tfBias = PERIOD_H1; g_tfEntry = PERIOD_M15;
      g_slAtrMult = 1.5; g_slAtrCap = 3.0; g_rrMult = 1.5; g_beR = 1.0; g_maxTrades = 3;
   }
}

// Buat ulang handle indikator di timeframe mode aktif. Handle lama
// dilepas dulu bila ada. Dipakai OnInit dan saat mode berganti.
bool RecreateIndicators()
{
   if(hATR != INVALID_HANDLE) IndicatorRelease(hATR);
   if(hEMA != INVALID_HANDLE) IndicatorRelease(hEMA);
   if(hADX != INVALID_HANDLE) IndicatorRelease(hADX);
   hATR = iATR(_Symbol, g_tfEntry, InpATRPeriod);
   hEMA = iMA(_Symbol, g_tfBias, InpEMAPeriod, 0, MODE_EMA, PRICE_CLOSE);
   hADX = iADX(_Symbol, g_tfBias, InpADXPeriod);
   if(hATR == INVALID_HANDLE || hEMA == INVALID_HANDLE || hADX == INVALID_HANDLE)
   {
      Print("Failed to create indicators for mode ", g_mode);
      return false;
   }
   return true;
}

// Ganti mode saat EA sudah jalan (perintah bridge dari website).
// Setup lama dari timeframe sebelumnya dibuang supaya tidak ke-entry
// dari sinyal yang sudah tidak valid di timeframe baru.
void ApplyMode(const string mode)
{
   if(!IsValidMode(mode))
   {
      Print("Mode tidak dikenal (diabaikan): ", mode);
      return;
   }
   if(mode == g_mode)
   {
      Print("Mode sudah ", ModeLabel(mode), " — tidak ada perubahan.");
      return;
   }
   string oldMode = g_mode;
   g_mode = mode;
   SetModeParams(g_mode);
   if(!RecreateIndicators())
   {
      // Indikator gagal dibuat — kembali ke mode lama supaya EA tidak
      // jalan dengan handle rusak.
      g_mode = oldMode;
      SetModeParams(g_mode);
      if(!RecreateIndicators())
      {
         // v1.20 audit #17: rollback pun gagal — JANGAN jalan dengan
         // handle rusak. Trading dimatikan (butuh attach ulang / restart).
         Print("Ganti mode GAGAL + rollback indikator GAGAL — trading DIMATIKAN");
         g_tradingEnabled = false;
         g_state = STATE_STOPPED;
         return;
      }
      Print("Ganti mode GAGAL — kembali ke ", ModeLabel(g_mode));
      return;
   }
   g_signalDir = 0; g_signalBarTime = 0; g_signalScore = 0;
   g_sanDir = 0; g_sanBarTime = 0; g_sanKind = "";   // v1.26: setup Santai dari timeframe lama dibuang juga
   // v1.20 audit #6c/#17: cache zona/volume dari timeframe lama tidak
   // boleh terbawa ke mode baru (scan ulang di bar tertutup berikutnya).
   g_sdScanBarTime = 0; g_qvBarTime = 0; g_sdDemCount = 0; g_sdSupCount = 0;
   g_lastEvent = "Mode diubah ke " + ModeLabel(g_mode) + " (dari website)";
   Print(g_lastEvent, " — ", ModeDesc(g_mode));
   SendTelegram("EnigmaSMC EA: MODE diubah ke " + ModeLabel(g_mode) +
                "\nSymbol: " + _Symbol +
                "\n" + ModeDesc(g_mode) +
                "\nGuard tetap aktif: daily loss 3%, max risk 20%.");
}

// Perintah mode dari bridge website (GET /api/ea/command).
void ApplyModeCommand(const string mode)
{
   if(mode == "swing")
   {
      // Swing DITUNDA (v1.19, permintaan user) — hanya Scalping +
      // Intraday + Intraday Quick + Santai. Perintah swing diabaikan,
      // mode aktif tidak berubah.
      Print("Bridge command mode 'swing' diabaikan — Swing ditunda (v1.19), hanya Scalping/Intraday/Intraday Quick/Santai.");
      return;
   }
   if(!IsValidMode(mode))
   {
      Print("Bridge command mode tidak valid (diabaikan): ", mode);
      return;
   }
   ApplyMode(mode);
}

//+------------------------------------------------------------------+
//| Bridge website <-> EA (v1.12)                                    |
//| MT5 EA tidak punya API inbound — EA yang menjangkau keluar:       |
//| heartbeat POST ke website tiap InpHeartbeatSec, lalu polling      |
//| GET perintah Start/Stop/Close. Perintah dieksekusi lewat          |
//| HandleCommand yang sama dengan perintah Telegram, jadi perilakunya |
//| identik. Bridge MATI bila InpBridgeUrl / InpBridgeToken kosong.   |
//| Kegagalan WebRequest tidak pernah memblokir logika trading        |
//| (OnTick): hanya satu baris Print, tanpa retry storm.              |
//+------------------------------------------------------------------+
bool BridgeEnabled()
{
   if(MQLInfoInteger(MQL_TESTER)) return false;   // no network in Strategy Tester
   return (InpBridgeUrl != "" && InpBridgeToken != "");
}

string BridgeHeaders()
{
   return "Content-Type: application/json\r\nX-EA-TOKEN: " + InpBridgeToken + "\r\n";
}

// Hapus karakter yang bisa merusak JSON dari sebuah string (kutip, newline).
string JsonEscape(const string s)
{
   string r = s;
   StringReplace(r, "\"", "'");
   StringReplace(r, "\n", " ");
   StringReplace(r, "\r", "");
   return r;
}

void SendHeartbeat()
{
   if(!BridgeEnabled()) return;
   ulong t;
   bool hasPos = HasOwnPosition(t);
   string posJson = "null";
   if(hasPos)
   {
      int pdir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
      posJson = StringFormat(
         "{\"ticket\":%I64u,\"symbol\":\"%s\",\"dir\":%d,\"lot\":%s,\"entry\":%s,\"sl\":%s,\"tp\":%s,\"profit\":%s}",
         t,
         _Symbol,
         pdir,
         DoubleToString(PositionGetDouble(POSITION_VOLUME), 2),
         DoubleToString(PositionGetDouble(POSITION_PRICE_OPEN), _Digits),
         DoubleToString(PositionGetDouble(POSITION_SL), _Digits),
         DoubleToString(PositionGetDouble(POSITION_TP), _Digits),
         DoubleToString(PositionGetDouble(POSITION_PROFIT), 2));
   }
   // Trade terakhir yang tertutup (untuk riwayat P&L di website).
   string lastClosedJson = "null";
   ulong lcTicket; string lcSym; int lcDir; double lcLot, lcProfit; datetime lcTime;
   if(LastClosedTrade(lcTicket, lcSym, lcDir, lcLot, lcProfit, lcTime))
   {
      lastClosedJson = StringFormat(
         "{\"ticket\":%I64u,\"symbol\":\"%s\",\"dir\":%d,\"lot\":%s,\"profit\":%s,\"closeTime\":%I64d}",
         lcTicket, lcSym, lcDir,
         DoubleToString(lcLot, 2), DoubleToString(lcProfit, 2), (long)lcTime);
   }
   string json = StringFormat(
      "{\"magic\":%I64u,\"version\":\"1.30\",\"symbol\":\"%s\",\"running\":%s,\"state\":\"%s\",\"mode\":\"%s\","
      "\"balance\":%s,\"equity\":%s,\"margin\":%s,\"freeMargin\":%s,\"marginLevel\":%s,\"floatingPnL\":%s,"
      "\"tradesToday\":%d,\"dailyPnL\":%s,\"lastClosedPnL\":%s,"
      "\"lastEvent\":\"%s\",\"reportedAt\":\"%s\",\"position\":%s,\"lastClosed\":%s}",
      InpMagic,
      _Symbol,
      g_tradingEnabled ? "true" : "false",
      StateText(g_state),
      g_mode,
      DoubleToString(AccountInfoDouble(ACCOUNT_BALANCE), 2),
      DoubleToString(AccountInfoDouble(ACCOUNT_EQUITY), 2),
      DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN), 2),
      DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN_FREE), 2),
      DoubleToString(AccountInfoDouble(ACCOUNT_MARGIN_LEVEL), 2),
      DoubleToString(OpenPositionProfit(), 2),
      g_tradesToday,
      DoubleToString(g_dailyPnL, 2),
      DoubleToString(LastClosedDealProfit(), 2),
      JsonEscape(g_lastEvent),
      TimeToString(TimeCurrent(), TIME_DATE | TIME_SECONDS),
      posJson,
      lastClosedJson);
   char data[];
   char result[];
   string headers;
   StringToCharArray(json, data);
   // StringToCharArray menyertakan byte NUL penutup — buang supaya body
   // JSON tidak rusak di server.
   if(ArraySize(data) > 0 && data[ArraySize(data) - 1] == 0)
      ArrayResize(data, ArraySize(data) - 1);
   string url = InpBridgeUrl + "/api/ea/heartbeat";
   int res = WebRequest("POST", url, BridgeHeaders(), 3000, data, result, headers);
   if(res != 200)
   {
      Print("Bridge heartbeat gagal, HTTP ", res, " (", url, ")");
      return;
   }
   // v1.29 news lock (Fundamental Guard): server membalas newsLockUntil
   // (ms epoch, null = tidak ada lock). JsonLong mengembalikan -1 bila
   // kunci tidak ada — bedakan "tidak ada lock" (null/-1) dari lock aktif.
   string hbBody = CharArrayToString(result);
   long lockMs = JsonLong(hbBody, "\"newsLockUntil\":");
   if(lockMs > 0)
      g_newsLockUntilMs = lockMs;
   else if(StringFind(hbBody, "\"newsLockUntil\":null") >= 0)
      g_newsLockUntilMs = 0;
}

void PollBridgeCommand()
{
   if(!BridgeEnabled()) return;
   char data[];
   char result[];
   string headers;
   // v1.28 Blocker 2: polling bawa identitas instance (simbol chart ini)
   // supaya server mencatat ack PER INSTANCE, bukan menandai terkirim
   // sekali baca. Simbol MT5 alfanumerik (mis. EURUSDc) — aman di query.
   string url = InpBridgeUrl + "/api/ea/command?instance=" + _Symbol;
   int res = WebRequest("GET", url, BridgeHeaders(), 3000, data, result, headers);
   if(res != 200)
   {
      Print("Bridge poll perintah gagal, HTTP ", res, " (", url, ")");
      return;
   }
   string body = CharArrayToString(result);
   string action = JsonTextAfter(body, "\"action\":\"");
   if(action == "close")
   {
      // v1.28: pengaman EA terhadap close basi — server sudah
      // mengedaluwarsakan close setelah 10 menit (utama); jaring
      // pengaman ini 70 menit supaya salah offset GMT 1 jam
      // (GmtNow() bergantung InpServerGMTOffset) TIDAK PERNAH bisa
      // membuat close segar ikut terbuang: offset salah 1 jam hanya
      // menggeser umur terhitung 1 jam, masih di bawah 70 menit.
      // createdAt = ms epoch (Date.now() server).
      long createdMs = JsonLong(body, "\"createdAt\":");
      if(createdMs > 0)
      {
         long ageSec = (long)GmtNow() - createdMs / 1000;
         if(ageSec > 4200)
         {
            Print("Bridge command close basi diabaikan (umur ", ageSec, " dtk > 70 mnt) — server sudah mengedaluwarsakannya.");
            return;
         }
      }
   }
   if(action == "mode")
   {
      string mode = JsonTextAfter(body, "\"mode\":\"");
      Print("Bridge command: mode -> ", mode, " (dari website)");
      ApplyModeCommand(mode);
      return;
   }
   if(action == "start" || action == "stop" || action == "close")
   {
      Print("Bridge command: ", action, " (dari website)");
      HandleCommand("/" + action);
   }
}

//+------------------------------------------------------------------+
//| Market data                                                      |
//+------------------------------------------------------------------+
bool RefreshData()
{
   // Timeframe mengikuti mode aktif: g_m15[] = bar ENTRY, g_h1[] = bar BIAS.
   g_m15Count = CopyRates(_Symbol, g_tfEntry, 0, 130, g_m15);
   g_h1Count  = CopyRates(_Symbol, g_tfBias,  0, 80,  g_h1);
   if(g_m15Count < 60 || g_h1Count < 55) return false;
   if(g_mode == "santai")
   {
      // v1.26: bar M1 untuk pemicu retest — HANYA mode Santai (mode lain tidak butuh data M1).
      g_m1retCount = CopyRates(_Symbol, PERIOD_M1, 0, 60, g_m1ret);
      if(g_m1retCount < 30) return false;
   }
   double atrBuf[];
   if(CopyBuffer(hATR, 0, 1, 1, atrBuf) != 1) return false;  // last closed bar
   g_atr = atrBuf[0];
   if(g_atr <= 0) return false;
   double adxBuf[];
   if(CopyBuffer(hADX, 0, 1, 1, adxBuf) != 1) return false;  // last closed bias-TF bar
   g_adx = adxBuf[0];
   // ATR average over closed bars (volatility filter)
   double atrHist[];
   int nHist = CopyBuffer(hATR, 0, 1, InpATRSMAPeriod, atrHist);
   g_atrSMA = 0.0;
   g_atrRatio = 0.0;
   if(nHist >= 20)
   {
      double sum = 0.0;
      for(int i = 0; i < nHist; i++) sum += atrHist[i];
      g_atrSMA = sum / nHist;
      if(g_atrSMA > 0) g_atrRatio = g_atr / g_atrSMA;
   }
   return true;
}

double LastClosedH1Close()
{
   return g_h1[1].close;   // index 0 = current (incomplete) bar, timeframe BIAS
}

double H1EMA()
{
   double buf[];
   if(CopyBuffer(hEMA, 0, 1, 1, buf) != 1) return 0.0;
   return buf[0];   // EMA bias-TF (mode: H1 intraday / M15 scalping)
}

// Most recent swing high/low over closed entry-TF bars (fractal, 2 bars each side)
// v1.20 audit #8: loop mulai i=3 (atau `from`) — bar [0] yang belum
// tertutup tidak boleh jadi fraktal. Parameter `from` untuk cek sweep
// (#11): swing acuan harus sudah ada SEBELUM bar penyapu.
double LastSwingHigh(int &outIdx, int from = 3)
{
   outIdx = -1;
   for(int i = from; i < g_m15Count - 2 && i < 60; i++)
   {
      if(g_m15[i].high > g_m15[i-1].high && g_m15[i].high > g_m15[i+1].high &&
         g_m15[i].high >= g_m15[i-2].high && g_m15[i].high >= g_m15[i+2].high)
      {
         outIdx = i;
         return g_m15[i].high;
      }
   }
   return 0.0;
}

double LastSwingLow(int &outIdx, int from = 3)
{
   outIdx = -1;
   for(int i = from; i < g_m15Count - 2 && i < 60; i++)
   {
      if(g_m15[i].low < g_m15[i-1].low && g_m15[i].low < g_m15[i+1].low &&
         g_m15[i].low <= g_m15[i-2].low && g_m15[i].low <= g_m15[i+2].low)
      {
         outIdx = i;
         return g_m15[i].low;
      }
   }
   return 0.0;
}

// Volume Profile: POC + Value Area (70%) over last InpProfileBars entry-TF bars
bool CalcVolumeProfile(double &poc, double &vah, double &val)
{
   int count = (int)MathMin((double)InpProfileBars, (double)(g_m15Count - 1));
   if(count < 30) return false;
   double lo = DBL_MAX, hi = -DBL_MAX, total = 0.0;
   for(int i = 1; i <= count; i++)
   {
      lo = MathMin(lo, g_m15[i].low);
      hi = MathMax(hi, g_m15[i].high);
      total += (double)g_m15[i].tick_volume;
   }
   if(hi <= lo || total <= 0) return false;
   const int bins = 20;
   double vol[20];
   ArrayInitialize(vol, 0.0);
   double step = (hi - lo) / bins;
   for(int i = 1; i <= count; i++)
   {
      int b = (int)((g_m15[i].close - lo) / step);
      if(b < 0) b = 0;
      if(b > bins - 1) b = bins - 1;
      vol[b] += (double)g_m15[i].tick_volume;
   }
   int pocBin = 0;
   for(int b = 1; b < bins; b++) if(vol[b] > vol[pocBin]) pocBin = b;
   poc = lo + (pocBin + 0.5) * step;
   double target = total * 0.70, acc = vol[pocBin];
   int up = pocBin, dn = pocBin;
   while(acc < target && (up < bins - 1 || dn > 0))
   {
      double upV = (up < bins - 1) ? vol[up + 1] : -1.0;
      double dnV = (dn > 0) ? vol[dn - 1] : -1.0;
      if(upV >= dnV) { up++; acc += upV; }
      else          { dn--; acc += dnV; }
   }
   vah = lo + (up + 1) * step;
   val = lo + dn * step;
   return true;
}

bool VolumeConfirmed()
{
   double sum = 0.0;
   for(int i = 1; i <= 20; i++) sum += (double)g_m15[i].tick_volume;
   double sma = sum / 20.0;
   return ((double)g_m15[1].tick_volume > sma);
}

//+------------------------------------------------------------------+
//| Dow Theory formal (v1.29) — swing HH/HL/LH/LL di TF bias (g_h1)  |
//| Fraktal 2 bar tiap sisi (sama seperti LastSwingHigh/Low) +        |
//| konfirmasi bar tertutup tambahan (InpDowConfirmBars). Dua swing    |
//| high + dua swing low terakhir menentukan tren; pasangan tidak      |
//| lengkap atau tidak searah = RANGE_CHOP. Semua dari bar TERTUTUP.  |
//+------------------------------------------------------------------+
// Swing high bias-TF: mengembalikan jumlah yang ditemukan (0..2),
// out1 = yang terbaru, out2 = sebelumnya. `from` = indeks awal (swing
// harus sudah dikonfirmasi InpDowConfirmBars bar tertutup setelahnya).
int DowSwingHigh(double &out1, double &out2)
{
   out1 = 0; out2 = 0;
   int found = 0;
   int from = 2 + InpDowConfirmBars;
   if(from < 3) from = 3;
   for(int i = from; i < g_h1Count - 2 && i < 60; i++)
   {
      if(g_h1[i].high > g_h1[i-1].high && g_h1[i].high > g_h1[i+1].high &&
         g_h1[i].high >= g_h1[i-2].high && g_h1[i].high >= g_h1[i+2].high)
      {
         if(found == 0) { out1 = g_h1[i].high; found = 1; }
         else { out2 = g_h1[i].high; return 2; }
      }
   }
   return found;
}

int DowSwingLow(double &out1, double &out2)
{
   out1 = 0; out2 = 0;
   int found = 0;
   int from = 2 + InpDowConfirmBars;
   if(from < 3) from = 3;
   for(int i = from; i < g_h1Count - 2 && i < 60; i++)
   {
      if(g_h1[i].low < g_h1[i-1].low && g_h1[i].low < g_h1[i+1].low &&
         g_h1[i].low <= g_h1[i-2].low && g_h1[i].low <= g_h1[i+2].low)
      {
         if(found == 0) { out1 = g_h1[i].low; found = 1; }
         else { out2 = g_h1[i].low; return 2; }
      }
   }
   return found;
}

void ComputeDow()
{
   g_dowTrend = 0; g_dowReason = "kurang data";
   if(!InpUseDowFilter) { g_dowReason = "OFF"; return; }
   double h1 = 0, h2 = 0, l1 = 0, l2 = 0;
   int nh = DowSwingHigh(h1, h2);
   int nl = DowSwingLow(l1, l2);
   if(nh < 2 || nl < 2) return;   // pasangan swing belum lengkap → RANGE
   if(h1 > h2 && l1 > l2) { g_dowTrend = 1;  g_dowReason = "HH/HL"; return; }
   if(h1 < h2 && l1 < l2) { g_dowTrend = -1; g_dowReason = "LH/LL"; return; }
   g_dowReason = "campur";
}

string DowText()
{
   if(!InpUseDowFilter) return "OFF";
   string t = (g_dowTrend == 1) ? "BULLISH" : (g_dowTrend == -1 ? "BEARISH" : "RANGE");
   return t + " " + g_dowReason;
}

//+------------------------------------------------------------------+
//| CRT — Candle Range Theory (v1.29)                                 |
//| Candle acuan (mother) = range terbesar di N bar tertutup terakhir |
//| TF entry. State dari bar TERTUTUP saja (no repaint): rejection    |
//| segar (bar 1) didahulukan atas sweep lama (bar 2-4).              |
//+------------------------------------------------------------------+
void ComputeCrt()
{
   g_crtState = 0; g_crtReason = "INSIDE";
   if(!InpUseCrt) { g_crtReason = "OFF"; return; }
   int look = InpCrtLookback;
   if(look < 3) look = 3;
   if(look > g_m15Count - 1) look = g_m15Count - 1;
   if(look < 3) return;
   // Candle acuan dihitung ulang hanya saat bar tertutup baru muncul.
   if(g_m15[1].time != g_crtBarTime)
   {
      double best = -1.0;
      g_crtHi = 0; g_crtLo = 0;
      for(int i = 1; i <= look; i++)
      {
         double r = g_m15[i].high - g_m15[i].low;
         if(r > best) { best = r; g_crtHi = g_m15[i].high; g_crtLo = g_m15[i].low; }
      }
      g_crtBarTime = g_m15[1].time;
   }
   if(g_crtHi <= g_crtLo) return;
   // Rejection segar: bar 1 menyapu batas lalu close kembali ke dalam.
   bool rejHi = (g_m15[1].high > g_crtHi && g_m15[1].close < g_crtHi);
   bool rejLo = (g_m15[1].low < g_crtLo && g_m15[1].close > g_crtLo);
   if(rejHi) { g_crtState = -1; g_crtReason = "REJECT HIGH"; return; }
   if(rejLo) { g_crtState = 1;  g_crtReason = "REJECT LOW";  return; }
   // Sweep lama (bar 2-4): pernah menyapu + close kembali, tanpa rejection segar.
   for(int i = 2; i <= 4 && i < g_m15Count; i++)
   {
      if(g_m15[i].high > g_crtHi && g_m15[i].close < g_crtHi) { g_crtState = -2; g_crtReason = "SWEEP HIGH"; return; }
      if(g_m15[i].low < g_crtLo && g_m15[i].close > g_crtLo)  { g_crtState = 2;  g_crtReason = "SWEEP LOW";  return; }
   }
}

string CrtText()
{
   return g_crtReason;
}

//+------------------------------------------------------------------+
//| News lock (v1.29) — veto Fundamental Guard dari website           |
//| Server menulis newsLockUntil (ms epoch) setiap alert fundamental; |
//| EA membacanya dari jawaban heartbeat. Perbandingan memakai        |
//| GmtNow() (UTC) vs ms epoch server (UTC) — konsisten. Lock hanya   |
//| memblokir ENTRY BARU; posisi terbuka tetap dikelola normal.       |
//+------------------------------------------------------------------+
bool NewsLockActive()
{
   if(g_newsLockUntilMs <= 0) return false;
   return ((long)GmtNow() * 1000 < g_newsLockUntilMs);
}

string NewsLockText()
{
   if(!NewsLockActive()) return "OFF";
   long untilSec = g_newsLockUntilMs / 1000;
   int hh = (int)((untilSec % 86400) / 3600);   // jam UTC (aritmetika epoch — tanpa zona waktu terminal)
   int mm = (int)((untilSec % 3600) / 60);
   return StringFormat("AKTIF s/d %02d:%02d GMT", hh, mm);
}

//+------------------------------------------------------------------+
//| Misi harian (v1.29) — target profit + stop "mission complete"     |
//| Total misi = P/L terealisasi hari ini + floating semua posisi     |
//| piramida. Tercapai = latch g_missionDone sampai rollover hari.    |
//+------------------------------------------------------------------+
double OpenPositionsProfitTotal()
{
   double sum = 0.0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == (long)InpMagic)
         sum += PositionGetDouble(POSITION_PROFIT);
   }
   return sum;
}

double MissionTotal()
{
   return g_dailyPnL + OpenPositionsProfitTotal();
}

bool MissionDoneToday()
{
   if(InpDailyProfitTargetUSC <= 0) return false;
   if(g_missionDone) return true;
   if(MissionTotal() >= InpDailyProfitTargetUSC)
   {
      g_missionDone = true;
      g_lastEvent = StringFormat("MISI SELESAI: +%.0f / %.0f USC — tidak ada entry baru hari ini",
                                 MissionTotal(), InpDailyProfitTargetUSC);
      Print(g_lastEvent);
      QueueTelegram(StringFormat("EnigmaSMC EA: MISI SELESAI\nSymbol: %s\nP/L hari ini: %.2f USC (target %.0f USC)\nEA tidak membuka entry baru hari ini.",
                                 _Symbol, MissionTotal(), InpDailyProfitTargetUSC));
      return true;
   }
   return false;
}

string MissionBarText()
{
   if(InpDailyProfitTargetUSC <= 0) return "OFF";
   double total = MissionTotal();
   double target = InpDailyProfitTargetUSC;
   int filled = (int)MathFloor(MathMax(0.0, MathMin(1.0, total / target)) * 6.0 + 1e-9);
   string bar = "";
   for(int i = 0; i < 6; i++) bar += (i < filled ? "#" : "-");
   string sgn = (total >= 0 ? "+" : "");
   return StringFormat("%s%.0f/%.0f [%s]", sgn, total, target, bar);
}

//+------------------------------------------------------------------+
//| Scale-in piramida (v1.29) — helper                                |
//+------------------------------------------------------------------+
int ScaleMaxEntries()
{
   int m = InpScaleInEntries;
   if(m < 1) m = 1;
   if(m > MAX_PYRAMID) m = MAX_PYRAMID;   // array piramida muat 3 entry
   return m;
}

// Risiko uang (USC) untuk satu lot pada jarak SL tertentu — rumus yang
// sama dengan CalcLot (tick value broker, bukan asumsi lot standar).
double RiskUSC(double lot, double slDistPoints)
{
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tickValue <= 0) tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickValue <= 0 || tickSize <= 0 || slDistPoints <= 0) return 0.0;
   return lot * (slDistPoints * _Point / tickSize) * tickValue;
}

// Scale-in boleh HANYA bila: setup masih berjalan (semua entry masih
// live), belum mencapai maks entry, dan entry TERAKHIR sudah +0.5R.
// Piramida — bukan martingale: tidak ada penambahan saat posisi rugi.
bool CanScaleInBasic()
{
   if(g_scaleOpen <= 0 || g_scaleOpen >= ScaleMaxEntries()) return false;
   if(g_pyCount != g_scaleOpen) return false;   // ada entry setup yang sudah tutup
   if(g_scaleDir == 0) return false;
   double rDist = MathAbs(g_scaleLastEntry - g_scaleLastSL);
   if(rDist <= 0) return false;
   double cur = (g_scaleDir == 1) ? SymbolInfoDouble(_Symbol, SYMBOL_BID)
                                  : SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double rNow = (g_scaleDir == 1) ? (cur - g_scaleLastEntry) / rDist
                                   : (g_scaleLastEntry - cur) / rDist;
   return (rNow >= 0.5);
}

// Scale-in Santai: bias masih searah + harga masih di dekat zona setup
// entry 1 (zona yang disimpan, bukan zona setup baru yang mungkin sudah
// discan SantaiScanSetup sesudah entry).
bool SantaiScaleInOK()
{
   if(g_scaleDir == 0 || g_scaleDir != g_bias) return false;
   double tol = 0.5 * g_atr;
   double price = (g_scaleDir == 1) ? SymbolInfoDouble(_Symbol, SYMBOL_ASK)
                                    : SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(g_scaleZoneHi <= g_scaleZoneLo) return false;
   if(price < g_scaleZoneLo - tol || price > g_scaleZoneHi + tol) return false;
   return true;
}

//+------------------------------------------------------------------+
//| Slot piramida (v1.29) — pelacakan posisi per identifier           |
//+------------------------------------------------------------------+
bool LivePositionHasId(ulong posId)
{
   if(posId == 0) return false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == (long)InpMagic &&
         (ulong)PositionGetInteger(POSITION_IDENTIFIER) == posId)
         return true;
   }
   return false;
}

bool SelectOwnPositionById(ulong posId)
{
   if(posId == 0) return false;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == (long)InpMagic &&
         (ulong)PositionGetInteger(POSITION_IDENTIFIER) == posId)
         return true;   // PositionGetTicket sudah memilih posisi ini
   }
   return false;
}

// Isi slot kosong pertama dengan posisi own yang baru dibuka (yang
// identifier-nya belum ada di slot mana pun). Dipanggil langsung setelah
// trade.Buy/Sell sukses — posisi sudah ada di terminal.
void FillPyramidSlot(int dir, double entry, double sl, double tp, double riskUSC)
{
   for(int i = 0; i < MAX_PYRAMID; i++)
   {
      if(g_pyId[i] != 0) continue;
      for(int p = PositionsTotal() - 1; p >= 0; p--)
      {
         ulong tk = PositionGetTicket(p);
         if(tk == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
         ulong pid = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
         bool known = false;
         for(int k = 0; k < MAX_PYRAMID; k++) if(g_pyId[k] == pid) { known = true; break; }
         if(known) continue;
         g_pyTicket[i] = tk; g_pyId[i] = pid;
         g_pyEntry[i] = entry; g_pySL[i] = sl; g_pyTP[i] = tp; g_pyRisk[i] = riskUSC;
         g_pyDir[i] = dir; g_pyBe[i] = false; g_pyMode[i] = g_mode; g_pyBeR[i] = g_beR;
         g_pyCount++;
         return;
      }
      return;   // tidak ada posisi baru ditemukan — jangan isi slot
   }
}

// Mirror g_open* (dipakai dashboard/heartbeat/CheckClose lama) ke slot
// live pertama; kosongkan bila tidak ada slot live.
void SyncMirror()
{
   for(int i = 0; i < MAX_PYRAMID; i++)
   {
      if(g_pyId[i] == 0) continue;
      if(!LivePositionHasId(g_pyId[i])) continue;
      g_openTicket = g_pyTicket[i];
      g_openEntry = g_pyEntry[i]; g_openSL = g_pySL[i]; g_openTP = g_pyTP[i]; g_openDir = g_pyDir[i];
      g_openPosId = g_pyId[i];
      g_openRiskUSC = g_pyRisk[i];
      g_beMoved = g_pyBe[i];
      g_entryMode = g_pyMode[i]; g_entryBeR = g_pyBeR[i];
      return;
   }
   g_openTicket = 0; g_openDir = 0; g_openPosId = 0; g_beMoved = false;
   g_openRiskUSC = 0.0; g_entryMode = ""; g_entryBeR = 1.0;
}

// Tutup SATU posisi berdasarkan ticket. Mengembalikan true bila close
// berhasil (dipakai quick profit per posisi + CloseOwnPosition).
bool ClosePositionByTicket(ulong ticket, const string reason)
{
   if(ticket == 0) return false;
   trade.SetExpertMagicNumber(InpMagic);
   if(trade.PositionClose(ticket))
   {
      g_lastEvent = "Position closed: " + reason;
      QueueTelegram("EnigmaSMC EA: position closed\n" + reason + "\nSymbol: " + _Symbol);
      return true;
   }
   Print("PositionClose failed: ", trade.ResultRetcodeDescription());
   return false;
}

//+------------------------------------------------------------------+
//| Confluence scoring (long and short, symmetric)                   |
//| Components: bias, BOS, sweep, OB retest, FVG, volume, POC  |
//+------------------------------------------------------------------+
void ComputeScores()
{
   g_scoreLong = 0;
   g_scoreShort = 0;
   g_bias = 0;
   // v1.26 Santai: reset detektor setup tiap tick — zona di bawah hanya
   // dari bar TERTUTUP (no repaint); bila tidak ada, flag tetap false.
   g_hasObL = false; g_hasObS = false;
   g_hasFvgL = false; g_hasFvgS = false;
   g_hasSweepL = false; g_hasSweepS = false;
   double ema = H1EMA();
   double h1Close = LastClosedH1Close();
   if(ema > 0)
      g_bias = (h1Close > ema) ? 1 : -1;

   // v1.29 Dow formal (TF bias): tren HH/HL/LH/LL — dipakai QualSetup
   // (veto + ambang RANGE) dan Gate 1 Santai.
   ComputeDow();

   int idxH = -1, idxL = -1;
   double swingH = LastSwingHigh(idxH);
   double swingL = LastSwingLow(idxL);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);

   // --- BOS: a closed entry-TF bar breaks the last swing
   // (v1.20: CHoCH dihapus dari klaim — hanya BOS yang diimplementasi)
   bool bosLong = false, bosShort = false;
   if(swingH > 0)
      for(int i = 1; i <= 3; i++) if(g_m15[i].close > swingH) bosLong = true;
   if(swingL > 0)
      for(int i = 1; i <= 3; i++) if(g_m15[i].close < swingL) bosShort = true;

   // --- Liquidity sweep: wick beyond a swing, close back inside
   // v1.20 audit #11: acuan harus swing yang SUDAH ADA sebelum bar
   // penyapu (bila tidak, bar penyapu + 2 reversal jadi fraktal baru
   // dan sweep tidak pernah terdeteksi). Toleransi 0.1 ATR, bukan 2 point.
   bool sweepLong = false, sweepShort = false;   // sweepLong = lows swept (bullish)
   double sweepTol = 0.1 * g_atr;
   if(swingL > 0)
      for(int i = 1; i <= 4; i++)
      {
         int ix; double s = LastSwingLow(ix, i + 3);
         if(s > 0 && g_m15[i].low < s - sweepTol && g_m15[i].close > s)
         {
            sweepLong = true;
            if(!g_hasSweepL) { g_hasSweepL = true; g_sweepLvlL = s; }   // v1.26 Santai: level swing yang disapu
         }
      }
   if(swingH > 0)
      for(int i = 1; i <= 4; i++)
      {
         int ix; double s = LastSwingHigh(ix, i + 3);
         if(s > 0 && g_m15[i].high > s + sweepTol && g_m15[i].close < s)
         {
            sweepShort = true;
            if(!g_hasSweepS) { g_hasSweepS = true; g_sweepLvlS = s; }   // v1.26 Santai
         }
      }

   // --- Order block retest: last opposing candle before the BOS bar, price back in its range
   bool obLong = false, obShort = false;
   double obLongHigh = 0, obLongLow = 0, obShortHigh = 0, obShortLow = 0;
   if(bosLong && idxH > 0)
   {
      // v1.20 audit #9: cari dulu BAR BOS (bar tertutup paling AWAL
      // yang close-nya menembus swing), lalu OB = candle lawan terakhir
      // SEBELUM bar BOS itu (bukan sebelum swing — itu zona basi).
      int bosIdx = -1;
      for(int i = 3; i >= 1; i--) if(g_m15[i].close > swingH) { bosIdx = i; break; }
      if(bosIdx > 0)
      for(int j = bosIdx + 1; j <= bosIdx + 10 && j < g_m15Count; j++)
      {
         if(g_m15[j].close < g_m15[j].open)   // last bearish candle before the BOS bar
         {
            obLongHigh = g_m15[j].high; obLongLow = g_m15[j].low;
            break;
         }
      }
      if(obLongHigh > 0)
         for(int i = 1; i <= 10; i++)
            if(g_m15[i].low <= obLongHigh + g_atr * 0.2 && g_m15[i].low >= obLongLow - g_atr * 0.2)
               obLong = true;
      // v1.26 Santai: simpan zona OB (dipakai gerbang setup M5).
      g_hasObL = (obLongHigh > 0);
      g_obHiL = obLongHigh; g_obLoL = obLongLow;
   }
   if(bosShort && idxL > 0)
   {
      // v1.20 audit #9: sama seperti long — OB dari bar BOS (simetris).
      int bosIdxS = -1;
      for(int i = 3; i >= 1; i--) if(g_m15[i].close < swingL) { bosIdxS = i; break; }
      if(bosIdxS > 0)
      for(int j = bosIdxS + 1; j <= bosIdxS + 10 && j < g_m15Count; j++)
      {
         if(g_m15[j].close > g_m15[j].open)
         {
            obShortHigh = g_m15[j].high; obShortLow = g_m15[j].low;
            break;
         }
      }
      if(obShortHigh > 0)
         for(int i = 1; i <= 10; i++)
            if(g_m15[i].high >= obShortLow - g_atr * 0.2 && g_m15[i].high <= obShortHigh + g_atr * 0.2)
               obShort = true;
      // v1.26 Santai: simpan zona OB (dipakai gerbang setup M5).
      g_hasObS = (obShortHigh > 0);
      g_obHiS = obShortHigh; g_obLoS = obShortLow;
   }

   // --- Fair Value Gap (3-candle gap) in the last 8 closed bars
   // v1.20 audit #10: gap hanya dihitung bila BELUM terisi penuh —
   // tidak ada bar yang lebih baru menembus batas jauh gap.
   bool fvgLong = false, fvgShort = false;
   for(int i = 1; i <= 8 && i + 2 < g_m15Count; i++)
   {
      double gapLo = g_m15[i+2].high, gapHi = g_m15[i].low;   // bullish gap
      if(gapHi > gapLo)
      {
         bool filled = false;
         for(int k = 1; k < i; k++) if(g_m15[k].low <= gapLo) { filled = true; break; }
         if(!filled)
         {
            fvgLong = true;
            if(!g_hasFvgL) { g_hasFvgL = true; g_fvgLoL = gapLo; g_fvgHiL = gapHi; }   // v1.26 Santai: FVG terdekat
         }
      }
      double gapHi2 = g_m15[i+2].low, gapLo2 = g_m15[i].high;   // bearish gap
      if(gapLo2 < gapHi2)
      {
         bool filled = false;
         for(int k = 1; k < i; k++) if(g_m15[k].high >= gapHi2) { filled = true; break; }
         if(!filled)
         {
            fvgShort = true;
            if(!g_hasFvgS) { g_hasFvgS = true; g_fvgLoS = gapLo2; g_fvgHiS = gapHi2; }   // v1.26 Santai: FVG terdekat
         }
      }
   }

   // v1.20 audit #6/#7d: bila filter volume sepi ON, Vol point diberikan
   // oleh filter itu sendiri (RelVolume < maks = konfirmasi volume) —
   // bukan oleh volume di atas rata-rata (yang justru bertabrakan dengan
   // arti "sepi"). Bila filter OFF, perilaku lama (v1.19).
   bool volOk = InpUseQuietVolume ? QuietVolumeOK() : VolumeConfirmed();
   bool pocOk = CalcVolumeProfile(g_poc, g_vah, g_val);
   // POC/VA confluence: diskon vs premium (v1.20 audit #10) — tidak bisa
   // true bersamaan (sebelumnya keduanya true setiap kali harga di VA).
   bool pocLong = false, pocShort = false;
   if(pocOk)
   {
      pocLong  = (bid >= g_val && bid <= g_poc);
      pocShort = (ask >= g_poc && ask <= g_vah);
   }

   if(g_bias == 1)  g_scoreLong++;
   if(g_bias == -1) g_scoreShort++;
   if(bosLong)  g_scoreLong++;
   if(bosShort) g_scoreShort++;
   if(sweepLong)  g_scoreLong++;
   if(sweepShort) g_scoreShort++;
   if(obLong)  g_scoreLong++;
   if(obShort) g_scoreShort++;
   if(fvgLong)  g_scoreLong++;
   if(fvgShort) g_scoreShort++;
   if(volOk)
   {
      // volume confirms the bias direction only (last closed bar direction)
      if(g_bias == 1 && g_m15[1].close > g_m15[1].open) g_scoreLong++;
      if(g_bias == -1 && g_m15[1].close < g_m15[1].open) g_scoreShort++;
   }
   if(pocLong)  g_scoreLong++;
   if(pocShort) g_scoreShort++;

   // --- Supply & Demand (v1.13): +1 bila entry di dalam zona segar searah.
   // Zona di-scan ulang hanya saat bar tertutup baru muncul (murah di
   // Strategy Tester "every tick" — zona tidak berubah di dalam satu bar).
   bool sdLong = false, sdShort = false;
   if(InpUseSupplyDemand)
   {
      if(g_m15[1].time != g_sdScanBarTime)
      {
         ScanSupplyDemandZones();
         g_sdScanBarTime = g_m15[1].time;
      }
      sdLong  = AtFreshZone(1, ask);
      sdShort = AtFreshZone(-1, bid);
   }
   if(sdLong)  g_scoreLong++;
   if(sdShort) g_scoreShort++;

   // --- CRT (v1.29): rejection valid searah bias = +1 skor (cap ScoreMax).
   // CRT tidak pernah membuka trade sendiri — hanya konfirmasi.
   bool crtLong = false, crtShort = false;
   if(InpUseCrt)
   {
      ComputeCrt();
      if(g_crtState == 1 && g_bias == 1)  crtLong = true;    // REJECT LOW = bullish
      if(g_crtState == -1 && g_bias == -1) crtShort = true;  // REJECT HIGH = bearish
   }
   if(crtLong)  g_scoreLong  = MathMin(g_scoreLong + 1, ScoreMax());
   if(crtShort) g_scoreShort = MathMin(g_scoreShort + 1, ScoreMax());

   g_scoreTextLong = StringFormat("Bias:%s BOS:%s Sweep:%s OB:%s FVG:%s Vol:%s POC:%s SD:%s CRT:%s",
      (g_bias == 1 ? "Y" : "-"), (bosLong ? "Y" : "-"), (sweepLong ? "Y" : "-"),
      (obLong ? "Y" : "-"), (fvgLong ? "Y" : "-"),
      (volOk && g_bias == 1 ? "Y" : "-"), (pocLong ? "Y" : "-"), (sdLong ? "Y" : "-"),
      (crtLong ? "Y" : "-"));
   g_scoreTextShort = StringFormat("Bias:%s BOS:%s Sweep:%s OB:%s FVG:%s Vol:%s POC:%s SD:%s CRT:%s",
      (g_bias == -1 ? "Y" : "-"), (bosShort ? "Y" : "-"), (sweepShort ? "Y" : "-"),
      (obShort ? "Y" : "-"), (fvgShort ? "Y" : "-"),
      (volOk && g_bias == -1 ? "Y" : "-"), (pocShort ? "Y" : "-"), (sdShort ? "Y" : "-"),
      (crtShort ? "Y" : "-"));
}

//+------------------------------------------------------------------+
//| Supply & Demand — zona segar (v1.13)                              |
//| Definisi zona (bar tertutup saja, no repaint):                     |
//|  - Base = 3 bar berurutan yang rapat (range gabungan <=            |
//|    InpZoneBaseATR x ATR entry-TF).                                 |
//|  - Rally = bar berikutnya menembus base (demand: close bullish    |
//|    di atas baseHigh; supply: close bearish di bawah baseLow).     |
//|  - Leg-in (v1.20): sebelum base, harga pernah bergerak >=           |
//|    InpMinZoneStrength x ATR dari sisi datangnya (demand: ada bar    |
//|    yang close di bawah baseLow - minDep; supply: sebaliknya).      |
//|    Tanpa leg-in zona hanya base-rally, bukan rally-base-rally.     |
//|  - Kekuatan = gerakan harga menjauh dari zona setelah rally        |
//|    (>= InpMinZoneStrength x ATR, kalau tidak zona diabaikan).      |
//|  - SEGAR = sejak terbentuk, tidak ada bar tertutup yang kembali    |
//|    ke zona (bar [1] dikecualikan — bar itu bisa jadi bar retest    |
//|    saat entry; bar pembentukan sendiri juga dikecualikan).         |
//|  - Zona yang tumpang tindih dengan zona yang sudah disimpan        |
//|    dilewati (satu area harga = satu zona). Zona disimpan dari      |
//|    yang terbaru; maks MAX_SD_ZONES per sisi.                       |
//| Order Block yang sudah ada TIDAK diduplikasi: OB adalah bentuk     |
//| S&D versi SMC; fungsi ini menambah zona fresh + veto, bukan OB     |
//| kedua.                                                              |
//+------------------------------------------------------------------+
bool ZonesOverlap(double lo1, double hi1, double lo2, double hi2)
{
   return !(hi1 < lo2 || lo1 > hi2);
}

void ScanSupplyDemandZones()
{
   g_sdDemCount = 0;
   g_sdSupCount = 0;
   if(g_atr <= 0) return;
   int maxR = (int)MathMin((double)InpZoneLookback, (double)(g_m15Count - 5));
   if(maxR < 1) return;
   double baseMax = InpZoneBaseATR * g_atr;
   double minDep  = InpMinZoneStrength * g_atr;
   for(int r = 1; r <= maxR; r++)
   {
      // Base = 3 bar tertutup sebelum bar rally (lebih tua = indeks lebih besar)
      double bHi = MathMax(g_m15[r+1].high, MathMax(g_m15[r+2].high, g_m15[r+3].high));
      double bLo = MathMin(g_m15[r+1].low,  MathMin(g_m15[r+2].low,  g_m15[r+3].low));
      double bRange = bHi - bLo;
      if(bRange <= 0 || bRange > baseMax) continue;

      // --- Demand (rally-base-rally): bar rally bullish, close di atas base
      if(g_m15[r].close > g_m15[r].open && g_m15[r].close > bHi)
      {
         double depHi = g_m15[r].high;
         for(int i = 1; i < r; i++) depHi = MathMax(depHi, g_m15[i].high);
         double dep = depHi - bHi;
         if(dep >= minDep)
         {
            // v1.20 audit #10a: leg-in — kaki pertama rally harus ada:
            // ada bar (r+4..r+10) yang close >= minDep DI BAWAH base.
            bool legIn = false;
            for(int j = r + 4; j <= r + 10 && j < g_m15Count; j++)
               if(g_m15[j].close < bLo - minDep) { legIn = true; break; }
            if(!legIn) continue;
            bool fresh = true;
            // v1.20 audit #10b: bar [1] dikecualikan dari cek sumbu,
            // tapi bila bar [1] CLOSE menembus zona, zona tidak segar lagi.
            if(g_m15[1].close < bLo) fresh = false;
            for(int i = 2; i < r; i++)
            {
               if(g_m15[i].low <= bHi) { fresh = false; break; }
            }
            if(fresh && g_sdDemCount < MAX_SD_ZONES)
            {
               bool dup = false;
               for(int k = 0; k < g_sdDemCount; k++)
                  if(ZonesOverlap(bLo, bHi, g_sdDemLow[k], g_sdDemHigh[k])) { dup = true; break; }
               if(!dup)
               {
                  g_sdDemHigh[g_sdDemCount] = bHi;
                  g_sdDemLow[g_sdDemCount]  = bLo;
                  g_sdDemStr[g_sdDemCount]  = dep / g_atr;
                  g_sdDemCount++;
               }
            }
         }
      }

      // --- Supply (drop-base-drop): bar rally bearish, close di bawah base
      if(g_m15[r].close < g_m15[r].open && g_m15[r].close < bLo)
      {
         double depLo = g_m15[r].low;
         for(int i = 1; i < r; i++) depLo = MathMin(depLo, g_m15[i].low);
         double dep = bLo - depLo;
         if(dep >= minDep)
         {
            // v1.20 audit #10a: leg-in simetris — ada bar (r+4..r+10)
            // yang close >= minDep DI ATAS base.
            bool legIn = false;
            for(int j = r + 4; j <= r + 10 && j < g_m15Count; j++)
               if(g_m15[j].close > bHi + minDep) { legIn = true; break; }
            if(!legIn) continue;
            bool fresh = true;
            // v1.20 audit #10b: bar [1] CLOSE menembus zona -> tidak segar.
            if(g_m15[1].close > bHi) fresh = false;
            for(int i = 2; i < r; i++)
            {
               if(g_m15[i].high >= bLo) { fresh = false; break; }
            }
            if(fresh && g_sdSupCount < MAX_SD_ZONES)
            {
               bool dup = false;
               for(int k = 0; k < g_sdSupCount; k++)
                  if(ZonesOverlap(bLo, bHi, g_sdSupLow[k], g_sdSupHigh[k])) { dup = true; break; }
               if(!dup)
               {
                  g_sdSupHigh[g_sdSupCount] = bHi;
                  g_sdSupLow[g_sdSupCount]  = bLo;
                  g_sdSupStr[g_sdSupCount]  = dep / g_atr;
                  g_sdSupCount++;
               }
            }
         }
      }
   }
}

// Entry (harga live) sedang di dalam zona segar searah? Toleransi
// InpZoneTolATR x ATR di luar batas zona.
bool AtFreshZone(int dir, double price)
{
   double tol = InpZoneTolATR * g_atr;
   if(dir == 1)
   {
      for(int i = 0; i < g_sdDemCount; i++)
         if(price >= g_sdDemLow[i] - tol && price <= g_sdDemHigh[i] + tol) return true;
   }
   else if(dir == -1)
   {
      for(int i = 0; i < g_sdSupCount; i++)
         if(price >= g_sdSupLow[i] - tol && price <= g_sdSupHigh[i] + tol) return true;
   }
   return false;
}

// Veto zona lawan: ada zona segar LAWAN yang OVERLAP dengan jalur
// entry–TP — harga harus menembus zona itu dulu sebelum TP tercapai.
// true = setup GUGUR. blockPrice = batas zona yang menghadang.
bool OpposingZoneBlocks(int dir, double entry, double tp, double &blockPrice)
{
   blockPrice = 0.0;
   if(dir == 1)   // long: supply segar yang menutupi sebagian jalur entry->TP
   {
      for(int i = 0; i < g_sdSupCount; i++)
      {
         // v1.20 audit #10c: veto bila zona MENUTUPI sebagian jalur
         // (sebelumnya hanya bila zona DIMULAI di atas entry — long yang
         // masuk DI DALAM supply segar tidak diveto).
         if(g_sdSupHigh[i] > entry && g_sdSupLow[i] < tp)
         {
            blockPrice = g_sdSupLow[i];
            return true;
         }
      }
   }
   else if(dir == -1)   // short: demand segar yang menutupi sebagian jalur entry->TP
   {
      for(int i = 0; i < g_sdDemCount; i++)
      {
         if(g_sdDemLow[i] < entry && g_sdDemHigh[i] > tp)
         {
            blockPrice = g_sdDemHigh[i];
            return true;
         }
      }
   }
   return false;
}

// Denominator skor + ambang efektif. S&D menambah 1 poin MAKS dan 1
// poin AMBANG, jadi ketetatan setara (6/8 = 75% vs 5/7 = 71% dulu).
// Bila S&D dimatikan: kembali /7 dan ambang InpMinScore (= v1.12).
int ScoreMax()  { return InpUseSupplyDemand ? 8 : 7; }
int ScoreNeed() { return InpMinScore + (InpUseSupplyDemand ? 1 : 0); }

//+------------------------------------------------------------------+
//| Risk / lot sizing                                                |
//+------------------------------------------------------------------+
double CalcLot(double slDistancePoints, double &outActualRiskPct)
{
   outActualRiskPct = 0.0;
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   if(balance <= 0 || slDistancePoints <= 0) return 0.0;
   // v1.20 audit #14: sisi RUGI pakai TICK_VALUE_LOSS (fallback ke
   // TICK_VALUE bila broker mengembalikan 0).
   double tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE_LOSS);
   if(tickValue <= 0) tickValue = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_VALUE);
   double tickSize  = SymbolInfoDouble(_Symbol, SYMBOL_TRADE_TICK_SIZE);
   if(tickValue <= 0 || tickSize <= 0) return 0.0;
   double riskMoney = balance * InpRiskPercent / 100.0;
   double lossPerLot = (slDistancePoints * _Point / tickSize) * tickValue;
   if(lossPerLot <= 0) return 0.0;
   double lot = riskMoney / lossPerLot;
   double lotStep = SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_STEP);
   double minLot = MathMax(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), InpMinLot);
   double maxLot = MathMin(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), InpMaxLot);
   if(maxLot < minLot)
   {
      // v1.20 audit #14: jangan pernah kirim lot di bawah minimum broker
      // (sebelumnya lot bisa terjepit di bawah min lalu order ditolak tiap tick).
      Print("CalcLot config error: maxLot ", DoubleToString(maxLot, 2),
            " < minLot ", DoubleToString(minLot, 2),
            " — cek InpMinLot/InpMaxLot");
      return 0.0;
   }
   if(lotStep > 0) lot = MathFloor(lot / lotStep + 1e-9) * lotStep;   // v1.20 audit #14: epsilon lawan pembulatan float (0.03/0.01 = 2.9999)
   if(lot < minLot) lot = minLot;
   if(lot > maxLot) lot = maxLot;
   // REAL risk at the lot actually used (min-lot floor can make it much bigger than InpRiskPercent)
   double lossAtLot = lossPerLot * lot;
   outActualRiskPct = lossAtLot / balance * 100.0;
   return NormalizeDouble(lot, 2);
}

bool SpreadOK()
{
   // v1.20 M3 + v1.30: cap spread per digit simbol — 30 points hanya
   // masuk akal untuk forex 4/5 digit. Emas 3 digit spread normalnya
   // ~200 points ($0,20) dan BTC <=2 digit jauh lebih besar; cap forex
   // yang dipaksakan ke emas memblokir semua entry (backtest 2026-12-06:
   // XAUUSDc 0 trade di semua mode, 398 percobaan entry gugur di sini).
   int maxPts = (_Digits <= 2) ? InpMaxSpreadPointsBTC
              : (_Digits == 3) ? InpMaxSpreadPointsGold
              : InpMaxSpreadPoints;
   if(maxPts <= 0) return true;
   double spread = (SymbolInfoDouble(_Symbol, SYMBOL_ASK) -
                    SymbolInfoDouble(_Symbol, SYMBOL_BID)) / _Point;
   return (spread <= maxPts);
}

// Jam GMT eksplisit (v1.20, audit #4): TimeGMT() di Strategy Tester
// diturunkan dari zona waktu PC — pakai offset server broker yang
// eksplisit supaya sesi + flat exit konsisten di tester dan live.
// Exness default GMT+2 (winter); VERIFIKASI di VPS dan sesuaikan.
datetime GmtNow() { return TimeCurrent() - InpServerGMTOffset * 3600; }

bool SessionOK()
{
   if(!InpUseSession) return true;
   MqlDateTime dt;
   TimeToStruct(GmtNow(), dt);
   if(InpSessionStartGMT <= InpSessionEndGMT)
      return (dt.hour >= InpSessionStartGMT && dt.hour < InpSessionEndGMT);
   return (dt.hour >= InpSessionStartGMT || dt.hour < InpSessionEndGMT);
}

//+------------------------------------------------------------------+
//| Adaptive filters (ANALISA > EKSEKUSI) — closed bars only          |
//+------------------------------------------------------------------+
// Bias-aligned setup with score >= minimum. This is the trend-
// alignment VETO: a setup against the bias-TF bias can never qualify,
// no matter how high its score is.
bool QualSetup(int &dir, int &score)
{
   dir = 0; score = 0;
   int need = ScoreNeed();   // 6/8 bila S&D aktif (default), 5/7 bila S&D mati (= v1.12)
   // v1.29 Dow: RANGE_CHOP (tren 0) = ambang lebih ketat (+1); tren
   // berlawanan arah entry = veto (setup gugur).
   if(InpUseDowFilter && g_dowTrend == 0) need = need + 1;
   if(g_bias == 1 && g_scoreLong >= need && (!InpUseDowFilter || g_dowTrend != -1))  { dir = 1;  score = g_scoreLong; }
   if(g_bias == -1 && g_scoreShort >= need && (!InpUseDowFilter || g_dowTrend != 1)){ dir = -1; score = g_scoreShort; }
   return (dir != 0);
}

// Re-validate the setup on every new closed entry-TF bar. The setup is
// only "live" while it still qualifies on the LATEST closed bar —
// a signal from an old bar that the market has since invalidated
// can never be entered.
void TrackSetup()
{
   int dir = 0, score = 0;
   if(QualSetup(dir, score))
   {
      g_signalBarTime = g_m15[1].time;
      g_signalDir = dir;
      g_signalScore = score;
   }
}

// Regime filter: skip when bias-TF ADX is below the threshold — the market
// is ranging/choppy and SMC setups fail most often there.
bool RegimeOK()
{
   if(InpMinADX <= 0) return true;   // filter off
   return (g_adx >= (double)InpMinADX);
}

// Volatility filter: skip when current ATR is far outside its own
// recent range — too dead (no movement to reach TP) or exploding
// (news spike / abnormal move). Needs >= 20 bars of ATR history,
// otherwise the filter stays open (not enough data yet).
bool VolatilityOK()
{
   if(g_atrSMA <= 0) return true;
   return (g_atrRatio >= InpATRMinRatio && g_atrRatio <= InpATRMaxRatio);
}

// Freshness: the setup must have validated on the latest closed bar.
bool SetupFresh()
{
   return (g_signalDir != 0 && g_signalBarTime == g_m15[1].time);
}

// No-chase rule: skip if the current price already ran far from the
// signal bar's close — either direction (v1.20 audit #10d: gerakan
// MELAWAN arah juga dibatasi; sebelumnya dist negatif selalu lolos).
bool ChaseOK(const int dir)
{
   if(InpMaxChaseATR <= 0) return true;   // rule off
   double refPrice = g_m15[1].close;
   double dist = (dir == 1) ? (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - refPrice)
                            : (refPrice - SymbolInfoDouble(_Symbol, SYMBOL_BID));
   return (MathAbs(dist) <= InpMaxChaseATR * g_atr);
}

//+------------------------------------------------------------------+
//| JPN225 idea 1 (v1.19) — quiet-volume filter                      |
//+------------------------------------------------------------------+
// RelVolume bar tertutup terakhir (indeks 1, timeframe entry) =
// tick volume bar / rata-rata tick volume DI JAM YANG SAMA selama
// InpRelVolumeDays hari trading sebelumnya (satu bar per hari, akhir
// pekan/libur dilewati — seperti TodBaselineScan JPN225). Mengembalikan
// -1.0 bila data kurang dari InpRelVolumeMinDays hari.
// Semua dari BAR TERTUTUP saja (no repaint). Tick volume bergantung
// feed broker — ambang 0,6 harus divalidasi ulang lewat backtest.
double RelVolumeEntry()
{
   int secPerBar = (int)PeriodSeconds(g_tfEntry);
   if(secPerBar <= 0) return -1.0;
   int barsPerDay = 86400 / secPerBar;
   int need = (int)(InpRelVolumeDays * barsPerDay * 1.5) + 10;
   if(need > 20000) need = 20000;
   MqlRates bars[];
   ArraySetAsSeries(bars, true);   // v1.20 audit #1: [1] harus bar tertutup terakhir
   int n = CopyRates(_Symbol, g_tfEntry, 0, need, bars);
   if(n < 10) return -1.0;
   // Bar tertutup terakhir = indeks 1; jam+menitnya jadi patokan.
   MqlDateTime ref;
   TimeToStruct(bars[1].time, ref);
   int lastDay = ref.day_of_year;
   long volSum = 0;
   int days = 0;
   for(int i = 2; i < n && days < InpRelVolumeDays; i++)
   {
      MqlDateTime d;
      TimeToStruct(bars[i].time, d);
      if(d.day_of_year == lastDay) continue;   // satu bar per hari
      if(d.hour != ref.hour || d.min != ref.min) continue;
      lastDay = d.day_of_year;
      volSum += bars[i].tick_volume;
      days++;
   }
   if(days <= 0 || days < InpRelVolumeMinDays) return -1.0;   // v1.20 audit #6b: guard pembagi nol
   double avg = (double)volSum / days;
   if(avg <= 0) return -1.0;
   return (double)bars[1].tick_volume / avg;
}

// Gate volume sepi: entry hanya bila RelVolume < InpRelVolumeMax.
// Dihitung ulang HANYA saat bar tertutup baru muncul (cache g_qvRelVol)
// supaya murah di Strategy Tester "every tick".
// Bila data kurang dari MinDays -> false (tidak ada trade, aman).
bool QuietVolumeOK()
{
   if(!InpUseQuietVolume) return true;
   if(InpRelVolumeMax <= 0) return true;   // ambang tidak valid -> filter mati
   if(g_qvBarTime != g_m15[1].time)
   {
      g_qvRelVol = RelVolumeEntry();
      g_qvBarTime = g_m15[1].time;
   }
   if(g_qvRelVol < 0) return false;   // data kurang
   return (g_qvRelVol < InpRelVolumeMax);
}

// Block reason: shown on the dashboard + Experts log, printed only
// when the reason CHANGES (so a blocked day does not spam the log).
void SetBlockReason(const string reason)
{
   if(reason != g_lastEvent)
   {
      g_lastEvent = reason;
      Print(reason);
   }
}

//+------------------------------------------------------------------+
//| Position handling (magic-number checked)                         |
//+------------------------------------------------------------------+
bool HasOwnPosition(ulong &ticket)
{
   // v1.20 audit #15: PositionSelect(_Symbol) hanya memilih SATU posisi
   // (di akun hedging bisa jadi posisi manual / EA lain) — iterasi semua
   // posisi dan cocokkan simbol + magic.
   ticket = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == (long)InpMagic)
      {
         ticket = tk;
         return true;
      }
   }
   return false;
}

int CountOwnPositions()
{
   int n = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      ulong tk = PositionGetTicket(i);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) == _Symbol &&
         PositionGetInteger(POSITION_MAGIC) == (long)InpMagic)
         n++;
   }
   return n;
}

// v1.29: floating P/L TOTAL semua posisi own (piramida) — bukan hanya
// posisi pertama. 0.0 bila tidak ada posisi (sama seperti v1.28).
double OpenPositionProfit()
{
   return OpenPositionsProfitTotal();
}

void CloseOwnPosition(const string reason)
{
   ulong t;
   if(!HasOwnPosition(t)) return;
   // v1.29: tutup SEMUA posisi piramida (slot) + posisi own lain yang
   // tidak terlacak di slot (jaring pengaman — mis. pulihan gagal).
   for(int i = 0; i < MAX_PYRAMID; i++)
   {
      if(g_pyId[i] == 0) continue;
      if(LivePositionHasId(g_pyId[i])) ClosePositionByTicket(g_pyTicket[i], reason);
   }
   int guard = 0;
   while(HasOwnPosition(t) && guard < 5)
   {
      if(!ClosePositionByTicket(t, reason)) break;
      guard++;
   }
}

// Profit of the most recent closed deal of this EA (for daily P/L + TP/SL detection)
double LastClosedDealProfit()
{
   datetime to = TimeCurrent();
   datetime from = to - 86400;
   if(!HistorySelect(from, to)) return 0.0;
   uint total = HistoryDealsTotal();
   for(int i = (int)total - 1; i >= 0; i--)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) continue;
      if(HistoryDealGetInteger(deal, DEAL_MAGIC) != (long)InpMagic) continue;
      if(HistoryDealGetInteger(deal, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;
      return HistoryDealGetDouble(deal, DEAL_PROFIT);
   }
   return 0.0;
}

// Jumlah P/L penutupan SATU posisi (v1.20 audit #16): semua deal posisi
// itu lewat POSITION_IDENTIFIER — PROFIT + COMMISSION + SWAP.
// Fallback ke deal OUT terakhir bila identifier tidak diketahui /
// belum ada deal posisi itu di history.
double PositionCloseProfit(ulong posId)
{
   if(posId != 0 && HistorySelectByPosition(posId))
   {
      uint total = HistoryDealsTotal();
      if(total == 0) return LastClosedDealProfit();
      double sum = 0.0;
      for(int i = 0; i < (int)total; i++)
      {
         ulong deal = HistoryDealGetTicket(i);
         if(deal == 0) continue;
         sum += HistoryDealGetDouble(deal, DEAL_PROFIT)
              + HistoryDealGetDouble(deal, DEAL_COMMISSION)
              + HistoryDealGetDouble(deal, DEAL_SWAP);
      }
      return sum;
   }
   return LastClosedDealProfit();
}

// Detail trade terakhir yang tertutup (untuk riwayat P&L di website).
// false bila tidak ada deal tertutup dalam 24 jam terakhir.
// dir: +1 = posisi LONG (deal keluar SELL), -1 = posisi SHORT (deal keluar BUY).
bool LastClosedTrade(ulong &ticket, string &sym, int &dir, double &lot, double &profit, datetime &closeTime)
{
   ticket = 0; sym = ""; dir = 0; lot = 0.0; profit = 0.0; closeTime = 0;
   datetime to = TimeCurrent();
   datetime from = to - 86400;
   if(!HistorySelect(from, to)) return false;
   uint total = HistoryDealsTotal();
   for(int i = (int)total - 1; i >= 0; i--)
   {
      ulong deal = HistoryDealGetTicket(i);
      if(deal == 0) continue;
      if(HistoryDealGetInteger(deal, DEAL_MAGIC) != (long)InpMagic) continue;
      if(HistoryDealGetInteger(deal, DEAL_ENTRY) != DEAL_ENTRY_OUT) continue;
      ticket = deal;
      sym = HistoryDealGetString(deal, DEAL_SYMBOL);
      dir = (HistoryDealGetInteger(deal, DEAL_TYPE) == DEAL_TYPE_SELL) ? 1 : -1;
      lot = HistoryDealGetDouble(deal, DEAL_VOLUME);
      profit = HistoryDealGetDouble(deal, DEAL_PROFIT);
      closeTime = (datetime)HistoryDealGetInteger(deal, DEAL_TIME);
      return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Entry                                                            |
//+------------------------------------------------------------------+
void TryEntry()
{
   if(!g_tradingEnabled || g_dailyLimitHit) return;
   // v1.29 misi: target harian tercapai = tidak ada entry baru hari ini.
   if(MissionDoneToday())
   {
      SetBlockReason("MISI SELESAI: target harian tercapai — tidak ada entry baru hari ini");
      return;
   }
   // v1.29 news lock (Fundamental Guard): tidak ada entry baru selama lock.
   if(NewsLockActive())
   {
      SetBlockReason("SKIP: news lock aktif — tidak ada entry baru sampai lock berakhir");
      return;
   }
   if(g_tradesToday >= g_maxTrades) return;   // maks trade/hari mode aktif (per instance)
   ulong t;
   bool hasPos = HasOwnPosition(t);
   // v1.29 scale-in: posisi terbuka bukan lagi penghalang mutlak — bila
   // piramida masih bisa tumbuh (entry terakhir sudah +0.5R), lanjut ke
   // gerbang di bawah sebagai entry TAMBAHAN. Bila tidak, tetap 1 posisi.
   bool scaling = hasPos && CanScaleInBasic();
   if(hasPos && !scaling) return;
   // v1.20 audit #7: 1 entry per bar sinyal + cooldown 30 detik setelah
   // order gagal (sebelumnya: re-entry tiap tick di bar yang sama,
   // sampai 10x di Scalping setelah SL kena).
   if(TimeCurrent() < g_nextTry || g_lastEntryBar == g_m15[1].time) return;
   if(!SpreadOK())
   {
      SetBlockReason("SKIP: spread terlalu lebar");
      return;
   }
   if(!SessionOK())
   {
      SetBlockReason(StringFormat("SKIP: di luar jam sesi (%02d:00-%02d:00 GMT)",
                                  InpSessionStartGMT, InpSessionEndGMT));
      return;
   }
   // v1.20 audit #5: gerbang entry setelah jam flat — tanpa ini EA bisa
   // buka posisi setelah jam flat lalu langsung ditutup tick berikutnya
   // (kena spread berulang sampai g_maxTrades habis).
   if(InpUseFlatHour)
   {
      MqlDateTime fd;
      TimeToStruct(GmtNow(), fd);
      if(fd.hour >= InpFlatHourGMT) return;
   }

   int dir = 0, score = 0;
   if(!QualSetup(dir, score)) return;   // bias veto + score >= minimum
   // v1.29 scale-in: arah setup harus SAMA dengan arah piramida yang
   // sedang berjalan — jangan tambah posisi lawan arah.
   if(scaling && dir != g_scaleDir) return;

   // Adaptive gates — a validated setup still does NOT enter when the
   // market regime is wrong. Each block says WHY on the dashboard.
   if(!RegimeOK())
   {
      SetBlockReason(StringFormat("SKIP: ranging — ADX %s %.1f < min %d", TfText(g_tfBias), g_adx, InpMinADX));
      return;
   }
   if(!VolatilityOK())
   {
      SetBlockReason(StringFormat("SKIP: volatilitas abnormal — ATR %.2fx dari rata-rata (batas %.2f-%.2f)",
                                  g_atrRatio, InpATRMinRatio, InpATRMaxRatio));
      return;
   }
   if(!SetupFresh())
   {
      SetBlockReason("SKIP: setup tidak valid lagi di bar tertutup terakhir — tunggu setup baru");
      return;
   }
   if(!ChaseOK(dir))
   {
      double refPrice = g_m15[1].close;
      double dist = (dir == 1) ? (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - refPrice)
                               : (refPrice - SymbolInfoDouble(_Symbol, SYMBOL_BID));
      SetBlockReason(StringFormat("SKIP: harga sudah lari %.2f ATR dari bar sinyal (maks %.2f) — no-chase",
                                  MathAbs(dist) / g_atr, InpMaxChaseATR));
      return;
   }
   // JPN225 idea 1 (v1.19): filter volume sepi — entry hanya bila bar
   // sinyal sepi (RelVolume < maks). OFF default = tidak ada efek.
   if(!QuietVolumeOK())
   {
      if(g_qvRelVol < 0)
         SetBlockReason(StringFormat("SKIP: data volume < min %d hari — belum cukup data",
                                     InpRelVolumeMinDays));
      else
         SetBlockReason(StringFormat("SKIP: volume tidak sepi — RelVolume %.2f >= %.2f",
                                     g_qvRelVol, InpRelVolumeMax));
      return;
   }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double point = _Point;
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

   // SL: structure beyond the sweep/OB, or g_slAtrMult x ATR — whichever
   // is wider, capped at g_slAtrCap x ATR (semua dari tabel mode aktif).
   int idxH = -1, idxL = -1;
   double swingH = LastSwingHigh(idxH);
   double swingL = LastSwingLow(idxL);
   double slDist = g_slAtrMult * g_atr;
   // v1.20 audit #12: SL diukur dari sisi ENTRY (ask/bid), bukan dari
   // sisi lawan — sebelumnya SL long jatuh DI ATAS swing low sebesar
   // spread (mudah kena stop hunt). Buffer 0.1 ATR.
   double buf = 0.1 * g_atr;
   if(dir == 1 && swingL > 0)
      slDist = MathMax(slDist, (ask - swingL) + buf);
   if(dir == -1 && swingH > 0)
      slDist = MathMax(slDist, (swingH - bid) + buf);
   slDist = MathMin(slDist, g_slAtrCap * g_atr);
   if(slDist <= 0) return;

   // v1.29 scale-in: lot TETAP InpScaleInLot (bukan CalcLot) + guard
   // risiko TOTAL setup (<= 3% ekuitas). Entry 1 tetap CalcLot 1%.
   double actualRiskPct = 0.0;
   double lot = 0.0;
   double entryRiskUSC = 0.0;
   if(scaling)
   {
      double minLot = MathMax(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), InpMinLot);
      double maxLot = MathMin(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), InpMaxLot);
      lot = InpScaleInLot;
      if(lot < minLot) lot = minLot;
      if(lot > maxLot) lot = maxLot;
      lot = NormalizeDouble(lot, 2);
      entryRiskUSC = RiskUSC(lot, slDist / point);
      double bal = AccountInfoDouble(ACCOUNT_BALANCE);
      actualRiskPct = (bal > 0) ? entryRiskUSC / bal * 100.0 : 0.0;
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      if(equity > 0 && g_scaleRiskUSC + entryRiskUSC > equity * 0.03)
      {
         SetBlockReason("SKIP: scale-in akan menembus batas risiko setup 3% ekuitas");
         return;
      }
   }
   else
   {
      lot = CalcLot(slDist / point, actualRiskPct);
      entryRiskUSC = AccountInfoDouble(ACCOUNT_BALANCE) * actualRiskPct / 100.0;
   }
   if(lot <= 0) return;
   if(actualRiskPct > InpMaxRiskPercent)
   {
      SetBlockReason(StringFormat("SKIP: real risk %.1f%% > max %.1f%% (min-lot floor, $10 cent)",
                                  actualRiskPct, InpMaxRiskPercent));
      return;
   }
   // v1.20 audit #2: anggaran loss harian — risiko trade ini tidak boleh
   // melebihi sisa jatah loss hari ini (limit 3% dari ekuitas awal hari
   // + P/L yang sudah terealisasi). Tanpa ini satu SL 20% bisa lewat
   // sebelum limit "terdeteksi".
   double lossAtLot = entryRiskUSC;
   double budget = g_dayStartEquity * InpDailyLossPct / 100.0 + g_dailyPnL;
   if(lossAtLot > budget)
   {
      SetBlockReason("SKIP: risiko trade > sisa jatah loss harian");
      return;
   }

   double sl, tp, entry;
   if(dir == 1)
   {
      entry = ask;
      sl = NormalizeDouble(entry - slDist, digits);
      tp = NormalizeDouble(entry + slDist * g_rrMult, digits);
   }
   else
   {
      entry = bid;
      sl = NormalizeDouble(entry + slDist, digits);
      tp = NormalizeDouble(entry - slDist * g_rrMult, digits);
   }

   // Veto zona lawan (v1.13): zona segar lawan di antara entry dan TP —
   // harga harus menembus zona itu dulu sebelum TP. Setup gugur.
   if(InpUseSupplyDemand)
   {
      double blockPrice = 0.0;
      if(OpposingZoneBlocks(dir, entry, tp, blockPrice))
      {
         SetBlockReason(StringFormat("SKIP: zona %s segar di %.5f menghadang TP %.5f — S&D veto",
                                     (dir == 1 ? "supply" : "demand"), blockPrice, tp));
         return;
      }
   }

   // v1.20 audit #7: cek broker sebelum kirim order — SL di bawah jarak
   // minimum broker, spread > 20% SL, dan margin bebas tidak cukup.
   // v1.30: alasan blokir ditulis (dulu diam — bug spread emas 0 trade
   // tidak terlihat dari log).
   double stopsLevel = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(slDist / point < stopsLevel)
   {
      SetBlockReason("SKIP: SL di bawah stops level broker");
      return;
   }
   if((ask - bid) > 0.2 * slDist)
   {
      SetBlockReason("SKIP: spread > 20% jarak SL");
      return;
   }
   double marginNeed = 0.0;
   if(!OrderCalcMargin((dir == 1) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lot, entry, marginNeed) ||
      marginNeed > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
   {
      SetBlockReason("SKIP: margin bebas tidak cukup untuk lot ini");
      return;
   }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(10);
   bool ok = (dir == 1) ? trade.Buy(lot, _Symbol, entry, sl, tp, "EnigmaSMC")
                        : trade.Sell(lot, _Symbol, entry, sl, tp, "EnigmaSMC");
   if(!ok)
   {
      g_lastEvent = "Entry FAILED: " + trade.ResultRetcodeDescription();
      Print(g_lastEvent);
      g_nextTry = TimeCurrent() + 30;   // v1.20 audit #7: jeda 30 detik sebelum coba lagi
      return;
   }
   // v1.29: entry 1 mengisi slot 0 + memulai setup piramida; scale-in
   // mengisi slot berikutnya TANPA menimpa mirror g_open* (milik entry 1).
   g_lastEntryBar = g_m15[1].time;   // v1.20 audit #7: 1 entry per bar sinyal
   g_tradesToday++;
   g_state = STATE_ENTRY;
   string dirTxt = (dir == 1) ? "BUY" : "SELL";
   if(scaling)
   {
      FillPyramidSlot(dir, entry, sl, tp, entryRiskUSC);
      g_scaleLastEntry = entry; g_scaleLastSL = sl;
      g_scaleRiskUSC += entryRiskUSC;
      g_scaleOpen++;
      g_lastEvent = StringFormat("SCALE-IN %d/%d %s %.2f lots @ %.5f  SL %.5f  TP %.5f",
                                 g_scaleOpen, ScaleMaxEntries(), dirTxt, lot, entry, sl, tp);
      Print(g_lastEvent);
      QueueTelegram(StringFormat(
         "EnigmaSMC EA: SCALE-IN %d/%d %s %s\nLot: %.2f (tetap)\nEntry: %.5f\nSL: %.5f\nTP: %.5f (%.2fR)\nSetup risk: %.2f USC",
         g_scaleOpen, ScaleMaxEntries(), dirTxt, _Symbol, lot, entry, sl, tp, g_rrMult, g_scaleRiskUSC));
   }
   else
   {
      g_openTicket = trade.ResultOrder();
      g_openEntry = entry; g_openSL = sl; g_openTP = tp; g_openDir = dir;
      g_beMoved = false;
      g_openRiskUSC = entryRiskUSC;
      g_entryMode = g_mode; g_entryBeR = g_beR;   // v1.27 M6: bekukan aturan exit trade ini
      ulong pt;
      if(HasOwnPosition(pt)) g_openPosId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      FillPyramidSlot(dir, entry, sl, tp, entryRiskUSC);
      g_scaleOpen = 1; g_scaleDir = dir; g_scaleRiskUSC = entryRiskUSC;
      g_scaleLastEntry = entry; g_scaleLastSL = sl;
      g_lastEvent = StringFormat("ENTRY %s %.2f lots @ %.5f  SL %.5f  TP %.5f  score %d/%d",
                                 dirTxt, lot, entry, sl, tp, score, ScoreMax());
      Print(g_lastEvent);
      QueueTelegram(StringFormat(   // v1.20: antre (OnTick path)
         "EnigmaSMC EA: ENTRY %s %s\nLot: %.2f (real risk %.1f%%)\nEntry: %.5f\nSL: %.5f\nTP: %.5f (%.2fR)\nScore: %d/%d\n%s",
         dirTxt, _Symbol, lot, actualRiskPct, entry, sl, tp, g_rrMult, score, ScoreMax(),
         (dir == 1 ? g_scoreTextLong : g_scoreTextShort)));
   }
}

//+------------------------------------------------------------------+
//| Santai mode (v1.26) — scalping retest, TANPA skor /8              |
//| Gerbang 1 — bias M15 (g_bias dari ComputeScores + RegimeOK).       |
//| Gerbang 2 — setup M5 searah bias: zona OB / FVG belum terisi,      |
//| sweep swing M5, atau harga di zona S&D/SNR segar. Zona disimpan.   |
//| Gerbang 3 — retest M1: bar M1 TERTUTUP menyentuh zona (sumbu) lalu |
//| close kembali searah bias. Close M1 menembus zona melawan bias =   |
//| setup GUGUR. Setup kadaluarsa setelah 12 bar M5. Tanpa retest,     |
//| TIDAK ADA entry (tidak ada ChaseOK — zona sendiri yang membatasi    |
//| harga entry; tidak ada SetupFresh — setup hidup sampai 12 bar M5).  |
//+------------------------------------------------------------------+
string SantaiStage()
{
   if(g_sanDir == 0) return "WAIT";
   return "SETUP " + g_sanKind;   // "SETUP OB" / "SETUP FVG" / "SETUP SD" / "SETUP SWEEP"
}

// Cari setup M5 searah bias dan simpan zonanya. Hanya bila belum ada
// setup tersimpan (setup yang sedang menunggu retest tidak diganti).
// Prioritas: OB -> FVG -> S&D/SNR -> sweep. Dipanggil tiap tick dari
// OnTick setelah ComputeScores (detektor sudah dihitung dari bar tertutup).
void SantaiScanSetup()
{
   if(g_sanDir != 0) return;
   if(g_bias == 0) return;
   // v1.29 Dow: Gate 1 = Dow + EMA + ADX sepakat. Dow RANGE (0) atau
   // berlawanan dengan bias EMA = tidak ada setup Santai. ADX = RegimeOK
   // (sudah dipakai di TryEntrySantai saat entry — di sini dicek lebih
   // awal supaya setup tidak disimpan saat ranging).
   if(InpUseDowFilter && g_dowTrend != g_bias) return;
   if(!RegimeOK()) return;
   int dir = g_bias;
   double zLo = 0, zHi = 0;
   string kind = "";
   double tol = InpZoneTolATR * g_atr;
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   if(dir == 1)
   {
      if(g_hasObL)
      {
         zLo = g_obLoL; zHi = g_obHiL; kind = "OB";
      }
      else if(g_hasFvgL)
      {
         zLo = g_fvgLoL; zHi = g_fvgHiL; kind = "FVG";
      }
      else if(InpUseSupplyDemand)
      {
         for(int i = 0; i < g_sdDemCount; i++)
         {
            if(ask >= g_sdDemLow[i] - tol && ask <= g_sdDemHigh[i] + tol)
            {
               zLo = g_sdDemLow[i]; zHi = g_sdDemHigh[i]; kind = "SD";
               break;
            }
         }
      }
      if(kind == "" && g_hasSweepL)
      {
         // Sweep: zona = level swing yang disapu +- 0.1 ATR.
         zLo = g_sweepLvlL - 0.1 * g_atr; zHi = g_sweepLvlL + 0.1 * g_atr; kind = "SWEEP";
      }
   }
   else // dir == -1
   {
      if(g_hasObS)
      {
         zLo = g_obLoS; zHi = g_obHiS; kind = "OB";
      }
      else if(g_hasFvgS)
      {
         zLo = g_fvgLoS; zHi = g_fvgHiS; kind = "FVG";
      }
      else if(InpUseSupplyDemand)
      {
         for(int i = 0; i < g_sdSupCount; i++)
         {
            if(bid >= g_sdSupLow[i] - tol && bid <= g_sdSupHigh[i] + tol)
            {
               zLo = g_sdSupLow[i]; zHi = g_sdSupHigh[i]; kind = "SD";
               break;
            }
         }
      }
      if(kind == "" && g_hasSweepS)
      {
         zLo = g_sweepLvlS - 0.1 * g_atr; zHi = g_sweepLvlS + 0.1 * g_atr; kind = "SWEEP";
      }
   }
   if(kind == "" || zHi <= zLo) return;
   g_sanDir = dir;
   g_sanZoneLo = zLo; g_sanZoneHi = zHi;
   g_sanKind = kind;
   g_sanBarTime = g_m15[1].time;
   g_lastEvent = StringFormat("SANTAI setup %s %s @ %.5f-%.5f — tunggu retest M1",
                              kind, (dir == 1 ? "BUY" : "SELL"), zLo, zHi);
   Print(g_lastEvent);
}

// Cek retest M1 atas setup yang tersimpan. true + dir = retest
// terkonfirmasi (bar M1 tertutup menyentuh zona lalu close kembali
// searah bias). false = belum retest, atau setup dibuang (kadaluarsa /
// close M1 menembus zona melawan bias).
bool SantaiCheckRetest(int &dir)
{
   dir = 0;
   if(g_sanDir == 0) return false;
   // Kadaluarsa: setup lebih tua dari 12 bar M5 (dihitung dari waktu bar).
   if(g_m15[1].time - g_sanBarTime > 12 * (int)PeriodSeconds(PERIOD_M5))
   {
      Print("SANTAI setup ", g_sanKind, " kadaluarsa (>12 bar M5) — dibuang");
      g_sanDir = 0; g_sanKind = ""; g_sanBarTime = 0;
      return false;
   }
   if(g_m1retCount < 2) return false;
   if(g_sanDir == 1)
   {
      // Invalidasi: bar M1 tertutup menembus zona ke bawah.
      if(g_m1ret[1].close < g_sanZoneLo)
      {
         Print("SANTAI setup ", g_sanKind, " gugur — M1 close menembus zona ke bawah");
         g_sanDir = 0; g_sanKind = ""; g_sanBarTime = 0;
         return false;
      }
      // Retest: sumbu M1 menyentuh zona, close kembali di atas tepi atas zona.
      if(g_m1ret[1].low <= g_sanZoneHi && g_m1ret[1].close > g_sanZoneHi)
      {
         dir = 1;
         return true;
      }
   }
   else // g_sanDir == -1
   {
      // Invalidasi: bar M1 tertutup menembus zona ke atas.
      if(g_m1ret[1].close > g_sanZoneHi)
      {
         Print("SANTAI setup ", g_sanKind, " gugur — M1 close menembus zona ke atas");
         g_sanDir = 0; g_sanKind = ""; g_sanBarTime = 0;
         return false;
      }
      // Retest: sumbu M1 menyentuh zona, close kembali di bawah tepi bawah zona.
      if(g_m1ret[1].high >= g_sanZoneLo && g_m1ret[1].close < g_sanZoneLo)
      {
         dir = -1;
         return true;
      }
   }
   return false;
}

// Entry Santai: 3 gerbang (bias M15 + setup M5 tersimpan + retest M1).
// Guard yang dipakai SAMA dengan TryEntry (spread, sesi, gerbang jam
// flat, RegimeOK, VolatilityOK, volume sepi, anggaran loss harian,
// veto zona lawan, cek broker, 1 entry per bar M1, cooldown 30 dtk).
// Yang TIDAK dipakai: skor /8 (QualSetup/SetupFresh/ChaseOK) —
// Santai tidak punya skor; harga entry dibatasi zona retest itu sendiri.
void TryEntrySantai()
{
   if(!g_tradingEnabled || g_dailyLimitHit) return;
   // v1.29 misi: target harian tercapai = tidak ada entry baru hari ini.
   if(MissionDoneToday())
   {
      SetBlockReason("MISI SELESAI: target harian tercapai — tidak ada entry baru hari ini");
      return;
   }
   // v1.29 news lock (Fundamental Guard): tidak ada entry baru selama lock.
   if(NewsLockActive())
   {
      SetBlockReason("SKIP: news lock aktif — tidak ada entry baru sampai lock berakhir");
      return;
   }
   if(g_tradesToday >= g_maxTrades) return;   // maks trade/hari mode aktif (per instance)
   ulong t;
   bool hasPos = HasOwnPosition(t);
   // v1.29 scale-in Santai: butuh +0.5R (CanScaleInBasic) + bias masih
   // searah + harga masih di zona setup entry 1 (SantaiScaleInOK).
   bool scaling = hasPos && CanScaleInBasic() && SantaiScaleInOK();
   if(hasPos && !scaling) return;
   // v1.20 audit #7 (diterapkan ke bar M1): 1 entry per bar retest +
   // cooldown 30 detik setelah order gagal.
   if(TimeCurrent() < g_nextTry || g_lastEntryBar == g_m1ret[1].time) return;
   if(!SpreadOK())
   {
      SetBlockReason("SKIP: spread terlalu lebar");
      return;
   }
   if(!SessionOK())
   {
      SetBlockReason(StringFormat("SKIP: di luar jam sesi (%02d:00-%02d:00 GMT)",
                                  InpSessionStartGMT, InpSessionEndGMT));
      return;
   }
   // v1.20 audit #5: gerbang entry setelah jam flat.
   if(InpUseFlatHour)
   {
      MqlDateTime fd;
      TimeToStruct(GmtNow(), fd);
      if(fd.hour >= InpFlatHourGMT) return;
   }

   // Gerbang 1 — bias M15 (dari ComputeScores).
   if(g_bias == 0) return;
   // Gerbang 2 + 3 — setup M5 tersimpan + retest M1 terkonfirmasi.
   // v1.29: scale-in tidak butuh retest ulang — setup sudah dikonsumsi
   // di entry 1; arah = arah piramida (sudah dipastikan == bias oleh
   // SantaiScaleInOK).
   int dir = 0;
   if(scaling)
      dir = g_scaleDir;
   else
   {
      if(!SantaiCheckRetest(dir)) return;
   }
   // Bias bisa berbalik sejak setup disimpan — setup lawan bias gugur.
   if(dir != g_bias)
   {
      Print("SANTAI setup ", g_sanKind, " gugur — bias berbalik");
      g_sanDir = 0; g_sanKind = ""; g_sanBarTime = 0;
      return;
   }

   // Adaptive gates — sama seperti TryEntry.
   if(!RegimeOK())
   {
      SetBlockReason(StringFormat("SKIP: ranging — ADX %s %.1f < min %d", TfText(g_tfBias), g_adx, InpMinADX));
      return;
   }
   if(!VolatilityOK())
   {
      SetBlockReason(StringFormat("SKIP: volatilitas abnormal — ATR %.2fx dari rata-rata (batas %.2f-%.2f)",
                                  g_atrRatio, InpATRMinRatio, InpATRMaxRatio));
      return;
   }
   // JPN225 idea 1 (v1.19): filter volume sepi — OFF default.
   if(!QuietVolumeOK())
   {
      if(g_qvRelVol < 0)
         SetBlockReason(StringFormat("SKIP: data volume < min %d hari — belum cukup data",
                                     InpRelVolumeMinDays));
      else
         SetBlockReason(StringFormat("SKIP: volume tidak sepi — RelVolume %.2f >= %.2f",
                                     g_qvRelVol, InpRelVolumeMax));
      return;
   }

   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double point = _Point;
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);

   // SL: struktur M5 (swing) atau g_slAtrMult x ATR M5 — mana yang lebih
   // lebar, cap g_slAtrCap x ATR (tabel mode Santai = Scalping).
   int idxH = -1, idxL = -1;
   double swingH = LastSwingHigh(idxH);
   double swingL = LastSwingLow(idxL);
   double slDist = g_slAtrMult * g_atr;
   // v1.20 audit #12: SL diukur dari sisi ENTRY + buffer 0.1 ATR.
   double buf = 0.1 * g_atr;
   if(dir == 1 && swingL > 0)
      slDist = MathMax(slDist, (ask - swingL) + buf);
   if(dir == -1 && swingH > 0)
      slDist = MathMax(slDist, (swingH - bid) + buf);
   slDist = MathMin(slDist, g_slAtrCap * g_atr);
   if(slDist <= 0) return;

   // v1.29 scale-in: lot TETAP InpScaleInLot (bukan CalcLot) + guard
   // risiko TOTAL setup (<= 3% ekuitas). Entry 1 tetap CalcLot 1%.
   double actualRiskPct = 0.0;
   double lot = 0.0;
   double entryRiskUSC = 0.0;
   if(scaling)
   {
      double minLot = MathMax(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MIN), InpMinLot);
      double maxLot = MathMin(SymbolInfoDouble(_Symbol, SYMBOL_VOLUME_MAX), InpMaxLot);
      lot = InpScaleInLot;
      if(lot < minLot) lot = minLot;
      if(lot > maxLot) lot = maxLot;
      lot = NormalizeDouble(lot, 2);
      entryRiskUSC = RiskUSC(lot, slDist / point);
      double bal = AccountInfoDouble(ACCOUNT_BALANCE);
      actualRiskPct = (bal > 0) ? entryRiskUSC / bal * 100.0 : 0.0;
      double equity = AccountInfoDouble(ACCOUNT_EQUITY);
      if(equity > 0 && g_scaleRiskUSC + entryRiskUSC > equity * 0.03)
      {
         SetBlockReason("SKIP: scale-in akan menembus batas risiko setup 3% ekuitas");
         return;
      }
   }
   else
   {
      lot = CalcLot(slDist / point, actualRiskPct);
      entryRiskUSC = AccountInfoDouble(ACCOUNT_BALANCE) * actualRiskPct / 100.0;
   }
   if(lot <= 0) return;
   if(actualRiskPct > InpMaxRiskPercent)
   {
      SetBlockReason(StringFormat("SKIP: real risk %.1f%% > max %.1f%% (min-lot floor, $10 cent)",
                                  actualRiskPct, InpMaxRiskPercent));
      return;
   }
   // v1.20 audit #2: anggaran loss harian.
   double lossAtLot = entryRiskUSC;
   double budget = g_dayStartEquity * InpDailyLossPct / 100.0 + g_dailyPnL;
   if(lossAtLot > budget)
   {
      SetBlockReason("SKIP: risiko trade > sisa jatah loss harian");
      return;
   }

   double sl, tp, entry;
   if(dir == 1)
   {
      entry = ask;
      sl = NormalizeDouble(entry - slDist, digits);
      tp = NormalizeDouble(entry + slDist * g_rrMult, digits);
   }
   else
   {
      entry = bid;
      sl = NormalizeDouble(entry + slDist, digits);
      tp = NormalizeDouble(entry - slDist * g_rrMult, digits);
   }

   // Veto zona lawan (v1.13).
   if(InpUseSupplyDemand)
   {
      double blockPrice = 0.0;
      if(OpposingZoneBlocks(dir, entry, tp, blockPrice))
      {
         SetBlockReason(StringFormat("SKIP: zona %s segar di %.5f menghadang TP %.5f — S&D veto",
                                     (dir == 1 ? "supply" : "demand"), blockPrice, tp));
         return;
      }
   }

   // v1.20 audit #7: cek broker sebelum kirim order.
   // v1.30: alasan blokir ditulis (dulu diam).
   double stopsLevel = (double)SymbolInfoInteger(_Symbol, SYMBOL_TRADE_STOPS_LEVEL);
   if(slDist / point < stopsLevel)
   {
      SetBlockReason("SKIP: SL di bawah stops level broker");
      return;
   }
   if((ask - bid) > 0.2 * slDist)
   {
      SetBlockReason("SKIP: spread > 20% jarak SL");
      return;
   }
   double marginNeed = 0.0;
   if(!OrderCalcMargin((dir == 1) ? ORDER_TYPE_BUY : ORDER_TYPE_SELL, _Symbol, lot, entry, marginNeed) ||
      marginNeed > AccountInfoDouble(ACCOUNT_MARGIN_FREE))
   {
      SetBlockReason("SKIP: margin bebas tidak cukup untuk lot ini");
      return;
   }

   trade.SetExpertMagicNumber(InpMagic);
   trade.SetDeviationInPoints(10);
   bool ok = (dir == 1) ? trade.Buy(lot, _Symbol, entry, sl, tp, "EnigmaSMC")
                        : trade.Sell(lot, _Symbol, entry, sl, tp, "EnigmaSMC");
   if(!ok)
   {
      g_lastEvent = "Entry FAILED: " + trade.ResultRetcodeDescription();
      Print(g_lastEvent);
      g_nextTry = TimeCurrent() + 30;   // v1.20 audit #7: jeda 30 detik sebelum coba lagi
      return;
   }
   string sanKind = g_sanKind;   // simpan dulu — setup dibersihkan di bawah
   // v1.29: scale-in mengisi slot berikutnya; entry 1 mengisi slot 0 +
   // memulai setup piramida + menangkap zona setup untuk scale-in.
   g_lastEntryBar = g_m1ret[1].time;   // v1.20 audit #7: 1 entry per bar retest M1
   g_tradesToday++;
   g_state = STATE_ENTRY;
   string dirTxt = (dir == 1) ? "BUY" : "SELL";
   if(scaling)
   {
      FillPyramidSlot(dir, entry, sl, tp, entryRiskUSC);
      g_scaleLastEntry = entry; g_scaleLastSL = sl;
      g_scaleRiskUSC += entryRiskUSC;
      g_scaleOpen++;
      g_lastEvent = StringFormat("SCALE-IN SANTAI %d/%d %s %.2f lots @ %.5f  SL %.5f  TP %.5f",
                                 g_scaleOpen, ScaleMaxEntries(), dirTxt, lot, entry, sl, tp);
      Print(g_lastEvent);
      QueueTelegram(StringFormat(
         "EnigmaSMC EA: SCALE-IN SANTAI %d/%d %s %s\nLot: %.2f (tetap)\nEntry: %.5f\nSL: %.5f\nTP: %.5f (%.2fR)\nSetup risk: %.2f USC",
         g_scaleOpen, ScaleMaxEntries(), dirTxt, _Symbol, lot, entry, sl, tp, g_rrMult, g_scaleRiskUSC));
   }
   else
   {
      g_openTicket = trade.ResultOrder();
      g_openEntry = entry; g_openSL = sl; g_openTP = tp; g_openDir = dir;
      g_beMoved = false;
      g_openRiskUSC = entryRiskUSC;
      g_entryMode = g_mode; g_entryBeR = g_beR;   // v1.27 M6: bekukan aturan exit trade ini
      ulong pt;
      if(HasOwnPosition(pt)) g_openPosId = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      FillPyramidSlot(dir, entry, sl, tp, entryRiskUSC);
      g_scaleOpen = 1; g_scaleDir = dir; g_scaleRiskUSC = entryRiskUSC;
      g_scaleLastEntry = entry; g_scaleLastSL = sl;
      g_scaleZoneLo = g_sanZoneLo; g_scaleZoneHi = g_sanZoneHi;   // zona setup entry 1
      g_sanDir = 0; g_sanKind = ""; g_sanBarTime = 0;   // setup sudah dipakai — scan setup baru
      g_lastEvent = StringFormat("ENTRY SANTAI %s %.2f lots @ %.5f  SL %.5f  TP %.5f  [%s retest]",
                                 dirTxt, lot, entry, sl, tp, sanKind);
      Print(g_lastEvent);
      QueueTelegram(StringFormat(   // v1.20: antre (OnTick path)
         "EnigmaSMC EA: ENTRY SANTAI %s %s\nLot: %.2f (real risk %.1f%%)\nEntry: %.5f\nSL: %.5f\nTP: %.5f (%.2fR)\nSetup: %s retest M1",
         dirTxt, _Symbol, lot, actualRiskPct, entry, sl, tp, g_rrMult,
         sanKind));
   }
}

//+------------------------------------------------------------------+
//| Manage open position: breakeven at +g_beR (per mode)              |
//+------------------------------------------------------------------+
void ManagePosition()
{
   if(!InpUseBreakeven) return;
   ulong t;
   if(!HasOwnPosition(t)) return;
   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   int digits = (int)SymbolInfoInteger(_Symbol, SYMBOL_DIGITS);
   // v1.29: breakeven per slot piramida (aturan mode + beR per slot —
   // v1.27 M6: breakeven mengikuti mode SAAT ENTRY slot itu).
   for(int i = 0; i < MAX_PYRAMID; i++)
   {
      if(g_pyId[i] == 0) continue;
      if(!SelectOwnPositionById(g_pyId[i])) continue;
      double entry = PositionGetDouble(POSITION_PRICE_OPEN);
      double sl    = PositionGetDouble(POSITION_SL);
      double tp    = PositionGetDouble(POSITION_TP);
      long   type  = PositionGetInteger(POSITION_TYPE);
      double riskDist = MathAbs(entry - sl);
      if(riskDist <= 0) continue;
      double beR = g_pyBeR[i];
      double beTrigger = riskDist * beR;   // jarak harga dari entry untuk breakeven
      if(type == POSITION_TYPE_BUY && bid >= entry + beTrigger)
      {
         if(sl < entry)
         {
            trade.SetExpertMagicNumber(InpMagic);
            // v1.20 audit LOW: cek hasil modify — sebelumnya event mengaku
            // breakeven walau modify gagal (lalu dicoba tiap tick).
            if(trade.PositionModify(g_pyTicket[i], NormalizeDouble(entry, digits), tp))
            {
               g_pyBe[i] = true;
               if(i == 0) g_beMoved = true;
               g_lastEvent = StringFormat("Breakeven moved SL to entry (BUY +%.1fR)", beR);
            }
            else
               Print("Breakeven PositionModify FAILED: ", trade.ResultRetcodeDescription());
         }
      }
      if(type == POSITION_TYPE_SELL && ask <= entry - beTrigger)
      {
         if(sl > entry || sl == 0)
         {
            trade.SetExpertMagicNumber(InpMagic);
            if(trade.PositionModify(g_pyTicket[i], NormalizeDouble(entry, digits), tp))
            {
               g_pyBe[i] = true;
               if(i == 0) g_beMoved = true;
               g_lastEvent = StringFormat("Breakeven moved SL to entry (SELL +%.1fR)", beR);
            }
            else
               Print("Breakeven PositionModify FAILED: ", trade.ResultRetcodeDescription());
         }
      }
   }
}

//+------------------------------------------------------------------+
//| JPN225 idea 2 (v1.19) — hourly flat exit                         |
//+------------------------------------------------------------------+
// Tutup semua posisi terbuka saat jam GMT mencapai InpFlatHourGMT.
// Dicek tiap tick, pakai GmtNow() (v1.20) agar konsisten dengan
// SessionOK() — jam adalah GMT, sesuaikan offset bila server broker
// beda zona waktu (lihat README). OFF default.
// Flag g_flatClosed membuat CheckClose mencatatnya sebagai FLAT EXIT,
// bukan TP/SL.
void ManageFlatRule()
{
   if(!InpUseFlatHour) return;
   if(InpFlatHourGMT < 0 || InpFlatHourGMT > 23) return;   // jam tidak valid -> mati
   ulong t;
   if(!HasOwnPosition(t)) return;
   // v1.20 audit #4/#5: jam GMT eksplisit + wrap-safe — momen flat hari
   // ini = tengah malam GMT + InpFlatHourGMT; tutup posisi yang dibuka
   // SEBELUM momen itu begitu jam GMT mencapainya. (Waktu buka posisi
   // dikonversi ke GMT dulu — POSITION_TIME memakai jam server.)
   datetime nowGmt = GmtNow();
   datetime flatMoment = (nowGmt - (nowGmt % 86400)) + InpFlatHourGMT * 3600;
   datetime openTimeGmt = (datetime)PositionGetInteger(POSITION_TIME) - InpServerGMTOffset * 3600;
   if(nowGmt < flatMoment || openTimeGmt >= flatMoment) return;
   g_flatClosed = true;
   g_flatHour = InpFlatHourGMT;   // v1.20 M5: label pakai jam KONFIGURASI, bukan jam aktual
   CloseOwnPosition(StringFormat("flat exit jam %02d:00 GMT", InpFlatHourGMT));
   ulong t2;
   if(HasOwnPosition(t2)) g_flatClosed = false;   // close gagal — jangan labeli flat nanti
}

// Tutup cepat saat biru (v1.22): floating profit >= ambang -> close
// sekarang, jangan tunggu TP. Ambang dalam USD, dikonversi ke USC
// (akun cent: 1 USD = 100 USC). POSITION_PROFIT sudah bersih spread,
// jadi +$0.05 floating = +$0.05 bersih. Dipanggil tiap tick di OnTick
// SETELAH upaya entry (v1.29: supaya scale-in pada tick yang sama sempat
// dibuka sebelum quick profit menutup entry 1).
// v1.29: quick profit PER POSISI — tiap slot piramida ditutup sendiri
// saat profitnya mencapai ambang mode entry-nya (sama seperti v1.28
// untuk satu posisi). Slot yang tutup tidak menghentikan slot lain.
void ManageQuickProfit()
{
   if(!InpUseQuickProfit) return;
   ulong t;
   if(!HasOwnPosition(t)) return;
   for(int i = 0; i < MAX_PYRAMID; i++)
   {
      if(g_pyId[i] == 0) continue;
      if(!SelectOwnPositionById(g_pyId[i])) continue;
      // v1.27 M6: mode yang dipakai = mode SAAT ENTRY slot ini, bukan
      // mode live — ganti mode di tengah trade tidak mengubah aturan
      // exit trade itu. (Mode kosong = tanpa entry tercatat → mode live.)
      string qMode = (g_pyMode[i] == "" ? g_mode : g_pyMode[i]);
      if(qMode != "scalping" && qMode != "santai" && qMode != "intraday_quick") continue;
      double thresholdUSD = (qMode == "intraday_quick") ? InpQuickProfitUSDIntraday : InpQuickProfitUSD;
      if(thresholdUSD <= 0) continue;
      double profitUSC = PositionGetDouble(POSITION_PROFIT);
      double thresholdUSC = thresholdUSD * 100.0;
      if(profitUSC < thresholdUSC) continue;
      if(ClosePositionByTicket(g_pyTicket[i],
         StringFormat("quick profit +%.2f USD", profitUSC / 100.0)))
         g_quickClosed = true;   // CheckClose melabeli penutupan ini "quick"
   }
}

// v1.29: adopsi posisi own yang live tapi belum ada di slot mana pun
// (mis. FillPyramidSlot kalah cepat dari terminal saat entry, atau
// pulihan OnInit). Tanpa ini posisi bisa jalan tanpa BE/quick profit.
// Adopsi HANYA untuk manajemen/exit — piramida tidak tumbuh dari
// posisi adopsi (g_scaleOpen tidak diubah di sini).
void AdoptUntrackedPositions()
{
   for(int p = PositionsTotal() - 1; p >= 0; p--)
   {
      ulong tk = PositionGetTicket(p);
      if(tk == 0) continue;
      if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
      if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
      ulong pid = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
      bool known = false;
      for(int k = 0; k < MAX_PYRAMID; k++) if(g_pyId[k] == pid) { known = true; break; }
      if(known) continue;
      for(int i = 0; i < MAX_PYRAMID; i++)
      {
         if(g_pyId[i] != 0) continue;
         double entry = PositionGetDouble(POSITION_PRICE_OPEN);
         double sl = PositionGetDouble(POSITION_SL);
         double tp = PositionGetDouble(POSITION_TP);
         int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         double lot = PositionGetDouble(POSITION_VOLUME);
         double risk = RiskUSC(lot, MathAbs(entry - sl) / _Point);
         g_pyTicket[i] = tk; g_pyId[i] = pid;
         g_pyEntry[i] = entry; g_pySL[i] = sl; g_pyTP[i] = tp; g_pyRisk[i] = risk;
         g_pyDir[i] = dir;
         g_pyBe[i] = (dir == 1) ? (sl >= entry - _Point * 0.5) : (sl <= entry + _Point * 0.5);
         g_pyMode[i] = g_mode; g_pyBeR[i] = g_beR;
         g_pyCount++;
         Print("Posisi untracked diadopsi ke slot ", i, ": ticket ", tk);
         break;
      }
   }
}

// Detect a close: position was open, now gone (v1.29: per slot piramida)
void CheckClose()
{
   static bool wasOpen = false;
   ulong t;
   bool isOpen = HasOwnPosition(t);
   AdoptUntrackedPositions();   // v1.29: slot kosong tapi posisi live = adopsi dulu
   // v1.29: tiap slot yang posisinya tidak lagi live = satu penutupan
   // yang harus dicatat. Label quick/flat diambil sekali per tick
   // (dua posisi yang tutup di tick yang sama berbagi label).
   bool quickClosed = g_quickClosed;
   bool flatClosed = g_flatClosed;
   g_quickClosed = false;
   g_flatClosed = false;
   for(int i = 0; i < MAX_PYRAMID; i++)
   {
      if(g_pyId[i] == 0) continue;
      if(LivePositionHasId(g_pyId[i])) continue;
      // Slot ini tutup (di tick ini atau sebelumnya tanpa tercatat).
      ulong closedId = g_pyId[i];
      int closedDir = g_pyDir[i];
      double closedTP = g_pyTP[i];
      double closedRisk = g_pyRisk[i];
      bool closedBe = g_pyBe[i];
      // v1.20 audit #16: P/L dari SEMUA deal posisi itu (PROFIT +
      // COMMISSION + SWAP) via POSITION_IDENTIFIER — bukan hanya deal
      // OUT terakhir (yang bisa jadi deal trade sebelumnya / belum ada).
      double pnl = PositionCloseProfit(closedId);
      g_dailyPnL += pnl;
      bool tpHit = false;
      if(closedDir == 1) tpHit = (SymbolInfoDouble(_Symbol, SYMBOL_BID) >= closedTP - _Point);
      else               tpHit = (SymbolInfoDouble(_Symbol, SYMBOL_ASK) <= closedTP + _Point);
      // Deal profit is the reliable tie-breaker
      if(pnl > 0) tpHit = true;
      if(pnl < 0) tpHit = false;
      // v1.20 audit #16: breakeven exit — SL sudah di entry dan P/L
      // kecil (bukan TP, bukan loss besar) — label BE HIT, bukan SL HIT.
      bool beHit = (closedBe && !tpHit && MathAbs(pnl) <= 0.5 * MathMax(closedRisk, 1.0));
      g_statClosed++;                    // statistik sesi (nyata — deal yang benar-benar tutup)
      if(quickClosed)
      {
         // Quick profit (v1.22): tutup karena floating profit >= ambang —
         // dihitung sebagai win (P/L positif), bukan TP.
         g_statWins++;
         g_state = STATE_TP;   // tampil sebagai hasil positif
         g_resultTime = TimeCurrent();
         g_lastEvent = StringFormat("CLOSED: QUICK PROFIT  P/L %.2f USC", pnl);
         Print(g_lastEvent);
         QueueTelegram(StringFormat("EnigmaSMC EA: QUICK PROFIT\nSymbol: %s\nP/L: %.2f USC\nDaily P/L: %.2f USC\nTrades today: %d",
                                   _Symbol, pnl, g_dailyPnL, g_tradesToday));
      }
      else if(flatClosed)
      {
         // Flat exit (v1.19): tutup karena jam, BUKAN TP/SL — jangan
         // hitung sebagai win dan jangan tampilkan TP/SL di dashboard.
         g_state = STATE_SCAN;
         g_lastEvent = StringFormat("CLOSED: FLAT EXIT jam %02d:00 GMT  P/L %.2f USC", InpFlatHourGMT, pnl);
         Print(g_lastEvent);
         QueueTelegram(StringFormat("EnigmaSMC EA: FLAT EXIT jam %02d:00 GMT\nSymbol: %s\nP/L: %.2f USC\nDaily P/L: %.2f USC\nTrades today: %d",
                                   InpFlatHourGMT, _Symbol, pnl, g_dailyPnL, g_tradesToday));
      }
      else if(beHit)
      {
         g_state = STATE_SL;   // tampil sebagai hasil (bukan TP); label event tetap BE HIT
         g_resultTime = TimeCurrent();
         g_lastEvent = StringFormat("CLOSED: BE HIT  P/L %.2f USC", pnl);
         Print(g_lastEvent);
         QueueTelegram(StringFormat("EnigmaSMC EA: BE HIT\nSymbol: %s\nP/L: %.2f USC\nDaily P/L: %.2f USC\nTrades today: %d",
                                   _Symbol, pnl, g_dailyPnL, g_tradesToday));
      }
      else
      {
         if(tpHit) g_statWins++;
         g_state = tpHit ? STATE_TP : STATE_SL;
         g_resultTime = TimeCurrent();
         g_lastEvent = StringFormat("CLOSED: %s  P/L %.2f USC", tpHit ? "TP HIT" : "SL HIT", pnl);
         Print(g_lastEvent);
         QueueTelegram(StringFormat("EnigmaSMC EA: %s\nSymbol: %s\nP/L: %.2f USC\nDaily P/L: %.2f USC\nTrades today: %d",
                                   tpHit ? "TP HIT" : "SL HIT", _Symbol, pnl, g_dailyPnL, g_tradesToday));
      }
      // Bersihkan slot + update mirror; bila piramida habis, reset setup.
      g_pyId[i] = 0; g_pyTicket[i] = 0; g_pyBe[i] = false;
      if(g_pyCount > 0) g_pyCount--;
      SyncMirror();
      if(g_pyCount == 0)
      {
         g_scaleOpen = 0; g_scaleDir = 0; g_scaleRiskUSC = 0.0;
         g_scaleLastEntry = 0.0; g_scaleLastSL = 0.0;
         g_scaleZoneLo = 0.0; g_scaleZoneHi = 0.0;
      }
   }
   wasOpen = isOpen;
}

//+------------------------------------------------------------------+
//| Dashboard v1.18 — jarak vertikal dilebarin lagi + label " :" +    |
//| spread pips + BUY/SELL (v1.17 masih terasa kehimpit: header/sub    |
//| masih tumpang di RDP scaling ~150-200% — font point ikut scaling    |
//| DPI, posisi pixel tidak). Font baris 8, strip/badge font 9 bold     |
//| ("Arial Bold"), header 10 bold "E.C.T Engine V3"; jarak vertikal    |
//| dilebarin (header Y=10, sub Y=42, badge Y=68, strip pertama Y=102,  |
//| baris 30px, VAL_X=180, panel 420x878, event max 30 karakter/       |
//| baris). v1.29: 18 baris (Dow + CRT + News Lock + Misi), panel       |
//| 420x878. Label semua pakai " :" ("Balance :", "Spread :" dst).       |
//| Spread tampil live dalam pips ("Melebar %.1f pips", pip = 10 point  |
//| di simbol 3/5 digit). Score tampil BUY/SELL. Dihitung dengan model  |
//| scaling 200%: tinggi teks = font x 2,0, kapital/angka 12px/        |
//| karakter di font 8. Panel OBJ_RECTANGLE_LABEL slate C'30,41,59'    |
//| (jelas lebih terang dari chart hitam) + border C'100,116,139'.     |
//| Strip section biru (gaya TW SNIPER HUNTER V2) + badge TRADING       |
//| ON/OFF + grid 2 kolom (label kiri | nilai kanan). Nilai dipendekin  |
//| (Score sisi aktif saja, Bias tanpa suffix, Balance tanpa USD,       |
//| event max 30 karakter/baris). Posisi panel diatur input             |
//| InpDashX / InpDashY. Objek dibuat sekali di OnInit; nilai ditulis   |
//| ulang HANYA bila ada yang berubah (snapshot string); semua objek    |
//| dihapus di OnDeinit lewat prefix "ENIGMA_DASH_". CreateDashboard   |
//| selalu hapus dulu semua objek lama — jadi geometri v1.13/v1.14/     |
//| v1.15/v1.16/v1.17 tidak pernah tertinggal.                          |
//| (snapshot string); semua objek dihapus di OnDeinit lewat prefix      |
//| "ENIGMA_DASH_". CreateDashboard selalu hapus dulu semua objek lama   |
//| — jadi geometri v1.13/v1.14/v1.15/v1.16 tidak pernah tertinggal.     |
//+------------------------------------------------------------------+
#define DASH_PREFIX    "ENIGMA_DASH_"
#define DASH_BG        "ENIGMA_DASH_BG"
#define DASH_BADGE     "ENIGMA_DASH_BADGE"
#define DASH_BADGE_TXT "ENIGMA_DASH_BADGE_TXT"
#define DASH_HEADER    "ENIGMA_DASH_HEADER"
#define DASH_SUB       "ENIGMA_DASH_SUB"
#define DASH_EVT_TXT1  "ENIGMA_DASH_EVT1"
#define DASH_EVT_TXT2  "ENIGMA_DASH_EVT2"
#define DASH_PIPE      "ENIGMA_DASH_PIPE"

//--- geometri panel (offset dari InpDashX / InpDashY, kiri atas)
// v1.29: panel 420x878, 18 baris — tambah Dow (STATUS) + CRT (STATUS)
// + News Lock (TRADING) + Misi (TRADING). Panel lebih lebar 40px supaya
// bar misi "+123/1000 [###---]" muat tanpa terpotong.
#define DASH_W         420
#define DASH_H         878
#define DASH_LBL_X     14
#define DASH_VAL_X     180
#define DASH_ROW_H     30
#define DASH_HDR_Y     10
#define DASH_SUB_Y     42
#define DASH_BADGE_Y   68
#define DASH_BADGE_W   170
#define DASH_BADGE_H   24
#define DASH_STRIP_X   10
#define DASH_STRIP_W   400
#define DASH_STRIP_H   22
//--- posisi strip (offset Y) — STATUS / ACCOUNT / TRADING / STATS / EVENT
#define DASH_S_STATUS  102
#define DASH_S_ACCOUNT 282
#define DASH_S_TRADING 464
#define DASH_S_STATS   646
#define DASH_S_EVENT   768
//--- baris pertama tiap section (offset Y)
#define DASH_RB_STATUS  130
#define DASH_RB_ACCOUNT 310
#define DASH_RB_TRADING 492
#define DASH_RB_STATS   674
#define DASH_EVT_Y1    796
#define DASH_EVT_Y2    826
#define DASH_PIPE_Y    854

//--- baris grid (urutan tampil, global 0..17)
#define DASH_R_STATE    0
#define DASH_R_BIAS     1
#define DASH_R_SCORE    2
#define DASH_R_DOW      3
#define DASH_R_CRT      4
#define DASH_R_BALANCE  5
#define DASH_R_EQUITY   6
#define DASH_R_MARGIN   7
#define DASH_R_FLOAT    8
#define DASH_R_DAILY    9
#define DASH_R_POS      10
#define DASH_R_TRADES   11
#define DASH_R_SPREAD   12
#define DASH_R_NEWSLOCK 13
#define DASH_R_MISSION  14
#define DASH_R_TOTAL    15
#define DASH_R_WINS     16
#define DASH_R_WINRATE  17
#define DASH_ROWS       18

//--- warna panel (TW-style: slate terang, strip biru, aksen hijau/merah)
#define DASH_C_BG        C'30,41,59'    // slate-800 — jelas lebih terang dari chart hitam
#define DASH_C_BORDER    C'100,116,139' // slate-400
#define DASH_C_STRIP     C'37,99,235'   // biru TW
#define DASH_C_GOLD      C'255,200,60'
#define DASH_C_LBL       C'148,163,184' // slate-400 (label)
#define DASH_C_GREEN     C'34,197,94'
#define DASH_C_RED       C'239,68,68'
#define DASH_C_BADGE_ON  C'22,163,74'
#define DASH_C_BADGE_OFF C'220,38,38'

int DashRowY(const int row)
{
   if(row < 5)  return InpDashY + DASH_RB_STATUS  + row * DASH_ROW_H;        // STATUS
   if(row < 10) return InpDashY + DASH_RB_ACCOUNT + (row - 5) * DASH_ROW_H;  // ACCOUNT
   if(row < 15) return InpDashY + DASH_RB_TRADING + (row - 10) * DASH_ROW_H; // TRADING
   return InpDashY + DASH_RB_STATS + (row - 15) * DASH_ROW_H;                // STATISTICS
}

int DashStripY(const int s)   // 0 STATUS, 1 ACCOUNT, 2 TRADING, 3 STATISTICS, 4 LAST EVENT
{
   if(s == 0) return InpDashY + DASH_S_STATUS;
   if(s == 1) return InpDashY + DASH_S_ACCOUNT;
   if(s == 2) return InpDashY + DASH_S_TRADING;
   if(s == 3) return InpDashY + DASH_S_STATS;
   return InpDashY + DASH_S_EVENT;
}

void DashLabel(const string name, const int x, const int y, const int size, const color clr, const string font="Arial")
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
   }
   // Posisi/font SELALU ditulis (bukan hanya saat create) — geometri lama
   // (mis. v1.13) tidak boleh tertinggal bila objek sudah ada.
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_FONTSIZE, size);
   ObjectSetString(0, name, OBJPROP_FONT, font);
   ObjectSetInteger(0, name, OBJPROP_COLOR, clr);
}

void DashRect(const string name, const int x, const int y, const int w, const int h, const color bg)
{
   if(ObjectFind(0, name) < 0)
   {
      ObjectCreate(0, name, OBJ_RECTANGLE_LABEL, 0, 0, 0);
      ObjectSetInteger(0, name, OBJPROP_CORNER, CORNER_LEFT_UPPER);
      ObjectSetInteger(0, name, OBJPROP_BORDER_TYPE, BORDER_FLAT);
      ObjectSetInteger(0, name, OBJPROP_SELECTABLE, false);
      ObjectSetInteger(0, name, OBJPROP_BACK, false);
   }
   ObjectSetInteger(0, name, OBJPROP_XDISTANCE, x);
   ObjectSetInteger(0, name, OBJPROP_YDISTANCE, y);
   ObjectSetInteger(0, name, OBJPROP_XSIZE, w);
   ObjectSetInteger(0, name, OBJPROP_YSIZE, h);
   ObjectSetInteger(0, name, OBJPROP_BGCOLOR, bg);
   ObjectSetInteger(0, name, OBJPROP_COLOR, DASH_C_BORDER);
}

void DashSet(const string name, const string text)
{
   ObjectSetString(0, name, OBJPROP_TEXT, text);
}

string DashRowName(const string kind, const int row)
{
   return DASH_PREFIX + kind + "_" + IntegerToString(row);
}

string DashMoneySigned(const double v)
{
   return StringFormat("%s%.2f USC", v >= 0 ? "+" : "", v);
}

// Spread LIVE dalam pips (bukan points) — JANGAN hardcode: pip = 10 point
// di simbol 3/5 digit (EURUSD 5 digit: 6 pts = 0.6 pips), 1 point di
// simbol 2/4 digit. Dipakai panel dashboard + teks /status Telegram.
double SpreadPips()
{
   double pipSize = ((_Digits == 3 || _Digits == 5) ? _Point * 10.0 : _Point);
   return (SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID)) / pipSize;
}

// Tampilan spread untuk dashboard + /status (v1.27 L2): simbol 2 digit
// (BTCUSD) spread-nya dolar, bukan pips — "1000.0 pips" itu angka
// ngawur (1000 pts = $10,00). Simbol lain tetap "Melebar X.X pips".
string SpreadText()
{
   if(_Digits <= 2)
      return StringFormat("Melebar $%.2f", SymbolInfoDouble(_Symbol, SYMBOL_ASK) - SymbolInfoDouble(_Symbol, SYMBOL_BID));
   return StringFormat("Melebar %.1f pips", SpreadPips());
}

void DashStrip(const int s, const string text)
{
   string rect = DASH_PREFIX + "STRIP_" + IntegerToString(s);
   string lbl  = DASH_PREFIX + "STRIP_TXT_" + IntegerToString(s);
   int y = DashStripY(s);
   DashRect(rect, InpDashX + DASH_STRIP_X, y, DASH_STRIP_W, DASH_STRIP_H, DASH_C_STRIP);
   DashLabel(lbl, InpDashX + DASH_STRIP_X + 10, y + 3, 9, clrWhite, "Arial Bold");
   DashSet(lbl, text);
}

void CreateDashboard()
{
   // Hapus DULU semua objek dashboard lama (v1.15 + v1.14 + v1.13 + v1.12) —
   // geometri lama tidak boleh tertinggal: posisi ditulis ulang dari nol.
   DeleteDashboard();

   DashRect(DASH_BG, InpDashX, InpDashY, DASH_W, DASH_H, DASH_C_BG);
   DashLabel(DASH_HEADER, InpDashX + DASH_LBL_X, InpDashY + DASH_HDR_Y, 10, DASH_C_GOLD, "Arial Bold");
   DashLabel(DASH_SUB, InpDashX + DASH_LBL_X, InpDashY + DASH_SUB_Y, 9, clrWhite);
   DashRect(DASH_BADGE, InpDashX + DASH_LBL_X, InpDashY + DASH_BADGE_Y, DASH_BADGE_W, DASH_BADGE_H, DASH_C_BADGE_OFF);
   DashLabel(DASH_BADGE_TXT, InpDashX + DASH_LBL_X, InpDashY + DASH_BADGE_Y + 5, 9, clrWhite, "Arial Bold");

   DashStrip(0, "STATUS");
   DashStrip(1, "ACCOUNT");
   DashStrip(2, "TRADING");
   DashStrip(3, "STATISTICS (SESSION)");
   DashStrip(4, "LAST EVENT");

   string labels[DASH_ROWS] = {"State :", "Bias :", "Score :", "Dow :", "CRT :",
                               "Balance :", "Equity :", "Free Margin :", "Floating P/L :", "Daily P/L :",
                               "Position :", "Trades Today :", "Spread :", "News Lock :", "Misi :",
                               "Total Trades :", "Wins :", "Win Rate :"};
   for(int r = 0; r < DASH_ROWS; r++)
   {
      int y = DashRowY(r);
      DashLabel(DashRowName("LBL", r), InpDashX + DASH_LBL_X, y, 8, DASH_C_LBL);
      DashLabel(DashRowName("VAL", r), InpDashX + DASH_VAL_X, y, 8, clrWhite);
      DashSet(DashRowName("LBL", r), labels[r]);
   }
   DashLabel(DASH_EVT_TXT1, InpDashX + DASH_LBL_X, InpDashY + DASH_EVT_Y1, 8, clrWhite);
   DashLabel(DASH_EVT_TXT2, InpDashX + DASH_LBL_X, InpDashY + DASH_EVT_Y2, 8, clrWhite);
   DashLabel(DASH_PIPE, InpDashX + DASH_LBL_X, InpDashY + DASH_PIPE_Y, 8, DASH_C_LBL);
   DashSet(DASH_HEADER, "E.C.T Engine V3");
   g_dashSnapshot = "";   // paksa gambar ulang penuh di UpdateDashboard() berikutnya
}

void UpdateDashboard()
{
   if(ObjectFind(0, DASH_BG) < 0)
      CreateDashboard();

   //--- kumpulkan nilai — SEMUA dari state EA / akun, tidak ada yang dibuat-buat
   double balance    = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity     = AccountInfoDouble(ACCOUNT_EQUITY);
   double freeMargin = AccountInfoDouble(ACCOUNT_MARGIN_FREE);
   double floating   = OpenPositionProfit();
   string biasTxt = (g_bias == 1) ? "BULLISH" : (g_bias == -1 ? "BEARISH" : "—");   // tanpa suffix — pendek, muat di panel
   string posTxt = "—";
   ulong t;
   if(HasOwnPosition(t))
      posTxt = StringFormat("%s @ %.5f", (g_openDir == 1 ? "BUY" : "SELL"), g_openEntry);
   string evt = StringSubstr(g_lastEvent, 0, 60);   // 2 baris x 30 karakter — muat di panel 420px
   string evt1 = StringSubstr(evt, 0, 30);
   string evt2 = StringSubstr(evt, 30, 30);

   string vals[DASH_ROWS];
   vals[DASH_R_STATE]   = StateText(g_state);
   vals[DASH_R_BIAS]    = biasTxt;
   // Score: hanya sisi aktif (pendek — muat di panel 420px). BUY/SELL, bukan LONG/SHORT.
   // v1.26 Santai: TIDAK ada skor /8 — tampilkan tahap setup ("WAIT" / "SETUP OB" / dst).
   if(g_mode == "santai")
      vals[DASH_R_SCORE] = SantaiStage();
   else if(g_scoreLong > 0 && g_scoreLong >= g_scoreShort)
      vals[DASH_R_SCORE] = StringFormat("BUY %d/%d", g_scoreLong, ScoreMax());
   else if(g_scoreShort > 0)
      vals[DASH_R_SCORE] = StringFormat("SELL %d/%d", g_scoreShort, ScoreMax());
   else
      vals[DASH_R_SCORE] = "—";
   vals[DASH_R_DOW]     = DowText();   // v1.29
   vals[DASH_R_CRT]     = CrtText();   // v1.29
   vals[DASH_R_BALANCE] = StringFormat("%.0f USC", balance);   // tanpa suffix USD — pendek, muat di panel
   vals[DASH_R_EQUITY]  = StringFormat("%.0f USC", equity);
   vals[DASH_R_MARGIN]  = StringFormat("%.0f USC", freeMargin);
   vals[DASH_R_FLOAT]   = DashMoneySigned(floating);
   vals[DASH_R_DAILY]   = DashMoneySigned(g_dailyPnL);
   vals[DASH_R_POS]     = posTxt;
   vals[DASH_R_TRADES]  = StringFormat("%d/%d", g_tradesToday, g_maxTrades);
   vals[DASH_R_SPREAD]  = SpreadText();   // live, bukan hardcode (6 pts EURUSD 5 digit = 0.6 pips; BTC tampil dolar — v1.27 L2)
   vals[DASH_R_NEWSLOCK] = NewsLockText();   // v1.29
   vals[DASH_R_MISSION]  = MissionBarText(); // v1.29
   vals[DASH_R_TOTAL]   = IntegerToString(g_statClosed);
   vals[DASH_R_WINS]    = IntegerToString(g_statWins);
   vals[DASH_R_WINRATE] = (g_statClosed > 0)
                          ? StringFormat("%.1f%%", 100.0 * g_statWins / g_statClosed)
                          : "—";

   // Pipeline: tahap aktif dalam [brackets]
   string pipe = "ANALISA>EKSEKUSI>ENTRY>TP";
   string cur = "";
   if(g_state == STATE_ANALISA)  cur = "ANALISA";
   else if(g_state == STATE_EKSEKUSI) cur = "EKSEKUSI";
   else if(g_state == STATE_ENTRY)    cur = "ENTRY";
   else if(g_state == STATE_TP)       cur = "TP";
   if(cur != "") StringReplace(pipe, cur, "[" + cur + "]");
   if(g_state == STATE_SL) pipe = "SL — kembali ke ANALISA";

   string badge = g_tradingEnabled ? "TRADING ON" : "TRADING OFF";
   string sub = StringFormat("%s · %s (%s/%s)", _Symbol, ModeLabel(g_mode), TfText(g_tfBias), TfText(g_tfEntry));
   //--- snapshot: bila tidak ada yang berubah, jangan sentuh objek sama sekali
   string snap = badge + "|" + sub + "|";
   for(int r = 0; r < DASH_ROWS; r++)
      snap += vals[r] + "|";
   snap += evt1 + "|" + evt2 + "|" + pipe;
   if(snap == g_dashSnapshot)
      return;
   g_dashSnapshot = snap;

   //--- tulis ke objek (hanya saat ada perubahan)
   for(int r = 0; r < DASH_ROWS; r++)
      DashSet(DashRowName("VAL", r), vals[r]);
   ObjectSetInteger(0, DashRowName("VAL", DASH_R_STATE), OBJPROP_COLOR, StateColor(g_state));
   ObjectSetInteger(0, DashRowName("VAL", DASH_R_FLOAT), OBJPROP_COLOR, floating >= 0 ? DASH_C_GREEN : DASH_C_RED);
   ObjectSetInteger(0, DashRowName("VAL", DASH_R_DAILY), OBJPROP_COLOR, g_dailyPnL >= 0 ? DASH_C_GREEN : DASH_C_RED);
   // v1.29: bar misi hijau saat target tercapai (MissionTotal() murni —
   // JANGAN panggil MissionDoneToday() dari dashboard: latch + Telegram).
   ObjectSetInteger(0, DashRowName("VAL", DASH_R_MISSION), OBJPROP_COLOR,
      (InpDailyProfitTargetUSC > 0 && MissionTotal() >= InpDailyProfitTargetUSC) ? DASH_C_GREEN : clrWhite);
   if(g_statClosed > 0)
   {
      double wr = 100.0 * g_statWins / g_statClosed;
      ObjectSetInteger(0, DashRowName("VAL", DASH_R_WINRATE), OBJPROP_COLOR, wr >= 50.0 ? DASH_C_GREEN : DASH_C_RED);
   }
   else
      ObjectSetInteger(0, DashRowName("VAL", DASH_R_WINRATE), OBJPROP_COLOR, clrWhite);
   ObjectSetInteger(0, DASH_BADGE, OBJPROP_BGCOLOR, g_tradingEnabled ? DASH_C_BADGE_ON : DASH_C_BADGE_OFF);
   DashSet(DASH_BADGE_TXT, badge);
   ObjectSetInteger(0, DASH_BADGE_TXT, OBJPROP_XDISTANCE, InpDashX + DASH_LBL_X + (DASH_BADGE_W - StringLen(badge) * 13) / 2);   // font 9 bold di scaling 200% ~13px/karakter
   DashSet(DASH_SUB, sub);
   DashSet(DASH_EVT_TXT1, evt1);
   DashSet(DASH_EVT_TXT2, evt2);
   DashSet(DASH_PIPE, pipe);
   ChartRedraw();
}

void DeleteDashboard()
{
   // Hapus semua objek dashboard v1.18/v1.17/v1.16/v1.15/v1.14/v1.13 (prefix ENIGMA_DASH_) ...
   for(int i = ObjectsTotal(0, 0, -1) - 1; i >= 0; i--)
   {
      string nm = ObjectName(0, i, 0, -1);
      if(StringFind(nm, DASH_PREFIX) == 0)
         ObjectDelete(0, nm);
   }
   // ... plus sisa dashboard lama v1.12 bila masih ada.
   ObjectDelete(0, "ENIGMA_BG");
   for(int i = 0; i <= 10; i++)
      ObjectDelete(0, "ENIGMA_L" + IntegerToString(i));
}

// Teks status untuk Telegram /status — BUKAN objek chart, jangan dihapus.
string DashboardText()
{
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);
   double equity  = AccountInfoDouble(ACCOUNT_EQUITY);
   string biasTxt = (g_bias == 1) ? "BULLISH (BUY)" : (g_bias == -1 ? "BEARISH (SELL)" : "—");
   // v1.26 Santai: TIDAK ada skor /8 — /status menampilkan tahap setup, bukan skor.
   if(g_mode == "santai")
   {
      string txt = StringFormat(
         "EnigmaSMC EA — %s\nState : %s\nMode : %s (%s / %s)\nBias %s : %s\nSantai : %s\nDow : %s\nCRT : %s\nNews Lock : %s\nMisi : %s\nBalance : %.0f USC (%.2f USD)  Equity : %.0f USC\nSpread : %s\nOpen P/L : %.2f USC  Trades today : %d  Daily P/L : %.2f USC\nLast : %s",
         _Symbol, StateText(g_state), ModeLabel(g_mode), TfText(g_tfBias), TfText(g_tfEntry), TfText(g_tfBias), biasTxt,
         SantaiStage(), DowText(), CrtText(), NewsLockText(), MissionBarText(),
         balance, balance / 100.0, equity, SpreadText(),
         OpenPositionProfit(), g_tradesToday, g_dailyPnL,
         g_lastEvent);
      return txt;
   }
   string txt = StringFormat(
      "EnigmaSMC EA — %s\nState : %s\nMode : %s (%s / %s)\nBias %s : %s\nBUY score : %d/%d  %s\nSELL score : %d/%d  %s\nDow : %s\nCRT : %s\nNews Lock : %s\nMisi : %s\nBalance : %.0f USC (%.2f USD)  Equity : %.0f USC\nSpread : %s\nOpen P/L : %.2f USC  Trades today : %d  Daily P/L : %.2f USC\nLast : %s",
      _Symbol, StateText(g_state), ModeLabel(g_mode), TfText(g_tfBias), TfText(g_tfEntry), TfText(g_tfBias), biasTxt,
      g_scoreLong, ScoreMax(), g_scoreTextLong,
      g_scoreShort, ScoreMax(), g_scoreTextShort,
      DowText(), CrtText(), NewsLockText(), MissionBarText(),
      balance, balance / 100.0, equity, SpreadText(),
      OpenPositionProfit(), g_tradesToday, g_dailyPnL,
      g_lastEvent);
   return txt;
}

//+------------------------------------------------------------------+
//| Daily reset + limits                                             |
//+------------------------------------------------------------------+
void DailyCheck()
{
   MqlDateTime dt;
   TimeToStruct(GmtNow(), dt);   // v1.20 M2: batas hari pakai jam GMT yang sama dengan sesi/flat
   if(dt.day_of_year != g_currentDay)
   {
      g_currentDay = dt.day_of_year;
      g_tradesToday = 0;
      g_dailyPnL = 0.0;
      g_dailyLimitHit = false;
      g_missionDone = false;   // v1.29: misi baru tiap hari GMT
      g_dayStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   }
   if(g_dayStartEquity > 0)
   {
      double limitMoney = g_dayStartEquity * InpDailyLossPct / 100.0;
      if(g_dailyPnL <= -limitMoney && !g_dailyLimitHit)
      {
         g_dailyLimitHit = true;
         // v1.20 audit #3: JANGAN matikan g_tradingEnabled di sini —
         // rollover hanya mereset g_dailyLimitHit, jadi EA mati selamanya
         // (di tester tidak ada /start). g_dailyLimitHit saja yang
         // menghentikan entry; rollover besok mengembalikannya.
         g_state = STATE_STOPPED;
         g_lastEvent = StringFormat("DAILY LIMIT: loss %.2f USC (-%.1f%%) — stopped for today",
                                    g_dailyPnL, InpDailyLossPct);
         Print(g_lastEvent);
         // v1.20 audit #2: posisi terbuka ikut ditutup saat limit kena —
         // sebelumnya loss mengambang tidak dihitung dan posisi dibiarkan
         // jalan melewati batas.
         ulong t;
         if(HasOwnPosition(t)) CloseOwnPosition("daily limit 3%");
         QueueTelegram("EnigmaSMC EA: DAILY LIMIT REACHED\nDaily P/L: " +
                      DoubleToString(g_dailyPnL, 2) +
                      " USC. No more trades today. Open positions were closed.");
      }
   }
}

//+------------------------------------------------------------------+
//| Expert entry points                                              |
//+------------------------------------------------------------------+
int OnInit()
{
   trade.SetExpertMagicNumber(InpMagic);
   trade.SetTypeFillingBySymbol(_Symbol);   // v1.20 audit #7: filling mode broker (bukan default FOK)
   // v1.20 audit #1 (KRITIS): array harga HARUS series — CopyRates ke
   // array non-series menaruh bar TERTUA di indeks 0, padahal seluruh
   // kode mengasumsikan [0]=bar berjalan, [1]=bar tertutup terakhir.
   ArraySetAsSeries(g_m15, true);
   ArraySetAsSeries(g_h1, true);
   ArraySetAsSeries(g_m1ret, true);   // v1.26 Santai: [0]=bar M1 berjalan, [1]=bar M1 tertutup terakhir
   // Mode awal dari input (tidak valid → intraday, default aman).
   // v1.20 audit #17: case-insensitive + Print saat fallback (sebelumnya
   // "Scalping" jatuh diam-diam ke intraday tanpa jejak).
   // v1.21: StringToLower butuh referensi yang bisa diubah — input adalah
   // konstanta, jadi salin dulu ke variabel lokal (sebelumnya error compile).
   string m0 = InpDefaultMode;
   StringToLower(m0);
   if(IsValidMode(m0)) g_mode = m0;
   else
   {
      Print("InpDefaultMode '", InpDefaultMode, "' tidak valid — fallback ke intraday");
      g_mode = "intraday";
   }
   SetModeParams(g_mode);
   if(!RecreateIndicators())
   {
      Print("Failed to create indicators");
      return INIT_FAILED;
   }
   MqlDateTime dt;
   TimeToStruct(GmtNow(), dt);   // v1.20 M2: batas hari pakai jam GMT yang sama dengan sesi/flat
   g_currentDay = dt.day_of_year;
   g_dayStartEquity = AccountInfoDouble(ACCOUNT_EQUITY);
   EventSetTimer(InpTelegramPollSec);
   CreateDashboard();
   g_tradingEnabled = InpStartEnabled;   // false by default: safe, waits for Telegram /start
   g_state = g_tradingEnabled ? STATE_SCAN : STATE_STOPPED;
   // v1.20 audit #16: pulihkan state posisi terbuka bila EA restart
   // saat posisi masih jalan — supaya penutupannya tetap tercatat di
   // g_dailyPnL (sebelumnya g_openTicket = 0 → close pasca-restart hilang).
   // v1.29: pulihkan SEMUA posisi (piramida, maks 3) ke slot — bukan
   // hanya satu. Risiko tiap slot dihitung ulang dari lot + jarak SL.
   // Zona setup Santai TIDAK bisa dipulihkan (tidak tersimpan) — scale-in
   // Santai mati sampai setup baru terbentuk setelah restart.
   ulong rt;
   if(HasOwnPosition(rt))
   {
      for(int i = 0; i < MAX_PYRAMID; i++)
      {
         g_pyId[i] = 0; g_pyTicket[i] = 0; g_pyBe[i] = false;
      }
      g_pyCount = 0;
      int recovered = 0;
      for(int p = PositionsTotal() - 1; p >= 0 && recovered < MAX_PYRAMID; p--)
      {
         ulong tk = PositionGetTicket(p);
         if(tk == 0) continue;
         if(PositionGetString(POSITION_SYMBOL) != _Symbol) continue;
         if(PositionGetInteger(POSITION_MAGIC) != (long)InpMagic) continue;
         ulong pid = (ulong)PositionGetInteger(POSITION_IDENTIFIER);
         double entry = PositionGetDouble(POSITION_PRICE_OPEN);
         double sl = PositionGetDouble(POSITION_SL);
         double tp = PositionGetDouble(POSITION_TP);
         int dir = (PositionGetInteger(POSITION_TYPE) == POSITION_TYPE_BUY) ? 1 : -1;
         double lot = PositionGetDouble(POSITION_VOLUME);
         g_pyTicket[recovered] = tk; g_pyId[recovered] = pid;
         g_pyEntry[recovered] = entry; g_pySL[recovered] = sl; g_pyTP[recovered] = tp;
         g_pyRisk[recovered] = RiskUSC(lot, MathAbs(entry - sl) / _Point);
         g_pyDir[recovered] = dir;
         g_pyBe[recovered] = (dir == 1) ? (sl >= entry - _Point * 0.5) : (sl <= entry + _Point * 0.5);
         g_pyMode[recovered] = g_mode; g_pyBeR[recovered] = g_beR;   // v1.27 M6: mode saat entry TIDAK diketahui pasca-restart — exit mengikuti mode AKTIF (didokumentasikan, bukan ditebak)
         g_pyCount++;
         recovered++;
      }
      // Setup piramida dipulihkan dari slot (entry terakhir = slot
      // terakhir yang dipulihkan — urutan terminal tidak dijamin
      // kronologis, jadi ini perkiraan terbaik; piramida tetap aman
      // karena scale-in butuh +0.5R dari entry terakhir itu).
      if(g_pyCount > 0)
      {
         int last = g_pyCount - 1;
         g_scaleOpen = g_pyCount;
         g_scaleDir = g_pyDir[last];
         g_scaleRiskUSC = 0.0;
         for(int i = 0; i < g_pyCount; i++) g_scaleRiskUSC += g_pyRisk[i];
         g_scaleLastEntry = g_pyEntry[last];
         g_scaleLastSL = g_pySL[last];
         SyncMirror();
         g_state = STATE_ENTRY;
         Print("Posisi terbuka dipulihkan setelah restart: ", g_pyCount, " posisi");
      }
   }
   g_lastEvent = g_tradingEnabled ? "EA loaded — trading ENABLED (InpStartEnabled)"
                                  : "EA loaded — send /start in Telegram to enable trading";
   Print("EnigmaSMC_EA v1.30 loaded on ", _Symbol, " — Mode: ", ModeLabel(g_mode),
         " (", ModeDesc(g_mode), "). Trading starts ",
         g_tradingEnabled ? "ENABLED." : "STOPPED; use Telegram /start.");
   if(TelegramEnabled())
      SendTelegram("EnigmaSMC EA loaded on " + _Symbol +
                   "\nMode: " + ModeLabel(g_mode) + " (" + ModeDesc(g_mode) + ")" +
                   (g_tradingEnabled ? "\nState: SCAN — trading enabled."
                                     : "\nState: STOPPED. Send /start to enable trading, /status for the dashboard."));
   else
      Print("Telegram not configured (empty token/chat id) — dashboard only, no Telegram control.");
   if(BridgeEnabled())
      Print("Bridge website AKTIF: heartbeat tiap ", InpHeartbeatSec, " detik ke ", InpBridgeUrl);
   else
      Print("Bridge website NONAKTIF (InpBridgeUrl / InpBridgeToken kosong) — kontrol via Telegram saja.");
   return INIT_SUCCEEDED;
}

void OnDeinit(const int reason)
{
   EventKillTimer();
   if(hATR != INVALID_HANDLE) IndicatorRelease(hATR);
   if(hEMA != INVALID_HANDLE) IndicatorRelease(hEMA);
   if(hADX != INVALID_HANDLE) IndicatorRelease(hADX);
   DeleteDashboard();
   ChartRedraw();
}

void OnTick()
{
   // v1.20 audit #5: yang tidak butuh data market jalan DULU — rollover
   // hari, close, breakeven, dan flat exit tidak boleh ikut terlewat
   // bila RefreshData() gagal (handle belum siap / data belum sinkron).
   DailyCheck();
   CheckClose();
   SyncMirror();   // v1.29: mirror g_open* ke slot piramida pertama yang live
   ManagePosition();
   ManageFlatRule();   // v1.19 — tutup posisi di jam GMT (bila ON)
   if(!RefreshData()) { UpdateDashboard(); return; }
   ComputeScores();
   if(g_mode == "santai")
      SantaiScanSetup();   // v1.26: cari setup M5 (tanpa skor /8)
   else
      TrackSetup();   // re-validate setup on the latest closed bar
   // Pipeline state for the dashboard (logged on every transition)
   ulong t;
   EnigmaState newState;
   if(HasOwnPosition(t))
      newState = STATE_ENTRY;
   else if(!g_tradingEnabled || g_dailyLimitHit)
      newState = STATE_STOPPED;
   else if((g_state == STATE_TP || g_state == STATE_SL) &&
           TimeCurrent() - g_resultTime <= 60)
      newState = g_state;   // keep showing the last TP/SL result for 60 seconds
   else
   {
      int qDir = 0, qScore = 0;
      // v1.26 Santai: pipeline mengikuti tahap setup, bukan skor /8.
      if(g_mode == "santai")
      {
         if(g_sanDir != 0)
            newState = STATE_EKSEKUSI;   // setup M5 tersimpan — menunggu retest M1
         else if(g_bias != 0)
            newState = STATE_ANALISA;    // bias OK — scan setup M5
         else
            newState = STATE_SCAN;
      }
      else if(QualSetup(qDir, qScore) && RegimeOK() && VolatilityOK() && SetupFresh())
         newState = STATE_EKSEKUSI;   // validated — waiting for entry conditions
      else if(MathMax(g_scoreLong, g_scoreShort) >= 3)
         newState = STATE_ANALISA;    // setup forming, or blocked by a filter
      else
         newState = STATE_SCAN;       // nothing forming yet
   }
   if(newState != g_state)
   {
      // v1.27 L1: Santai TIDAK punya skor /8 — log tahap setup, bukan LONG/SHORT x/8.
      if(g_mode == "santai")
         Print("PIPELINE: ", StateText(g_state), " -> ", StateText(newState),
               " | Santai ", SantaiStage(), "  bias ", g_bias,
               "  ADX ", DoubleToString(g_adx, 1), "  ATRx ", DoubleToString(g_atrRatio, 2));
      else
         Print("PIPELINE: ", StateText(g_state), " -> ", StateText(newState),
               " | LONG ", g_scoreLong, "/", ScoreMax(), "  SHORT ", g_scoreShort, "/", ScoreMax(), "  bias ", g_bias,
               "  ADX ", DoubleToString(g_adx, 1), "  ATRx ", DoubleToString(g_atrRatio, 2));
      g_state = newState;
   }
   if(g_tradingEnabled && !g_dailyLimitHit)
   {
      if(g_mode == "santai")
         TryEntrySantai();   // v1.26: 3 gerbang (bias + setup + retest), tanpa skor /8
      else
         TryEntry();
   }
   // v1.29: quick profit SETELAH upaya entry — supaya scale-in pada tick
   // yang sama sempat dibuka sebelum quick profit menutup entry 1
   // (quick profit $0.05 ≈ +0.5R di risiko 1% = pemicu scale-in).
   ManageQuickProfit();   // v1.22 — tutup cepat saat floating profit >= ambang (bila ON)
   UpdateDashboard();
}

void OnTimer()
{
   PollTelegram();
   if(BridgeEnabled() && TimeCurrent() - g_lastBridgeBeat >= InpHeartbeatSec)
   {
      g_lastBridgeBeat = TimeCurrent();
      SendHeartbeat();
      PollBridgeCommand();
   }
   FlushTelegramQueue();   // v1.20: kirim antrean Telegram dari jalur OnTick
   UpdateDashboard();
}
//+------------------------------------------------------------------+
