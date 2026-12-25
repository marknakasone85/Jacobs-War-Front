# The map of "train": writes design/train.json. Run it from the project folder: python3 tools/plans/train.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
#!/usr/bin/env python3
"""Writes design/train.json (level 11). Metres, x east, y north."""
import json, math
OUT="design/train.json"
R=150.0            # the rails under the train (its own corner of the map, far above everything)
F=R+1.15           # the wagons' floor
ROOF=F+2.85
XC=250.0
Y0=12.0            # the last wagon's back end
PITCH=15.0
def wy(k): return Y0+6.9+PITCH*k            # the middle of wagon k (0 = the last one)

def lerp(a,b,t): return a+(b-a)*t
def along(p,x):
    for a,b in zip(p,p[1:]):
        if x<=b[0]: return lerp(a[1],b[1],max(0,(x-a[0])/(b[0]-a[0])))
    return p[-1][1]
def sm(a,b,v):
    k=min(1,max(0,(v-a)/(b-a))); return k*k*(3-2*k)
PX=[[-40,9.6],[26,7.8],[46,7.2],[70,6.2],[94,5.0],[116,3.7],[126,3.1],[400,3.1]]
PY=[[-40,0],[95,0.0],[118,0.9],[136,1.4],[400,1.6]]
def H(x,y): return round(along(PX,x)+along(PY,y)*(1-sm(95,125,x)),2)

T=lambda c,k: [c[0],c[1],c[2],k]
styles={
 "house":{"fh":2.9,"face":"S","front_floor":0,"back_floor":0,"wall":[0.80,0.77,0.70,"plain"],"wall2":[0.80,0.77,0.70,"plain"],"trim":[0.17,0.115,0.08,"paint"],
   "inside":[[0.78,0.74,0.64,"plain"],[0.72,0.68,0.58,"plain"],[0.76,0.70,0.60,"plain"]],"floor0":[0.60,0.585,0.40,"plain"],"floor1":[0.58,0.565,0.39,"plain"],"beams":True,"pots":False,"shutters":False,
   "blank":0.12,"lit":0.95,"hall":0,"daylight":0.42,"pitch":0.85,"eaves":1.05,"past":0.95,"snow":0.42,"timber":True,"band":[0.36,0.36,0.37,"masonry"]},
 "farm":{"like":"house","pitch":1.45,"eaves":0.9,"past":0.8,"snow":0.50,"thatch":True,"wall":[0.70,0.66,0.58,"plain"],"wall2":[0.30,0.205,0.135,"boards"]},
 "shop":{"like":"house","shop":True,"lit":1.0,"noren":True,"wall2":[0.33,0.225,0.15,"boards"],"pitch":0.72},
 "dark":{"like":"house","wall":[0.29,0.195,0.13,"boards"],"wall2":[0.29,0.195,0.13,"boards"],"pitch":0.8},
 "station":{"like":"house","fh":3.3,"run":4.6,"wall":[0.33,0.225,0.15,"boards"],"wall2":[0.80,0.77,0.70,"plain"],"pitch":0.62,"eaves":1.0,"floor0":[0.42,0.41,0.39,"floortile"],"floor1":[0.44,0.34,0.24,"boards"],"blank":0.0,"lit":1.0},
 "shed":{"like":"house","fh":4.2,"wall":[0.27,0.18,0.12,"boards"],"floor0":[0.46,0.45,0.42,"concrete"],"pitch":0.5,"room":999,"lit":0.8,"timber":False,"blank":0.3,"daylight":0.5},
}
def B(nm,x,y,w,d,fl,st,**k):
    k2={"style":st}; k2.update(k)
    return [nm,x,y,w,d,fl,0,k2]
