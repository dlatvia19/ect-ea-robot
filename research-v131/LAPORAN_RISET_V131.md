# Riset Penguatan Robot v1.31 — Putaran 1 (19 Des 2026 malam)

## Cara riset (jujur soal batasnya)
- MT5 Strategy Tester tidak tersedia di mesin ini, jadi dibuat **replika Python**
  logika inti v1.31: bias M15 EMA50, ADX≥20, rasio ATR 0,6–1,8, sesi 07–20 GMT,
  Dow (veto lawan + ambang +1 saat RANGE), skor /8 (bias, BOS, sweep, OB, FVG,
  volume, POC/VA, S&D segar + veto zona lawan, CRT cap 8), SL 0,7×ATR
  (struktur melebarkan s.d. cap 1,5×ATR), TP 1,43R, breakeven +0,7R,
  quick profit 5 USC/posisi, scale-in maks 3×0,05 lot bila +0,5R,
  risiko target 1% dari 1.000 USC, limit rugi harian 3%, maks 10 trade/hari.
- Data: candle M1 bid XAUUSD Dukascopy 1 Jan–18 Des 2026 (370.080 bar M1;
  cakupan hari kerja: Jan–Mei 104/107, Jun–Des 127/145 — sisanya kosong di sumber).
- Entry di open bar M5 berikutnya; SL/TP/BE/quick dicek intrabar M1,
  urutan konservatif SL dulu bila ambigu.
- Biaya cent realistis: spread+slippage total $0,30/roundtrip
  (sensitivitas $0,20 dan $0,40 di bawah). Komisi Standard Cent = 0 (spread saja).
- Periode: **Train Jun–Des 2026** dan **out-of-sample Jan–Mei 2026**.
  Gerbang premium: PF > 1,3 dan DD < 15% di **kedua** periode.
- Tanpa uang live, tanpa martingale/grid/hedge tak terbatas.

## Kalibrasi vs angka MT5 yang sudah ada
| Periode | MT5 real-tick (recorded) | Replika Python |
|---|---|---|
| Jun–Des 2026 | +25,30 USC, PF 1,11, 78 trade, DD 7,25% | +14,20 USC, PF 1,091, 53 trade, DD 3,94% |
| Jan–Mei 2026 (OOS) | +48,50 USC, PF 1,59, DD 3,49% | −49,86 USC, PF 0,609, 26 trade, DD 6,51% |

Arah Jun–Des sejalan, tapi OOS replika jauh lebih buruk dari MT5.
Penyebab yang masuk akal: EA asli menilai tiap tick intrabar (replika hanya
di open bar berikutnya), feed Exness vs Dukascopy, tick volume beda,
news-lock/misi tidak direplika, dan 18 hari kerja Jun–Des kosong di data.
**Kesimpulan kalibrasi: angka replika hanya sah untuk membandingkan varian
relatif satu sama lain, bukan menggantikan angka MT5.** Varian yang menang
di replika wajib dibuktikan ulang di MT5 Strategy Tester (VPS) sebelum live.

## Hasil putaran 1 (satu variabel sekali jalan, biaya $0,30)
| Varian | OOS Jan–Mei: trade / net USC / PF / DD% | Train Jun–Des: trade / net USC / PF / DD% | Putusan |
|---|---|---|---|
| Baseline v1.31 | 26 / −49,86 / 0,609 / 6,51 | 53 / +14,20 / 1,091 / 3,94 | Fondasi |
| Sesi 12–20 GMT | 12 / −36,79 / 0,480 / 4,59 | 33 / +12,20 / 1,129 / 3,97 | Buang (OOS memburuk) |
| Skor min 7/8 | 1 / −27,68 / 0,000 / 2,77 | 3 / −7,46 / 0,387 / 0,75 | Buang (trade mati) |
| ADX min 25 | 18 / −42,76 / 0,555 / 5,62 | 39 / −19,86 / 0,848 / 4,39 | Buang |
| Quick profit OFF | 24 / −12,15 / 0,912 / 6,70 | 52 / −0,80 / 0,995 / 4,10 | Campuran (lihat bawah) |
| Scale-in OFF | identik baseline | identik baseline | Scale-in tidak pernah terpicu di replika |
| Dow OFF (ablasi) | 81 / −128,56 / 0,634 / 16,16 | 119 / −27,93 / 0,925 / 8,06 | Dow terbukti penting, pertahankan |
| TP 2,0R | identik OOS | 53 / +7,07 / 1,045 / 3,94 | Buang (quick memotong sebelum TP) |
| Breakeven OFF | identik OOS | 53 / +7,81 / 1,048 / 3,94 | Buang (BE membantu) |
| Biaya $0,20 | 26 / −48,46 / 0,618 / 6,42 | 53 / +17,50 / 1,112 / 3,81 | Sensitivitas |
| Biaya $0,40 | 26 / −51,26 / 0,600 / 6,59 | 53 / +10,90 / 1,069 / 4,07 | Sensitivitas |

