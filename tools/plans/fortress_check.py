# Checks and writes the map of "fortress" (used by fortress.py; --draw makes a picture, fort.png)
import json, math, os, sys
import fortress_ground as G
RAD={"hedgehog":0.8,"teeth":3.0,"wire":3.1,"block":1.25,"crates_big":1.7,"barrier":1.5,"flatbed":4.2,"van":2.5,"tractor":2.8,"forklift":1.6,"tyres":1.0,"drumstack":1.1,"generator":1.9,"cable_drum":1.0,"missiles":2.9,"transformer":1.5,"fan":1.6,"tank_round":1.9,"crates":1.1,"speaker":0.2,"flagpole":0.2,"scope":0.2,"windsock":0.2,"vent":0.0,"padlight":0.0}
LONG={"teeth":(2.9,0.6),"wire":(3.0,0.5),"block":(1.2,0.45),"barrier":(1.5,0.3),"flatbed":(1.3,4.2),"van":(1.0,2.4),"tractor":(1.2,2.7),"forklift":(0.7,2.0),"generator":(0.95,1.7),"missiles":(1.1,2.6),"transformer":(1.3,0.95),"crates_big":(1.72,0.65),"fan":(1.5,1.5),"cable_drum":(0.65,0.8)}
def setup(P):
    I=P["island"]
    G.PAD=tuple(I["pad"]);G.PROF=I["hill"];G.COAST=[tuple(p) for p in I["coast"]];G.VOL=tuple(I["volcano"]);G.ROADP=I["road"]
    G.WAYS=[[tuple(q) for q in r["pts"]] for r in I["roads"]]
    G.ROADS=G.road_tables()
def area_at(P,x,y):
    best=None
    for a in P["areas"]:
        r=a["rect"]
        if r[0]<=x<=r[0]+r[2] and r[1]<=y<=r[1]+r[3]: best=a
    return best
def ground(P,x,y):
    a=area_at(P,x,y)
    if a:
        h=a["h"]
        if isinstance(h,list):
            r=a["rect"];return h[0]+(h[1]-h[0])*(y-r[1])/r[3]
        return h
    return raw(P,x,y)
def raw(P,x,y):
    B=P["island"]["beach"]
    if B[0]-7<x<B[1]+7 and y<57:
        b=max(min(B[4],(y-B[2])*B[3]),-7)
        for f in P["island"]["flats"]:
            fx=max(f[0]-x,0,x-f[0]-f[2]);fy=max(f[1]-y,0,y-f[1]-f[3])
            b=f[4]+(b-f[4])*G.smooth(0.6,4.0,math.hypot(fx,fy))
        return b
    return G.raw(x,y)
def box(o,yaw,hx,hy):
    c,s=math.cos(yaw),math.sin(yaw)
    return [(o[0]+a*hx*c-b*hy*s,o[1]+a*hx*s+b*hy*c) for a,b in((-1,-1),(1,-1),(1,1),(-1,1))]
