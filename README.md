# EnigmaSMC EA v1.19 — SUPER (SMC + Supply & Demand + JPN225 ideas)

Smart Money Concept + Supply & Demand + Volume Profile EA for a **$10 cent account** (balance ≈ 1,000 USC), controlled from Telegram, with an on-chart dashboard.

> **Honest warning first.** No EA guarantees profit — and no EA guarantees DAILY profit. This EA is deliberately picky: it only trades on a confluence score ≥ 6/8 (5/7 when Supply & Demand is off), and **taking zero trades on a day with no setup is correct behaviour**. Its target is positive expectancy over MANY trades, proven only by backtest — never a promise. Test it on demo, then on cent with the smallest risk, and backtest it in the Strategy Tester before you let it trade real money. Past signals from the Telegram bot do not predict this EA's results.

## What it does

- **Timeframes (per mode, v1.12 — tidak berubah di v1.13):** Intraday (default) = H1 bias, M15 entries; Scalping = M15 bias, M5 entries. Attach it to any chart — it trades that chart's symbol (`_Symbol`), so it works on EURUSD and XAUUSD. All distances use ATR/points, never hard-coded pip values (gold would break otherwise). Mode dipilih manual di website (/ea) dan dikirim ke EA lewat bridge — 1 mode per member, berlaku untuk semua instance EA-nya.
- **Modes (v1.12, jadi 2 mode di v1.19) — parameter per mode** (logika SMC + semua guard tetap sama di semua mode):

  | Mode | Bias + entry | SL | TP | Breakeven | Maks trade/hari |
  |---|---|---|---|---|---|
  | Intraday (default = v1.11) | H1 + M15 | 1.5× ATR (cap 3×) | SL × 1.5R | +1R | 3 |
  | Scalping | M15 + M5 | 0.7× ATR (cap 1.5×) | 1.0× ATR (= SL × 1.43R) | +0.7R | 10 |

  **Swing DITUNDA (v1.19, permintaan user 2026-12-04):** EA hanya punya 2 mode — Scalping + Intraday. Mode Swing (bias H4 + entry H1, SL 1.0× ATR, TP 2.5R, maks 2 trade/hari) dihapus dari tabel mode, validasi mode, dan picker website. Perintah bridge `{"action":"mode","mode":"swing"}` diabaikan + dicatat di log Experts (mode aktif tidak berubah, EA tidak crash). Swing bisa kembali nanti kalau user minta.

  SL selalu dilebarkan oleh struktur (sweep/order block) bila itu lebih lebar, sampai cap. Mode awal saat EA dipasang diatur input `InpDefaultMode` (default `intraday`); ganti mode dari website kapan saja — EA menerapkannya saat polling berikutnya (maks ~30 detik), membuang setup lama dari timeframe sebelumnya, dan memberitahu lewat Telegram. **Catatan jujur:** brief awal menulis intraday "SL 1×ATR", tapi kode v1.11 memakai SL dasar 1.5×ATR — v1.12 mempertahankan 1.5×ATR untuk intraday supaya perilaku default identik dengan v1.11.
