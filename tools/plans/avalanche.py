# The map of "avalanche": writes design/avalanche.json. Run it from the project folder: python3 tools/plans/avalanche.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
# Writes design/avalanche.json (a readable plan). Terraces follow bend(x), so houses' y are worked out here.
import json, math
OUT="design/avalanche.json"
BEND=[[40,3.0],[85,0.0],[125,0.0],[176,4.0]]
def bend(x):
    p=BEND
    if x<=p[0][0]: return p[0][1]
    for a,b in zip(p,p[1:]):
        if x<=b[0]:
            k=(x-a[0])/(b[0]-a[0]); k=k*k*(3-2*k)
            return a[1]+(b[1]-a[1])*k
    return p[-1][1]
def r5(v): return round(v*2)/2
def r1(v): return round(v,1)

rows={1:(54,6,9,1),2:(73.5,9,15,2),3:(93,15,21,2),4:(112,21,None,-1)}
# The terraces were 5 m wide at first and are 7.5 m now: MY() moves everything that was placed on the old ones.
OLD=[0,66,71,83,88.5,100.5,106,118,126,150,160,174]; NEW=[0,66,73.5,85.5,93,105,112,124,132.5,154,161.5,174]
def sm(a,b,v):
    k=min(1,max(0,(v-a)/(b-a))); return k*k*(3-2*k)
def ip(v,A,Bb):
    if v<=A[0]: return v
    for i in range(1,len(A)):
        if v<=A[i]: return Bb[i-1]+(v-A[i-1])*(Bb[i]-Bb[i-1])/(A[i]-A[i-1])
    return v
def on_ridge(x,y):
    for (ax,ay,_),(bx,by,_) in zip(RIDGE,RIDGE[1:]):
        t=max(0,min(1,((x-ax)*(bx-ax)+(y-ay)*(by-ay))/((bx-ax)**2+(by-ay)**2)))
        if math.hypot(x-ax-t*(bx-ax),y-ay-t*(by-ay))<7: return True
    return False
RIDGE=[[133,214,56],[141,206,55.1],[147,196,54.0],[152,186,52.9],[158,176,51.7],[164,167,50.6],[169,157,49.3],[174.5,147,48.0],[181,138,46.7],[188,129,45.3],[194,120,44.0],[200,111,42.8],[204,104.6,42.0]]
def MY(x,y):
    if y>=174 or x>177.5 or on_ridge(x,y): return y
    b=bend(x); v=ip(y-b*(1-sm(104,119,y)),OLD,NEW); q=v
    for _ in range(12): q=v+b*(1-sm(111,126,q))
    return round(q,1)
def mv(e): return [e[0],MY(e[0],e[1])]+list(e[2:])
def mvk(e): return [e[0],e[1],MY(e[1],e[2])]+list(e[3:])
B=[]; pads=[]
def house(nm,row,x,w,cfg,d=12,floors=None):
    y0,h0,h1,bf=rows[row]
    y=r5(y0+bend(x+w/2))
    fl=floors or {1:2,2:3,3:3,4:3}[row]
    c=dict(cfg); c["z0"]=h0
    c["back_floor"]=bf
    B.append([nm,x,y,w,d,fl,0,c])
    pads.append([r1(x-0.7),r1(y-2.7),r1(w+1.4),2.7,h0])
    pads.append([r1(x-0.7),r1(y+d),r1(w+1.4),2.4,h1 if bf>0 else 25.0])
    return y
H={}
def chalet(nm,row,x,w=10,**k):
    st=k.pop("style","chalet")
    c={"style":st}; c.update(k)
    H[nm]=(house(nm,row,x,w,c),x,w)
deck1={"decks":[1],"open":[[1,"S",1,"door"]]}
deck2={"decks":[1,2],"open":[[1,"S",1,"door"],[2,"S",1,"door"]]}
# the station square (front 6, back door 9)
house("Ski Hire",1,46,12,{"style":"shop","roles":[["skishop","store"],["living","bed"]],"sign":"SKI HIRE","sign_col":[0.10,0.22,0.36],"room0":80,"shop":True})
house("Bakery",1,62,11,{"style":"shop","roles":[["bakery","bakehouse"],["living","bed"]],"sign":"BAKERY","sign_col":[0.42,0.22,0.08],"room0":60,"shop":True,"hall":-1,"trim":[0.44,0.20,0.08,"paint"]})
chalet("Fir Chalet",1,82,roles=[["skis","store"],["living","kitchen"]],trim=[0.12,0.27,0.18,"paint"],firewood=["S",1],**deck1)
chalet("Marmot Chalet",1,101,roles=[["skis","workshop"],["living","kitchen"]],trim=[0.46,0.11,0.08,"paint"],firewood=["S",1],hall=-1,**deck1)
chalet("Fox Chalet",1,116,roles=[["store","skis"],["living","bed"]],trim=[0.09,0.20,0.34,"paint"],firewood=["S",1],**deck1)
chalet("Owl Chalet",1,131,roles=[["skis","store"],["living","kitchen"]],trim=[0.36,0.28,0.10,"paint"],hall=-1,firewood=["S",1],style="dark",**deck1)
chalet("Hare Chalet",1,150,hall=-1,roles=[["store","store"],["living","bed"]],trim=[0.12,0.27,0.18,"paint"],firewood=["S",1],**deck1)
# Lower Lane (9, back door 15)
chalet("Larch Chalet",2,44,roles=[["skis","store"],["living","kitchen"],["bunk","bed"]],trim=[0.46,0.11,0.08,"paint"],firewood=["S",1],**deck2)
house("Rescue Hut",2,79,13,{"style":"dark","roles":[["rescue","skis"],["dining","radio"],["bunk","bunk"]],"paw":True,"paw_at":0.62,"paw_h":4.75,"decks":[2],"open":[[2,"S",1,"door"]],"lit":1.0,"trim":[0.10,0.22,0.38,"paint"],"big_lamp":True})
chalet("Edelweiss Chalet",2,111,roles=[["skis","store"],["living","kitchen"],["bed","bed"]],trim=[0.09,0.20,0.34,"paint"],hall=-1,firewood=["S",1],**deck2)
chalet("Gentian Chalet",2,126,roles=[["workshop","store"],["living","kitchen"],["bunk","bed"]],trim=[0.12,0.27,0.18,"paint"],firewood=["S",1],style="dark",**deck2)
chalet("Ibex Chalet",2,160,11,roles=[["skis","store"],["living","kitchen"],["bed","books"]],trim=[0.46,0.11,0.08,"paint"],firewood=["S",1],**deck2)
# Middle Lane (15, back door 21)
chalet("Stoat Chalet",3,44,roles=[["store","skis"],["living","kitchen"],["bed","bunk"]],trim=[0.36,0.28,0.10,"paint"],firewood=["S",1],style="dark",**deck2)
house("Hotel",3,79,22,{"style":"chalet","ridge":"ew","pitch":0.62,"hall":2,"room":44,"roles":[["lobby","dining","skis","kitchen"],["hotel"],["bar","living","hotel"],["hotel"]],"sign":"HOTEL","sign_col":[0.36,0.09,0.07],"wall":[0.74,0.71,0.64],"wall2":[0.70,0.665,0.59],"surround":[0.36,0.25,0.16,"wood"],"trim":[0.36,0.10,0.07,"paint"],"decks":[1,2,3],"fairy":True,"lit":1.0,"big_lamp":True,"blank":0.0,
  "open":[[0,"S",2,"wide"],[0,"S",0,"door"],[0,"S",5,"door"],[1,"S",0,"door"],[1,"S",5,"door"],[2,"S",1,"door"],[2,"S",4,"door"],[3,"S",0,"door"],[3,"S",5,"door"],[2,"N",2,"door"],[2,"N",5,"door"]]},floors=4)
