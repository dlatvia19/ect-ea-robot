import datetime, json
from backtest_replica import *
m1=load_m1(); m5=prepare(resample(m1,5),resample(m1,15))
cache={}
for i in range(120,len(m5)-1):
    b=int(m5.bias.values[i])
    if b!=0: cache[i]=score_at(m5,i,b)
def T(y,mo,d): return int(datetime.datetime(y,mo,d,tzinfo=datetime.timezone.utc).timestamp())
periods={"OOS_JanMei":(T(2026,1,1),T(2026,6,1)),"Train_JunDes":(T(2026,6,1),T(2026,12,19))}
variants={
 "quick_10USC":{"quick_usc":10.0},
 "quick_7.5USC":{"quick_usc":7.5},
 "sl_cap_1.0ATR":{"sl_cap":1.0},
 "sl_0.5ATR":{"sl_mult":0.5},
 "atr_max_1.4":{"atr_max":1.4},
 "sesi_7-17GMT":{"sess_end":17},
 "adx_min_15":{"adx_min":15},
}
out={}
for name,cfg in variants.items():
    cfg=dict(cfg);cfg["score_cache"]=cache
    out[name]={p:run(m5,m1,cfg,*rng) for p,rng in periods.items()}
    print(name,json.dumps(out[name],default=float),flush=True)
json.dump(out,open("hasil_round2.json","w"),indent=1,default=float)
