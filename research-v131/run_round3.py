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
 "atr1.4+quick7.5":{"atr_max":1.4,"quick_usc":7.5},
 "atr1.4+slcap1.0":{"atr_max":1.4,"sl_cap":1.0},
 "atr1.4+adx15":{"atr_max":1.4,"adx_min":15},
 "atr1.4+quick7.5+slcap1.0":{"atr_max":1.4,"quick_usc":7.5,"sl_cap":1.0},
 "atr1.4+quick7.5+adx15":{"atr_max":1.4,"quick_usc":7.5,"adx_min":15},
 "semua4":{"atr_max":1.4,"quick_usc":7.5,"sl_cap":1.0,"adx_min":15},
}
out={}
for name,cfg in variants.items():
    cfg=dict(cfg);cfg["score_cache"]=cache
    out[name]={p:run(m5,m1,cfg,*rng) for p,rng in periods.items()}
    print(name,json.dumps(out[name],default=float),flush=True)
json.dump(out,open("hasil_round3.json","w"),indent=1,default=float)