chalet("Snowdrop Chalet",3,110,roles=[["skis","store"],["living","kitchen"],["bed","bed"]],trim=[0.46,0.11,0.08,"paint"],firewood=["S",1],**deck2)
chalet("Chamois Chalet",3,125,roles=[["store","workshop"],["living","kitchen"],["bunk","bed"]],trim=[0.09,0.20,0.34,"paint"],hall=-1,firewood=["S",1],style="dark",**deck2)
chalet("Eagle Chalet",3,160,11,roles=[["skis","store"],["living","kitchen"],["bed","books"]],trim=[0.12,0.27,0.18,"paint"],firewood=["S",1],**deck2)
# Upper Lane (21, the slope behind)
for i,(nm,x,w) in enumerate([("Lynx Chalet",48,10),("Badger Chalet",63,10),("Dormouse Chalet",79,10),("Old Chalet",95,11),("Otter Chalet",112,10),("Squirrel Chalet",128,10)]):
    chalet(nm,4,x,w,roles=[["skis","store"],["living","kitchen"],[["bed","bed"],["bunk","bed"],["bunk","books"]][i%3]],trim=[[0.46,0.11,0.08,"paint"],[0.12,0.27,0.18,"paint"],[0.09,0.20,0.34,"paint"],[0.36,0.28,0.10,"paint"]][i%4],
        hall=-1 if i%2 else 0,firewood=["S",1],style="dark" if i%3==1 else "chalet",**deck2)
B.insert(0,["Lower Station",90,32,34,14,2,0,{"style":"station","z0":6,"face":"N","front_floor":0,"back_floor":0,"hall":5,"roles":[["tickets","engine"],["panorama","office"]],"sign":"STATION","sign_at":0.32,"sign_col":[0.10,0.13,0.16],"big_lamp":True,
  "open":[[0,"S",2,"gate"],[0,"N",2,"wide"],[0,"S",8,"gate"],[0,"N",8,"door"],[0,"S",5,"door"],[0,"N",5,"door"]]+[[1,"S",i,"shop"] for i in range(10)]+[[1,"N",i,"shop"] for i in range(5)]}])