def finish(P):
    setup(P)
    bad=[]
    H=P["buildings"]
    def in_house(x,y,g=0.0):
        for b in H:
            if b[1]-g<x<b[1]+b[3]+g and b[2]-g<y<b[2]+b[4]+g: return b[0]
    # the waves from two of the roads
    for k,s,nm in ((2,62,"west"),(4,60,"east")):
        r=G.ROADS[k];L=r[-1][3];t=L-s
        for i in range(1,len(r)):
            if r[i][3]>=t:
                f=(t-r[i-1][3])/(r[i][3]-r[i-1][3]);p=(r[i-1][0]+(r[i][0]-r[i-1][0])*f,r[i-1][1]+(r[i][1]-r[i-1][1])*f);break
        P["waves"][nm]["from"]=[round(p[0],1),round(p[1],1)]
    items=[]
    for t in P["things"]:
        k=t[0];yaw=math.radians(t[3]) if len(t)>3 else 0
        hx,hy=LONG.get(k,(RAD.get(k,1),RAD.get(k,1)))
        items.append((k,t[1],t[2],box((t[1],t[2]),yaw,hx,hy),RAD.get(k,1)))
    for s in P["sandbags"]: items.append(("sandbags",s[0],s[1],box((s[0],s[1]),math.radians(s[2]),2.0,0.35),2.0))
    for d in P["drums"]: items.append(("drum",d[0],d[1],box(d,0,0.32,0.32),0.35))
    for r in P["rocks"]: items.append(("rock",r[0],r[1],box(r,0,r[2]*0.85,r[2]*0.85),r[2]))
    for l in P["lamps"]:
        if l[0] in("flood","post"): items.append(("lamp",l[1],l[2],box((l[1],l[2]),0,0.32,0.32),0.3))
    for m in P["mounts"]: items.append(("mount",m[0],m[1],box(m,0,0.8,0.8),0.9))
    for m in P["aa"]:
        items.append(("aa",m[0],m[1],box(m,0,3.2,3.2),3.3))
    for e in P["pipes3"]:
        pts=e[2:]
        for a,b in zip(pts,pts[1:]):
            ln=math.dist(a,b);fl=math.dist(a[:2],b[:2])
            if fl<0.9*ln: continue
            for q in range(int(ln/3.4)):
                f=(q+.5)*3.4/ln;x=a[0]+(b[0]-a[0])*f;y=a[1]+(b[1]-a[1])*f;z=a[2]+(b[2]-a[2])*f
                if 0.2<z-e[0]-ground(P,x,y) and z-ground(P,x,y)<6 and not in_house(x,y): items.append(("pipe's foot",round(x,1),round(y,1),box((x,y),0,0.1,0.1),0.1))
            if not in_house(*a[:2]) and a[2]-e[0]-ground(P,a[0],a[1])<1.9 and ln>1: print("low pipe",a,b)
    # every door has to have room in front of it
    for h_ in H:
        nu=max(2,round(h_[3]/3.25));nv=max(2,round(h_[4]/3.25));n=0
        for o in h_[7].get("open",[]):
            if o[3] not in("door","wide","gate") or o[0]!=0: continue
            n+=1
            if o[1] in "SN": q=(h_[1]+(o[2]%nu+.5)*h_[3]/nu, h_[2]-0.8 if o[1]=="S" else h_[2]+h_[4]+0.8)
            else: q=(h_[1]-0.8 if o[1]=="W" else h_[1]+h_[3]+0.8, h_[2]+(o[2]%nv+.5)*h_[4]/nv)
            for b in items:
                if b[0] in("padlight","vent"): continue
                if pd(q,b[3])<0.8: bad.append("%s's %s door at %.1f,%.1f: %s %s,%s is %.2f away"%(h_[0],o[1],q[0],q[1],b[0],b[1],b[2],pd(q,b[3])))
            z=ground(P,h_[1]+h_[3]/2,h_[2]-0.4)
            if abs(ground(P,*q)-z)>0.12: bad.append("%s's %s door at %.1f,%.1f: the ground is %.2f, the floor %.2f"%(h_[0],o[1],q[0],q[1],ground(P,*q),z))
        if n<2: bad.append("%s has %d doors"%(h_[0],n))
    for i,b in enumerate(items):
        if b[0] in("padlight","vent"): continue
        for x,y in b[3]:
            n=in_house(x,y,0.05)
            if n: bad.append("%s at %s,%s stands in %s"%(b[0],b[1],b[2],n))
        a0=ground(P,b[1],b[2])
        for x,y in b[3]:
            if abs(ground(P,x,y)-a0)>(0.5 if b[0] in("teeth","wire","rock","hedgehog","drum","sandbags","barrier") else 0.3): bad.append("%s at %s,%s: the ground isn't level (%.2f, %.2f)"%(b[0],b[1],b[2],a0,ground(P,x,y)));break
        for c in items[i+1:]:
            if c[0] in("padlight","vent"): continue
            if overlap(b[3],c[3]): bad.append("%s %s,%s touches %s %s,%s"%(b[0],b[1],b[2],c[0],c[1],c[2]))
    def clear(nm,x,y,r):
        n=in_house(x,y,r)
        if n: bad.append("%s at %.1f,%.1f is within %.1f of %s"%(nm,x,y,r,n))
        for b in items:
            if b[0] in("padlight","vent"): continue
            if pd((x,y),b[3])<r: bad.append("%s at %.1f,%.1f is %.2f from %s %s,%s"%(nm,x,y,pd((x,y),b[3]),b[0],b[1],b[2]))
    for k,v in P["spots"].items():
        for p in (v if isinstance(v[0],list) else [v]):
            clear("spot "+k,p[0],p[1],6.0 if k=="pickup" else (1.5 if k in("lotus","duchess") else 0.7))
    for k,v in P["guards"].items():
        for p in v:
            if len(p)==2: clear("guard "+k,p[0],p[1],0.5)
    for k,v in P["waves"].items(): clear("wave "+k,v["from"][0],v["from"][1],2.5)
    for i,p in enumerate(P["route"]): clear("route %d"%i,p[0],p[1],0.5)
    for s in P["steps"]: clear("step",s["at"][0],s["at"][1],0.6)
    # a clear way for elephants, and room to charge
    way=[P["spots"]["lotus"],[128,51],[128,60]]+P["big_way"]
    for a,b in zip(way,way[1:]): lane(P,items,H,a,b,2.0,"the elephants' way",bad)
    way=[[192,51],[192,58]]+P["big_way"][:2]
    for a,b in zip(way,way[1:]): lane(P,items,H,a,b,2.0,"the elephants' way from the east",bad)
    for w in P["weak"]:
        lane(P,items,H,[w["at"][0],w["at"][1]-2.3],[w["at"][0],w["at"][1]-14.3],1.2,"room to charge at "+w["id"],bad)
        lane(P,items,H,[w["at"][0],w["at"][1]+1.2],[w["at"][0],w["at"][1]+7],2.4,"behind "+w["id"],bad)
    for a in P["areas"]:
        r=a["rect"]
        for v in r[:4]:
            if abs(v/2-round(v/2))>1e-6 and a["rect"][0] in(92,116): bad.append("odd area "+str(r))
    # roads: off the terraces, not too steep, close to the bombs' line
    for k,t in enumerate(G.ROADS):
        L=t[-1][3];w=G.WAYS[k];n=len(w);a=w[3];b=(w[-1][0]*.25+w[-2][0]*.75,w[-1][1]*.25+w[-2][1]*.75);off=0
        for i in range(1,len(t)):
            m=max(1,int((t[i][3]-t[i-1][3])/2))
            for q in range(m+1):
                f=q/m;x=t[i-1][0]+(t[i][0]-t[i-1][0])*f;y=t[i-1][1]+(t[i][1]-t[i-1][1])*f;s=t[i-1][3]+(t[i][3]-t[i-1][3])*f
                dx,dy=t[i][0]-t[i-1][0],t[i][1]-t[i-1][1];l=math.hypot(dx,dy)
                for o in(-4.6,4.6):
                    ar=area_at(P,x-dy/l*o,y+dx/l*o)
                    if ar and L-s>5: bad.append("%s runs into %s at %.0f,%.0f"%(P["island"]["roads"][k]["name"],ar.get("name"),x,y))
                if L-s<70: off=max(off,G.segd(x,y,a,b)[0] if L-s>8 else 0)
        print("%-18s %3.0f m, begins at %.1f m; its last 70 m lie within %.1f m of the bombs' line"%(P["island"]["roads"][k]["name"],L,t[0][2],off))
    cams(P)
    if '--draw' in sys.argv: draw(P,items)
    for l in bad: print("  !",l)
    print(len(H),"houses,",len(P["things"]),"things,",len(P["lamps"]),"lamps,",len(P["areas"]),"areas;",len(bad),"to look at")
    out="design/fortress.json"
    with open(out,"w") as f:
        f.write("{\n"+",\n".join("\t%s: %s"%(json.dumps(k),pretty(v)) for k,v in P.items())+"\n}\n")
    json.load(open(out))
