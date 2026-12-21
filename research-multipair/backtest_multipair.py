"""Riset multi-pair logika v1.31 (skor /8 incl. sweep/OB/FVG/POC/S&D/CRT,
bias EMA50 TF atas, ADX, ATR ratio, Dow, SL 0.7ATR cap1.5, TP1.43R, BE+0.7R,
quick, scale-in, risiko 1% dari 1000 USC, lot min 0.01 maks 0.30).
XAUUSD: M1 Dukascopy cache lama (replika persis riset v1.31).
BTCUSD: klines 5m Binance BTCUSDT (intrabar konservatif SL dulu di bar 5m).
EURUSD/GBPUSD/USDJPY/NASDAQ(NQ=F): H1 Yahoo setahun, bias H4 — ADAPTASI
timeframe, bukan scalping M5 yang sama; volume forex Yahoo=0 -> volume=1
konstan (komponen vol/POC jadi densitas harga, keterbatasan dicatat).
Biaya roundtrip realistis per pair dalam satuan harga. Tanpa uang live.
"""
import os, sys, json, math, datetime, urllib.request
import numpy as np, pandas as pd
sys.path.insert(0, os.path.expanduser("~/workspace/ea-robot/research-v131"))
from backtest_replica import load_m1, resample, atr, adx, swings, score_at

BASE = os.path.dirname(os.path.abspath(__file__))
T = lambda y, m, d: int(datetime.datetime(y, m, d, tzinfo=datetime.timezone.utc).timestamp())
PERIODS = {"JanMei": (T(2026,1,1), T(2026,6,1)), "JunDes": (T(2026,6,1), T(2026,12,19))}

def prepare_gen(sig, bias_df, bias_sec):
    sig = sig.copy(); b = bias_df.copy()
    sig["atr"] = atr(sig); sig["atr_sma"] = sig.atr.rolling(50).mean()
    b["ema50"] = b.close.ewm(span=50, adjust=False).mean(); b["adx"] = adx(b)
    shb, slb = swings(b)
    idx = np.searchsorted(b.ts.values + bias_sec, sig.ts.values, side="right") - 1
    sig["bias"] = 0; sig["adx15"] = np.nan; sig["dow"] = 0
    highs, lows = b.high.values, b.low.values
    for j in np.where(idx >= 0)[0]:
        i = idx[j]
        sig.at[j, "bias"] = 1 if b.close.values[i] > b.ema50.values[i] else -1
        sig.at[j, "adx15"] = b.adx.values[i]
        sh_idx = [k for k in range(max(0,i-60), i-1) if shb[k]][-2:]
        sl_idx = [k for k in range(max(0,i-60), i-1) if slb[k]][-2:]
        if len(sh_idx) == 2 and len(sl_idx) == 2:
            hh, hl = highs[sh_idx[1]] > highs[sh_idx[0]], lows[sl_idx[1]] > lows[sl_idx[0]]
            lh, ll = highs[sh_idx[1]] < highs[sh_idx[0]], lows[sl_idx[1]] < lows[sl_idx[0]]
            sig.at[j, "dow"] = 1 if (hh and hl) else (-1 if (lh and ll) else 0)
    sh, sl = swings(sig); sig["sh"], sig["sl"] = sh, sl
    return sig

