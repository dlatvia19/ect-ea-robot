# E.C.T EA v1.31 + CHoCH/MSS/IDM — Riset Satu Variabel

File: `EnigmaSMC_EA_v131_smc_research.mq5` — salinan persis EA live/baseline
v1.31 (`../EnigmaSMC_EA.mq5`, XAUUSD Scalping) + 3 switch riset.
**RISET SAJA. Live v1.31 tidak disentuh/diubah/deploy oleh riset ini.**
Semua switch default OFF = trading identik baseline (dihitung selalu tanpa
efek samping, dipakai hanya bila switch ON; teks skor dashboard/Telegram
bertambah field MSS/IDM/CHoCH — tampilan saja, bukan logika).

Baseline pembanding (real ticks XAUUSDc, saldo 1.000 USC, preset default
v1.31 + `InpStartEnabled=true` khusus tester; lot entry 1 dari CalcLot
risiko 1% — di skala cent umumnya 0,01 — scale-in piramida default v1.31
tetap aktif persis baseline):

| Periode | Net (USC) | PF | DD maks | Trade | WR |
|---|---|---|---|---|---|
| OOS Jan–Mei 2026 | +48,50 | 1,59 | 3,49% | 34 | 76,47% |
| In-sample Jun–3 Des 2026 | +25,30 | 1,11 | 7,25%* | 78 | 60,26% |

*DD baseline yang dilaporkan = balance DD maks 7,24843661%; equity DD maks
report yang sama 77,30 USC (7,32423726%). Tabel hasil riset memakai equity
DD dari report agar konsisten antar-varian.

Gerbang lulus: PF > 1,3 DAN DD < 15% di KEDUA periode, trade cukup, tidak
flip untung/rugi antar-periode. Jujur: baseline sendiri in-sample PF 1,11
di bawah 1,3 — jadi tidak ada klaim "lulus gerbang" hanya karena membaik
relatif; yang dinilai di sini perbaikan vs baseline tanpa merusak periode
lain.

## Definisi persis (dikunci sebelum backtest, bar tertutup saja)