## Bacaan jujur
1. **Tidak ada varian putaran 1 yang lolos gerbang PF > 1,3 + DD < 15%
   di kedua periode.** DD semua varian (kecuali Dow OFF di OOS) di bawah 15%,
   yang gagal adalah PF, terutama OOS replika.
2. Quick profit adalah pedang bermata dua: mematikan quick menaikkan PF OOS
   0,609 → 0,912 (avg win 4,85 → 13,94 USC) tapi menurunkan PF Train
   1,091 → 0,995. Win rate baseline 61–64% ditopang quick, tapi avg loss
   (−8,26 s.d. −12,75 USC) jauh lebih besar dari avg win (~5 USC) —
   struktur payoff ini rapuh.
3. Filter Dow adalah komponen terpenting: mematikannya melipatgandakan
   trade dan menghancurkan kedua periode.
4. Menaikkan ambang skor/ADX atau mempersempit sesi tidak membantu.

## File
- `backtest_replica.py` — mesin replika + varian putaran 1
- `hasil_replika.json`, `hasil_run.log` — angka mentah putaran 1
- `run_round2.py`, `hasil_round2.json` — putaran 2 (ambang quick, cap SL, dll)
- `data/` — candle M1 Dukascopy per hari (cache lokal, jangan push ke GitHub)

## Putaran 2 (satu variabel, biaya $0,30)
| Varian | OOS: trade/net/PF/DD% | Train: trade/net/PF/DD% | Putusan |
|---|---|---|---|
| Quick 10 USC | 24/−29,93/0,782/6,65 | 52/+1,95/1,011/4,10 | Buang |
| Quick 7,5 USC | 25/−27,22/0,790/6,17 | 52/+28,13/1,168/3,60 | Kandidat (membaik dua periode) |
| Cap SL 1,0×ATR | 28/−38,48/0,695/4,80 | 58/+30,97/1,196/3,24 | Kandidat |
| SL 0,5×ATR | 26/−49,86/0,609/6,51 | 54/+3,36/1,020/3,94 | Buang |
| ATR maks 1,4× | 24/−14,30/0,844/3,39 | 44/+36,15/1,326/3,30 | Kandidat terkuat tunggal |
| Sesi 07–17 GMT | 21/−56,08/0,509/6,26 | 47/+7,59/1,053/3,31 | Buang |
| ADX min 15 | 35/−30,10/0,787/4,38 | 72/+41,63/1,209/4,24 | Kandidat |

## Putaran 3 (kombinasi kandidat yang menang sendiri-sendiri)
| Kombinasi | OOS: trade/net/PF/DD% | Train: trade/net/PF/DD% |
|---|---|---|
| ATR1,4 + Quick7,5 | 23/+8,34/1,089/3,62 | 43/+37,57/1,309/2,85 |
| ATR1,4 + CapSL1,0 | 26/−12,36/0,876/2,56 | 49/+49,37/1,410/2,26 |
| ATR1,4 + ADX15 | 32/+0,61/1,006/3,52 | 59/+62,18/1,453/3,50 |
| ATR1,4 + Quick7,5 + CapSL1,0 | 25/+3,21/1,032/2,58 | 45/+36,66/1,321/2,75 |
| **ATR1,4 + Quick7,5 + ADX15** | **31/+10,16/1,084/2,71** | **58/+83,62/1,563/3,30** |
| Keempatnya | 35/+11,70/1,087/3,24 | 61/+46,90/1,289/3,06 |

## Kesimpulan + langkah berikutnya
- Kombinasi terbaik replika: `InpATRMaxRatio 1,8→1,4`,
  `InpQuickProfitUSD $0,05→$0,075`, `InpMinADX 20→15`.
  PF Train 1,563 (lolos >1,3), PF OOS 1,084 (**belum** lolos >1,3),
  DD kedua periode <3,5% (lolos <15%). Jadi **gerbang premium belum lolos**.
- Peringatan overfit: periode Jan–Mei ikut dipakai memilih kombinasi,
  jadi statusnya bukan lagi out-of-sample murni. Angka ini kandidat untuk
  dibuktikan, bukan bukti final.
- Langkah wajib berikutnya: backtest MT5 Strategy Tester real-tick di VPS
  dengan 3 input di atas vs baseline v1.31, periode sama Jun–Des + Jan–Mei,
  deposit 1.000 USC. Hanya bila PF MT5 naik di kedua periode tanpa DD naik,
  perubahan diterima ke EA. Forward test tetap menunggu modal + akun terpisah.
- Yang dibuang permanen dari riset ini: skor 7/8, ADX 25, sesi dipersempit,
  TP 2R (selama quick aktif), SL 0,5×ATR, quick 10 USC, Dow dimatikan.