def run_gen(sig, intra, bar_sec, cfg, t0, t1):
    cost = cfg["cost"]; half = cost/2; V = cfg["V"]
    bal = 1000.0; peak = bal; maxdd = 0.0
    trades = []; positions = []
    day = None; trades_today = 0; day_pnl = 0.0; day_start_bal = bal
    setup_seq = 0; cur_setup = None
    i_ts = intra.ts.values; i_h = intra.high.values; i_l = intra.low.values
    ts = sig.ts.values
    for i in range(120, len(sig)-1):
        t = ts[i]
        if t < t0 or t >= t1: continue
        dt = datetime.datetime.fromtimestamp(t, datetime.timezone.utc)
        if dt.date() != day:
            day = dt.date(); trades_today = 0; day_pnl = 0.0; day_start_bal = bal
        lo_i = np.searchsorted(i_ts, t); hi_i = np.searchsorted(i_ts, t+bar_sec)
        for mi in range(lo_i, hi_i):
            for p in list(positions):
                d = p["dir"]
                fav = (i_h[mi]-p["entry"]) if d > 0 else (p["entry"]-i_l[mi])
                adv = (p["entry"]-i_l[mi]) if d > 0 else (i_h[mi]-p["entry"])
                exit_px = None; why = None
                if adv >= abs(p["entry"]-p["sl"]):
                    exit_px = p["sl"] - d*half; why = "BE" if p["be"] else "SL"
                elif fav*p["lot"]*V >= (cfg["quick_r"]*p["risk_dist"]*p["lot"]*V if "quick_r" in cfg else cfg.get("quick_usc", 5.0)) and fav < abs(p["tp"]-p["entry"]):
                    q_usc = cfg["quick_r"]*p["risk_dist"]*p["lot"]*V if "quick_r" in cfg else cfg.get("quick_usc",5.0)
                    exit_px = p["entry"] + d*(q_usc/(p["lot"]*V)) - d*half; why = "QUICK"
                elif fav >= abs(p["tp"]-p["entry"]):
                    exit_px = p["tp"] - d*half; why = "TP"
                if exit_px is None:
                    if not p["be"] and fav >= 0.7*p["risk_dist"]:
                        p["sl"] = p["entry"]; p["be"] = True
                    continue
                pnl = d*(exit_px-p["entry"])*p["lot"]*V
                bal += pnl; day_pnl += pnl
                trades.append({"t": int(i_ts[mi]), "pnl": pnl, "why": why, "lot": p["lot"]})
                positions.remove(p)
                if cur_setup and not any(q["setup"] == p["setup"] for q in positions):
                    cur_setup = None
            peak = max(peak, bal); maxdd = max(maxdd, (peak-bal)/peak*100 if peak > 0 else 0)
        if trades_today >= 10 or day_pnl <= -0.03*day_start_bal: continue
        if not (7 <= dt.hour < 20): continue
        bias = int(sig.bias.values[i])
        if bias == 0: continue
        if not np.isfinite(sig.adx15.values[i]) or sig.adx15.values[i] < cfg.get("adx_min", 20): continue
        ratio = sig.atr.values[i]/sig.atr_sma.values[i] if sig.atr_sma.values[i] else 0
        if not (0.6 <= ratio <= cfg.get("atr_max", 1.8)): continue
        dow = int(sig.dow.values[i])
        if dow == -bias: continue
        need = 6 + (1 if dow == 0 else 0)
        score, comp = cfg["score_cache"].get(i, (-1, {}))
        if score < need or comp.get("veto"): continue
        entry_raw = sig.open.values[i+1]
        if abs(entry_raw - sig.close.values[i]) > 0.5*sig.atr.values[i]: continue
        a = sig.atr.values[i]
        sl_dist = min(0.7*a, 1.5*a)
        for k in range(i-2, max(0, i-20), -1):
            if bias > 0 and sig.sl.values[k]:
                sl_dist = min(max(sl_dist, entry_raw-sig.low.values[k]+0.1*a), 1.5*a); break
            if bias < 0 and sig.sh.values[k]:
                sl_dist = min(max(sl_dist, sig.high.values[k]-entry_raw+0.1*a), 1.5*a); break
        if sl_dist <= 0: continue
        entry = entry_raw + bias*half; tp_dist = sl_dist*1.43
        same = [p for p in positions if p["dir"] == bias]
        if positions and not same: continue
        if same:
            if cur_setup is None or cur_setup["entries"] >= 3: continue
            if bias*(entry_raw-same[-1]["entry"]) < 0.5*same[-1]["risk_dist"]: continue
            lot = 0.05; risk = lot*sl_dist*V
            if cur_setup["risk"] + risk > 0.03*bal: continue
            cur_setup["entries"] += 1; cur_setup["risk"] += risk; sid = cur_setup["id"]
        else:
            if positions: continue
            lot = min(max(math.floor((0.01*bal)/(sl_dist*V)/0.01)*0.01, cfg.get("lot_min",0.01)), 0.30) if cfg.get("lot_min",0.01)>=0.01 else min((0.01*bal)/(sl_dist*V), 0.30)
            setup_seq += 1; sid = setup_seq
            cur_setup = {"id": sid, "entries": 1, "risk": lot*sl_dist*V}
        positions.append({"dir": bias, "entry": entry, "sl": entry-bias*sl_dist,
                          "tp": entry+bias*tp_dist, "lot": lot, "be": False,
                          "risk_dist": sl_dist, "setup": sid})
        trades_today += 1
    last_px = sig.close.values[max(0, np.searchsorted(ts, t1)-1)]
    for p in positions:
        pnl = p["dir"]*(last_px-p["dir"]*half-p["entry"])*p["lot"]*V
        bal += pnl; trades.append({"t": int(t1), "pnl": pnl, "why": "END", "lot": p["lot"]})
    wins = [x for x in trades if x["pnl"] > 0]; losses = [x for x in trades if x["pnl"] <= 0]
    pf = sum(x["pnl"] for x in wins)/abs(sum(x["pnl"] for x in losses)) if losses and sum(x["pnl"] for x in losses) else float("inf")
    return {"trades": len(trades), "net_usc": round(bal-1000, 2),
            "pf": round(pf, 3) if pf != float("inf") else None,
            "wr_pct": round(100*len(wins)/len(trades), 1) if trades else 0,
            "maxdd_pct": round(maxdd, 2),
            "avg_lot": round(float(np.mean([x["lot"] for x in trades])), 3) if trades else 0,
            "why": {w: sum(1 for x in trades if x["why"] == w) for w in ["TP","SL","BE","QUICK","END"]}}

