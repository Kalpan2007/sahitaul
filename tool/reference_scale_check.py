# Reference implementation of the SahiTaul scale check (PRD section 4).
# Run: python3 tool/reference_scale_check.py  -> regenerates test/fixtures/golden_scale_cases.json
# The Dart code in lib/core/scale_check.dart must give the same results.
import json, random
def rnd(x,d): return int(x/d+.5)*d
def check(P,A,G,T,d,rate=None):
    if not(100<=P<=400): return {"error":"PHONE_WEIGHT_OUT_OF_RANGE"}
    if min(A,G,T)<=0: return {"error":"READING_NOT_POSITIVE"}
    added=T-G
    if not(0.5*P<=added<=1.5*P): return {"error":"READINGS_INCONSISTENT"}
    k=added/P; b=A-added
    gd=abs(added-P); od=abs(b); eps=1e-6
    if gd>2*d+eps or od>3*d+eps: s="RED"
    elif gd>d+eps or od>1.5*d+eps: s="YELLOW"
    else: s="GREEN"
    if s=="GREEN": W=G
    elif s=="YELLOW": W=None
    else: W=max(0,G-b) if gd<=d+eps else max(0,(G-b)/k)
    o=None if (rate is None or W is None) else round((G-W)/1000*rate,2)
    W=None if W is None else round(W,1)
    return {"status":s,"k":round(k,4),"b":round(b,2),"estimatedRealWeight":W,"overchargeRupees":o,"largeStepWarning":d>=20 or d/P>0.08}
cases=[]
def add(name,P,A,G,T,d,rate=None): cases.append(dict(name=name,input=dict(P=P,A=A,G=G,T=T,d=d,ratePerKg=rate),expected=check(P,A,G,T,d,rate)))
add("correct scale",210,210,1000,1210,5,40)
add("shows 10% extra",210,230,1100,1330,5,40)
add("always adds 100 g",210,310,1100,1310,5,40)
add("shows 5% less (customer gains)",210,200,950,1150,5,40)
add("rounding only, stays green",210,210,1000,1215,5,40)
add("yellow band, exactly 2 steps off",210,215,1000,1220,5,40)
add("red, 3 steps off",210,210,1000,1225,5,40)
add("10 g step, 10% extra",210,230,1100,1330,10,40)
add("large 20 g step warning",210,220,1000,1220,20,40)
add("no rate given",210,230,1100,1330,5,None)
add("T less than G",210,210,1000,900,5,40)
add("phone weight too small",50,50,1000,1050,5,40)
add("zero reading",210,0,1000,1210,5,40)
json.dump(cases,open("test/fixtures/golden_scale_cases.json","w"),indent=2)
for c in cases: print(c["name"],c["expected"])
# simulation check
random.seed(7)
for nm,k,b in(("correct",1,0),("10%",1.1,0),("+50g",1,50)):
  for d in(5,10):
    c={"RED":0,"YELLOW":0,"GREEN":0}
    for _ in range(20000):
      P=random.uniform(180,230);W=random.uniform(250,3000)
      r=check(P,*[rnd(k*x+b,d) for x in(P,W,W+P)],d); c[r["status"]]+=1
    print(nm,d,c)