b=[
 B("Old Farmhouse",30,104,13,14,3,"farm",face="S",ridge="ns",roles=[["tatami","irori"],["futon","store"],["silk"]],hall=0,open=[[0,"W",2,"door"]]),
 B("Tea House",48,102.5,11,11.5,2,"shop",face="S",roles=[["tearoom","kitchen"],["tatami","futon"]],lantern=[0.62,0.10,0.06]),
 B("Lantern Shop",63,99.5,10,11,2,"shop",face="S",roles=[["lanterns","store"],["tatami","futon"]],hall=-1,lantern=[0.80,0.42,0.10]),
 B("Noodle Shop",78,94,11,11,2,"shop",face="S",roles=[["noodles","kitchen"],["futon","tatami"]],lantern=[0.62,0.10,0.06]),
 B("Toy Maker",93,89.5,10,11,2,"shop",face="S",roles=[["dolls","workshop"],["futon","tatami"]],hall=-1,lantern=[0.80,0.42,0.10]),
 B("Ski House",108,81.5,11,11,2,"farm",face="S",ridge="ns",roles=[["skis","store"],["tatami","futon"]],pitch=1.25),
 B("Woodcutter's House",28,83,11,11.5,2,"farm",face="N",ridge="ns",roles=[["workshop","irori"],["futon","store"]],hall=-1,pitch=1.3,firewood=["N",1]),
 B("Blacksmith",44,81.5,11,11,2,"dark",face="N",roles=[["forge","store"],["tatami","futon"]],hall=0),
 B("Fish Shop",60,77.5,10,11,2,"shop",face="N",roles=[["fish","kitchen"],["tatami","futon"]],lantern=[0.62,0.10,0.06]),
 B("Sweet Shop",75,71,11,11,2,"shop",face="N",roles=[["sweets","kitchen"],["futon","tatami"]],hall=-1,lantern=[0.80,0.42,0.10]),
 B("Paper Maker",91,64,10,11,2,"house",face="N",roles=[["paper","store"],["tatami","futon"]]),
 B("School",104,52,10.5,11,2,"dark",face="N",roles=[["class","office"],["class","store"]],hall=-1),
 B("Inn",54,122,20,14,3,"farm",face="S",ridge="ew",pitch=1.05,roles=[["lobby","dining","irori","bath"],["futon","tatami","futon","futon"],["futon","tatami","futon","store"]],hall=2,lit=1.0,noren=True,lantern=[0.80,0.42,0.10],open=[[0,"W",1,"door"],[0,"E",1,"door"],[0,"S",4,"door"]]),
 B("Bath House",62,35,11,10.5,1,"dark",face="N",roles=[["bath","store"]],noren=True,ridge="ew",fh=3.3,open=[[0,"E",1,"door"]]),
 B("Carpenter",104,32.5,11,11,2,"dark",face="N",roles=[["workshop","store"],["tatami","futon"]],hall=-1),
 B("Station",138.5,37.5,12,23,2,"station",face="S",doors=False,ridge="ns",roles=[["waiting"],["office","tatami","futon"]],open_floors=[0],hall=0,
   open=[[0,"W",2,"wide"],[0,"W",4,"door"],[0,"E",2,"wide"],[0,"E",4,"door"],[0,"E",5,"door"],[0,"S",2,"door"],[0,"N",2,"door"]],z0=3.1),
 B("Signal Box",141.5,77.5,7.6,7.6,2,"station",doors=False,ridge="ew",fh=3.4,open_hall=True,roles=[["store"],["signals"]],hall=0,blank=0.0,
   open=[[0,"S",1,"door"],[0,"E",0,"door"],[1,"E",1,"shop"],[1,"N",1,"shop"],[1,"S",1,"shop"],[1,"E",0,"shop"]],z0=3.1),
 B("Goods Shed",137,20,13,11,1,"shed",doors=False,ridge="ew",roles=[["goods"]],open=[[0,"E",1,"gate"],[0,"N",1,"door"],[0,"W",1,"gate"],[0,"N",3,"door"]],z0=3.1),
]
pads=[]
for r in b:
    nm,x,y,w,d,fl,_,c=r
    if "z0" not in c:
        c["z0"]=H(x+w/2,y+(-1 if c.get("face","S")=="S" else d+1))
    z=c["z0"]
    pads.append([x-0.7,y-2.4,w+1.4,2.4,z]); pads.append([x-0.7,y+d,w+1.4,2.4,z])
    for e in c.get("open",[]):
        if e[0]==0 and e[1] in "WE" and e[3] in ("door","wide","gate"):
            n=max(2,round(d/3.25)); at=y+(e[2]+0.5)*d/n
            pads.append([x-2.2 if e[1]=="W" else x+w,at-1.9,2.2,3.8,z])