def pretty(v):
    s=json.dumps(v)
    if len(s)<170 or not isinstance(v,(list,dict)): return s
    if isinstance(v,dict): return "{\n"+",\n".join("\t\t%s: %s"%(json.dumps(k),json.dumps(x)) for k,x in v.items())+"\n\t}"
    if len(json.dumps(v[0]))>60: return "[\n"+",\n".join("\t\t"+json.dumps(x) for x in v)+"\n\t]"
    out=[];line=""
    for x in v:
        e=json.dumps(x)
        if len(line)+len(e)>165: out.append(line);line=""
        line+=(", " if line else "")+e
    out.append(line)
    return "[\n\t\t"+",\n\t\t".join(out)+"\n\t]"
def sub(a,b): return (a[0]-b[0],a[1]-b[1])
def overlap(p,q):
    for poly in(p,q):
        for i in range(4):
            e=sub(poly[(i+1)%4],poly[i]);n=(-e[1],e[0])
            a=[n[0]*v[0]+n[1]*v[1] for v in p];b=[n[0]*v[0]+n[1]*v[1] for v in q]
            if max(a)<=min(b)+1e-6 or max(b)<=min(a)+1e-6: return False
    return True
def pd(p,q):
    ins=True
    for i in range(4):
        e=sub(q[(i+1)%4],q[i]);
        if e[0]*(p[1]-q[i][1])-e[1]*(p[0]-q[i][0])<0: ins=False
    if ins: return 0
    return min(G.segd(p[0],p[1],q[i],q[(i+1)%4])[0] for i in range(4))