t=lambda x,y,h:[r1(x),r1(y+bend(x)),h]
lanes=[
 {"name":"Lower Lane","w":4.6,"pack":0.85,"pts":[t(x,69.8,9) for x in (41,56,72,90,110,130,148,164,176)]},
 {"name":"Middle Lane","w":4.6,"pack":0.8,"pts":[t(x,89.3,15) for x in (41,56,72,90,110,130,148,164,176)]},
 {"name":"Upper Lane","w":4.6,"pack":0.8,"pts":[t(x,108.5,21) for x in (41,56,72,90,110,130,148,164,173)]},
 {"name":"Sledge Lane","w":4.4,"pack":0.9,"soft":3.2,"pts":[[77.5,49,6],[77.5,55,6.6],[77,62,8.1],[75,67,9],[71.5,72,9.6],[66,78,12],[60.5,84,14.6],[58.5,88.5,15.2],[61.5,93.5,17.2],[67,98,19.4],[72,103,21]]},
 {"name":"Lantern Lane","w":4.4,"pack":0.9,"soft":3.2,"pts":[[145.5,49,6],[145.5,56,6.5],[144.8,64,8.3],[143,70,9],[144.5,76,10.4],[150,82,13],[154,88,15],[153,93.5,16.7],[147.5,99,19.2],[143,104.5,21]]},
 {"name":"the road","w":6.4,"pack":0.95,"soft":5.0,"pts":[[152,105,21],[162,108.5,21.4],[166.5,114.5,22.4],[161,121,23.9],[146,124,25.8],[122,126.5,28.8],[100,130,31.6],[83,134.5,33.8],[76,140.5,35.2],[82,147,36.6],[98,150,38.3],[118,151.5,40.2],[133,154.5,41.4],[138,160,42],[130,165.5,42]]},
]
stairs=[
 {"name":"Station Steps","w":3.4,"steps":True,"soft":1.8,"pts":[[96.5,54.5,6],[96.5,65.8,9]]},
 {"name":"Hotel Steps","w":3.2,"steps":True,"soft":1.8,"pts":[[105.5,89.2,15],[105.5,100.8,21]]},
 {"name":"Fox Steps","w":2.8,"steps":True,"soft":1.8,"pts":[[123.5,71.8,9],[123.5,83.4,15]]},
]
ridge=[[133,214,56],[141,206,55.1],[147,196,54.0],[152,186,52.9],[158,176,51.7],[164,167,50.6],[169,157,49.3],[174.5,147,48.0],[181,138,46.7],[188,129,45.3],[194,120,44.0],[200,111,42.8],[204,104.6,42.0]]
inside={
 "rooms":[
  {"name":"Main Tunnel","rect":[124,175.6,4,11.6],"z":42,"h":3.6,"arch":"ns","lamps":[[2,2.4],[2,6.4],[2,10.2]],"real":[1],"light":"warm","power":0.55,"red":[["E",1.2],["W",7.6]],"stuff":[["crates",0.05,3.0,1]],"arrows":[["W",9.4,"right"]]},
  {"name":"Cross Tunnel","rect":[100,187.2,48,3.6],"z":42,"h":3.6,"arch":"ew","lamps":[[4,1.8],[10,1.8],[16,1.8],[22,1.8],[28,1.8],[34,1.8],[40,1.8],[45.5,1.8]],"real":[1,3,5,7],"light":"white","power":0.55,"red":[["N",8.8],["N",24.2],["S",43.2]],"pipe_side":"S","stuff":[["crates",7.6,0.05,0],["barrels",30.4,2.75,2],["crates",37.6,0.05,0],["sandbags",19.4,0.1,0]],"arrows":[["N",20.5,"left"],["N",30.5,"right"]]},
  {"name":"Guard Room","rect":[129.2,177,10,9],"z":42,"h":3.3,"look":"concrete","lamps":[[2.6,4.5],[7.4,4.5]],"roles":["guard"]},
  {"name":"Ammo Store","rect":[140.4,177,10,9],"z":42,"h":3.3,"look":"mixed","lamps":[[2.6,4.5],[7.4,4.5]],"roles":["ammo"]},
  {"name":"Store Room","rect":[113.6,177,9.2,9],"z":42,"h":3.3,"look":"mixed","light":"warm","lamps":[[2.4,4.5],[6.8,4.5]],"roles":["store"],"stuff":[["bigcrates",3.2,3.4,0]]},
  {"name":"Generator Hall","rect":[117.4,192,20,15],"z":42,"h":7.0,"look":"mixed","lamps":[[3.4,3.5,5.6],[10,3.5,5.6],[16.6,3.5,5.6],[3.4,11.5,5.6],[10,11.5,5.6],[16.6,11.5,5.6]],"power":1.05,"reach":10,"real":[0,2,3,5],"dark":0.24,
     "stuff":[["generator",3.6,3.0,0],["generator",10.8,9.2,0],["tank",16.8,0.4,0],["bigcrates",3.4,10.4,0],["desk",0.3,6.4,1],["drumrow",12.6,0.2,0],["bigcrates",11.6,4.6,0],["locker",0.2,12.0,1]]},
  {"name":"Bunk Room","rect":[138.8,192,12,9.4],"z":42,"h":3.3,"look":"concrete","light":"warm","lamps":[[3,4.7],[9,4.7]],"roles":["bunk","bunk"]},
  {"name":"Mess","rect":[138.8,202.6,12,8.6],"z":42,"h":3.3,"look":"concrete","light":"warm","lamps":[[3,4.3],[9,4.3]],"roles":["mess"]},
  {"name":"Workshop","rect":[104,192,12.2,9.6],"z":42,"h":3.5,"look":"mixed","lamps":[[3,4.8],[9.2,4.8]],"roles":["workshop"],"stuff":[["cart",8.6,3.6,0]]},
  {"name":"North Tunnel","rect":[112.6,208.2,25,3.2],"z":42,"h":3.5,"arch":"ew","lamps":[[2.5,1.6],[8.5,1.6],[14.5,1.6],[21,1.6]],"real":[1,3],"light":"warm","power":0.5,"red":[["S",18.6],["S",1.2]],"pipe_side":"N","stuff":[["crates",15.4,2.1,2]],"arrows":[["S",3.4,"right"]]},
  {"name":"Control Room","rect":[93,176.4,16,9.6],"z":47,"h":3.4,"look":"concrete","lamps":[[3.6,6.4],[8,6.4]],"power":0.62,"dark":0.24,"roles":["screens"],"stuff":[["longtable",2.4,3.0,0],["files",6.6,9.1,2],["bookcase",3.2,9.2,2]]},
  {"name":"Office","rect":[92.2,192,9.6,9.0],"z":47,"h":3.3,"look":"concrete","light":"warm","lamps":[[2.6,4.5],[7,4.5]],"roles":["safe"],"safe":True,"pipes":False},
  {"name":"Radio Room","rect":[92.2,202.2,9.6,9.2],"z":47,"h":3.3,"look":"concrete","lamps":[[2.6,4.6],[7,4.6]],"roles":["servers"]},
  {"name":"Upper Tunnel","rect":[87.2,177,3.6,34],"z":47,"h":3.6,"arch":"ns","lamps":[[1.8,3],[1.8,8.6],[1.8,14.4],[1.8,20],[1.8,26],[1.8,31.4]],"real":[1,3,5],"light":"white","power":0.5,"red":[["E",4.8],["E",22.0],["E",33.0]],"pipe_side":"W","stuff":[["crates",0.05,10.6,1],["barrels",2.75,23.4,3]],"arrows":[["E",16.6,"left"]]},
  {"name":"the stairs up","rect":[84.6,212.4,8.8,4.2],"z":47,"h":12.0,"floors":4,"shaft":True,"look":"concrete","exit":["N",0.95],"lamps":[[4.4,0.3,3.0],[8.3,2.1,5.4],[4.4,3.9,8.4],[3.0,0.3,11.4]],"real":[0,1,2],"power":0.8,"pipes":False},
 ],
 "doors":[
  ["","Main Tunnel",126,2.8,2.4,"portal",2.2],
  ["Main Tunnel","Cross Tunnel",126,3.4,2.4,"rock"],
  ["Main Tunnel","Guard Room",181.5,1.5,2.3,"steel"],
  ["Main Tunnel","Store Room",181.5,1.5,2.3,"steel"],
  ["Guard Room","Cross Tunnel",134,1.5,2.3,"steel"],
  ["Guard Room","Ammo Store",180.5,1.5,2.3,"steel"],
  ["Ammo Store","Cross Tunnel",145.4,1.5,2.3,"steel"],
  ["Store Room","Cross Tunnel",117,1.5,2.3,"steel"],
  ["Cross Tunnel","Workshop",108,1.6,2.3,"steel"],
  ["Cross Tunnel","Generator Hall",121.4,2.0,2.4,"yellow"],
  ["Cross Tunnel","Generator Hall",133,2.0,2.4,"yellow"],
  ["Cross Tunnel","Bunk Room",142.6,1.5,2.3,"steel"],
  ["Workshop","Generator Hall",199.4,1.6,2.3,"steel"],
  ["Generator Hall","Bunk Room",199.6,1.5,2.3,"steel"],
  ["Generator Hall","North Tunnel",127.6,1.8,2.35,"yellow"],
  ["Bunk Room","Mess",147,1.5,2.3,"steel"],
  ["North Tunnel","Mess",209.8,1.5,2.35,"steel"],
  ["Cross Tunnel","Upper Tunnel",189,2.4,2.4,"rock"],
  ["North Tunnel","Radio Room",209.8,2.0,2.35,"rock"],
  ["Upper Tunnel","Control Room",179.0,1.5,2.3,"steel"],
  ["Upper Tunnel","Control Room",184.4,1.5,2.3,"steel"],
  ["Upper Tunnel","Office",196.4,1.5,2.3,"steel"],
  ["Office","Radio Room",99.4,1.4,2.3,"steel"],
  ["Upper Tunnel","Radio Room",206.6,1.5,2.3,"steel"],
  ["Upper Tunnel","the stairs up",89,1.8,2.4,"yellow"],
 ],
 "windows":[["Control Room","S",101,9.4,0.95,2.6,2.0]]
}
plan={
 "id":"avalanche","name":"Avalanche Station",
 "about":"Level 3, a radar station in the Alps, in snow. Metres; x = east, y = north, (0,0) = the bottom left corner. One smooth mountainside (place_avalanche_ground.gd explains land, lanes, yards, ridge), 24 houses (the station among them) on three terraces that follow it, and 15 rooms and tunnels inside the mountain (inside: place_avalanche_room.gd). Front doors are on one lane, back doors one or two floors higher on the next. The run at the end goes from the dish south along the ridge.",
 "size":[260,260],"rim":14,"water":-137.4,"heights":[2.0,63.0],"map":[36,8,218,254],
 "land":{"profile":[[-900,-139],[-430,-138],[-300,-112],[-180,-78],[-90,-46],[-30,-21],[0,-7],[10,0.5],[15,6],[54,6],[66,9],[73.5,9],[85.5,15],[93,15],[105,21],[112,21],[125,25],[139,31.5],[154,38.8],[161.5,42],[190,43]],
  "bend":BEND,
  "massif":[[160,52.5],[176,53.5],[184,56.5],[198,57.6],[207,56.4],[251,56],[254,54.6],[262,45],[300,14],[400,-55],[700,-120],[1200,-139]],
  "cliff":[174.4,86,152],
  "east":[[-100,176],[20,178],[70,182],[96,196],[104,205],[129,190],[167,166],[206,143],[214,138],[252,137],[300,128]],
  "reach":800},
 "lanes":lanes+stairs,"ridge":ridge,"ridge_w":6.4,"ridge_ends":[[[129.6,208.9],[199.7,104.8]],[[135.8,217.4],[208.3,104.8]]],
 "yards":[
  {"name":"the station square","kind":"square","rect":[60,46,86,7.4],"h":6,"soft":2.5,"pack":0.7},
  {"rect":[42,16,46,31],"h":6,"soft":2.5,"pack":0.25},{"rect":[126,16,50,31],"h":6,"soft":2.5,"pack":0.25},
  {"name":"the platform","kind":"quay","rect":[88,12,38,20],"h":6,"pack":0,"dig":0.001,"soft":0.1},
  {"rect":[91,-12,32,41],"dig":7.5,"soft":2.6},
  {"name":"the kennel yard","kind":"yard","rect":[93.2,71,10.4,7.6],"h":9,"soft":1.5,"pack":0.75},
  {"name":"the tunnel yard","kind":"yard","rect":[111,160.5,31.5,13.5],"h":42,"soft":3.0,"hard":"n","pack":0.75},
  {"name":"the plateau","kind":"yard","rect":[84,208.6,52,42],"h":56,"soft":3.2,"bare":0.75,"pack":0.35},
  {"name":"the plateau","rect":[70,233,15,10],"h":55.8,"soft":3.0,"bare":0.5,"pack":0.3},
 ],
 "pads":pads,
 "holes":[[84.3,212.1,93.7,216.9]],
 "decks":[[88,12,17.6,20,6],[108.4,12,17.6,20,6],[105.6,17.6,2.8,14.4,6],[199.4,94,3.2,10.6,42],[205.4,94,3.2,10.6,42],[202.6,99.4,2.8,5.2,42]],
 "ice":[[70.5,73.5,2.6],[64.5,95.8,2.4],[118,69.0,2.8],[146.5,78.5,2.6],[150.0,96.6,2.3],[92,86.2,2.6],[136,103.6,2.8],[164.5,112,3.2],[90,132.5,3.4],[78,143.5,3.0],[126,152.6,3.2],[120,166,3.0],[96,222,3.4],[122,240,3.6],[154,182,2.4],[177.5,142.5,2.6]],
 "zones":[["the slope above the village",40,118,134,42]],
 "styles":{
  "chalet":{"fh":3.0,"face":"S","front_floor":0,"wall":[0.52,0.50,0.47,"masonry"],"wall2":[0.40,0.27,0.17,"boards"],"stone":True,"trim":[0.36,0.10,0.07,"paint"],"inside":[[0.56,0.42,0.28,"boards"],[0.60,0.46,0.31,"boards"],[0.50,0.37,0.25,"boards"]],"floor0":[0.43,0.42,0.40,"floortile"],"floor1":[0.46,0.35,0.24,"boards"],"beams":True,"pots":False,"shutters":True,"blank":0.06,"lit":0.9,"hall":0,"daylight":0.4,"rail":[0.42,0.28,0.17,"wood"]},
  "dark":{"like":"chalet","wall2":[0.255,0.17,0.115,"boards"],"rail":[0.30,0.20,0.13,"wood"],"fairy":True},
  "shop":{"like":"chalet","wall":[0.72,0.69,0.62],"lit":1.0,"fairy":True,"decks":[1],"open":[[1,"S",1,"door"]]},
  "station":{"fh":3.9,"run":5.4,"ridge":"ew","pitch":0.44,"past":0.9,"eaves":0.8,"wall":[0.50,0.50,0.485,"concrete"],"wall2":[0.35,0.24,0.155,"boards"],"stone":True,"trim":[0.16,0.18,0.19,"paint"],"tall":1.22,"inside":[[0.60,0.585,0.55,"concrete"],[0.58,0.44,0.30,"boards"]],"floor0":[0.44,0.44,0.43,"floortile"],"floor1":[0.46,0.35,0.24,"boards"],"beams":True,"pots":False,"shutters":False,"blank":0.0,"lit":1.0,"room":999,"icicles":1.2,"dry":True}
 },
 "buildings":B,"inside":inside,
 "edges":[[[41.4,15.6],[41.4,121],[55,128],[62,144],[72,154],[96,158.5],[110.4,162.5],[110.4,173.8]],[[142.8,173.8],[142.8,166],[146,156],[152,144],[160.5,129.5],[169.0,122.5],[173.4,113.4],[173.4,105.6],[171.4,102.6],[171.4,90.6],[173.4,86],[176.6,78],[176.6,15.6]],[[176.6,16.2],[126.2,16.2],[126.2,12.2]],[[126.2,12.3],[108.3,12.3],[108.3,17.7],[105.7,17.7],[105.7,12.3],[87.8,12.3]],[[87.8,12.2],[87.8,16.2],[41.4,16.2]]],
 "walked":[
  [[40.5,16],[87.5,16],[87.5,11.5],[126.5,11.5],[126.5,16],[177.4,16],[177.4,78.4],[174.2,86.4],[174.2,113.6],[169.8,123.2],[161.2,130.2],[152.8,144.6],[146.8,156.4],[143.6,166.4],[143.6,174.4],[109.6,174.4],[109.6,163],[95.6,159.3],[71.6,154.8],[61.4,144.6],[54.4,128.8],[40.5,121.6]],
  [[83.6,208.2],[129.6,208.2],[137.4,209.0],[137.4,217.6],[136.4,217.6],[136.4,250.8],[83.6,250.8],[83.6,243.4],[69.8,243.4],[69.8,232.6],[83.6,232.6]],
  [[199.0,106],[199.0,93.6],[209.0,93.6],[209.0,106]]],
 "rims":[
  {"h":[49.5,64],"pts":[[84.2,176.6],[151,176.6]]},
  {"h":[53.5,75],"pts":[[84.2,217.2],[84.2,233.2],[70.4,233.2],[70.4,242.8],[84.2,242.8],[84.2,250.2],[135.8,250.2],[135.8,217.4]]},
  {"h":[53.5,75],"pts":[[84.2,217.2],[84.2,208.9],[129.6,208.9]]},
  {"h":[39,58],"pts":[[199.7,104.8],[199.7,94.3],[202.5,94.3],[202.5,99.5],[205.5,99.5],[205.5,94.3],[208.3,94.3],[208.3,104.8]]}],
 "sandbags":[[95.5,49.6,12],[131.5,49.8,-10],[70.0,69.6,80],[108.4,68.0,90],[138.6,69.4,90],[80,103.8,90],[122,103.0,90],[118.5,163.6,8],[133.6,164.6,-14],
   [95.6,220.6,60],[92.6,227.4,90],[97.8,246.4],[113.4,217.4],[121.8,214.0,-20],[126.6,222.8,90],[127.6,233.6,90],[117.4,245.8,15],[113.0,232.6,70]],
 "drums":[[66.6,50.6],[139.2,49.6],[121.6,86.8],[110.6,70.8],[156.4,103.4],[116.4,170.8],[137.6,170.2],[89.2,246.6],[131.4,240.4],[120.8,227.4],[109.8,214.6]],
 "machine_guns":[{"at":{"in":"Hotel","floor":3,"u":11.0,"v":-0.62},"look":[0,-1],"in":"Hotel","floor":3},{"at":[126.0,168.4],"look":[0,-1],"in":"the tunnel yard","floor":0},{"at":[108.0,229.6],"look":[1,-0.6],"in":"the plateau","floor":0}],
 "mounts":[[94.6,229.6,275],[125.0,224.6,105]],
 "waves":{"village":{"from":[167.5,103.6],"to":[98.4,69.6]},"road":{"from":[136.0,168.6],"to":[98.0,150.0]},"tunnel":{"from":[146.6,205.0,42],"to":[101.0,184.0,47]},"plateau_east":{"from":[149.5,191.0],"to":[122,226]},"plateau_west":{"from":[73.5,238.0],"to":[100,227]}},
 "kennel":[98.6,76.9],"dish":[104.0,237.0,56],
 "spots":{
  "arrive":[107.0,21.0],
  "cabin_way":[[107,-420,-112],[107,-300,-82],[107,-200,-55],[107,-110,-30],[107,-45,-11],[107,-8,0.6],[107,14.8,6.05]],
  "hut":[98.6,73.6],
  "tunnel_door":[126.0,171.6],
  "generators":[[121.2,193.6,42],[131.8,206.0,42]],
  "control":[97.4,181.0,47],
  "plateau":[114.0,226.6],
  "dish_legs":[[100.4,232.5],[107.6,232.5]],
  "cabin":[204.0,101.0],
  "cabin_out":[[204,96.7,42.05],[204.6,80,37.6],[206,50,29.4],[208,10,17],[211,-60,-6],[215,-160,-40],[220,-300,-82],[224,-420,-112]],
  "run":[[117.0,228.0],[125.0,220.6],[133.0,214.0],[141.0,206.0],[147.0,196.0],[152.0,186.0],[158.0,176.0],[164.0,167.0],[169.0,157.0],[174.5,147.0],[181.0,138.0],[188.0,129.0],[194.0,120.0],[200.0,111.0],[204.0,103.6]],
  "crates":[[102.4,29.2],[88.6,51.6],[101.6,72.4],[108.0,86.0],[158.8,108.8],[121.4,170.6],[137.6,193.0,42],[111.0,220.0]]
 },
 "route":[[107.0,21.0],[96,24.6],[86.4,30],[84.6,42],[79,50],[77.3,58],[75.6,66.4],[84,69],[96,69],[110,68.6],[124,68.8],[138,69.3],[145.2,76.6],[150.4,82.6],[153.8,88.6],[152.0,94.6],[147.0,99.6],[145,104.6],[153,105.4],[162,108.6],[166.2,114.6],[160.6,121],[146,124],[122,126.6],[100,130],[83,134.6],[76.6,140.6],[82,147],[98,150],[118,151.6],[132,154.6],[136.4,160],[131,166],[126.0,171.6]],
 "groups":{"station":["Lower Station","Ski Hire"],"low":["Fir Chalet","Marmot Chalet","Edelweiss Chalet","Gentian Chalet"],"high":["Snowdrop Chalet","Chamois Chalet","Eagle Chalet","Dormouse Chalet","Old Chalet","Hotel"],
  "tunnel":["Guard Room","Ammo Store","Store Room","Generator Hall","Bunk Room","Mess","Workshop","Control Room","Office","Radio Room"]},
 "guards":{
  "station":[[96.0,27.4],[117.6,25.6],[98.4,37.6,6],[121.8,36.2,6],[90.6,49.0],[119.0,49.8]],
  "low":[[78.4,58.6],[88.0,69.4],[104.6,69.0],[121.0,68.6],[134.6,69.4],[147.4,55.4],[62.4,69.8],[158.4,71.0]],
  "high":[[95.2,86.0],[113.6,85.8],[132.0,86.2],[156.6,89.0],[84.6,103.6],[107.6,103.4],[126.4,103.6],[146.2,105.4]],
  "road":[[163.6,117.6],[134.0,125.4],[104.6,129.2],[80.6,142.4],[110.0,151.0],[129.4,163.4]],
  "tunnel":[[126.0,184.0,42],[133.6,181.8,42],[116.0,182.4,42],[108.8,189.2,42],[128.6,189.4,42],[141.6,188.8,42],[122.4,199.6,42],[130.6,199.6,42],[112.2,198.6,42],[130.0,209.6,42],[89.0,184.0,47],[89.0,203.0,47],[100.4,183.6,47],[105.0,179.2,47]],
  "plateau":[[90.0,221.8],[98.6,216.0],[107.8,221.0],[118.4,221.6],[128.0,217.8],[130.6,229.4],[121.0,238.4],[110.6,244.2],[93.4,241.8],[88.8,232.4]]},
 "things":[
  ["snowmobile",70.4,48.4,20],["snowmobile",73.0,47.6,28],["snowmobile",152.6,48.6,-60],["snowmobile",95.4,66.2,100],["snowmobile",135.0,171.2,70],["snowmobile",139.4,163.0,-35],["snowmobile",88.4,238.4,100],["snowmobile",127.6,245.4,30],
  ["groomer",160.6,42.6,-70],["groomer",116.6,166.6,80],
  ["sledge",60.6,52.6,15],["sledge",59.4,51.6,40],["sledge",109.6,53.0,80],["sledge",88.6,70.9,75],["sledge",137.8,71.6,-20],["sledge",74.6,87.4,80],["sledge",124.0,104.6,10],["sledge",156.4,87.0,60],
  ["crates",92.6,24.4],["barrels",119.6,16.6],["crates",121.6,22.4],["bench",98.2,31.2],["bench",116.6,31.2],["crates",110.8,28.6],["barrier",100.8,15.2,90],["barrier",113.4,15.4,90],["barrier",97.0,19.6],["barrier",117.8,20.4],
  ["heap",54.4,49.4],["heap",124.6,50.6],["heap",164.4,50.8],["heap",48.6,42.0],["heap",136.0,40.0],["heap",168.6,28.0],["heap",64.0,30.0],["heap",147.0,28.6],
  ["fir",52.6,45.0],["fir",58.0,38.6],["fir",48.0,30.6],["fir",66.0,38.4],["fir",74.0,28.6],["fir",80.6,38.0],["fir",55.2,24.6],["fir",134.6,45.4],["fir",131.0,34.0],["fir",142.0,34.6],["fir",153.0,38.0],["fir",166.0,40.2],["fir",171.0,46.6],["fir",157.4,28.0],["fir",138.6,24.4],["fir",170.0,60.8],["fir",166.6,64.4],
  ["fir",57.6,63.4],["fir",79.8,64.2],["fir",112.8,62.6],["fir",128.2,60.4],["fir",56.0,75.4],["fir",76.2,79.8],["fir",74.6,83.0],["fir",138.6,80.4],["fir",157.4,77.6],["fir",109.0,80.6],["fir",139.0,75.0],
  ["fir",56.6,101.0],["fir",76.0,93.0],["fir",103.0,97.6],["fir",122.0,97.8],["fir",139.4,93.6],["fir",157.6,101.4],["fir",137.0,97.4],
  ["fir",60.6,113.0],["fir",76.4,112.0],["fir",92.4,113.4],["fir",109.2,112.6],["fir",125.2,113.0],["fir",142.6,112.6],["fir",147.4,117.6],["fir",153.6,113.6],["fir",45.6,112.0],
  ["fir",52.0,124.0],["fir",66.0,125.0],["fir",74.6,128.0],["fir",90.0,123.0],["fir",106.0,121.6],["fir",118.6,120.8],["fir",134.6,119.8],["fir",68.6,136.0],["fir",92.6,141.4],["fir",106.0,140.0],["fir",119.6,138.2],["fir",131.4,142.0],["fir",143.6,136.6],["fir",153.0,132.0],["fir",140.8,148.0],["fir",88.0,155.0],["fir",104.0,157.0],
  ["rock",95.6,144.6,1.9],["rock",112.6,144.8,1.8],["rock",124.6,134.0,2.4],["rock",136.4,136.0,1.9],["rock",86.4,142.6,1.8],["rock",148.6,130.4,2.2],["rock",112.4,162.6,2.0],["rock",141.6,170.8,2.2],["rock",112.0,172.4,1.7],
  ["rock",86.4,226.4,2.0],["rock",90.2,248.6,2.4],["rock",104.0,249.0,2.1],["rock",125.6,248.8,2.3],["rock",134.4,243.0,2.0],["rock",134.6,226.0,1.8],["rock",98.4,210.2,2.4],["rock",108.0,210.0,1.9],["rock",119.0,210.4,2.5],["rock",82.0,234.4,2.2],["rock",78.4,241.6,2.0],
  ["crates",130.8,162.2],["crates",122.0,158.0],["barrels",114.6,166.0],["crates",99.6,226.0],["crates",121.0,232.4],["bigcrates",110.4,240.6],["bigcrates",118.6,218.6],["crates",129.0,238.0],["barrels",92.0,236.0],["crates",103.0,214.8],["crates",106.6,244.8],["sacks",124.2,229.2],["bigcrates",131.0,222.0],
  ["log",150.0,188.0,40],["rock",171.0,153.6,1.5],["sledge_broken",186.4,131.6,35],
  ["crates",206.4,102.6]
 ],
 "fences":[[[93.4,71.8],[93.4,78.4],[103.4,78.4],[103.4,74.8]],[[45,47],[45,39],[58,33]],[[150,45],[163,33],[172,33]],[[62,20],[84,20]],[[130,20],[158,20]]],
 "views":{
  "arrive":[107.0,21.4,1.65,100,60,14,74],"platform":[118,29.6,1.65,102,8,4,78],"hall":[105.6,33.4,7.65,92,44,6.9,86,"abs"],"panorama":[92,44.4,11.6,112,30,9.6,84,"abs"],"square":[121,50.4,1.65,70,58,10,76],"square_up":[92,48.2,1.65,112,84,17,76],
  "sledge_lane":[77,52,1.65,72,80,13,74],"lower_lane":[128,68.4,1.65,84,72,11,74],"kennel":[104.4,69.4,1.65,92,77,11,74],"middle_lane":[76,85.6,1.65,112,92,18,76],"hotel":[104,84.6,1.65,84,92,20,84],"upper_lane":[142,103.6,1.65,90,108,23,74],"village_down":[100.5,111.4,28.65,106,60,13,82,"abs"],"chute":[107,72,1.65,106,90,17,78],
  "chalet_room":[86.2,55.0,10.65,91.6,65,9.7,88,"abs"],"chalet_top":[112.2,75.6,16.65,119,84.4,16.3,88,"abs"],"skis":[86.2,65.0,7.65,91.4,55,6.8,88,"abs"],"lobby":[79.8,104.2,16.65,85.4,94,15.8,88,"abs"],"engine":[122.6,33.4,7.65,108,45,6.8,84,"abs"],"rescue":[83.2,74.6,10.65,91,84,9.8,88,"abs"],
  "road":[156,123,1.65,110,140,38,74],"road2":[100,149,1.65,128,172,45,74],"yard":[120,157,1.65,126,175,45,76],"door":[126,165,1.65,126,176,44.4,74],
  "main_tunnel":[126.8,176.4,43.65,125.6,190,43.4,80,"abs"],"cross":[146.6,189.4,43.65,110,188.6,43.3,78,"abs"],"generators":[118.4,192.8,43.9,133,203,43.4,86,"abs"],"generators2":[136.4,206.2,43.8,121,195,43.6,86,"abs"],"control":[94,185,48.7,108,178.6,48.0,86,"abs"],"window":[101,179.6,48.65,103,150,40,78,"abs"],"office":[100.8,193,48.6,94,199.6,47.8,86,"abs"],"bunks":[139.8,193,43.6,149,200,42.9,86,"abs"],"mess":[139.8,210,43.6,149,204,42.9,86,"abs"],"upper":[89.6,178,48.6,88.8,206,48.2,80,"abs"],"ramp":[100.8,189,43.8,90,189,46.8,80,"abs"],"stairs":[91.8,213.2,48.6,86,215.8,51.5,90,"abs"],"stores":[121.8,185,43.6,115,178.6,43.0,86,"abs"],
  "plateau":[88,219.6,1.65,112,238,63,78],"dish":[124,219,1.65,104,238,66,80],"plateau_west":[130,236,1.65,86,232,60,76],"ridge":[132,216,1.9,152,186,53.6,74],"ridge2":[163,169,1.65,190,124,44,74],"ridge_back":[186,130,1.65,140,200,62,70],"upper_station":[196.4,117.4,1.65,204.6,99,44.4,70],"cabin":[204,103.4,1.65,205,60,30,78],
  "over":[120,-70,70,115,110,18,62,"abs"],"above":[128,120,265,128,129,20,60,"abs"],"from_east":[285,150,95,120,150,34,62,"abs"],"from_west":[-10,190,110,130,130,28,64,"abs"]
 },
 "spoken":{"Lower Station":"lower station","Ski Hire":"ski hire shop","Bakery":"bakery","Rescue Hut":"rescue hut","Hotel":"hotel","Generator Hall":"generator hall","Control Room":"control room","Office":"office","Radio Room":"radio room","Guard Room":"guard room","Ammo Store":"ammo store","Store Room":"store room","Bunk Room":"bunk room","Mess":"mess","Workshop":"workshop","Main Tunnel":"main tunnel","Cross Tunnel":"cross tunnel","North Tunnel":"north tunnel","Upper Tunnel":"upper tunnel","the plateau":"plateau","the ridge path":"ridge","the tunnel yard":"tunnel door","the station square":"station square","the kennel yard":"kennels",
   **{n:n.lower() for n in H}}
}
for l in plan["lanes"]:
    if l["name"] in ("Sledge Lane","Lantern Lane","the road") or l.get("steps"): l["pts"]=[mv(e) for e in l["pts"]]