street=[[25,100.4],[36,99.0],[46,98.0],[58,96.2],[70,93.0],[82,88.8],[94,83.8],[105,77.6],[116,69.6],[124,61.6],[130,54.0]]
def lane(nm,w,pts,pack=0.8,**k):
    d={"name":nm,"w":w,"pack":pack,"pts":[[p[0],p[1],p[2] if len(p)>2 else H(p[0],p[1])] for p in pts]}; d.update(k); return d
lanes=[
 lane("Lantern Street",5.4,street,0.9),
 lane("Inn Lane",3.0,[[43.2,97.4],[45.5,102.5],[45.5,113.5],[47.4,118.0],[54,119.4],[66,119.4],[76,118.6]],0.7,soft=2.6),
 lane("Temple Lane".replace("Temple","Ginger"),3.2,[[75.4,91.8],[75.6,102],[75.8,112],[76,118.6]],0.7,soft=2.4),
 lane("Pond Lane",3.2,[[41.6,97.2],[41.6,88],[41.2,76],[46,64],[56,54.5],[68,49.6],[82,47.6],[96,47.0],[108,47.2],[120,49.6]],0.7,soft=2.8),
 lane("Cat Lane",3.0,[[88.6,86.0],[88.8,76],[88.4,62],[87.6,47.6]],0.7,soft=2.2),
]
g=json.loads  # nothing
spring=[43.5,131.0]
d={
 "id":"train","name":"The Iron Train",
 "about":"Level 11: a snowed-in mountain village with its station (west, 180 m), and an armoured train that stands in its own corner far above the map (x 246 to 254) while the world goes by. Metres; x = east, y = north. place_train.gd says how it fits together; the train's wagons are place_train_wagon.gd, what flies past is place_train_ride.gd.",
 "size":[320,180],"rim":16,"heights":[-3.0,160.0],"map":[14,10,180,152],
 "train":{"x":XC,"back":Y0,"rail":R,"at":[166.0,40.0,2.25]},
 "wet":0.0,"wind":[0.9,0.3,0.45],
 "land":{"px":PX,"py":PY,"cliff":[15.4,155.0,177.0],"reach":900},
 "lanes":lanes,
 "ridge":[[106,190,39.5],[90,187,36.8],[74,182.5,33.6],[59,178.5,30.4],[44.5,175,27.0],[31,168.5,23.4],[21,159.5,19.9],[16.2,148,16.9],[14.6,135.5,14.2],[15.2,123.5,11.8],[17.6,113.2,9.9],[23.0,105.2,8.6],[31.0,101.0,7.9]],
 "ridge_w":4.6,
 "yards":[
  {"name":"the station square","kind":"square","rect":[117,40,21.5,26],"h":3.1,"soft":4.0,"pack":0.75},
  {"rect":[110,17.5,49,22.5],"h":3.1,"soft":3.0,"pack":0.45,"hard":"s"},
  {"rect":[138,60,25.6,26],"h":3.1,"soft":3.0,"pack":0.55},
  {"name":"the railway line","kind":"street","rect":[160,16.2,11,110],"h":2.0,"soft":2.6,"pack":0.35,"hard":"s"},
  {"rect":[150.4,31,13.7,40],"h":3.1,"soft":0.6,"hard":"e","pack":0.5},
  {"name":"the forest edge","kind":"yard","rect":[146.5,100,14,21],"h":2.4,"soft":3.0,"pack":0.4},
  {"name":"the hot spring","kind":"yard","rect":[33.5,122.5,20.5,20],"h":H(44,131),"soft":3.0,"pack":0.5},
  {"name":"the frozen pond","kind":"yard","rect":[81,26.5,20,17],"h":H(92,36),"soft":4.0,"pack":0.15},
  {"name":"the top of the street","kind":"square","rect":[23.5,97.4,10,6.4],"h":H(29,100),"soft":3.0,"pack":0.8},
 ],
 "pads":pads,
 "ramps":[[158.4,26.0,163.6,32.0,2.0,3.1],[158.4,70.0,163.6,76.0,3.1,2.0]],
 "holes":[[151.6,32,164.2,70],[36.4,127.6,45.8,135.2]],
 "decks":[[XC-6.0,Y0-3,12.0,160.0,F],[151.6,32,12.6,38,3.1],[163.1,-2,5.8,18.2,2.0]],
 "ice":[[88,33,2.6],[94.5,30.5,2.4],[97,37.5,2.2],[66.5,93.8,1.7],[110,74.4,1.8]],
 "zones":[["the forest road",10,100,20,80]],
 "styles":styles,"buildings":b,
 "edges":[[[25.0,83.0],[23.4,96.0],[23.4,104.6],[27.4,107.0],[27.4,122],[31.8,124],[31.8,140.5],[40,144.2],[55,144.2],[76.4,139.5],[80.4,123.0],[92,115.5],[107,105],[122,93.5],[138.6,89.5],[145.4,99.5],[145.4,121.8],[170.3,121.8],[170.3,16.0]],
          [[163.1,16.6],[134,17.2],[110,17.2],[101.6,23.6],[80,24.4],[77,31.4],[57.4,31.6],[47.6,52],[38,67],[25.0,83.0]]],
 "walked":[[[23,96],[25,82],[38,66],[47,51],[57,30.8],[76.6,30.8],[79.6,23.6],[101,22.8],[110,16.6],[163,15.8],[170.8,15.8],[170.8,122.4],[144.8,122.4],[144.8,99.8],[138.4,90.2],[122.2,94.2],[107.2,105.8],[92.2,116.2],[80.9,123.4],[77,140],[55,144.8],[39.8,144.8],[31.2,141],[31.2,124.4],[26.8,122.4],[26.8,107.4],[22.8,105]]],
 "groups":{"village":["Old Farmhouse","Tea House","Lantern Shop","Noodle Shop","Fish Shop","Sweet Shop"],"station":["Station","Signal Box","Goods Shed"]},
}
# sandbags, drums, crates in the village and at the station
d["sandbags"]=[[60.5,95.9,90],[86.6,87.4,75],[104.0,78.0,60],[122.0,57.5,90],[126.5,47.0,60],[133.0,63.0,20],
  [154.6,57.8,90],[154.4,42.4,90],[158.6,36.2,0],[158.8,63.6,0],[160.4,53.8,90],[160.4,46.6,90],[156.8,73.4,0],[155.2,27.6,0],[151.6,107.0,0]]
