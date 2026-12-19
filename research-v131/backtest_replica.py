"""Replika Python logika inti EnigmaSMC v1.31 (Scalping XAUUSD) untuk riset.
BUKAN MT5 Strategy Tester real-tick: candle M1 bid Dukascopy -> M5/M15,
entry di open bar M5 berikutnya, SL/TP/BE/quick dicek intrabar M1 (urutan
konservatif: SL dulu bila ambigu dalam 1 menit yang sama).
Biaya: spread+slippage dimodelkan sebagai geser harga entry/exit.
Sizing cent: pnl_USC = lot * gerak_harga * 100 ; risiko target 1% dari
1000 USC, lot dibatasi 0.01..0.30, scale-in lot tetap 0.05 maks 3 entry
hanya bila entry sebelumnya +0.5R, total risiko setup <=3% ekuitas.
"""
import struct, os, datetime, json, math
import numpy as np, pandas as pd

BASE = os.path.dirname(os.path.abspath(__file__))

def load_m1():
    rows = []
    for fn in sorted(os.listdir(f"{BASE}/data")):
        if not fn.endswith(".bin"): continue
        raw = open(f"{BASE}/data/{fn}", "rb").read()
        if len(raw) < 24: continue
        day = datetime.date.fromisoformat(fn[:-4])
        base_ts = int(datetime.datetime(day.year, day.month, day.day,
                        tzinfo=datetime.timezone.utc).timestamp())
        n = len(raw) // 24
        arr = np.frombuffer(raw[:n*24], dtype=">i4").reshape(n, 6)
        # time(sec), open, close, low, high (x1000), volume(float bits)
        vol = np.frombuffer(raw[:n*24], dtype=">f4").reshape(n, 6)[:, 5]
        df = pd.DataFrame({
            "ts": base_ts + arr[:, 0].astype(np.int64),
            "open": arr[:, 1]/1000, "close": arr[:, 2]/1000,
            "low": arr[:, 3]/1000, "high": arr[:, 4]/1000,
            "volume": vol.astype(float)})
        rows.append(df[df.open > 0])
    m1 = pd.concat(rows).sort_values("ts").drop_duplicates("ts").reset_index(drop=True)
    return m1

