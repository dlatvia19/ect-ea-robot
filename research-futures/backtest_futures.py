"""Backtest signal futures crypto modal Rp100rb (~$6.06 @16.500).
Setup: skor konfluensi /8 v1.31 (BOS, sweep, OB, FVG, volume, POC/VA, S&D, CRT)
+ bias EMA50 TF atas + ADX>=15 + ATR ratio 0.6-1.4 (combo) + Dow veto.
Orderflow proxy: delta taker asli (2*taker_buy - volume) futures Binance Vision;
varian delta wajib searah bias (3 bar terakhir).
Data: klines futures UM 5m BTCUSDT/ETHUSDT Des2025-Nov2026 (arsip Binance Vision,
proxy harga Bitget; bukan data Bitget persis). Intrabar 5m konservatif SL dulu.
Modal 100rb IDR, risiko 1%/trade, leverage maks 5x (notional<=5x ekuitas),
satu posisi per pair, maks 6 trade/hari, stop harian -3%.
Biaya: fee taker 0.06%/sisi + slippage 0.02%/sisi = 0.16% notional roundtrip;
funding 0.01% notional per 8 jam ditahan (asumsi merugikan, konservatif).
SL 0.7ATR diperluas ke swing, cap 1.5ATR; TP 1.43R (varian 2R); BE +0.7R.
Tanpa uang live. Sizing fraksi (cek minimum order exchange terpisah di laporan).
"""
import os, sys, json, math, datetime, zipfile, io, csv
import numpy as np, pandas as pd
sys.path.insert(0, os.path.expanduser("~/workspace/ea-robot/research-v131"))
sys.path.insert(0, os.path.expanduser("~/workspace/ea-robot/research-multipair"))
from backtest_replica import score_at
from backtest_multipair import prepare_gen, resample_gen

BASE = os.path.dirname(os.path.abspath(__file__))
T = lambda y,m,d: int(datetime.datetime(y,m,d,tzinfo=datetime.timezone.utc).timestamp())
PERIODS = {"JanMei2026": (T(2026,1,1), T(2026,6,1)), "JunNov2026": (T(2026,6,1), T(2026,12,1))}
MODAL_IDR = 100_000; KURS = 16_500; MODAL_USD = MODAL_IDR/KURS
FEE_RT = 0.0016          # 0.16% notional roundtrip (fee+slippage)
FUNDING_8H = 0.0001      # 0.01% notional / 8 jam
LEV_MAX = 5.0; RISK = 0.01

def load_fut(sym):
    cache = f"{BASE}/data/{sym}_fut5m.csv"
    if os.path.exists(cache): return pd.read_csv(cache)
    rows = []
    for fn in sorted(os.listdir(f"{BASE}/data")):
        if fn.startswith(f"FUT-{sym}-") and fn.endswith(".zip"):
            z = zipfile.ZipFile(f"{BASE}/data/{fn}")
            for name in z.namelist():
                for r in csv.reader(io.TextIOWrapper(z.open(name))):
                    if r and r[0].isdigit():
                        rows.append({"ts": int(r[0])//1000, "open": float(r[1]), "high": float(r[2]),
                                     "low": float(r[3]), "close": float(r[4]), "volume": float(r[5]),
                                     "taker_buy": float(r[9])})
    df = pd.DataFrame(rows).drop_duplicates("ts").sort_values("ts").reset_index(drop=True)
    df.to_csv(cache, index=False); return df

