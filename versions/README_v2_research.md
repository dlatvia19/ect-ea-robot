# E.C.T Robot EA v2 — Versi Riset Multi-Pair

File: `EnigmaSMC_EA_v2_research.mq5` (892 baris, komentar Bahasa Indonesia).
Status: **RISET — belum lulus backtest, belum boleh live.** EA live v1.31 tidak
disentuh. Hasil backtest v1.31 (XAUUSD saja: OOS PF 1,59 / in-sample PF 1,11)
**tidak berlaku** untuk versi ini; v2 wajib membuktikan dirinya dari nol.

Mandat: kelangsungan akun > konsistensi > profit. Dilarang martingale, grid
tanpa batas, averaging down, trade tanpa SL. Tidak ada janji profit harian.
Perbedaan sadar dari v1.31: maks **3 trade/hari** (prompt user; v1.31 maks 10),
multi-pair scanner, lot tetap 0,01 dengan cap risiko uang 1% equity,
offset server default 0 (terverifikasi Exness UTC+0; v1.31 mempertahankan 2
agar identik baseline-nya).

## Langkah 1 — Pseudocode & flowchart teks

```text
tiap tick:
  ganti hari WIB? -> catat ringkasan skip, reset statistik harian dari history
  kelola posisi terbuka (breakeven +0,7R, Friday flat opsional,
                         posisi tanpa SL/TP ditutup demi keamanan)
  bila STOPPED / tidak terkoneksi / trade tidak diizinkan -> selesai
  untuk tiap simbol (XAUUSDc, XAGUSDc, GBPUSDc, USDJPYc):
    bar M5 baru? bila tidak, lewati (new-bar logic)
    CHECKLIST (gagal satu = skip + penghitung alasan naik):
      sesi 16:00-05:00 WIB & bukan Minggu -> blackout berita
      -> batas harian (daily loss 3% / 3 trade) -> belum ada posisi magic ini
      -> spread <= batas KHUSUS simbol -> ATR normal (0,6-1,8x rata-rata)
      -> ADX M15 >= 20 -> bias EMA50 M15 jelas & Dow tidak melawan
      -> skor SMC >= 6/8 (Dow ranging: 7/8) -> no-chase <= 0,5 ATR
      -> margin level cukup -> risiko lot 0,01 <= 1% equity
    lolos semua -> entry 0,01 lot, SL 0,7xATR (cap 1,5xATR), TP 1,43R
                   retry requote maks 3x, lalu cooldown 60 detik
  satu posisi total: simbol berikutnya kena skip "posisi terbuka"
```

Skor /8 (bar tertutup saja, anti repaint/look-ahead): bias EMA/Dow, BOS,
sweep, order block, volume tick di atas rata-rata, dekat POC volume profile,
zona supply/demand segar, CRT rejection.

## Tabel input & rentang optimasi

| Input | Default | Rentang optimasi wajar | Keterangan |
|---|---|---|---|
| InpSymbol1..4 + Enable | XAU/XAG/GBP/JPY cent, semua on | on/off per simbol | Uji per simbol dulu, baru gabungan |
| InpSpreadCap1..4 | 600/120/30/30 points | ±50% dari spread normal teramati | **Wajib verifikasi spread asli tiap simbol di terminal**; USDJPY 3 digit bukan emas |
| InpFixedLot | 0,01 | tetap 0,01 selama pembuktian | Naik hanya setelah gerbang lulus |
| InpMaxRiskPercent | 1,0 | 0,5–1,0 | Lot minimum melebihi ini = skip |
| InpDailyLossPct | 3,0 | 2–3 | Berhenti entry hari itu |
| InpMaxTradesDay | 3 | 2–5 | Semua pair digabung |
| InpMagic | 20261210 | — | Unik, beda dari v1.31 |
| InpMinMarginLevel | 300 | 200–500 | Hanya bila ada margin terpakai |
| InpSessionStart/EndWIB | 16 / 5 | geser ±2 jam | Sesi London+NY dalam WIB |
| InpServerGMTOffset | 0 | sesuai broker | Verifikasi TimeCurrent vs TimeGMT |
| InpBlackoutUntil | 0 | — | Diisi manual/website nanti; veto entry baru saja |
| InpMinScore | 6 | 5–7 | Dow ranging otomatis +1 |
| InpEMAPeriod | 50 | 34–100 | Bias M15 |
| InpATRPeriod / ADXPeriod | 14 / 14 | 10–21 | |
| InpMinADX | 20 | 18–25 | Di bawah = ranging |
| InpATRMin/MaxRatio | 0,6 / 1,8 | 0,5–0,8 / 1,5–2,2 | Filter volatilitas ekstrem |
| InpMaxChaseATR | 0,5 | 0,3–0,8 | Anti entry mengejar harga |
| InpSLAtrMult / Cap | 0,7 / 1,5 | 0,5–1,0 / 1,2–2,0 | SL berbasis ATR |
| InpRRMult | 1,43 | 1,2–2,0 | TP = SL x RR |
| InpBreakevenR | 0,7 | 0,5–1,0 | |
| InpStartEnabled | false | — | true hanya backtest |

