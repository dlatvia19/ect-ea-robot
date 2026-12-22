# Backtest Signal Futures Crypto Modal Rp100rb — 22 Des 2026

Tanpa uang live. Gerbang premium: PF > 1,3 dan DD < 15% di **kedua** periode.

## Metode & batas jujur
- Modal Rp100.000 ≈ $6,06 (kurs asumsi Rp16.500), risiko 1%/trade,
  leverage maks 5x, satu posisi/pair, maks 6 trade/hari, stop harian −3%.
- Setup: skor konfluensi /8 v1.31 (BOS, **sweep**, OB, FVG, volume, POC/VA,
  S&D, CRT) + bias EMA50 TF atas + ADX ≥15 + rasio ATR 0,6–1,4 (combo)
  + Dow veto. Varian orderflow: delta taker asli (2×taker_buy − volume)
  3 bar terakhir wajib searah bias ≥5% volume.
- Data: klines futures UM 5m BTCUSDT/ETHUSDT arsip Binance Vision
  Des 2025–Nov 2026 (proxy harga Bitget, bukan data Bitget persis;
  footprint penuh tidak ada di OHLCV, delta taker adalah proxy orderflow).
  Intrabar 5m konservatif: SL dulu bila ambigu.
- SL 0,7×ATR diperluas ke swing, cap 1,5×ATR; TP 1,43R (varian 2R);
  BE +0,7R. Tanpa quick profit (itu khusus akun cent).
- Biaya realistis: fee taker 0,06%/sisi + slippage 0,02%/sisi =
  **0,16% notional roundtrip**; funding 0,01% notional/8 jam ditahan
  (asumsi merugikan). Varian maker 0,04% roundtrip dan tanpa-biaya
  hanya diagnostik.
- Periode: Jan–Mei 2026 dan Jun–Nov 2026 (Des belum lengkap di arsip).
- Sizing fraksi. **Cek minimum order exchange terpisah**: notional rata-rata
  hasil backtest $8–14; bila minimum order Bitget di atas itu, modal
  Rp100rb tidak bisa menjalankan sizing 1% ini apa adanya.

## Hasil utama (trade / net Rp / PF / DD%)
### BTC M5 — hancur oleh biaya
| Varian | Jan–Mei | Jun–Nov |
|---|---|---|
| Konfluensi TP1,43 | 148 / −45.555 / 0,237 / 45,6 | 165 / −58.621 / 0,134 / 58,6 |
| + delta orderflow | 125 / −37.767 / 0,262 / 37,8 | 131 / −50.597 / 0,127 / 50,6 |
| + delta + sweep wajib | 90 / −29.058 / 0,260 / 29,1 | 90 / −38.604 / 0,137 / 39,5 |
| Maker 0,04% + delta | 125 / −8.992 / 0,814 / 14,2 | 131 / −28.636 / 0,420 / 30,3 |
| Tanpa biaya (diagnostik) | 125 / +11.499 / 1,264 / 6,5 | 131 / −12.905 / 0,701 / 16,4 |

Fee saja Rp43–53rb per periode — lebih dari separuh modal. SL M5 terlalu
kecil dibanding biaya 0,16% notional.

### BTC M15 — paling dekat, tetap tidak lolos
| Varian | Jan–Mei | Jun–Nov |
|---|---|---|
| Konfluensi TP1,43 | 46 / −7.046 / 0,638 / 8,8 | 56 / −11.175 / 0,554 / 16,1 |
| + delta orderflow | 34 / −1.086 / 0,910 / 3,4 | 35 / −6.670 / 0,573 / 10,6 |
| + delta + sweep wajib | 21 / +956 / 1,150 / 2,5 | 23 / −4.612 / 0,559 / 5,7 |
| Maker 0,04% + delta | 34 / +8.128 / 1,782 / 2,1 | 35 / +432 / 1,031 / 7,1 |
| Tanpa biaya (diagnostik) | 34 / +12.862 / 2,382 / 2,0 | 35 / +4.140 / 1,322 / 5,5 |

Sinyal BTC M15 punya edge kotor, tapi fee taker memakannya. Maker hanya
tercapai bila entry limit benar-benar terisi sebagai maker — belum terbukti.

### ETH — ditolak semua timeframe
M5 PF 0,13–0,31, net −20rb s.d. −52rb per periode. M15 PF 0,41–0,70
(taker), maker 1,046 / 0,745. H1 sampel 5–8 trade, tidak sah dinilai.
BTC H1 juga sampel 5–8 trade, PF 0,63–0,95.

## Putusan
- **Tidak ada varian lolos gerbang PF > 1,3 + DD < 15% dua periode**
  dengan biaya taker realistis. Signal futures **belum boleh dijual /
  dipasang live** dengan modal Rp100rb.
- Yang hidup hanya BTC M15 + delta (+sweep) sebagai kandidat riset:
  wajib bukti eksekusi maker (limit terisi) + forward test tanpa uang
  live dulu sebelum modal disentuh.
- Di website, scan pair ditampilkan sebagai **STANDBY pantau** dengan
  entry/SL/TP terkunci + notifikasi standby — bukan perintah entry.

## File
- `backtest_futures.py`, `hasil_futures.json`, `hasil_run2.log`
- `data/` cache candle (jangan push ke GitHub)