- **Strategy (confluence score, 8 points):** Bias (EMA50, timeframe mode) +1, BOS/CHoCH +1, liquidity sweep +1, order-block retest +1, FVG +1, volume confirmation +1, Volume Profile POC/Value Area confluence +1, **fresh Supply & Demand zone +1**. **Enter only at score ≥ 6/8, in the bias direction.** Long and short are symmetric.
- **Supply & Demand (v1.13) — kualitas di atas kuantitas:** zona demand = rally-base-rally, zona supply = drop-base-drop, dihitung dari bar tertutup saja (no repaint). Base = 3 bar rapat (range ≤ 0.6× ATR); bar rally menembus base dan harga menjauh ≥ 1.0× ATR. Zona SEGAR = harga belum pernah kembali ke zona sejak terbentuk (belum dites). **+1 skor** bila entry di dalam zona segar searah; **VETO** — setup gugur bila ada zona segar lawan di antara entry dan TP (long ke supply segar, short ke demand segar). Tujuannya: lebih sedikit entry, tapi yang masuk lebih berkualitas — memotong reversal yang kena SL. Order Block yang sudah ada TIDAK diduplikasi (OB adalah bentuk S&D versi SMC). Bila S&D dimatikan (`InpUseSupplyDemand=false`), skor kembali /7 dan ambang 5 — sama persis seperti v1.12.
- **Risk:** target 1% of balance per trade, lot computed from SL distance, min 0.01 / max 0.05 lots on cent. SL = structure beyond the sweep/order block, or the mode's SL-ATR multiple (intraday 1.5×, scalping 0.7×), whichever is wider, capped at the mode's cap. TP = mode's multiple of risk (intraday 1.5R, scalping 1.0× ATR). Optional breakeven at +R of the mode. Max 1 open position per symbol, max trades/day per mode (intraday 3, scalping 10), daily loss limit 3% of equity — the EA stops for the day and tells you on Telegram. **No martingale, no grid, no hedging, no averaging down.**
- **Filters:** max spread, London/New York session hours (GMT, configurable). **Plus adaptive filters (v1.10):** ADX (timeframe bias) — skip kalau pasar ranging/choppy (ADX < 20); ATR vs rata-ratanya — skip kalau pasar terlalu mati (ATR < 0,6× rata-rata) atau meledak (ATR > 1,8× rata-rata); **veto bias** — setup yang melawan bias tidak pernah lolos, berapa pun skornya; **no-chase** — skip kalau harga sudah lari > 0,5 ATR dari close bar sinyal; dan setup harus **re-validasi di bar tertutup terakhir** — sinyal dari bar lama yang sudah tidak valid tidak bisa di-entry. Setiap penolakan entry ditulis alasannya di dashboard ("SKIP: ...") dan di log Experts, jadi lu tahu kenapa EA diam. No news API is used, and the EA evaluates on every tick but only ever uses closed bars for signals.
- **Telegram:** `/start` enables trading, `/stop` disables new entries (open positions are kept and still managed), `/status` sends a dashboard snapshot, `/close` closes the EA's open position. It messages you on start/stop, setup found, entry, TP hit, SL hit, and daily-limit reached. It only manages its own trades (magic number `20261123`).
- **Dashboard (panel TW-style, v1.18 — jarak dilebarin lagi + label " :" + spread pips + BUY/SELL):** panel slate terang di kiri atas chart (380×758 px, warna `C'30,41,59'` — jelas lebih terang dari chart hitam — + border `C'100,116,139'`, semua objek ber-prefix `ENIGMA_DASH_*`, dihapus saat EA dilepas): header emas `E.C.T Engine V3` (font 10 **bold** `"Arial Bold"`), sub-header `<symbol> · <mode> (<bias>/<entry>)` (font 9), badge `TRADING ON` (hijau) / `TRADING OFF` (merah, font 9 **bold**), lalu 5 strip section biru gaya TW SNIPER HUNTER V2 (font 9 **bold**) — **STATUS** (State, Bias, Score sisi aktif saja), **ACCOUNT** (Balance, Equity, Free Margin, Floating P/L, Daily P/L), **TRADING** (Position, Trades Today x/max, Spread), **STATISTICS (SESSION)** (Total Trades, Wins, Win Rate — dihitung nyata dari deal yang tutup sejak EA dipasang, reset saat EA di-restart), **LAST EVENT** (2 baris) — plus baris pipeline di bawah (`ANALISA>EKSEKUSI>ENTRY>TP`, tahap aktif dalam `[brackets]`). Grid 2 kolom (label kiri | nilai kanan, font 8, jarak baris 30 px, nilai di x=180 — label panjang tidak nempel nilai; jarak vertikal dilebarin — header Y=10, sub Y=42, badge Y=68, strip pertama Y=102, celah antar-section +6 px vs v1.17 — supaya tidak ada teks yang kehimpit baris di atasnya walau di RDP display scaling ~200%, dihitung dengan model tinggi teks = font × 2,0 dan lebar kapital/angka 12 px/karakter di font 8); semua label pakai pemisah " :" (`Balance :`, `Spread :`, dst — sama di teks `/status` Telegram); nilai dipendekin (Score sisi aktif saja — tampil **BUY 5/8 / SELL 2/8**, bukan LONG/SHORT — Bias tanpa suffix, Balance tanpa USD, event max 30 karakter/baris); Spread tampil **live dalam pips** (`Melebar %.1f pips` — pip = 10 point di simbol 3/5 digit, jadi 6 pts EURUSD = 0.6 pips; bukan angka hardcode); angka P/L hijau/merah. Posisi panel diatur input `InpDashX` / `InpDashY` (default 6/6). Semua nilai nyata dari state EA/akun; nilai hanya ditulis ulang bila berubah (snapshot string — hemat CPU, tanpa flicker). `CreateDashboard()` selalu hapus dulu semua objek lama, jadi geometri v1.17/v1.16/v1.15/v1.14/v1.13 tidak pernah tertinggal. Teks `/status` di Telegram tetap ada (fungsi `DashboardText()` — label " :" dan BUY/SELL yang sama).
- **v1.18 = v1.17 trading logic unchanged — dashboard spacing/labels/spread-format change only.** Logika SMC + S&D, skor /8 ambang 6 (/7 ambang 5 bila S&D off), veto zona lawan, tabel mode, dan semua guard SAMA PERSIS dengan v1.13/v1.14/v1.15/v1.16/v1.17 — jadi hasil backtest v1.18 IDENTIK dengan v1.13/v1.14/v1.15/v1.16/v1.17, dan perbandingan v1.12-vs-v1.13 tetap berlaku (tes v1.18 di periode yang sama).
- **v1.19 — ide JPN225 (default OFF) + hanya 2 mode.** Dua fitur baru dari studi JPN225 Quiet Drift (MQL5 Code Base, gratis — laporan studi: `~/workspace/ea-study/jpn225/STUDY-ID.md`), **keduanya default MATI (`false`)**, jadi v1.19 dengan input default trading PERSIS seperti v1.18 (nol regresi). Dashboard v1.18 TIDAK disentuh. (1) **Filter volume sepi** — `InpUseQuietVolume` (default `false`), `InpRelVolumeMax = 0.6`, `InpRelVolumeDays = 20`, `InpRelVolumeMinDays = 7`: entry hanya bila tick volume bar sinyal < 60% dari rata-rata tick volume DI JAM YANG SAMA selama 20 hari trading sebelumnya (satu bar per hari, akhir pekan/libur dilewati); kalau data kurang dari 7 hari → tidak ada trade. Dihitung dari bar tertutup saja (no repaint), di timeframe entry, cache per bar baru — murah di Strategy Tester. Tick volume BERGANTUNG feed broker — ambang 0,6 di Exness cent harus divalidasi ulang lewat backtest, bukan angka universal. (2) **Flat exit per jam** — `InpUseFlatHour` (default `false`), `InpFlatHourGMT = 20`: tutup semua posisi terbuka saat jam GMT mencapai 20:00 (default = akhir sesi London+NY), dicek tiap tick, pakai `TimeGMT()` agar konsisten dengan `SessionOK()`. **Jam adalah GMT** — sesuaikan bila server broker beda zona waktu. Flat close dicatat sebagai `FLAT EXIT` (bukan TP/SL) di Last Event + Telegram, dan tidak dihitung sebagai win di statistik sesi. **Mode Swing dihapus di v1.19** (ditunda atas permintaan user) — EA hanya Scalping + Intraday; perintah bridge mode "swing" diabaikan + dicatat di log. **Jujur:** kedua ide ini hipotesis yang harus dibuktikan backtest — backtest ≠ profit masa depan.