Optimasi: satu variabel sekali jalan, periode out-of-sample tidak disentuh
selama tuning. Mengoptimasi semua parameter sekaligus = overfit.

## Langkah 3 — Audit mandiri (temuan & perbaikan)

1. **Daily loss awalnya hanya menghitung PnL terealisasi** (floating saling
   meniadakan dalam rumus equity awal hari). Diperbaiki: saldo awal hari dari
   balance − PnL terealisasi, dicek terhadap equity berjalan, jadi floating
   ikut terhitung.
2. **Minggu WIB** sesi 16:00 akan mencoba entry saat market tutup.
   Diperbaiki: Minggu WIB selalu di luar sesi. Sabtu dini hari (sesi Jumat
   malam) tetap boleh sampai 05:00 WIB; Friday flat opsional tersedia.
3. **ClosePosition dipakai sebelum didefinisikan** — ditambah deklarasi awal.
4. **Spread cap per digit (bug kelas v1.30)** dihindari total: batas spread
   per simbol sebagai input terpisah, termasuk USDJPY 3 digit = 30 points,
   bukan 600 seperti emas.
5. **Gap harga**: no-chase menolak entry bila harga sudah lari >0,5 ATR dari
   close bar sinyal. Gap yang menembus SL posisi terbuka tetap bisa membuat
   kerugian melebihi rencana — tidak bisa dihilangkan, hanya dibatasi lot kecil.
6. **Spread melebar tiba-tiba**: dicek ulang di bar entry; deviasi eksekusi
   dibatasi InpDeviationPoints; requote/price-changed retry maks 3x lalu
   cooldown — tidak ada loop tanpa batas (tidak ada `while` di kode).
7. **Partial fill**: retcode DONE_PARTIAL diterima, dicatat di log, posisi
   dikelola apa adanya dan aturan 1 posisi mencegah entry ulang.
8. **Market closed / koneksi putus / invalid stops / no money**: retcode
   selain requote menghentikan percobaan + cooldown 60 detik; OnTick berhenti
   bila terminal tidak terkoneksi atau trade tidak diizinkan.
9. **Posisi tanpa SL/TP** (seharusnya mustahil): ditutup demi keamanan.
10. **Restart EA** tidak mereset batas harian: trade hari ini + PnL dibaca
    ulang dari history deal magic ini sejak awal hari WIB.
11. **Breakeven R** dihitung dari jarak SL saat ini; karena SL tidak pernah
    digeser selain ke breakeven, jarak itu sama dengan risiko awal. Bila SL
    diubah manual, patokan R ikut berubah — jangan ubah SL manual.
12. **Warmup indikator**: EMA50/ATR50 butuh riwayat bar cukup; di awal
    backtest/live skor bisa belum stabil — beri masa pemanasan, jangan nilai
    trade minggu pertama backtest.
13. **Korelasi emas–perak tinggi**: XAU+XAG bukan diversifikasi penuh;
    aturan 1 posisi total membatasi risiko gabungan, tapi peluang entry
    tambahan dari perak mungkin lebih kecil dari kelihatannya.
14. **POC dari tick volume broker**, bukan volume bursa asli — hanya 1 dari
    8 poin, tidak pernah memicu entry sendiri.
15. **Blackout** saat ini input manual `InpBlackoutUntil`; integrasi
    heartbeat website (seperti v1.31) adalah pekerjaan terpisah sebelum live,
    termasuk mengirim penghitung alasan skip ke website.

Belum terverifikasi: **compile di MetaEditor belum dilakukan** (tidak ada
MetaEditor/Wine di mesin ini; compile harus di VPS tanpa mengganggu terminal
live, atau di terminal tester terpisah). Pemeriksaan statis: kurung seimbang,
tidak ada loop tanpa batas, tidak ada martingale/grid/averaging.

## Langkah 4 — Rencana pengujian

1. Compile di MetaEditor (0 error) di lingkungan terpisah dari live.
2. Verifikasi simbol cent + spread normal + tick value tiap simbol di
   terminal; sesuaikan InpSpreadCap1..4 dari data asli, catat angkanya.
3. Backtest **every tick based on real ticks**, deposit 1.000 USC, lot 0,01,
   per simbol sendiri-sendiri dulu (3 simbol lain dimatikan), lalu scanner
   gabungan. Riwayat tick multi-simbol harus diunduh dulu di tester.