for k in ("sandbags","drums","route","ice"): plan[k]=[mv(e) for e in plan[k]]
plan["things"]=[mvk(e) for e in plan["things"]]
for g in plan["guards"]: plan["guards"][g]=[mv(e) for e in plan["guards"][g]]
for w in plan["waves"].values():
    for k in w: w[k]=mv(w[k])
plan["spots"]["hut"]=mv(plan["spots"]["hut"]); plan["kennel"]=mv(plan["kennel"])
plan["spots"]["crates"]=[mv(e) for e in plan["spots"]["crates"]]
for k in ("edges","walked","fences"): plan[k]=[[mv(e) for e in l] for l in plan[k]]
for y in plan["yards"]:
    if y.get("name")=="the kennel yard": y["rect"]=[93.2,73.5,10.4,7.6]
for k,v in plan["views"].items():
    if k in ("chalet_room","chalet_top","skis","lobby","rescue","engine","village_down"): continue
    v[1]=MY(v[0],v[1]); v[4]=MY(v[3],v[4])
plan["zones"]=[["the chute",103.8,73.5,7,14],["the slope above the village",40,124,134,38]]
# ---- write it so that a person can read it
def one(v): return json.dumps(v,ensure_ascii=False,separators=(", ", ": "))
def dump(d):
    out=["{"]
    ks=list(d)
    for i,k in enumerate(ks):
        v=d[k]; end="," if i<len(ks)-1 else ""
        if isinstance(v,dict) and k in("land","styles","waves","spots","groups","guards","views","spoken"):
            out.append('  %s: {'%json.dumps(k))
            sub=list(v)
            for j,s in enumerate(sub): out.append('    %s: %s%s'%(json.dumps(s,ensure_ascii=False),one(v[s]),"," if j<len(sub)-1 else ""))
            out.append('  }'+end)
        elif k=="inside":
            out.append('  "inside": {')
            sub=list(v)
            for j,s in enumerate(sub):
                out.append('    %s: ['%json.dumps(s))
                for q,e in enumerate(v[s]): out.append('      '+one(e)+("," if q<len(v[s])-1 else ""))
                out.append('    ]'+("," if j<len(sub)-1 else ""))
            out.append('  }'+end)
        elif isinstance(v,list) and k in("lanes","yards","buildings","rims","machine_guns","edges","walked"):
            out.append('  %s: ['%json.dumps(k))
            for q,e in enumerate(v): out.append('    '+one(e)+("," if q<len(v)-1 else ""))
            out.append('  ]'+end)
        elif isinstance(v,list) and len(one(v))>260 and isinstance(v[0],list):
            out.append('  %s: ['%json.dumps(k))
            line="    "
            for q,e in enumerate(v):
                s=one(e)+("," if q<len(v)-1 else "")
                if len(line)+len(s)>230: out.append(line.rstrip()); line="    "
                line+=s+" "
            out.append(line.rstrip()); out.append('  ]'+end)
        else: out.append('  %s: %s%s'%(json.dumps(k),one(v),end))
    out.append("}")
    return "\n".join(out)+"\n"
open(OUT,"w").write(dump(plan))
json.load(open(OUT))
for b in B: print(b[0],b[1:7])
