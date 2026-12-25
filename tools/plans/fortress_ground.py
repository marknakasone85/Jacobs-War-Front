# The ground of "fortress": island, volcano and roads (used by fortress_check.py)
# the same sums as scripts/line/place_fortress_ground.gd, to look at the island without Godot
import math, zlib, struct
W,H=320,280
PAD=(140,178,40,34)
HP=47.0
PROF=[[0,42.5],[5,39.0],[40,28.5],[100,19.0],[150,14.5],[260,9.0],[600,4.0]]
COAST=[(90,4),(83,20),(81,44),(80,66),(77,86),(60,90),(36,91),(16,100),(4,120),(-6,150),(-14,190),(-20,230),(-60,270),(-160,330),(-300,430),(-380,640),(-300,900),(-60,1090),(260,1090),(480,920),(550,660),(480,430),(390,312),(346,262),(336,220),(332,180),(328,150),(318,122),(300,102),(272,91),(250,88),(243,66),(241,44),(239,20),(232,4)]
BEACH_SEG=len(COAST)-1   # last -> first
VOL=(60,640,430,255.0)
WAYS=[
 [(18,282),(31,272),(46,262.5),(62,255.5),(78,249),(94,242),(109,235),(122,228),(134,221.5),(143,216),(150,211.5)],
 [(309,281),(305,266),(299,252),(286,241.5),(270,234),(252,229),(234,225),(216,222),(200,219.5),(184,216),(175,211.5)],
 [(56,100),(40,111.5),(30,132),(37,155),(54,168),(72,176.5),(90,183),(107,188.5),(121,192.5),(132,195.8),(140.5,198)],
 [(240,103),(263,104.5),(285,117),(290,137),(275,150.5),(257,158.5),(239,165.5),(222,171.5),(205,177.5),(189,182.3),(179.5,185)],
 [(311,146),(314,160),(313,181),(302,195),(284,201),(264,203),(244,203.5),(224,203.2),(205,202.8),(189,202.4),(179.5,202)],
]
HS=[None]*5
def smooth(a,b,v):
    k=min(1,max(0,(v-a)/(b-a))); return k*k*(3-2*k)
def along(p,y):
    for k in range(1,len(p)):
        if y<=p[k][0]:
            a,b=p[k-1],p[k]; return a[1]+(b[1]-a[1])*(y-a[0])/max(b[0]-a[0],1e-6)
    return p[-1][1]
def segd(px,py,a,b):
    dx,dy=b[0]-a[0],b[1]-a[1]; l=dx*dx+dy*dy
    t=max(0,min(1,((px-a[0])*dx+(py-a[1])*dy)/l)) if l else 0
    return math.hypot(px-a[0]-dx*t,py-a[1]-dy*t),t
def inside(px,py,poly):
    c=False;n=len(poly);j=n-1
    for i in range(n):
        xi,yi=poly[i];xj,yj=poly[j]
        if (yi>py)!=(yj>py) and px<(xj-xi)*(py-yi)/(yj-yi)+xi: c=not c
        j=i
    return c
def wlen(w): return sum(math.dist(w[i],w[i+1]) for i in range(len(w)-1))
ROADP=[[0,47.0],[8,46.2],[45,34.5],[110,23.0],[150,17.5],[220,12.5]]     # how high a road is, that many metres before the pad
def road_tables():
    out=[]
    for w in WAYS:
        L=wlen(w); acc=0; t=[]
        for i,p in enumerate(w):
            if i: acc+=math.dist(w[i-1],p)
            t.append((p[0],p[1],along(ROADP,L-acc),acc))
        # level inside the tunnel
        h=t[1][2]; t[0]=(t[0][0],t[0][1],h,0.0)
        out.append(t)
    return out
ROADS=road_tables()
def on_road(r,x,y):
    best=1e9;hh=0;s=0
    for i in range(1,len(r)):
        d,t=segd(x,y,r[i-1],r[i])
        if d<best: best=d;hh=r[i-1][2]+(r[i][2]-r[i-1][2])*t;s=r[i-1][3]+(r[i][3]-r[i-1][3])*t
    return best,hh,s
