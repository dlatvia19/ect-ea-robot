# Riset Robot Multi-Pair — 22 Des 2026 dini hari

Nama script EA baru: **ectrobot** (bukan EnigmaSMC_EA). Tanpa uang live.
Gerbang: PF > 1,3 dan DD < 15% di **kedua** periode (Jan–Mei & Jun–18 Des 2026),
deposit acuan 1.000 USC, risiko target 1%/trade, lot min 0,01.

## Metode & batas jujur
- Logika v1.31 persis: bias EMA50 TF atas, ADX, rasio ATR, Dow veto, skor /8
  (BOS, **sweep**, OB, FVG, volume, POC/VA, S&D + veto zona lawan, CRT),
  SL 0,7×ATR (struktur s.d. cap 1,5×ATR), TP 1,43R, BE +0,7R, quick profit,
  scale-in, sesi 07–20 GMT, limit rugi harian 3%.
- **XAUUSD M5/M15**: M1 Dukascopy cache lama, intrabar M1 konservatif.
  Angka baseline & combo cocok persis riset v1.31 sebelumnya (validasi mesin).
- **BTCUSD M5/M15**: klines 5m BTCUSDT arsip Binance Vision, intrabar bar 5m
  konservatif (SL dulu bila ambigu).
- **EURUSD/GBPUSD/USDJPY/NASDAQ H1/H4**: H1 Yahoo setahun penuh (NASDAQ = NQ=F).
  Ini **adaptasi timeframe**, bukan scalping M5 yang sama. Data M5 forex setahun
  tidak tersedia malam ini (Dukascopy 429/throttle, Yahoo 5m hanya 60 hari).
  Volume forex Yahoo = 0 → komponen volume mati, POC jadi densitas harga.
- Biaya roundtrip realistis: XAU $0,30; EUR 1,2 pip; GBP 1,8 pip; JPY 1,8 pip;
  BTC $30; NASDAQ 2 poin.
- Dua varian: baseline v1.31 dan combo terbaik riset sebelumnya
  (ATR maks 1,4 + quick 7,5 USC + ADX min 15), plus varian diagnostik
  "normalized" (lot fraksi + quick 0,5R) untuk memisahkan kualitas sinyal
  dari masalah lot minimum — varian ini tidak bisa dieksekusi apa adanya
  di akun cent.

## Hasil per pair (trade / net USC / PF / DD%)

### XAUUSD M5
| Varian | Jan–Mei | Jun–Des |
|---|---|---|
| Baseline | 26 / −49,86 / 0,609 / 6,51 | 53 / +14,20 / 1,091 / 3,94 |
| Combo | 31 / +10,16 / 1,084 / 2,71 | 58 / +83,62 / 1,563 / 3,30 |
| Normalized | 31 / +13,88 / 1,147 / 4,15 | 63 / +46,60 / 1,251 / 4,17 |

Belum lolos gerbang (PF Jan–Mei < 1,3), tapi satu-satunya pair yang hidup
dan hijau dua periode pada combo.

### BTCUSD M5
| Varian | Jan–Mei | Jun–Des |
|---|---|---|
| Baseline | 17 / −1.071,69 / 0,000 / 107,17 | 33 / −1.004,44 / 0,402 / 100,35 |
| Combo | 46 / −1.143,04 / 0,324 / 110,73 | 41 / −1.051,34 / 0,346 / 104,36 |
| Normalized | 77 / +33,84 / 1,130 / 5,49 | 87 / −188,55 / 0,507 / 21,39 |

**Akun cent 1.000 USC hancur**: lot min 0,01 BTC membuat risiko/trade
jauh di atas 1%, dan quick 5–7,5 USC lebih kecil dari biaya spread $30
sehingga exit quick pun rugi. Bahkan normalized (lot fraksi) PF Jun–Des
0,507. BTC ditolak untuk Robot cent.

### EURUSD / GBPUSD / USDJPY H1
Setup hampir tidak terbentuk: EUR 0–1 trade, GBP 0–2, JPY 0–1 dalam setahun.
Skor /8 dirancang untuk M5; di H1 komponen S&D ≈ 0 dan volume forex mati,
skor maksimum praktis 6 padahal ambang 6–7. Ini bukan bukti pair-nya jelek,
ini bukti logika M5 tidak bisa dipindah mentah ke H1. Perlu data M5 forex
setahun + backtest MT5 sebelum pair forex dinyatakan layak/tidak.

### NASDAQ (NQ) H1
| Varian | Jan–Mei | Jun–Des |
|---|---|---|
| Baseline | 3 / +12,00 / — / 0,00 | 17 / −215,28 / 0,218 / 25,13 |
| Combo | 6 / −12,54 / 0,722 / 4,50 | 18 / −171,28 / 0,378 / 24,28 |
| Normalized | 6 / +8,51 / 1,422 / 2,02 | 14 / −35,53 / 0,484 / 4,50 |

Ditolak: PF Jun–Des jauh di bawah 1, DD combo 24% > gerbang 15%,
lot min 0,01 juga membuat risiko/trade ±3% di akun 1.000 USC.

## Putusan
- **Tidak ada pair baru yang lolos gerbang PF > 1,3 + DD < 15% dua periode.**
- Scan multi-pair autopilot **belum boleh live**: yang terbukti hanya XAUUSD
  combo (itu pun PF OOS 1,084, belum premium).
- BTC & NASDAQ berbahaya di modal cent kecil karena lot minimum + biaya.
- Forex belum teruji secara sah (butuh M5 setahun / MT5 Strategy Tester di VPS).
- Langkah berikutnya: backtest MT5 real-tick ectrobot di VPS untuk XAUUSD
  combo vs baseline + EURUSD/GBPUSD M5, sebelum pair mana pun ditambah live.
  Robot tetap OFF, saldo 652 USC tidak disentuh riset ini.

## File
- `backtest_multipair.py`, `hasil_multipair.json`, `hasil_run2.log`
- `data/` cache candle (jangan push ke GitHub)