## Pipeline ANALISA > EKSEKUSI > ENTRY > TP (v1.13)

EA bekerja sebagai pipeline ketat — tidak ada lompat tahap, dan setiap transisi tahap ditulis di log Experts (`PIPELINE: ... -> ...`) plus terlihat di dashboard.

1. **ANALISA** — EA scan struktur dan hitung skor confluence /8 (bias timeframe mode, BOS/CHoCH, liquidity sweep, order-block retest, FVG, volume, POC/Value Area, zona S&D segar). Semua sinyal hanya dari **bar tertutup** — bar yang masih berjalan tidak pernah menghasilkan sinyal. Skor 3–5 = setup sedang terbentuk; skor < 3 = `SCAN`.
2. **EKSEKUSI** — setup **valid**: skor ≥ 6 **dan** searah bias (veto: melawan bias = gugur, berapa pun skornya) **dan** semua filter adaptif lolos: ADX (timeframe bias) ≥ 20 (tidak ranging), ATR dalam 0,6×–1,8× rata-ratanya (tidak mati, tidak meledak), setup masih valid di bar tertutup terakhir. Di tahap ini EA menunggu kondisi entry (spread, jam sesi, no-chase, risiko lot, veto zona lawan). Kalau ada yang belum lolos, EA diam dan menulis alasannya (`SKIP: ...`) — diam itu benar, bukan error.
3. **ENTRY** — posisi terbuka dengan SL/TP terpasang. SL = struktur di balik sweep/order block atau SL-ATR mode (mana yang lebih lebar, maks cap mode); TP = kelipatan risiko mode (lihat tabel Modes di atas). SL pindah ke breakeven saat harga +R mode. Maks 1 posisi, maks trade/hari sesuai mode, stop harian kalau rugi 3%.
4. **TP** — hasil: `TP HIT` atau `SL HIT` (keduanya ditampilkan 60 detik, lalu EA kembali ke ANALISA). SL kena itu hasil yang normal, bukan kegagalan sistem.