def resample(m1, minutes):
    g = m1.copy(); g["b"] = (g.ts // (minutes*60)) * (minutes*60)
    out = g.groupby("b").agg(open=("open","first"), high=("high","max"),
        low=("low","min"), close=("close","last"), volume=("volume","sum"),
        n=("ts","count")).reset_index().rename(columns={"b":"ts"})
    return out[out.n >= minutes*0.6].reset_index(drop=True)  # bar cukup utuh

def atr(df, p=14):
    pc = df.close.shift(1)
    tr = pd.concat([df.high-df.low, (df.high-pc).abs(), (df.low-pc).abs()], axis=1).max(axis=1)
    return tr.ewm(alpha=1/p, adjust=False).mean()

def adx(df, p=14):
    up = df.high.diff(); dn = -df.low.diff()
    plus = np.where((up > dn) & (up > 0), up, 0.0)
    minus = np.where((dn > up) & (dn > 0), dn, 0.0)
    pc = df.close.shift(1)
    tr = pd.concat([df.high-df.low, (df.high-pc).abs(), (df.low-pc).abs()], axis=1).max(axis=1)
    atr_ = tr.ewm(alpha=1/p, adjust=False).mean()
    pdi = 100*pd.Series(plus, index=df.index).ewm(alpha=1/p, adjust=False).mean()/atr_
    mdi = 100*pd.Series(minus, index=df.index).ewm(alpha=1/p, adjust=False).mean()/atr_
    dx = 100*(pdi-mdi).abs()/(pdi+mdi).replace(0, np.nan)
    return dx.ewm(alpha=1/p, adjust=False).mean()

def swings(df, left=2, right=2):
    h, l = df.high.values, df.low.values
    sh = np.zeros(len(df), bool); sl = np.zeros(len(df), bool)
    for i in range(left, len(df)-right):
        if h[i] == h[i-left:i+right+1].max() and (h[i-left:i+right+1] == h[i]).sum() == 1: sh[i] = True
        if l[i] == l[i-left:i+right+1].min() and (l[i-left:i+right+1] == l[i]).sum() == 1: sl[i] = True
    return sh, sl

def prepare(m5, m15):
    m5 = m5.copy(); m15 = m15.copy()
    m5["atr"] = atr(m5); m5["atr_sma"] = m5.atr.rolling(50).mean()
    m15["ema50"] = m15.close.ewm(span=50, adjust=False).mean()
    m15["adx"] = adx(m15)
    sh15, sl15 = swings(m15); m15["sh"], m15["sl"] = sh15, sl15
    # bias/adx M15 terakhir yang SUDAH tutup saat bar M5 mulai
    idx = np.searchsorted(m15.ts.values + 900, m5.ts.values, side="right") - 1
    ok = idx >= 0
    m5["bias"] = 0; m5["adx15"] = np.nan; m5["dow"] = 0
    highs = m15.high.values; lows = m15.low.values
    for j in np.where(ok)[0]:
        i = idx[j]
        m5.at[j, "bias"] = 1 if m15.close.values[i] > m15.ema50.values[i] else -1
        m5.at[j, "adx15"] = m15.adx.values[i]
        # Dow: 2 swing high + 2 swing low terakhir (konfirmasi 2 bar)
        sh_idx = [k for k in range(max(0,i-60), i-1) if sh15[k]][-2:]
        sl_idx = [k for k in range(max(0,i-60), i-1) if sl15[k]][-2:]
        if len(sh_idx) == 2 and len(sl_idx) == 2:
            hh, hl = highs[sh_idx[1]] > highs[sh_idx[0]], lows[sl_idx[1]] > lows[sl_idx[0]]
            lh, ll = highs[sh_idx[1]] < highs[sh_idx[0]], lows[sl_idx[1]] < lows[sl_idx[0]]
            m5.at[j, "dow"] = 1 if (hh and hl) else (-1 if (lh and ll) else 0)
    sh5, sl5 = swings(m5); m5["sh"], m5["sl"] = sh5, sl5
    return m5

def score_at(m5, i, direction):
    """Skor /8 mengikuti komponen ComputeScores() v1.31 (bar tertutup i)."""
    c=m5.close.values; h=m5.high.values; l=m5.low.values; o=m5.open.values
    v=m5.volume.values; a=m5.atr.values[i]
    if not np.isfinite(a) or a<=0: return -1, {}
    comp={}
    # swing terakhir (fraktal, mulai 3 bar ke belakang s.d. 60)
    def last_swing(kind, frm=3):
        for k in range(i-frm, max(1,i-60), -1):
            if kind>0 and h[k]>h[k-1] and h[k]>h[k+1] and h[k]>=h[k-2] and h[k]>=h[k+2]: return k,h[k]
            if kind<0 and l[k]<l[k-1] and l[k]<l[k+1] and l[k]<=l[k-2] and l[k]<=l[k+2]: return k,l[k]
        return -1,0.0
    idxH,swingH=last_swing(1); idxL,swingL=last_swing(-1)
    bos=0
    if direction>0 and swingH>0 and any(c[i-j]>swingH for j in range(3)): bos=1
    if direction<0 and swingL>0 and any(c[i-j]<swingL for j in range(3)): bos=1
    comp["bos"]=bos
    sweep=0
    for j in range(4):  # bar penyapu i-j, swing acuan sebelum itu
        k=i-j
        if direction>0:
            _,s=last_swing(-1, frm=j+3)
            if s>0 and l[k]<s-0.1*a and c[k]>s: sweep=1
        else:
            _,s=last_swing(1, frm=j+3)
            if s>0 and h[k]>s+0.1*a and c[k]<s: sweep=1
    comp["sweep"]=sweep
    ob=0
    if bos and direction>0 and idxH>0:
        bos_idx=[i-j for j in (2,1,0) if c[i-j]>swingH]
        if bos_idx:
            for k in range(bos_idx[0]-1, max(0,bos_idx[0]-11), -1):
                if c[k]<o[k]:
                    if any(l[i-j]<=h[k]+0.2*a and l[i-j]>=l[k]-0.2*a for j in range(10)): ob=1
                    break
    if bos and direction<0 and idxL>0:
        bos_idx=[i-j for j in (2,1,0) if c[i-j]<swingL]
        if bos_idx:
            for k in range(bos_idx[0]-1, max(0,bos_idx[0]-11), -1):
                if c[k]>o[k]:
                    if any(h[i-j]>=l[k]-0.2*a and h[i-j]<=h[k]+0.2*a for j in range(10)): ob=1
                    break
    comp["ob"]=ob
    fvg=0
    for j in range(8):  # gap di bar i-j vs i-j-2, belum terisi bar lebih baru
        k=i-j
        if k-2<0: break
        if direction>0 and l[k]>h[k-2] and not any(l[i-x]<=h[k-2] for x in range(j)): fvg=1
        if direction<0 and h[k]<l[k-2] and not any(h[i-x]>=l[k-2] for x in range(j)): fvg=1
    comp["fvg"]=fvg
    vol_ok = v[i] > np.mean(v[i-19:i+1])
    comp["vol"]=1 if vol_ok and ((direction>0 and c[i]>o[i]) or (direction<0 and c[i]<o[i])) else 0
    # Volume profile 100 bar, 20 bin, VA 70% (persis CalcVolumeProfile)
    seg=slice(max(0,i-99),i+1); lo,hi=l[seg].min(),h[seg].max(); poc_pt=0
    if hi>lo and v[seg].sum()>0:
        bins=np.linspace(lo,hi,21); step=(hi-lo)/20
        hist=np.zeros(20)
        for cc,vv in zip(c[seg],v[seg]):
            hist[min(19,max(0,int((cc-lo)/step)))]+=vv
        pb=int(np.argmax(hist)); poc=lo+(pb+0.5)*step
        target=v[seg].sum()*0.70; acc=hist[pb]; up=dn=pb
        while acc<target and (up<19 or dn>0):
            upv=hist[up+1] if up<19 else -1; dnv=hist[dn-1] if dn>0 else -1
            if upv>=dnv: up+=1; acc+=upv
            else: dn-=1; acc+=dnv
        vah=lo+(up+1)*step; val=lo+dn*step
        poc_pt=1 if (direction>0 and val<=c[i]<=poc) or (direction<0 and poc<=c[i]<=vah) else 0
    comp["poc"]=poc_pt
    # S&D scan (ScanSupplyDemandZones aproksimasi setia): base 3 bar, rally,
    # leg-in, departure>=1ATR, segar; at-zone + veto overlap entry-TP
    dem=[]; sup=[]
    for r in range(i, max(4,i-60), -1):  # r = bar rally
        bhi=h[r-3:r].max(); blo=l[r-3:r].min()
        if bhi-blo<=0 or bhi-blo>0.6*a: continue
        if c[r]>o[r] and c[r]>bhi:
            dep=h[r:i+1].max()-bhi
            leg=any(c[k]<blo-a for k in range(r-10,r-3) if k>=0)
            fresh=c[i]>=blo and not any(l[k]<=bhi for k in range(r+1,i))
            if dep>=a and leg and fresh and not any(not(bhi<z[0] or blo>z[1]) for z in dem):
                dem.append((blo,bhi))
        if c[r]<o[r] and c[r]<blo:
            dep=blo-l[r:i+1].min()
            leg=any(c[k]>bhi+a for k in range(r-10,r-3) if k>=0)
            fresh=c[i]<=bhi and not any(h[k]>=blo for k in range(r+1,i))
            if dep>=a and leg and fresh and not any(not(bhi<z[0] or blo>z[1]) for z in sup):
                sup.append((blo,bhi))
    tol=0.2*a; sd=0; veto=0
    tp_approx=c[i]+direction*1.43*0.7*a
    if direction>0:
        sd=1 if any(z[0]-tol<=c[i]<=z[1]+tol for z in dem) else 0
        veto=1 if any(z[1]>c[i] and z[0]<tp_approx for z in sup) else 0
    else:
        sd=1 if any(z[0]-tol<=c[i]<=z[1]+tol for z in sup) else 0
        veto=1 if any(z[0]<c[i] and z[1]>tp_approx for z in dem) else 0
    comp["sd"]=sd; comp["veto"]=veto
    # CRT rejection
    crt=0; seg=slice(max(0,i-9),i)
    ranges=h[seg]-l[seg]
    if len(ranges):
        mk=max(0,i-9)+int(np.argmax(ranges))
        if direction>0 and l[i]<l[mk] and c[i]>l[mk]: crt=1
        if direction<0 and h[i]>h[mk] and c[i]<h[mk]: crt=1
    comp["crt"]=crt
    s=1+bos+sweep+ob+fvg+comp["vol"]+poc_pt+sd
    return min(8,s+crt), comp

def run(m5, m1, cfg, t0, t1):
    cost = cfg.get("cost", 0.30)          # spread+slippage total per roundtrip ($)
    half = cost/2
    bal = 1000.0; peak = bal; maxdd = 0.0
    trades = []; positions = []           # dict dir, entry, sl, tp, lot, be, risk_usc, setup_id
    day = None; trades_today = 0; day_pnl = 0.0; day_start_bal = bal
    setup_seq = 0; cur_setup = None       # (id, dir, entries, risk_total, last_entry, last_sl_dist)
    m1_ts = m1.ts.values; m1_h = m1.high.values; m1_l = m1.low.values; m1_c = m1.close.values
    ts = m5.ts.values
    for i in range(120, len(m5)-1):
        t = ts[i]
        if t < t0 or t >= t1: continue
        dt = datetime.datetime.fromtimestamp(t, datetime.timezone.utc)
        if dt.date() != day:
            day = dt.date(); trades_today = 0; day_pnl = 0.0; day_start_bal = bal
        # --- kelola posisi di menit-menit bar M5 i (entry bar sebelumnya) ---
        lo_i = np.searchsorted(m1_ts, t); hi_i = np.searchsorted(m1_ts, t+300)
        for mi in range(lo_i, hi_i):
            for p in list(positions):
                d = p["dir"]
                fav = (m1_h[mi]-p["entry"]) if d > 0 else (p["entry"]-m1_l[mi])
                adv = (p["entry"]-m1_l[mi]) if d > 0 else (m1_h[mi]-p["entry"])
                exit_px = None; why = None
                sl_dist = abs(p["entry"]-p["sl"])
                if adv >= sl_dist:  # SL dulu (konservatif)
                    exit_px = p["sl"] - d*half; why = "BE" if p["be"] else "SL"
                elif cfg.get("quick", True) and fav*p["lot"]*100 >= cfg.get("quick_usc",5.0) and \
                        fav < abs(p["tp"]-p["entry"]):
                    exit_px = p["entry"] + d*(cfg.get("quick_usc",5.0)/(p["lot"]*100)) - d*half; why = "QUICK"
                elif fav >= abs(p["tp"]-p["entry"]):
                    exit_px = p["tp"] - d*half; why = "TP"
                if exit_px is None:
                    if cfg.get("be", True) and not p["be"] and fav >= 0.7*p["risk_dist"]:
                        p["sl"] = p["entry"]; p["be"] = True
                    continue
                pnl = d*(exit_px-p["entry"])*p["lot"]*100
                bal += pnl; day_pnl += pnl
                trades.append({"t": int(m1_ts[mi]), "dir": d, "pnl": pnl, "why": why,
                               "lot": p["lot"], "setup": p["setup"]})
                positions.remove(p)
                if cur_setup and cur_setup["id"] == p["setup"] and \
                   not any(q["setup"] == p["setup"] for q in positions):
                    cur_setup = None
            peak = max(peak, bal); maxdd = max(maxdd, (peak-bal)/peak*100 if peak > 0 else 0)
        # --- sinyal dari bar tertutup i, entry open i+1 ---
        if trades_today >= cfg.get("max_trades", 10): continue
        if day_pnl <= -0.03*day_start_bal: continue
        hour = dt.hour
        if not (cfg.get("sess_start", 7) <= hour < cfg.get("sess_end", 20)): continue
        bias = int(m5.bias.values[i])
        if bias == 0: continue
        if not np.isfinite(m5.adx15.values[i]) or m5.adx15.values[i] < cfg.get("adx_min", 20): continue
        ratio = m5.atr.values[i]/m5.atr_sma.values[i] if m5.atr_sma.values[i] else 0
        if not (cfg.get("atr_min",0.6) <= ratio <= cfg.get("atr_max",1.8)): continue
        dow = int(m5.dow.values[i])
        if cfg.get("dow", True) and dow == -bias: continue
        need = cfg.get("min_score", 6) + (1 if cfg.get("dow", True) and dow == 0 else 0)
        if "score_cache" in cfg and i in cfg["score_cache"]:
            score, comp = cfg["score_cache"][i]
        else:
            score, comp = score_at(m5, i, bias)
        if score < need or comp.get("veto"): continue
        # no-chase aproksimasi: entry open i+1 vs close i
        entry_raw = m5.open.values[i+1]
        if abs(entry_raw - m5.close.values[i]) > 0.5*m5.atr.values[i]: continue
        a = m5.atr.values[i]
        sl_dist = min(max(cfg.get("sl_mult",0.7)*a, 0.35), cfg.get("sl_cap",1.5)*a)
        # struktur: swing lawan terdekat melebarkan SL s.d. cap
        for k in range(i-2, max(0, i-20), -1):
            if bias > 0 and m5.sl.values[k]:
                sl_dist = min(max(sl_dist, entry_raw-m5.low.values[k]+0.1*a), cfg.get("sl_cap",1.5)*a); break
            if bias < 0 and m5.sh.values[k]:
                sl_dist = min(max(sl_dist, m5.high.values[k]-entry_raw+0.1*a), cfg.get("sl_cap",1.5)*a); break
        entry = entry_raw + bias*half
        tp_dist = sl_dist*cfg.get("rr", 1.43)
        # scale-in / posisi baru
        same = [p for p in positions if p["dir"] == bias]
        if positions and not same: continue
        if same:
            if not cfg.get("scale_in", True): continue
            if cur_setup is None or cur_setup["entries"] >= 3: continue
            last = same[-1]
            if bias*(entry_raw-last["entry"]) < 0.5*last["risk_dist"]: continue
            lot = 0.05
            risk = lot*sl_dist*100
            if cur_setup["risk"] + risk > 0.03*bal: continue
            cur_setup["entries"] += 1; cur_setup["risk"] += risk
            sid = cur_setup["id"]
        else:
            if positions: continue
            lot = min(max(math.floor((0.01*bal)/(sl_dist*100)/0.01)*0.01, 0.01), 0.30)
            risk = lot*sl_dist*100
            setup_seq += 1; sid = setup_seq
            cur_setup = {"id": sid, "entries": 1, "risk": risk}
        positions.append({"dir": bias, "entry": entry, "sl": entry-bias*sl_dist,
                          "tp": entry+bias*tp_dist, "lot": lot, "be": False,
                          "risk_dist": sl_dist, "setup": sid})
        trades_today += 1
    # tutup sisa di harga terakhir periode
    last_px = m5.close.values[np.searchsorted(ts, t1)-1]
    for p in positions:
        pnl = p["dir"]*(last_px-p["dir"]*half-p["entry"])*p["lot"]*100
        bal += pnl; trades.append({"t": int(t1), "dir": p["dir"], "pnl": pnl,
                                   "why": "END", "lot": p["lot"], "setup": p["setup"]})
    wins = [x for x in trades if x["pnl"] > 0]; losses = [x for x in trades if x["pnl"] <= 0]
    pf = sum(x["pnl"] for x in wins)/abs(sum(x["pnl"] for x in losses)) if losses and sum(x["pnl"] for x in losses) else float("inf")
    return {"trades": len(trades), "net_usc": round(bal-1000, 2),
            "pf": round(pf, 3) if pf != float("inf") else None,
            "wr_pct": round(100*len(wins)/len(trades), 1) if trades else 0,
            "maxdd_pct": round(maxdd, 2),
            "avg_win": round(np.mean([x["pnl"] for x in wins]), 2) if wins else 0,
            "avg_loss": round(np.mean([x["pnl"] for x in losses]), 2) if losses else 0,
            "why": {w: sum(1 for x in trades if x["why"] == w) for w in
                    ["TP","SL","BE","QUICK","END"]}}

if __name__ == "__main__":
    m1 = load_m1()
    print("M1 bars", len(m1), datetime.datetime.fromtimestamp(m1.ts.iloc[0], datetime.timezone.utc),
          datetime.datetime.fromtimestamp(m1.ts.iloc[-1], datetime.timezone.utc),
          "price range", m1.close.min(), m1.close.max())
    m5 = prepare(resample(m1, 5), resample(m1, 15))
    def T(y, mo, d): return int(datetime.datetime(y, mo, d, tzinfo=datetime.timezone.utc).timestamp())
    periods = {"OOS_JanMei": (T(2026,1,1), T(2026,6,1)),
               "Train_JunDes": (T(2026,6,1), T(2026,12,19))}
    variants = {
        "baseline_v131": {},
        "sesi_12-20GMT": {"sess_start": 12},
        "skor_min_7": {"min_score": 7},
        "adx_min_25": {"adx_min": 25},
        "quick_OFF": {"quick": False},
        "scalein_OFF": {"scale_in": False},
        "dow_OFF": {"dow": False},
        "rr_2.0": {"rr": 2.0},
        "be_OFF": {"be": False},
    }
    # cache skor sekali (arah=bias) untuk semua varian
    cache = {}
    for i in range(120, len(m5)-1):
        b = int(m5.bias.values[i])
        if b != 0: cache[i] = score_at(m5, i, b)
    print("score cache", len(cache))
    out = {}
    for name, cfg in variants.items():
        cfg = dict(cfg); cfg["score_cache"] = cache
        out[name] = {p: run(m5, m1, cfg, *rng) for p, rng in periods.items()}
        print(name, json.dumps(out[name]))
    # sensitivitas biaya baseline
    for c in (0.20, 0.40):
        r = {p: run(m5, m1, {"cost": c, "score_cache": cache}, *rng) for p, rng in periods.items()}
        out[f"baseline_cost_{c}"] = r; print(f"baseline_cost_{c}", json.dumps(r))
    json.dump(out, open(f"{BASE}/hasil_replika.json", "w"), indent=1)