4. Periode: minimal 2 tahun bila data real ticks tersedia; pisah
   in-sample / out-of-sample, kriteria dikunci sebelum hasil dilihat.
5. Walk-forward: optimasi jendela berjalan, uji di jendela berikutnya yang
   belum disentuh; kandidat yang flip profit in-sample → rugi OOS = overfit,
   dibuang.
6. Uji variasi spread: spread normal, +50%, +100% — strategi harus tetap
   PF > 1, kalau tidak, edge-nya rapuh.
7. Baca penghitung alasan skip tiap run; 0 trade = curigai filter/input dulu,
   bukan langsung menyalahkan strategi.
8. Forward test **demo minimal 4 minggu** (atau 30 trade, mana lebih lama)
   sebelum pertimbangan live apa pun. Live pun mulai 0,01 lot dengan stop
   rule yang sama seperti v1.31.

## Langkah 5 — Metrik & gerbang lulus (dikunci di muka)

- Profit factor **> 1,3** dan max drawdown **< 15%** — di in-sample DAN
  out-of-sample. Gagal satu = gagal.
- Expectancy per trade positif setelah spread/komisi/swap.
- Win rate + rata-rata win/loss (RR riil, bukan RR rencana).
- Recovery factor (net profit / max DD) > 1.
- Jumlah trade cukup untuk bermakna (target ≥ 50 per periode; di bawah itu
  kesimpulan ditunda, bukan dipaksakan).
- Kurva equity: tidak bergantung pada 1–2 trade raksasa.
- Per simbol dan gabungan dilaporkan terpisah; simbol yang gagal dimatikan,
  bukan ditutup-tutupi hasil gabungan.

## Risiko & kapan EA ini diperkirakan rugi

- Pasar ranging berkepanjangan: ADX/score menahan entry (hari kosong), dan
  entry yang lolos bisa kena SL beruntun.
- Berita besar di luar blackout manual: spread melebar, slippage, gap
  menembus SL — kerugian bisa melebihi 1% rencana pada trade itu.
- Spread broker memburuk permanen: edge scalping tipis langsung tergerus.
- Rezim volatilitas berubah (ATR ratio filter menolak banyak setup, atau
  sebaliknya meloloskan setup di pasar yang karakternya sudah beda).
- Korelasi antar pair saat krisis USD: semua setup searah USD bisa salah
  bersamaan; 1 posisi total membatasi, tidak menghilangkan.
- Overfit parameter ke masa lalu: itulah gunanya gerbang OOS + walk-forward.
- Kegagalan operasional: VPS mati, MT5 tertutup, token/allowlist reset —
  posisi terbuka tetap dilindungi SL/TP broker, tapi breakeven tidak jalan.

Kesimpulan jujur: file ini adalah fondasi profesional yang aman secara
desain, **bukan bukti profit**. Kepercayaan member dibangun dari gerbang uji
di atas dilewati sungguhan dan hasilnya dilaporkan apa adanya — termasuk
bila hasilnya gagal dan versi ini tidak jadi live.

## Iterasi satu variabel (2026-12-10, real ticks, 1000 USC, lot 0,01)

Diagnosa penghitung skip baseline (skor 6, ADX 20): penolak terbesar di dalam
sesi adalah skor (9.279–12.800 bar/pair/periode), lalu ADX (2.342–3.291),
bias/Dow, ATR. Risk cap 1% hampir tidak pernah menolak (0–1).

Iterasi 1 — InpMinScore 6→5 saja: trade naik bermakna 0–4 → 15–38/pair.
XAU OOS net -12,60 PF 0,78 DD 3,28% 26 trade WR 50%; XAU in-sample +9,20
PF 1,19 DD 2,28% 38 trade WR 52,6%. XAG PF 0,46/0,47 net -40,60/-45,50.
GBP PF 1,07/0,42. USDJPY PF 0,07/0,29. GAGAL gerbang PF>1,3 dua periode.

Iterasi 2 — tambah InpMinADX 20→15: trade naik lagi (19–48) tapi PF turun
hampir di semua pair. XAU OOS -16,30 PF 0,75; in-sample +15,20 PF 1,27
DD 2,33% 43 trade. XAG PF 0,47/0,49, GBP 0,87/0,34, USDJPY 0,19/0,25.
GAGAL gerbang. Melonggarkan filter menambah trade tapi menggerus kualitas;
iterasi pelonggaran dihentikan agar tidak overfit. v2 tidak dipakai,
v1.31 live tidak disentuh. Catatan: kerugian per trade XAG besar relatif
pair lain — verifikasi tick value/risiko uang perak sebelum uji lanjutan.