**Jujur:** filter-filter ini membuat EA lebih selektif — lebih sedikit trade, lebih sedikit loss ngawur — tapi **tidak menjanjikan profit dan tidak menghilangkan loss**. Loss pasti terjadi. Yang dicari EA adalah setup dengan expectancy positif selama banyak trade, dan itu **hanya terbukti lewat backtest**, bukan janji. Kalau EA tidak trade seharian, itu bisa jadi karena tidak ada setup yang lolos filter — dan itu perilaku yang benar.

## The $10 cent-account math (read this)

On a cent account $10 = 1,000 USC. The 0.01 minimum lot is the problem: true 1% risk is usually impossible.

**Worked example — EURUSD, SL 20 pips:**
- Risk budget at 1% = 10 USC.
- Loss at 0.01 lot with a 20-pip SL ≈ $2.00 = **200 USC** (0.01 lot ≈ $0.10/pip × 20 pips).
- Lot needed for 10 USC risk = 0.0005 → clamped up to the 0.01 minimum → **real risk = 200 USC = 20% of the account**.
- XAUUSD is the same shape: 0.01 lot, $2 SL ≈ $2.00 = 200 USC.

So the EA has `InpMaxRiskPercent = 20` (default): if the minimum-lot real risk is above that, it **skips the trade and says so on the dashboard** instead of silently risking 30–40%. To keep real risk near 5–10% on $10, use a tighter SL (5–10 pips ≈ 50–100 USC) or a bigger balance. The dashboard always shows the real risk of the lot it would use. This is not a bug — it is the honest consequence of a $10 account and a 0.01 minimum lot.

## Broker (parent's recommendation — verify it yourself)

**Exness Standard Cent** — $10 minimum, MT5, instant withdrawals on most methods. That is a recommendation, not a guarantee: **withdrawals are never guaranteed by any broker or by this EA.**

Before funding, verify: (1) which Exness entity your account is under and its regulation, (2) use the **same payment method in and out**, (3) **test a small withdrawal first** (e.g. $1–2) before you scale anything, (4) check the cent account's symbol names (some brokers suffix symbols, e.g. `EURUSDc` — attach the EA to that chart and it will trade it).

## Install