def lane(P,items,H,a,b,r,nm,bad):
    n=max(2,int(math.dist(a,b)/0.5))
    seen={}
    def note(k,d): seen[k]=min(seen.get(k,9e9),d)
    for i in range(n+1):
        x=a[0]+(b[0]-a[0])*i/n;y=a[1]+(b[1]-a[1])*i/n
        for h in H:
            if h[1]-r<x<h[1]+h[3]+r and h[2]-r<y<h[2]+h[4]+r: note(h[0],0)
        for t in items:
            if t[0] in("padlight","vent"): continue
            if pd((x,y),t[3])<r: note("%s %s,%s"%(t[0],t[1],t[2]),pd((x,y),t[3]))
    for s,d in seen.items(): bad.append("%s: %s is %.1f from its middle"%(nm,s,d))
def cams(P):
    """where the camera hangs: checks what it sees of its road"""
    C=P.get("cams_wanted",[])
    out=[]
    for i,c in enumerate(C):
        x,y,h=c
        g=ground(P,x,y)
        out.append([x,y,round(max(h,g+3.0),1)])
        if i<5 or i in(5,6):
            w=G.WAYS[i%5];r=G.ROADS[i%5];n=len(w);a=w[3];b=(w[-1][0]*.25+w[-2][0]*.75,w[-1][1]*.25+w[-2][1]*.75)
            t=((a[0]+b[0])/2,(a[1]+b[1])/2) if i<5 else a
            th=ground(P,*t)
            seen=[]
            for q in r:
                ok=True
                for k in range(1,30):
                    f=k/30;px=x+(q[0]-x)*f;py=y+(q[1]-y)*f;ph=out[-1][2]+(q[2]+1.0-out[-1][2])*f
                    if ground(P,px,py)>ph+0.05 and math.hypot(px-q[0],py-q[1])>3: ok=False;break
                seen.append(ok)
            d=math.hypot(t[0]-x,t[1]-y)
            print("cam %d at %s (ground %.1f) looks at (%.0f,%.0f,%.1f), %.0f m away, %.0f degrees down; sees %d of %d points of its road; compass %.0f"%(i,out[-1],g,t[0],t[1],th,d,math.degrees(math.atan2(out[-1][2]-th-1.5,d)),sum(seen),len(seen),math.degrees(math.atan2(t[0]-x,t[1]-y))%360))
        else: print("cam %d at %s ground %.1f"%(i,out[-1],g))
    P["cams"]=out;P.pop("cams_wanted",None)

