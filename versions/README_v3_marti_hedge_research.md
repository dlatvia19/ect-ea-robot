# E.C.T Robot EA v3 — Riset Martingale 2 Layer + Hedge 1 Layer

File: `EnigmaMartiHedge_EA_v3_research.mq5`
Status: **RISET SAJA — belum boleh live.** Live v1.31 tidak disentuh.
Strategi dari pengalaman manual user (2026-12-11): marti maks 2 layer,
hedge 1 layer penahan floating minus, exit semua entry minus bila floating
> 3 jam, logic EMA + ATR + Liquidity + SNR + FMC.

**Asumsi yang wajib dikonfirmasi user:** FMC ditafsirkan sebagai konfirmasi
momentum candle + pergeseran struktur di bar tertutup. Bila maksud FMC lain,
definisi diganti dan backtest diulang dari nol.

## Desain persisnya

- Simbol XAUUSDc saja, sesi 16:00–05:00 WIB, blackout news veto entry baru
  (batas keras basket tetap jalan saat blackout).
- Skor 5 komponen bar tertutup: EMA (bias M15 + EMA21 M5 searah), ATR normal
  0,6–1,8× rata-rata, Liquidity sweep swing + close kembali, SNR dekat zona
  swing (≤0,35 ATR), FMC momentum. Entry layer 1 bila skor ≥4/5.
- Layer 1: 0,01 lot. Layer 2 (martingale): 0,02 lot bila harga melawan
  ≥0,8 ATR dari layer 1 DAN skor masih ≥4/5 searah. Maks 2 layer, dikunci
  di kode (`InpMaxLayers > 2` ditolak saat init).
- Hedge: 1 layer berlawanan, lot = 0,5× total lot utama, bila harga melawan
  ≥1,6 ATR dari harga rata-rata atau floating ≤ −1,2% equity. Sekali per basket.
- Exit basket (semua posisi ditutup bersama):
  - target +0,7% equity, atau
  - **batas rugi keras −2,5% equity**, atau
  - **floating minus dan umur basket > 3 jam** (aturan user), atau
  - ada posisi tanpa SL (keamanan).
- SL darurat per posisi 4×ATR (tidak pernah nol), daily loss 3%, maks
  3 basket/hari, margin level minimum 300%, spread cap 600 points,
  requote retry maks 3× lalu cooldown 60 detik, restart tidak mereset
  hitungan basket harian (dibaca dari history).

## Audit risiko jujur (marti + hedge)

1. **Hedge tidak menghapus rugi.** Hedge mengunci floating minus pada level
   saat hedge dibuka, ditambah spread dua sisi, swap, dan margin ekstra.
   Selama hedge terbuka kerugian berhenti membesar — tapi juga tidak bisa
   pulih sendiri. Satu-satunya jalan keluar di desain ini: exit basket
   (target mustahil tercapai bila terkunci dalam, jadi praktis keluar lewat
   batas −2,5% atau aturan 3 jam). Artinya hedge di sini pada dasarnya
   **menunda realisasi rugi**, bukan menyelamatkan. Ini harus terbukti
   membantu di backtest, bukan diasumsikan.
2. **Martingale 2 layer di emas:** layer 2 menggandakan eksposur tepat saat
   harga melawan. Contoh kasar akun 1.000 USC, ATR M15 emas ±3 USD:
   layer1 0,01 + layer2 0,02, harga lanjut melawan 1 ATR lagi setelah
   layer 2 ≈ floating −(0,01×1,8 + 0,02×1,0)×100 ≈ −3,8 USC per ATR
   lanjutan… di tren berita 10–20 USD tanpa pullback, floating bisa
   menembus batas −2,5% (25 USC) dengan cepat dan exit paksa mengunci rugi
   itu sekaligus. Satu basket buruk ≈ menghapus ±2–3 basket target
   (+0,7% = 7 USC). Maka win rate basket wajib sangat tinggi (>~78%)
   hanya untuk impas — itu yang diuji backtest.
3. **Aturan 3 jam** memotong basket yang "hampir pulih" juga; di sesi
   London/NY emas sering ranging >3 jam sebelum bergerak. Bisa membantu
   (memotong tren melawan) bisa menyakiti (exit sebelum pullback).
   Backtest yang menjawab, bukan perasaan.
4. **Gap & spread berita:** SL darurat 4 ATR dan batas basket dieksekusi di
   harga pasar; gap akhir pekan/berita bisa membuat rugi nyata melebihi
   −2,5%. Blackout mengurangi, tidak menghilangkan.
5. **Margin:** 0,03 lot utama + 0,015 hedge di akun cent leverage 1:2000
   marginnya kecil; risiko utama bukan margin call, tapi exit paksa
   beruntun (daily loss 3% membatasi per hari).
6. Strategi ini **bertentangan dengan mandat 2026-12-10** (tanpa martingale).
   Karena itu statusnya riset terpisah: hanya boleh dipertimbangkan live
   bila lulus gerbang yang sama seperti v2, tanpa pengecualian.

## Gerbang lulus (dikunci sebelum hasil dilihat)

Real ticks XAUUSDc, saldo 1.000 USC, lot dasar 0,01:
- OOS Jan–Mei 2026: PF > 1,3 dan DD < 15%
- In-sample Jun–Des 2026: PF > 1,3 dan DD < 15%
- Jumlah trade cukup untuk dinilai; tidak ada flip untung in-sample /
  rugi OOS.
Pembanding v1.31: OOS +48,50 PF 1,59 DD 3,49% 34 trade;
in-sample +25,30 PF 1,11 DD 7,25% 78 trade.

## Hasil compile & backtest (2026-12-11, portable tester VPS, live tidak disentuh)

Compile MetaEditor: **0 errors, 0 warnings**. Real ticks 100%, saldo
1.000 USC, lot dasar 0,01, leverage tester 1:500 (sama rig v2).

| Periode | Net (USC) | PF | DD equity maks | Posisi | Win rate posisi |
|---|---|---|---|---|---|
| OOS Jan–Mei 2026 | **−142,80** | **0,93** | **21,38%** | 281 | 61,92% |
| In-sample Jun–10 Des 2026 | **−160,73** | **0,91** | **28,21%** | 363 | 58,68% |

**GAGAL GERBANG di kedua periode** (syarat PF > 1,3 dan DD < 15%).
Layer 2 dan hedge benar-benar terpicu (komentar deal layer2/hedge muncul
puluhan kali per periode), exit target/batas-keras/3-jam semua bekerja,
tidak ada posisi tanpa SL. Jadi kegagalannya bukan karena fitur mati —
strateginya sendiri yang rugi: win rate ~60% tidak cukup menutup basket
yang kena batas −2,5% / exit 3 jam, persis risiko di audit di atas.
DD tembus 21–28% walau ada daily loss 3%: rugi harian kecil yang beruntun
tetap menggerus akun.

Perbandingan v1.31 (tetap live, tidak diubah): OOS +48,50 PF 1,59
DD 3,49%; in-sample +25,30 PF 1,11 DD 7,25%. **v3 marti/hedge jauh lebih
buruk dari v1.31 dan TIDAK dipakai.** Melonggarkan/mengetatkan parameter
mengejar angka ini = overfit; bila user ingin iterasi, satu variabel sekali
jalan dengan gerbang yang sama, dan definisi FMC dikonfirmasi dulu.