def flow(x): return 279+4.0*math.sin(x*0.045)+2.5*math.sin(x*0.11+1.0)
def raw(x,y,roads=True):
    dx=max(PAD[0]-x,0,x-PAD[0]-PAD[2]);dy=max(PAD[1]-y,0,y-PAD[1]-PAD[3])
    h=along(PROF,math.hypot(dx,dy))
    h*=0.30+0.70*smooth(56,116,y)
    r=math.hypot(x-VOL[0],y-VOL[1])
    v=0
    if r<VOL[2]:
        v=VOL[3]*(1-r/VOL[2])**1.7
        if r<34: v=min(v, VOL[3]*(1-34/VOL[2])**1.7-(34-r)*0.9)
    h=max(h,v)+min(h,v)*0.25*smooth(0,20,min(h,v))
    h+=13.0*smooth(0,6.5,y-flow(x))
    for (hx,hy,hr,hh) in [(84,30,17,9.0),(238,30,17,9.0),(82,8,14,5.0),(240,8,14,5.0)]:
        d=math.hypot(x-hx,y-hy)/hr
        if d<1: h+=hh*(1-d*d)**2
    for t in ROADS:      # rock behind every tunnel
        ux,uy=t[1][0]-t[0][0],t[1][1]-t[0][1];l=math.hypot(ux,uy);ux/=l;uy/=l
        back=-((x-t[1][0])*ux+(y-t[1][1])*uy);side=abs((x-t[1][0])*uy-(y-t[1][1])*ux)
        if -1<back<34 and side<20:
            k=smooth(-0.5,2.5,back)*(1-smooth(20,34,back))*(1-smooth(9,20,side))
            h=max(h,h+(t[1][2]+10.5-h)*k)
    # the coast
    best=1e9;bi=0
    n=len(COAST)
    for i in range(n):
        d,_=segd(x,y,COAST[i],COAST[(i+1)%n])
        if d<best:best=d;bi=i
    sd=best if inside(x,y,COAST) else -best
    if 88<x<236 and y<48:
        b=min(4.0,(y-8.0)*0.115)                      # the beach
        k=smooth(88,95,x)*(1-smooth(229,236,x))
        cap=0.4+sd*1.6 if sd>0 else max(sd*0.35,-7.0)
        c=min(h,cap)
        h=c+(b-c)*k
        if y<8: h=max(h,-7.0)
    else:
        h=min(h,0.4+sd*1.7) if sd>0 else max(sd*0.45,-7.0)
    if roads:
        for t in ROADS:
            d,hh,s=on_road(t,x,y)
            if d<10.5: h=hh+(h-hh)*smooth(5.0,10.5,d)
    return h
def png(path,w,h,px):
    raw_=b''.join(b'\0'+bytes(px[y*w*3:(y+1)*w*3]) for y in range(h))
    def ch(t,d): return struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
    open(path,'wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,2,0,0,0))+ch(b'IDAT',zlib.compress(raw_,6))+ch(b'IEND',b''))
if __name__=='__main__':
    for i,w in enumerate(WAYS):
        L=wlen(w);n=len(w);a=w[int(n*0.3)];b=(w[-1][0]*0.25+w[-2][0]*0.75,w[-1][1]*0.25+w[-2][1]*0.75)
        # how far the road is from the bombs' line over its last 60 m
        t=ROADS[i];off=[]
        for k in range(0,70,5):
            s=L-k
            for q in range(1,n):
                if t[q][3]>=s-1e-6:
                    f=(s-t[q-1][3])/(t[q][3]-t[q-1][3]);p=(t[q-1][0]+(t[q][0]-t[q-1][0])*f,t[q-1][1]+(t[q][1]-t[q-1][1])*f);break
            off.append(round(segd(p[0],p[1],a,b)[0],1))
        print(i,'length %.0f'%L,'from',a,'to (%.0f,%.0f)'%b,'mid (%.0f,%.0f)'%((a[0]+b[0])/2,(a[1]+b[1])/2),'start h %.1f'%t[0][2],'off the bombs line, from the pad back:',off)

    # a relief map
    AREAS=[(92,46,140,42,'T2'),(92,88,140,40,'T3'),(116,128,88,50,'T4'),(140,178,40,34,'PAD')]
    x0,y0,x1,y1=-90,-20,420,420;st=1.5
    W_=int((x1-x0)/st);H_=int((y1-y0)/st)
    hs=[[raw(x0+(i+.5)*st,y1-(j+.5)*st) for i in range(W_)] for j in range(H_)]
    px=[]
    for j in range(H_):
        for i in range(W_):
            h=hs[j][i];x=x0+(i+.5)*st;y=y1-(j+.5)*st
            sx=(hs[j][min(i+1,W_-1)]-hs[j][max(i-1,0)])/(2*st);sy=(hs[max(j-1,0)][i]-hs[min(j+1,H_-1)][i])/(2*st)
            l=max(0.15,min(1.5,0.75-0.5*sx+0.3*sy*-1))
            c=(50,90,140) if h<0 else (150*l,140*l,120*l)
            if h>=0 and int(h/5)!=int(hs[j][min(i+1,W_-1)]/5): c=(60,50,40)
            for a in AREAS:
                if a[0]<=x<=a[0]+a[2] and a[1]<=y<=a[1]+a[3]: c=(c[0]*.4+90,c[1]*.4+70,c[2]*.4+80)
            for t in ROADS:
                if on_road(t,x,y)[0]<3.6: c=(230,190,90)
            if 0<=x<=W and 0<=y<=H and (abs(x)<1 or abs(x-W)<1 or abs(y)<1 or abs(y-H)<1): c=(255,0,0)
            px+= [int(max(0,min(255,v))) for v in c]
    png('map.png',W_,H_,px)