d["drums"]=[[52.6,94.0],[98.6,85.2],[119.4,64.6],[135.6,43.2],[157.6,22.2],[153.0,80.4],[160.4,92.0]]
d["mounts"]=[[157.6,66.4,5],[157.6,34.2,175]]
d["waves"]={"village":{"from":[98.6,80.9],"to":[157.5,50.5]},"forest":{"from":[153.5,115.0],"to":[157.5,50.5]},"tunnel":{"from":[166.0,8.6,2.0],"to":[157.5,50.5]}}
p={}
p["village"]=[33.5,100.6]
p["station"]=[131.6,51.0]
p["spring"]=[48.6,129.6]
p["signal"]={"in":"Signal Box","floor":1,"u":5.0,"v":4.0}
p["platform"]=[157.5,50.5]
p["board"]=[162.7,43.6]
p["crates"]=[[37.6,102.6],[128.6,60.6],[155.6,53.4],[XC-1.0,wy(0)+0.6,F],[XC-1.1,wy(4)+2.1,F],[XC-1.0,wy(7)+3.6,F]]
p["goodbye"]=[91.0,36.6]
# the train
P=lambda x,k,z,h=F: [round(XC+x,2),round(wy(k)-z,2),round(h,2)]       # x across, z back (+) or forward (-) from the wagon's middle
p["last"]=P(0,0,1.6)
# (people who fall off or start again stand here and up to 1.3 m to each side and behind: nothing may be in the way)
p["wagons"]=[P(0,0,1.6),P(0.2,1,4.6),P(0,2,4.5),P(0,3,4.5),P(0.4,4,1.45),P(0,5,4.5),P(0,6,4.5),P(0,7,4.5),P(0,8,3.4)]
p["command"]=P(0,8,3.3)
p["map"]=P(0.98,8,0.2)
p["desk"]=P(0.95,8,-3.7)
p["engine"]=[XC,154.9,F]
p["brake"]=[XC+0.35,155.5,F]
p["pickup"]=P(0,5,0,ROOF)
p["couplings"]=[P(0.55,8,-6.6),P(0.55,7,-6.6)]
p["locks"]={"lock0":P(0,2,6.3),"lock1":P(0,5,6.3)}
d["drums"]+=[P(1.15,1,5.3),P(-1.1,1,-2.05),P(-1.15,4,2.35)]
d["spots"]=p
d["guards"]={
 "village":[[45.0,99.4],[55.2,98.0],[63.8,93.0],[74.6,90.2],[84.0,90.2],[92.2,84.0],[100.6,82.2],[110.4,75.2],[88.6,72.0],[76.4,100.0]],
 "station":[[122.4,52.4],[129.2,58.6],[127.0,43.0],[135.6,65.6],[134.0,30.0],[154.6,48.0],[156.6,60.8],[152.6,82.4],[154.4,30.0],[145.4,72.6]],
 "wagon0":[P(0.2,0,-3.8),P(-0.5,0,-5.2)],
 "wagon1":[P(0.2,1,2.9),P(0.7,1,-2.5),P(0.5,1,-0.1)],
 "wagon2":[P(0.4,2,0.4),P(0.3,2,-4.4),P(0,2,-2.0,ROOF)],
 "wagon3":[P(0.1,3,2.2),P(0.1,3,-3.0),P(0.3,3,-4.6)],
 "wagon4":[P(0.8,4,-1.6),P(0.85,4,2.0),P(0.8,4,-4.4)],
 "wagon5":[P(0,5,2.6),P(0,5,-4.0),P(0.2,5,-3.6,ROOF)],
 "wagon6":[P(0.4,6,1.6),P(0.4,6,-3.8)],
 "wagon7":[P(-0.6,7,2.6),P(-0.6,7,-2.8),P(-0.5,7,-4.8)],
 "wagon8":[],
 "command":[P(0.95,8,-1.4),P(-0.9,8,-1.0),P(0.9,8,-4.9),P(0.3,8,-5.4)],
 "engine":[[XC+0.0,149.8,F],[XC-0.6,154.6,F]],
}
d["steps"]=[{"n":1,"at":p["village"],"title":"Take the village","enemies":20},{"n":2,"at":p["station"],"title":"Turn the signal red","enemies":18},{"n":3,"at":p["platform"],"title":"Take the platform","enemies":30},
 {"n":4,"at":p["last"],"title":"To the engine","enemies":24},{"n":5,"at":p["command"],"title":"Get the Admiral","enemies":4},{"n":6,"at":p["engine"],"title":"Stop the train","enemies":2}]
