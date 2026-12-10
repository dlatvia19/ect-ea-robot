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
| In-sample Jun–Des 2026 | +25,30 | 1,11 | 7,25% | 78 | 60,26% |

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

## Hasil

_(diisi setelah backtest selesai — angka apa adanya)_