Swing = fraktal 2 bar tiap sisi di TF entry (M5), sama seperti
`LastSwingHigh/Low` v1.31. Swing acuan harus sudah ada SEBELUM bar
penembus/penyapu (`LastSwingHigh/Low(ix, i+3)`, pola anti-look-ahead sweep
v1.20 #11). Tidak ada bar berjalan [0] yang dipakai: no repaint/look-ahead.

- **CHoCH (varian A, `InpUseChochVeto`)** — break struktur minor segar:
  bar tertutup i = 1..`InpSmcFreshBars` (default 3, jendela sama BOS) yang
  close-nya menembus swing high/low terakhir yang sudah ada sebelum bar
  itu. Arah break paling baru (i terkecil) = `g_chochDir`; break dua arah
  di bar yang sama = ambigu (0, tidak veto). Veto: entry yang arahnya
  MELAWAN break segar itu diblokir di `QualSetup` (tren minor TF entry
  baru saja berbalik melawan arah entry/bias M15).
- **MSS (varian B, `InpUseMssScore`)** — break struktur segar SEARAH entry
  (definisi break sama di atas) + displacement dan/atau FVG:
  displacement = body bar break searah dan >= `InpMssDispATR` (default
  0,8) x ATR; FVG = gap 3-candle di sekitar bar break (bar break = candle
  tengah; butuh bar tertutup sesudahnya, jadi break di bar 1 hanya bisa
  displacement). Efek: +1 skor sisi searah, cap `ScoreMax` (8) — pola CRT.
- **IDM / inducement (varian C, `InpUseIdmFilter`)** — sweep minor searah
  yang segar: wick bar tertutup i = 1..`InpIdmFreshBars` (default 4,
  jendela sama sweep lama) menembus swing minor yang sudah ada sebelumnya
  lebih dari 0,1 ATR lalu close kembali ke dalam (sweep low = IDM bullish,
  sweep high = IDM bearish). Efek: entry hanya lolos bila IDM searah ada.

### Keterbatasan jujur (tumpang tindih)

1. **MSS tumpang tindih BOS + FVG lama.** Break yang sama sudah memberi +1
   BOS di skor /8, dan FVG di sekitar break sering juga memberi +1 FVG.
   Varian B jadi menguji BOBOT ekstra untuk break ber-displacement, bukan
   informasi yang sepenuhnya baru. Cap 8 juga berarti MSS tidak membantu
   setup yang skornya sudah 8.
2. **IDM mekaniknya = sweep lama.** Sweep skor /8 memakai wick+close
   kembali yang sama (jendela 4 bar, toleransi 0,1 ATR). Varian C menguji
   MEWAJIBKAN sweep itu sebagai filter, bukan konsep yang benar-benar baru.
   "Minor" di sini = swing fraktal TF entry M5 (vs struktur Dow M15).
3. **CHoCH di sini struktur minor TF entry**, bukan CHoCH tren besar M15/H1.
   Karena entry wajib searah bias EMA M15, CHoCH yang memveto adalah break
   minor melawan bias — bisa saja hanya pullback dalam, bukan pembalikan
   tren sungguhan. Dow filter v1.31 sudah memveto tren M15 berlawanan.
4. Parameter (jendela 3/4 bar, displacement 0,8 ATR) dipilih di muka dari
   konvensi kode v1.31, TIDAK dituning setelah lihat hasil. Mengutak-atiknya
   mengejar angka = overfit, apalagi trade per periode kecil (34/78).
5. Backtest real ticks tetap masa lalu: spread/slippage live bisa beda,
   hasil bagus di sini bukan jaminan profit.

## Cara uji

Portable tester saja (`C:\ECT\MT5Test\`, terminal live tidak disentuh),
compile MetaEditor, lalu per run: hapus
`MQL5\Profiles\Tester\EnigmaSMC_EA_v131_smc_research.set` sebelum run
(preset sisa bisa mengontaminasi), Model=4 (every tick based on real
ticks), XAUUSDc M5, deposit 1.000 USC, leverage tester 1:500 (rig yang
sama dengan v2/v3), `InpStartEnabled=true`, semua input lain default
v1.31 persis selain SATU switch varian. Periode: OOS 2026.01.01–
2026.05.31, in-sample 2026.06.01–2026.12.10. Varian tidak digabung:
A = `InpUseChochVeto=true` saja, B = `InpUseMssScore=true` saja,
C = `InpUseIdmFilter=true` saja. Plus run verifikasi semua OFF untuk
membuktikan identik baseline.

## Hasil (2026-12-11, portable tester VPS, live tidak disentuh)

Compile MetaEditor: **0 errors, 3 warnings** (warning konversi ushort->uchar
baris 548/567/569 = kode lama v1.31, bukan kode riset). Semua run
`100% real ticks`, deposit 1.000 USC, leverage tester 1:500, preset default
v1.31 + `InpStartEnabled=true` + satu switch varian. DD di tabel = equity
DD maks dari report (baseline OOS 3,79% / in-sample 7,32% dengan definisi
ini; angka 3,49%/7,25% yang selama ini dilaporkan = balance DD).

Verifikasi OFF = baseline: run semua switch OFF in-sample sempat memakai
ToDate 2026.12.10 (bukan 12.03): net +35,30, PF 1,16, equity DD 7,32%,
80 trade, WR 61,25%. Selisih vs baseline persis perpanjangan 4–10 Des
(+2 trade, +10,00 USC; equity DD maks identik 77,30 USC / 7,32423726%).
Bukti lebih kuat: varian A in-sample hasilnya IDENTIK baseline sampai
desimal terakhir (lihat tabel) — veto-nya tidak pernah memblokir entry
in-sample, jadi jalur kode + preset terbukti sama dengan baseline.

| Varian | Periode | Net (USC) | PF | Equity DD maks | Trade | WR |
|---|---|---|---|---|---|---|
| Baseline v1.31 | OOS Jan–Mei 2026 | +48,50 | 1,59 | 3,79% | 34 | 76,47% |
| Baseline v1.31 | In Jun–3 Des 2026 | +25,30 | 1,11 | 7,32% | 78 | 60,26% |
| A CHoCH veto | OOS | +43,50 | 1,53 | 3,79% | 33 | 75,76% |
| A CHoCH veto | In | +25,30 | 1,11 | 7,32% | 78 | 60,26% |
| B MSS +1 skor | OOS | +86,70 | 1,16 | 5,42% | 179 | 70,39% |
| B MSS +1 skor | In | +68,40 | 1,07 | 11,49% | 296 | 63,85% |
| C IDM filter | OOS | +53,40 | 1,74 | 3,40% | 32 | 78,12% |
| C IDM filter | In | +36,60 | 1,21 | 5,52% | 63 | 61,90% |

### Bacaan jujur per varian

- **A CHoCH veto — tidak membantu.** In-sample tidak berubah sama sekali
  (veto tidak pernah kena entry yang lolos skor+bias+Dow), OOS malah
  membuang 1 trade menang (+48,50 -> +43,50, PF 1,59 -> 1,53). Struktur
  minor TF entry yang berbalik melawan bias ternyata bukan sinyal bahaya
  di setup ini — atau definisinya terlalu sempit (jendela 3 bar). Jangan
  dipakai; melonggarkan jendela mengejar hasil = overfit.
- **B MSS +1 skor — net naik, kualitas turun.** Trade meledak 34->179
  (OOS) dan 78->296 (in) karena +1 MSS sering terjadi (break searah itu
  umum), jadi ambang efektif turun dari 6/8 ke 5/8 untuk banyak setup.
  Net naik di kedua periode (+86,70/+68,40) TAPI PF turun di kedua
  periode (1,59->1,16; 1,11->1,07) dan DD naik (3,79->5,42%;
  7,32->11,49%). Ini pola melonggarkan filter: lebih banyak trade, edge
  per trade lebih tipis, risiko lebih besar. PF in-sample 1,07 nyaris 1 —
  spread/slippage live sedikit saja bisa menghapusnya. **Tidak lulus
  gerbang, jangan dipakai** sebagai +1 skor polos. (MSS sebagai filter
  wajib atau pengganti poin BOS adalah hipotesis lain, belum diuji.)
- **C IDM filter — satu-satunya yang membaik di kedua periode.**
  OOS: net +48,50->+53,40, PF 1,59->1,74, DD 3,79->3,40%, trade 34->32.
  In: net +25,30->+36,60, PF 1,11->1,21, DD 7,32->5,52%, trade 78->63.
  Mewajibkan sweep minor searah membuang trade yang lebih buruk dari
  rata-rata di kedua periode. TAPI: PF in-sample 1,21 tetap di bawah
  gerbang 1,3, jadi **belum lulus gerbang** — ini kandidat perbaikan,
  bukan bukti siap live. Jumlah trade kecil (32/63) dan IDM mekaniknya
  sama dengan sweep lama, jadi sebagian perbaikan bisa keberuntungan
  sampel; jangan tuning jendela/toleransi dari hasil ini.

Tidak ada varian yang flip untung/rugi antar-periode; semua tetap positif
di kedua periode seperti baseline. Tidak ada varian yang lulus gerbang
PF > 1,3 + DD < 15% di kedua periode (DD semua lolos; PF in-sample semua
di bawah 1,3, sama seperti baseline).

## Audit mandiri

1. **No repaint/look-ahead**: hanya bar tertutup 1..N; swing acuan dari
   `LastSwingHigh/Low(ix, i+3)` harus sudah terkonfirmasi sebelum bar
   penembus/penyapu; FVG MSS butuh bar tertutup sesudah bar break.
2. **OFF identik baseline**: switch OFF tidak mengubah skor/QualSetup;
   perhitungan CHoCH/MSS/IDM tanpa efek samping. Terbukti empiris:
   varian A in-sample = baseline persis, run OFF s/d 10 Des konsisten.
3. **Satu variabel**: tiap run hanya satu switch true; preset `.set`
   tester dihapus sebelum tiap run; input lain default v1.31.
4. **Scale-in**: veto/filter di `QualSetup` juga berlaku untuk entry
   scale-in (jalur yang sama), konsisten dengan entry pertama.
5. **Cap skor**: MSS +1 di-cap `ScoreMax` pola CRT; skor tidak pernah
   tampil 9/8.
6. **Live tidak disentuh**: compile + backtest hanya di portable
   `C:\ECT\MT5Test` (+ salinan sementara MT5Test2 untuk paralel, sudah
   dihapus; report-nya disalin ke MT5Test). Terminal live tetap proses
   yang sama sepanjang riset. Scheduled task antrean sudah dihapus.
7. Keterbatasan: 2 periode yang sama dipakai berulang untuk banyak riset
   (v2/v3/ini) — risiko overfit ke periode ini nyata walau definisi
   dikunci di muka. Trade count kecil. Backtest bukan jaminan live.

## Rekomendasi

- **A dan B: tidak dipakai.** A tidak berefek/membuang winner, B
  melonggarkan ambang secara terselubung (PF turun, DD naik).
- **C IDM: kandidat satu-satunya, tapi belum lulus gerbang** (PF
  in-sample 1,21 < 1,3). Jangan langsung live. Langkah berikutnya yang
  jujur: (1) biarkan forward test v1.31 live jalan apa adanya sampai
  30 trade; (2) bila mau lanjut, uji C di periode/data yang belum pernah
  disentuh (mis. 2025 bila tick tersedia) TANPA mengubah parameter, dan
  atau forward-test demo C berdampingan; (3) hanya pertimbangkan live
  bila PF > 1,3 di data segar itu juga. Menggabung C dengan A/B sekarang
  = variabel baru yang belum diuji, jangan.