d["route"]=[[33.5,100.6],[46,98],[58,96.2],[70,93.6],[82,89.0],[94,84.2],[105,77.6],[116,69.6],[124,61.6],[130.4,53.0]]
d["fences"]=[[[80.4,27.5],[80.4,44.2]],[[101.8,28.4],[101.8,30.4]],[[56,60],[62,56.4]],[[33.0,123.0],[33.0,139.6]],[[111,19.0],[134,19.0]]]
d["things"]=[["cart",99.4,56.4],["wood",57.4,117.0],["wood",60.0,111.6],["wood",104.8,97.0],["crates",136.0,34.6],["crates",153.2,24.4],["crates",155.4,46.6],["crates",155.2,62.0],["bigcrates",146.0,33.6],["bigcrates",156.8,31.0],
 ["sledge",38.0,97.2,20],["sledge",68.8,97.6,80],["sledge",96.6,87.2,60],["heap",36.0,96.6],["heap",92.0,79.0],["heap",112.0,66.0],["heap",128.0,69.0],["heap",52.0,60.6],["heap",74.0,45.6],
 ["barrels",47.0,101.0],["barrels",61.4,103.0],["barrels",91.6,93.2],["bench",134.2,56.0],["bench",134.2,46.0],["snowman",87.0,41.4],["snowman",124.6,66.6],["snowman",39.6,121.4],["handcart",118.4,44.0,30],["handcart",153.6,38.6,80],
 ["fir",36.4,79.0],["fir",48.4,70.4],["fir",58.0,63.6],["fir",70.6,62.0],["fir",79.4,58.0],["fir",97.4,56.6],["fir",103.4,67.0],["fir",90.6,106.0],["fir",101.0,104.6],["fir",61.0,115.4],["fir",37.6,141.0],["fir",115.0,95.0],["fir",124.0,80.0],["fir",133.4,74.0],["fir",116.2,26.6],["fir",126.0,24.6],["fir",103.0,26.0],["fir",147.6,95.4],["fir",157.0,102.6],["fir",149.4,111.6],["fir",68.6,29.6]]