def yahoo_h1(sym):
    cache = f"{BASE}/data/{sym.replace('=','_').replace('%','')}_h1.csv"
    if os.path.exists(cache): return pd.read_csv(cache)
    u = (f"https://query1.finance.yahoo.com/v8/finance/chart/{sym}"
         f"?interval=1h&period1={T(2025,12,1)}&period2={T(2026,12,19)}")
    req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"})
    d = json.load(urllib.request.urlopen(req, timeout=30)); r = d["chart"]["result"][0]
    q = r["indicators"]["quote"][0]
    df = pd.DataFrame({"ts": r["timestamp"], "open": q["open"], "high": q["high"],
                       "low": q["low"], "close": q["close"],
                       "volume": [v or 0 for v in q["volume"]]}).dropna()
    df = df[df.open > 0].sort_values("ts").drop_duplicates("ts").reset_index(drop=True)
    if (df.volume <= 0).all(): df["volume"] = 1.0
    df.to_csv(cache, index=False); return df

def binance_5m():
    cache = f"{BASE}/data/BTCUSDT_5m.csv"
    if os.path.exists(cache): return pd.read_csv(cache)
    import io, zipfile, csv
    rows = []
    months = [(2025,12)] + [(2026,m) for m in range(1,12)]
    for y, m in months:
        u = f"https://data.binance.vision/data/spot/monthly/klines/BTCUSDT/5m/BTCUSDT-5m-{y}-{m:02d}.zip"
        req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"})
        raw = urllib.request.urlopen(req, timeout=60).read()
        z = zipfile.ZipFile(io.BytesIO(raw))
        for name in z.namelist():
            for r in csv.reader(io.TextIOWrapper(z.open(name))):
                if r and r[0].isdigit(): rows.append(r)
    for d_ in range(1, 19):
        u = f"https://data.binance.vision/data/spot/daily/klines/BTCUSDT/5m/BTCUSDT-5m-2026-12-{d_:02d}.zip"
        try:
            req = urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"})
            raw = urllib.request.urlopen(req, timeout=60).read()
        except Exception:
            continue
        z = zipfile.ZipFile(io.BytesIO(raw))
        for name in z.namelist():
            for r in csv.reader(io.TextIOWrapper(z.open(name))):
                if r and r[0].isdigit(): rows.append(r)
    # timestamp arsip = mikrodetik -> ms
    rows = [[int(r[0])//1000 if int(r[0]) > 10**14 else int(r[0])] + list(r[1:]) for r in rows]
    df = pd.DataFrame([{"ts": r[0]//1000, "open": float(r[1]), "high": float(r[2]),
                        "low": float(r[3]), "close": float(r[4]), "volume": float(r[5])}
                       for r in rows]).drop_duplicates("ts").reset_index(drop=True)
    df.to_csv(cache, index=False); return df

def resample_gen(df, minutes, sig_minutes):
    g = df.copy(); g["b"] = (g.ts // (minutes*60)) * (minutes*60)
    out = g.groupby("b").agg(open=("open","first"), high=("high","max"),
        low=("low","min"), close=("close","last"), volume=("volume","sum"),
        n=("ts","count")).reset_index().rename(columns={"b":"ts"})
    return out[out.n >= (minutes//sig_minutes)*0.6].reset_index(drop=True)

def evaluate(name, sig, intra, bar_sec, cost, V):
    cache = {}
    for i in range(120, len(sig)-1):
        b = int(sig.bias.values[i])
        if b != 0: cache[i] = score_at(sig, i, b)
    out = {}
    for label, extra in [("baseline_v131", {}),
                         ("combo_ATR1.4_Quick7.5_ADX15", {"atr_max": 1.4, "quick_usc": 7.5, "adx_min": 15}),
                         ("combo_normalized_lotfraksi_quick0.5R", {"atr_max": 1.4, "adx_min": 15, "lot_min": 0.0001, "quick_r": 0.5})]:
        cfg = {"cost": cost, "V": V, "score_cache": cache, **extra}
        out[label] = {p: run_gen(sig, intra, bar_sec, cfg, *rng) for p, rng in PERIODS.items()}
    print(name, "bars", len(sig), json.dumps(out), flush=True)
    return out

if __name__ == "__main__":
    results = {}
    m1 = load_m1()
    sig = prepare_gen(resample(m1, 5), resample(m1, 15), 900)
    results["XAUUSD_M5"] = evaluate("XAUUSD_M5", sig, m1, 300, 0.30, 100)
    btc = binance_5m()
    sig = prepare_gen(btc, resample_gen(btc, 15, 5), 900)
    results["BTCUSD_M5"] = evaluate("BTCUSD_M5", sig, btc, 300, 30.0, 100)
    for name, sym, cost, V in [("EURUSD_H1", "EURUSD=X", 0.00012, 100000),
                               ("GBPUSD_H1", "GBPUSD=X", 0.00018, 100000),
                               ("USDJPY_H1", "USDJPY=X", 0.018, 650),
                               ("NASDAQ_NQ_H1", "NQ=F", 2.0, 100)]:
        h1 = yahoo_h1(sym)
        sig = prepare_gen(h1, resample_gen(h1, 240, 60), 14400)
        results[name] = evaluate(name, sig, h1, 3600, cost, V)
    json.dump(results, open(f"{BASE}/hasil_multipair.json", "w"), indent=1)
    print("DONE")