def draw(P,items):
    sc=8;x0,y0,x1,y1=84,0,240,226
    W_=int((x1-x0)*sc);H_=int((y1-y0)*sc)
    px=bytearray(W_*H_*3)
    def put(i,j,c):
        if 0<=i<W_ and 0<=j<H_: k=(j*W_+i)*3;px[k:k+3]=bytes(c)
    def rect(a,b,c,d,col):
        for j in range(int((y1-d)*sc),int((y1-b)*sc)):
            for i in range(int((a-x0)*sc),int((c-x0)*sc)): put(i,j,col)
    def poly(q,col):
        xs=[v[0] for v in q];ys=[v[1] for v in q]
        for j in range(int((y1-max(ys))*sc),int((y1-min(ys))*sc)+1):
            for i in range(int((min(xs)-x0)*sc),int((max(xs)-x0)*sc)+1):
                if pd((x0+(i+.5)/sc,y1-(j+.5)/sc),q)==0: put(i,j,col)
    def line(a,b,w,col):
        n=int(math.dist(a,b)*sc)+1
        for k in range(n+1):
            cx=a[0]+(b[0]-a[0])*k/n;cy=a[1]+(b[1]-a[1])*k/n;r=int(w*sc/2)
            for i in range(-r,r+1):
                for j in range(-r,r+1): put(int((cx-x0)*sc)+i,int((y1-cy)*sc)+j,col)
    rect(x0,y0,x1,y1,(40,42,48)); rect(92,8,232,56,(92,86,80)); rect(92,0,232,8,(40,60,90))
    tone={4:(96,96,90),7.5:(112,112,104),17:(88,98,108),28:(74,66,72),47:(120,120,122),49:(140,140,140)}
    for a in P["areas"]:
        h=a["h"];r=a["rect"];col=tone.get(h,(130,110,80)) if not isinstance(h,list) else (150,130,90)
        rect(r[0],r[1],r[0]+r[2],r[1]+r[3],col)
    for t in G.ROADS:
        for a,b in zip(t,t[1:]): line(a,b,7,(110,80,60))
    for b in P["buildings"]:
        rect(b[1],b[2],b[1]+b[3],b[2]+b[4],(170,90,60)); rect(b[1]+.4,b[2]+.4,b[1]+b[3]-.4,b[2]+b[4]-.4,(120,62,44))
        nu=max(2,round(b[3]/3.25));nv=max(2,round(b[4]/3.25))
        for o in b[7].get("open",[]):
            if o[0]!=0 or o[3] not in("door","wide","gate"): continue
            sd=o[1]
            if sd in "SN": cx=b[1]+(o[2]%nu+.5)*b[3]/nu;cy=b[2] if sd=="S" else b[2]+b[4]
            else: cy=b[2]+(o[2]%nv+.5)*b[4]/nv;cx=b[1] if sd=="W" else b[1]+b[3]
            rect(cx-.7,cy-.7,cx+.7,cy+.7,(250,230,120))
    for r in P["ramparts"]: rect(r[0],54,r[1],56,(30,28,30))
    for w in P["weak"]: rect(w["at"][0]-2.5,54.2,w["at"][0]+2.5,55.8,(230,170,40))
    for p in P["parapets"]: line((p[0],p[1]),(p[2],p[3]),0.4,(215,215,225))
    for e in P["edges"]:
        for a,b in zip(e,e[1:]): line(a,b,0.2,(90,150,255))
    for e in P["rims"]: line((e[0],e[1]),(e[2],e[3]),0.15,(90,220,255))
    for t in items:
        if t[0] in("padlight","vent"): continue
        poly(t[3],{"drum":(230,40,30),"sandbags":(190,170,110),"rock":(20,20,24),"lamp":(255,210,120),"aa":(90,130,90),"mount":(110,190,110)}.get(t[0],(60,110,140)))
    for k,v in P["guards"].items():
        for p in v:
            if len(p)==2: rect(p[0]-.35,p[1]-.35,p[0]+.35,p[1]+.35,(255,80,160))
    for k,v in P["spots"].items():
        for p in (v if isinstance(v[0],list) else [v]): rect(p[0]-.35,p[1]-.35,p[0]+.35,p[1]+.35,(90,255,120))
    G.png("fort.png",W_,H_,px)