E_=1.65
d["views"]={
 "village":[33.5,100.6,E_,60,95,7,76],"village_north":[33.5,99.0,E_,40,130,16,80],"street":[62,95.0,E_,92,84.5,7.0,72],"street_back":[104,78.6,E_,70,93.5,10,72],"street_low":[118,67.4,E_,90,86,9,72],
 "sledge_top":[88,186.6,2.0,50,120,10,76],"sledge_mid":[16.4,147.0,2.0,60,95,8,80],"spring":[50.4,132.8,E_,38,130.6,8.2,76],"spring_wide":[50.0,125.4,2.6,36,134,10,80],"inn":[60,117.6,E_,64,128,13,84],
 "pond":[100.0,29.0,E_,70,60,12,74],"goodbye":[95.6,34.0,1.5,80,45,8.2,70],"square":[119.6,44.4,E_,144,52,7,76],"station_street":[121,64,1.7,146,46,7,74],"platform":[156.6,67.6,4.75,160,40,4.2,78,"abs"],"platform_s":[154.0,36.0,4.75,163,70,5,78,"abs"],
 "tunnel":[164.0,44.0,4.75,166,12,5,70,"abs"],"signal_box":[153.4,72.0,E_,144,82,8,80],"signal_room":[143.0,79.0,8.2,147.6,83.6,7.2,86,"abs"],"waiting":[141.0,41.0,4.75,148,56,4.0,86,"abs"],"goods":[138.6,21.6,4.75,148,29,4.4,86,"abs"],
 "tearoom":[52.0,104.0,8.65,57,112,7.8,88,"abs"],"farm_room":[37.8,105.4,9.1,31,116,8.2,88,"abs"],"inn_hall":[63.0,123.6,8.9,70,134,8.0,88,"abs"],"lantern_shop":[65.4,101.0,7.95,71,109,7.2,88,"abs"],"above":[100,20,46,96,84,4,70,"abs"],"above_w":[20,60,40,90,90,4,72,"abs"],
}
def V(nm,x,k,z,h,x2,k2,z2,h2,fov): d["views"][nm]=[round(XC+x,2),round(wy(k)-z,2),round(R+h,2),round(XC+x2,2),round(wy(k2)-z2,2),round(R+h2,2),fov,"abs"]
d["views"]["monkeys"]=[45.4,131.2,1.1,40,131.2,8.4,52]; V("w0",0,0,5.4,2.8,0,0,-6,2.0,86); V("w0_back",0.3,0,3.0,2.8,0,0,16,1.2,80); V("w1",0.6,1,6.0,2.8,-0.2,1,-6,2.4,80); V("w2",0.8,2,5.6,2.8,-0.4,2,-6,1.9,86); V("w3",0.2,3,5.6,2.8,0,3,-6,1.9,86)
V("w4",0.9,4,6.0,2.8,-0.3,4,-6,2.6,86); V("w5",0,5,5.6,2.8,0,5,-6,1.9,86); V("w6",0.5,6,5.6,2.8,-0.3,6,-6,1.9,86); V("w7",-0.7,7,5.6,2.8,0.4,7,-6,1.9,86); V("w8",0.6,8,5.6,2.8,-0.3,8,-6,1.7,86)
V("roof",0,3,5.0,5.7,0,8,0,4.4,78); V("roof_back",0,6,-3.0,5.7,0.2,0,0,4.6,78); V("side",0.9,5,2.0,5.7,40,5,-26,1,80); V("side_l",-0.9,3,2.0,5.7,-40,3,-26,6,80); V("look_out",0.7,7,4.5,2.85,10,7,2.5,2.2,80); V("cab",0.3,8,-14.6,2.85,-0.05,8,-20,2.1,88)
V("tender",0,8,-7.4,2.8,0,8,-16,2.6,80); d["views"]["last"]=[309,62,R+3,250,88,R-17,66,"abs"]; d["views"]["arrival"]=[158.2,72.5,5.3,164.5,40,4.6,72,"abs"]; V("best_roof",0.55,2,-0.5,5.85,-0.6,7,0,5.6,74); V("best_open",0.9,1,6.4,2.95,-1.2,2,0,3.6,78); V("heli",24,5,30,21,0,3,-4,2,74); V("heli_far",40,5,60,34,0,4,0,-14,70); V("front",3.6,8,-44,3.4,0,8,-10,2.8,60); V("gap",0.3,1,-6.4,2.8,-2.5,3,2.2,5.0,84); V("portal",0,3,3.0,5.7,0,6,0,5.0,74); V("under",30,5,40,-16,0,4,0,-10,70)
d["spoken"]={"Station":"station","Signal Box":"signal box","Goods Shed":"goods shed","Old Farmhouse":"old farmhouse","Tea House":"tea house","Lantern Shop":"lantern shop","Noodle Shop":"noodle shop","Toy Maker":"toy shop","Ski House":"ski house","Woodcutter's House":"woodcutter's house","Blacksmith":"blacksmith",
 "Fish Shop":"fish shop","Sweet Shop":"sweet shop","Paper Maker":"paper maker","School":"school","Inn":"inn","Bath House":"bath house","Carpenter":"carpenter","Lantern Street":"lantern street","the station square":"station square","the hot spring":"hot spring","the frozen pond":"pond","the platform":"platform","the railway line":"railway line","the forest edge":"forest","the railway tunnel":"tunnel",
 "Guards' Wagon":"guards' wagon","Goods Wagon":"goods wagon","Kitchen Wagon":"kitchen wagon","Sleeping Wagon":"sleeping wagon","Gun Wagon":"gun wagon","Ammo Wagon":"ammo wagon","Radio Wagon":"radio wagon","Lounge":"lounge","Admiral's Wagon":"admiral's wagon","the engine":"engine"}
def flat(v,deep=0):
    """One line for every short thing, so that a person can read it."""
    one=json.dumps(v)
    if len(one)<230 or not isinstance(v,(dict,list)): return one
    pad=" "*(deep+1)
    if isinstance(v,dict): return "{\n"+",\n".join(pad+json.dumps(k)+": "+flat(e,deep+1) for k,e in v.items())+"\n"+" "*deep+"}"
    if all(not isinstance(e,(dict,list)) or len(json.dumps(e))<60 for e in v):
        rows=[];row=""
        for e in v:
            j=json.dumps(e)
            if len(row)+len(j)>200: rows.append(row); row=""
            row+=(", " if row else "")+j
        rows.append(row)
        return "["+(",\n"+pad).join(rows)+"]"
    return "[\n"+",\n".join(pad+flat(e,deep+1) for e in v)+"\n"+" "*deep+"]"
open(OUT,"w").write(flat(d)+"\n"); assert json.load(open(OUT))==json.loads(json.dumps(d))
s=json.dumps(d); print(len(s), "z0:",{r[0]:r[7]["z0"] for r in b})