def add_delta(sig, intra, sig_min):
    # delta 3 bar sinyal terakhir dari bar 5m penyusunnya
    d = (2*intra.taker_buy - intra.volume)
    intra = intra.assign(delta=d)
    g = intra.copy(); g["b"] = (g.ts // (sig_min*60)) * (sig_min*60)
    agg = g.groupby("b").agg(delta=("delta","sum"), vol=("volume","sum"))
    sig = sig.copy()
    sig["delta"] = sig.ts.map(agg.delta).fillna(0.0)
    sig["delta3"] = sig.delta.rolling(3).sum()
    sig["vol3"] = sig.ts.map(agg.vol).rolling(3).sum()
    return sig

def run(sig, intra, bar_sec, cfg, t0, t1):
    bal = MODAL_USD; peak = bal; maxdd = 0.0
    trades = []; pos = None
    day = None; n_today = 0; day_pnl = 0.0; day_bal = bal
    i_ts, i_h, i_l = intra.ts.values, intra.high.values, intra.low.values
    ts = sig.ts.values
    fees = 0.0; funding = 0.0
    for i in range(120, len(sig)-1):
        t = ts[i]
        if t < t0 or t >= t1: continue
        dt = datetime.datetime.fromtimestamp(t, datetime.timezone.utc)
        if dt.date() != day:
            day = dt.date(); n_today = 0; day_pnl = 0.0; day_bal = bal
        # kelola posisi pada bar intra penyusun bar sinyal i
        lo = np.searchsorted(i_ts, t); hi = np.searchsorted(i_ts, t+bar_sec)
        for mi in range(lo, hi):
            if pos is None: break
            d = pos["dir"]
            fav = (i_h[mi]-pos["entry"]) if d>0 else (pos["entry"]-i_l[mi])
            adv = (pos["entry"]-i_l[mi]) if d>0 else (i_h[mi]-pos["entry"])
            exit_px = why = None
            if adv >= abs(pos["entry"]-pos["sl"]):
                exit_px, why = pos["sl"], ("BE" if pos["be"] else "SL")
            elif fav >= abs(pos["tp"]-pos["entry"]):
                exit_px, why = pos["tp"], "TP"
            if exit_px is None:
                if not pos["be"] and fav >= 0.7*pos["risk_dist"]:
                    pos["sl"] = pos["entry"]; pos["be"] = True
                continue
            gross = d*(exit_px-pos["entry"])*pos["qty"]
            fee = cfg.get("fee_rt",FEE_RT)*pos["notional"]
            held8 = max(0, (i_ts[mi]-pos["t_entry"])) // (8*3600)
            fund = FUNDING_8H*pos["notional"]*held8
            pnl = gross - fee - fund
            fees += fee; funding += fund
            bal += pnl; day_pnl += pnl
            trades.append({"t": int(i_ts[mi]), "pnl": pnl, "why": why,
                           "notional": pos["notional"], "lev": pos["notional"]/max(bal-pnl,1e-9)})
            pos = None
            peak = max(peak, bal); maxdd = max(maxdd, (peak-bal)/peak*100 if peak>0 else 0)
        if pos is not None or bal <= 0: continue
        if n_today >= 6 or day_pnl <= -0.03*day_bal: continue
        bias = int(sig.bias.values[i])
        if bias == 0: continue
        if not np.isfinite(sig.adx15.values[i]) or sig.adx15.values[i] < 15: continue
        ratio = sig.atr.values[i]/sig.atr_sma.values[i] if sig.atr_sma.values[i] else 0
        if not (0.6 <= ratio <= 1.4): continue
        dow = int(sig.dow.values[i])
        if dow == -bias: continue
        need = cfg.get("need", 6 + (1 if dow == 0 else 0))
        score, comp = cfg["cache"].get(i, (-1, {}))
        if score < need or comp.get("veto"): continue
        if cfg.get("sweep_req") and not comp.get("sweep"): continue
        if cfg.get("delta_req"):
            d3, v3 = sig.delta3.values[i], sig.vol3.values[i]
            if not np.isfinite(d3) or v3 <= 0 or bias*d3 < 0.05*v3: continue
        entry = sig.open.values[i+1]
        if abs(entry - sig.close.values[i]) > 0.5*sig.atr.values[i]: continue
        a = sig.atr.values[i]; sl_dist = 0.7*a
        for k in range(i-2, max(0, i-20), -1):
            if bias > 0 and sig.sl.values[k]:
                sl_dist = min(max(sl_dist, entry-sig.low.values[k]+0.1*a), 1.5*a); break
            if bias < 0 and sig.sh.values[k]:
                sl_dist = min(max(sl_dist, sig.high.values[k]-entry+0.1*a), 1.5*a); break
        if sl_dist <= 0: continue
        # sizing: risiko 1% termasuk biaya; notional dibatasi leverage 5x
        risk_usd = RISK*bal
        qty = risk_usd/(sl_dist + cfg.get("fee_rt",FEE_RT)*entry)
        notional = qty*entry
        if notional > LEV_MAX*bal:
            notional = LEV_MAX*bal; qty = notional/entry
        pos = {"dir": bias, "entry": entry, "sl": entry-bias*sl_dist,
               "tp": entry+bias*sl_dist*cfg.get("tp_r", 1.43), "qty": qty,
               "notional": notional, "be": False, "risk_dist": sl_dist,
               "t_entry": int(ts[i+1])}
        n_today += 1
    if pos is not None:
        last = sig.close.values[max(0, np.searchsorted(ts, t1)-1)]
        pnl = pos["dir"]*(last-pos["entry"])*pos["qty"] - cfg.get("fee_rt",FEE_RT)*pos["notional"]
        bal += pnl; trades.append({"t": int(t1), "pnl": pnl, "why": "END",
                                   "notional": pos["notional"], "lev": 0})
    wins = [x for x in trades if x["pnl"] > 0]; losses = [x for x in trades if x["pnl"] <= 0]
    pf = sum(x["pnl"] for x in wins)/abs(sum(x["pnl"] for x in losses)) if losses and sum(x["pnl"] for x in losses) else None
    return {"trades": len(trades), "net_idr": round((bal-MODAL_USD)*KURS),
            "net_pct": round((bal/MODAL_USD-1)*100, 2),
            "pf": round(pf, 3) if pf else None,
            "wr_pct": round(100*len(wins)/len(trades), 1) if trades else 0,
            "maxdd_pct": round(maxdd, 2),
            "fees_idr": round(fees*KURS), "funding_idr": round(funding*KURS),
            "avg_notional_usd": round(float(np.mean([x["notional"] for x in trades])), 2) if trades else 0,
            "why": {w: sum(1 for x in trades if x["why"] == w) for w in ["TP","SL","BE","END"]}}

def evaluate(sym, sig_min, bias_min):
    fut = load_fut(sym)
    sig = fut if sig_min == 5 else resample_gen(fut, sig_min, 5)
    bias = resample_gen(fut, bias_min, 5)
    sig = prepare_gen(sig, bias, bias_min*60)
    sig = add_delta(sig, fut, sig_min)
    cache = {i: score_at(sig, i, int(sig.bias.values[i]))
             for i in range(120, len(sig)-1) if int(sig.bias.values[i]) != 0}
    variants = {
        "A_konfluensi_TP1.43": {},
        "B_+delta_orderflow": {"delta_req": True},
        "C_+delta+sweep_wajib": {"delta_req": True, "sweep_req": True},
        "D_konfluensi_TP2R": {"tp_r": 2.0},
        "E_skor>=7_+delta": {"need": 7, "delta_req": True},
        "F_maker_fee0.04_+delta": {"delta_req": True, "fee_rt": 0.0004},
        "G_tanpa_biaya_diagnostik": {"delta_req": True, "fee_rt": 0.0},
    }
    out = {}
    for name, extra in variants.items():
        cfg = {"cache": cache, **extra}
        out[name] = {p: run(sig, fut, sig_min*60, cfg, *rng) for p, rng in PERIODS.items()}
        print(sym, f"M{sig_min}", name, json.dumps(out[name]), flush=True)
    return out

if __name__ == "__main__":
    results = {}
    for sym in ["BTCUSDT", "ETHUSDT"]:
        results[f"{sym}_M5"] = evaluate(sym, 5, 15)
        results[f"{sym}_M15"] = evaluate(sym, 15, 60)
        results[f"{sym}_H1"] = evaluate(sym, 60, 240)
    json.dump(results, open(f"{BASE}/hasil_futures.json", "w"), indent=1)
    print("DONE modal_usd", round(MODAL_USD, 2))