1. In MT5: **File → Open Data Folder → MQL5 → Experts**. Copy `EnigmaSMC_EA.mq5` there.
2. Open MetaEditor (F4), open the file, press **Compile (F7)**. Fix any errors it reports — do not run an EA that failed to compile.
3. **Tools → Options → Expert Advisors:** tick *Allow Algo Trading* and *Allow WebRequest for listed URL*, add `https://api.telegram.org`.
4. Create your Telegram bot (see `TELEGRAM_SETUP.md`), put the token and your chat id in the EA inputs.
5. Drag the EA onto an **M15 chart** of EURUSD (or XAUUSD). In the dialog, tick *Allow Algo Trading*, set inputs (defaults are for a $10 cent account), click OK.
6. Make sure the **Algo Trading** button in the MT5 toolbar is ON (green). The dashboard appears top-left; STATE starts `STOPPED`.
7. In Telegram send **/start** to the bot. STATE becomes `SCAN`.
8. **Test first:** run it in the Strategy Tester (see below) and on a demo/cent account for at least a week before judging it. MT5 must stay running (your PC or a VPS) — if MT5 closes, the EA stops.

## Backtest (Strategy Tester)

- MT5 → **View → Strategy Tester**, select `EnigmaSMC_EA`, symbol EURUSD (or XAUUSD), **M15**, model *Every tick based on real ticks*, a date range of at least 3–6 months, deposit **10 USD** on a cent/demo account type if your broker offers it in the tester (otherwise note the deposit currency — results scale).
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

> Note: the EA was written and reviewed without an MT5 terminal available, so it has **not been compiled or backtested here**. Compile it in MetaEditor first; if MetaEditor reports an error, do not trade with it — report the error back and it will be fixed.

## Inputs

| Input | Default | Meaning |
|---|---|---|
| InpTelegramToken | (empty) | Bot token from BotFather |
| InpTelegramChatId | (empty) | Your Telegram user/chat id |
| InpTelegramPollSec | 5 | Telegram poll interval, seconds |
| InpStartEnabled | false | Start trading enabled — set `true` ONLY for backtests |
| InpRiskPercent | 1.0 | Target risk % of balance per trade |
| InpMaxRiskPercent | 20.0 | Max REAL risk % (min-lot floor) — skip trade if above |
| InpMinLot / InpMaxLot | 0.01 / 0.05 | Lot clamp for cent account |
| InpMagic | 20261123 | Magic number — EA manages only its own trades |
| InpDailyLossPct | 3.0 | Daily loss limit % of equity |
| InpUseBreakeven | true | Move SL to entry at +R (per mode: +1R intraday, +0.7R scalping) |
| InpDefaultMode | "intraday" | Mode saat EA pertama dipasang: "scalping" \| "intraday" (v1.19: Swing ditunda) |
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
| InpMaxSpreadPoints | 30 | Max spread in points (0 = no limit) |
| InpUseSession | true | Trade only in session hours |
| InpSessionStartGMT / InpSessionEndGMT | 7 / 20 | London + New York hours (GMT) |
| InpMinADX | 20 | Min ADX (bias TF) untuk entry (0 = filter mati) — skip saat ranging |
| InpADXPeriod | 14 | ADX period (bias TF) |
| InpATRMinRatio | 0.6 | Min ATR / rata-rata ATR — skip kalau pasar mati |
| InpATRMaxRatio | 1.8 | Max ATR / rata-rata ATR — skip kalau pasar meledak |
| InpATRSMAPeriod | 50 | Bar untuk rata-rata ATR |
| InpMaxChaseATR | 0.5 | Max jarak entry dari close bar sinyal, dalam ATR (0 = no-chase mati) |
| InpBridgeUrl | "" (kosong = bridge mati) | URL dasar website E.C.T, misal https://xxx.vercel.app (tanpa / di akhir) |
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
   listed URL", tambahkan URL website (misal `https://xxx.vercel.app`).
3. Pasang EA ke chart, isi `InpBridgeUrl` (URL website) dan `InpBridgeToken`
   (token pribadi dari `/ea`). Compile (F7), backtest 3–6 bulan, aktifkan
   Algo Trading.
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
