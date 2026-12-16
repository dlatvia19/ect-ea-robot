# E.C.T Robot Trailing Stop — Riset (2026-12-16)

File: `EnigmaTrailing_EA_research.mq5`
**Status: RISET GAGAL GERBANG. Compile MetaEditor 0 errors (1 warning
versi), backtest real-tick VPS selesai 2026-12-16, tidak live, tidak
dijual.** Live v1.31 tidak disentuh (terminal live tetap jalan).

## Hasil backtest VPS 2026-12-16 (Model=4, 100% real ticks)

XAUUSDc M5, deposit 1.000 USC, leverage 1:500, parameter default
persis, tanpa tuning antar-run. Report `ECT_trail_*.htm` di
`C:\ECT\MT5Test\`.

| Preset | Periode | Net USC | PF | Equity DD maks | Trade | WR |
|---|---|---:|---:|---:|---:|---:|
| QUICK | OOS Jan–Mei | -123,20 | 0,73 | 16,58% | 140 | 64,29% |
| QUICK | In Jun–10 Des | -118,35 | 0,76 | 15,21% | 201 | 68,16% |
| BALANCED | OOS Jan–Mei | -170,30 | 0,66 | 21,91% | 138 | 57,97% |
| BALANCED | In Jun–10 Des | -160,45 | 0,70 | 19,12% | 186 | 60,22% |
| RUNNER | OOS Jan–Mei | -151,30 | 0,74 | 21,30% | 121 | 43,80% |
| RUNNER | In Jun–10 Des | -212,28 | 0,66 | 23,03% | 158 | 44,30% |

**Kesimpulan: GAGAL total.** Semua preset PF <1 dan DD >15% di kedua
periode, jauh di bawah gerbang PF >1,3 & DD <15% dan kalah dari
baseline v1.31 (OOS +48,50 PF 1,59; in +25,30 PF 1,11). Win rate
QUICK/BALANCED memang naik (trailing bekerja mekanis), tapi rata-rata
win jauh lebih kecil dari rata-rata loss — entry price-action ini
tidak punya edge, trailing tidak bisa menyelamatkannya. Trade
terburuk -34,30 USC menunjukkan risiko per trade juga bocor di atas
rencana 1% pada sebagian trade (lot minimum/gap).

Keputusan: **tidak dijual, tidak masuk panel, tidak live.**
Parameter tidak diutak-atik mengejar angka (overfit). Hipotesis baru
= file riset baru dengan entry yang terbukti edge dulu (mis. exit
trailing di atas entry v1.31), bukan preset ini.

## Logika (dikunci sebelum backtest, anti-overfit)

Prinsip quant: **trailing tidak menciptakan edge.** Entry harus punya
edge; trailing mengubah distribusi exit (WR naik, win rata-rata turun,
ekor rugi dipotong). "Selalu biru" tidak ada — yang dikejar PF dan DD.

Entry price-action XAUUSD M5, bar tertutup saja:
- Bias M15: EMA50 + slope, ADX ≥ 20; regime ATR 0,6–1,8× rata-rata 50.
- Skor ≥3/5: sweep+close kembali, BOS, rejection (pin/engulfing),
  pullback EMA21, displacement ≥0,8 ATR. Wajib sweep atau BOS.
- No-chase 0,5 ATR, sesi GMT 07–20 (offset server 2, sama baseline),
  spread cap 600 points (XAUUSDc).
- SL struktur swing/sweep 0,5–1,2 ATR; di luar itu SKIP (tidak
  melebarkan risiko). Hard TP pengaman 2,5R sejak entry.
- Risiko maks 1% equity; lot minimum yang memaksa risiko >2% = skip.
- 1 posisi. Tanpa martingale/grid/averaging/scale-in.
- Maks 3 trade/hari, daily loss 3%, 2 kalah beruntun berhenti,
  cooldown 30 menit setelah kalah.

Exit/trailing per tick, ratchet satu arah (SL tidak pernah mundur),
hormati stops/freeze level, langkah modify minimum anti-spam:
- Preset QUICK: BE +0,5R, partial 50% di +0,8R, trail 0,45 ATR.
- Preset BALANCED (default): BE +0,7R, partial 50% di +1,0R lalu
  kunci +0,3R, trail 0,60 ATR.
- Preset RUNNER: BE +1,0R, partial 30% di +1,5R, trail 0,90 ATR.
- Trailing gabungan: ATR dari titik ekstrem + swing M5 terkonfirmasi,
  ambil yang paling melindungi. Ratchet kunci: 1,5R→kunci 0,8R,
  2,0R→kunci 1,3R.
- Exhaustion exit: engulfing lawan (bar tertutup) + tembus EMA9 saat
  profit ≥0,5R. Time-stop 90 menit bila <0,3R. Maks hold 4 jam.
- State per tiket (risiko awal, ekstrem, partial) disimpan di
  GlobalVariable agar restart MT5 tidak menghilangkan konteks R.

Mode manager (inti produk "premium khusus trailing"):
- `InpManagerOnly=true`: tidak entry, hanya mengelola exit.
- Default hanya magic sendiri. `InpManageAllPositions=true` mengelola
  posisi manual/EA lain di simbol yang sama; posisi tanpa SL langsung
  diberi SL pelindung 1 ATR. Peringatan: jangan bareng EA lain yang
  juga modify SL posisi sama (rebutan).

## Matriks backtest VPS (wajib sebelum klaim apa pun)

Portable tester saja, Model=4 real ticks, XAUUSDc M5, deposit
1.000 USC, leverage tester 1:500, `InpStartEnabled=true`, hapus
file `.set` tester sebelum tiap run. Periode OOS 2026.01.01–05.31
dan in-sample 2026.06.01–12.10. Enam run: QUICK/BALANCED/RUNNER ×
2 periode, parameter lain default persis, tidak dituning antar-run.

Catat per run: net USC, PF, equity DD maks %, trade, WR, rata-rata
win/loss (R), trade terburuk. Bandingkan juga vs baseline v1.31
(OOS +48,50 PF 1,59 DD 3,79% 34 trade; in +25,30 PF 1,11 DD 7,32%
78 trade) — trailing harus mengalahkan exit lama, bukan sekadar hijau.

**Gerbang lulus jual/live: PF > 1,3 DAN equity DD < 15% di KEDUA
periode, trade cukup (≥30/periode), tidak flip antar-periode.**
Lulus backtest pun baru lanjut forward demo berdampingan, bukan
langsung live/jual. Gagal = tidak dijual, parameter tidak diutak-atik
mengejar angka (overfit); hipotesis baru = file riset baru.

Catatan jujur: dua periode yang sama sudah dipakai banyak riset
(v2/v3/CHoCH-MSS-IDM) — risiko overfit ke periode ini nyata.
Spread/slippage live bisa lebih buruk dari tester.

## Rencana panel (setelah lulus gate saja)

- Panel Admin: produk "Robot Trailing Premium" terpisah dari Robot
  VIP utama — file EA + panduan pasang (manager-only vs full-auto),
  preset yang lulus gate jadi default terkunci di panduan.
- Halaman member VIP: claim file seperti claim existing, status
  heartbeat bila bridge ditambah, peringatan manage-all dan larangan
  dua EA modify SL yang sama, disclaimer hasil masa lalu.
- Harga/tier: keputusan user setelah ada angka backtest + forward
  demo; jangan jual janji "selalu biru/profit cepat".
- Sebelum gate lulus: panel tidak dibuat, produk tidak diumumkan.
