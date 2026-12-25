# The map of "canyon": writes design/canyon.json. Run it from the project folder: python3 tools/plans/canyon.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
import json
P={}
P["id"]="canyon"
P["name"]="Canyon Road"
P["about"]=("Level 6, a drone base cut into red cliffs in the desert. Metres; x = east, y = north, (0,0) = the bottom left corner. The gorge comes down from the west (height 10) to the "
 "roadblock (3), the village climbs three terraces (3, 6.2, 9.4) to the cliff, the terrace (9.4) lies in front of it, the wadi comes up from the south-east, the plateau (18.2) is a ledge above. "
 "How a plan works: scripts/line/site_ground.gd (areas, streets), town_rooms.gd config() (houses), site_props.gd (things), place_base.gd (spots). Only here: \"canyon\" (place_canyon_ground.gd: the rock), "
 "\"inside\" (place_canyon_room.gd: rooms in the rock), \"front\" (place_canyon_front.gd), \"aerials\", \"racks\", \"hangar_gate\" (place_canyon.gd) and more kinds of things (place_canyon_props.gd).")
P["size"]=[300,220]
P["heights"]=[0.0,40.0]
P["rim"]=80
P["lamps_lit"]=False
P["wind"]=[0.85,0.45,0.35]
P["map"]=[2,2,298,192]
P["land"]={"rough":[0.0,17],"reach":1700,"wall":"terrace_wall","steep_surface":"ledge"}
P["surfaces"]={
 "terrace_wall":[0.62,0.42,0.30,"masonry","stone"],
 "ledge":[0.5,0.5,0.5,"strata","stone"],
 "yard":[0.0,0.5,0.0,"desert","sand"],
 "flags":[0.60,0.44,0.32,"ashlar","stone"],
 "stairs":[0.55,0.40,0.29,"concrete","stone"],
 "step_edge":[0.66,0.50,0.37,"concrete","stone"],
}
V1,V2,V3=3.0,6.2,9.4
P["canyon"]={
 "top":33.0,
 "ways":[
  {"name":"Canyon Road","road":True,"pts":[[-62,184,11,5],[-30,180,10.6,5],[2,174,10,5],[21,168,9.6,4.6],[36,154,9,4.4],[39.5,136,8.4,4.2],[51,121,7.8,4.6],[69,113,7.2,4.5],[79,99,6.6,4.3],[74.5,80,5.8,4.5],[80,62,4.9,4.6],[95,52,4,4.9],[112,49,3.1,6.6],[124,48,3,8],[142,48,3,7.6],[160,49,3,7],[176,50.5,3,6.6],[190,57,3.2,6],[198.5,69,4.8,5.8],[202.5,85,6.9,5.8],[205.5,101,8.6,6],[209,116,9.4,7]]},
  {"name":"the wadi","road":True,"pts":[[306,-80,1.7,18],[286,-42,1.8,15],[271,-12,2.2,12],[261,10,2.7,10.5],[252,30,3.4,8.6],[243,50,4.6,8],[235,68,5.9,7.6],[228,86,7.3,7.4],[223,102,8.6,8.4],[221,114,9.4,10]]}],
 "open":[
  [196,116,36,32,9.4,4,0.55,0.8],
  [112,110,74,38,V3,3,0.5,0],
  [184,137,14,11,V3,2,0.3,0.3],
  [116,84,70,29,V2,3,0.5,0],
  [116,50,68,37,V1,3,0.5,0],
  [248,80,26,20,18.2,5,0.8,0.7],
  [226,104.8,36,4.4,9.2,1,0.1,0.5],
  [260,98,8,11.2,18.2,1,0.2,0.7,0.9],
  [252,2,22,21,2.8,5,0.3,0],
  [50,121,13,10.5,7.8,3,0.5,0],
  [78,71,13.5,12.5,5.9,3,0.5,0],
  [42,130.6,6.2,19,8.4,1,0.2,0],
  [65.2,71.6,6,19.4,6.0,1,0.2,0],
  [96.4,42.1,20,4,3.4,1,0.1,0],
  [106.4,117,8.8,17.6,V3,1,0.3,0.4],
  [43,141,6,9.4,11.4,1,0.3,0.75,0.9],[64,71.6,5.6,8.4,8.5,1,0.3,0.75,0.9],[95.6,38,10.4,5.8,6.3,1,0.3,0.75,0.9],
  [196,-90,320,52,1.7,6,3.0,0]],
 "lower":[[191,76,17,16],[191,99,17,19],[190,121,16,21],[212,92,13,21],[240,99,13,15],[150,28,34,24],[205,34,34,20],[226,40,20,18],[290,20,40,20],[240,-20,50,17],[318,-30,40,16]],
 "calm":[[160,146.5,233.5,149.5],[231,121,233,133]],
 "cuts":[[161.8,147.0,232.4,150.6,8.6,28.2],[230.4,121.8,234,132.2,9.0,17.4]],
 "sunk":[[232.5,120,300,160,8.4],[160,148.5,250,190,8.4]],
 "arches":[[31.0,146.5,25.0,49.0,151.5,27.0,1.9,2.6],[67.0,92.0,21.0,87.0,86.0,24.0,2.3,2.2]],
 "buttes":[[330,-150,26,62],[395,-210,40,78],[268,-230,20,46],[470,-120,46,70],[215,-330,44,84],[560,-300,70,96],[330,-420,60,90],[640,-90,60,74],[120,-420,55,70],[760,-420,90,110],[430,-640,90,120]]
}
P["areas"]=[
 {"name":"the village","kind":"yard","rect":[112,56,73,28],"h":V1,"surface":"yard"},
 {"name":"the middle terrace","kind":"terrace","rect":[112,84,76,26],"h":V2,"surface":"yard"},
 {"name":"the upper terrace","kind":"terrace","rect":[108,110,80,42],"h":V3,"surface":"yard"},
 {"name":"the well","rect":[148,60,14,11],"h":V1,"surface":"flags"},
 {"name":"the middle terrace","rect":[133,86,36,8],"h":V2,"surface":"flags"},
 {"name":"the upper terrace","rect":[126,130,46,7],"h":V3,"surface":"flags"},
 {"name":"the west ledge","kind":"terrace","rect":[104,126,11.1,10],"h":13.4,"surface":"ledge","wall":"ledge"},
]
st=lambda n,w,pts,**k: dict({"name":n,"w":w,"steps":True,"surface":"stairs","wall":"ledge","pts":pts},**k)
P["streets"]=[
 st("the potter's steps",2.8,[[136.2,78.4,V1],[136.2,84,V2]],wall="terrace_wall"),
 st("the spice steps",2.8,[[166,78.4,V1],[166,84,V2]],wall="terrace_wall"),
 st("the baker's steps",2.8,[[135,104.4,V2],[135,110,V3]],wall="terrace_wall"),
 st("the wide steps",4.0,[[166.4,104.4,V2],[166.4,110,V3]],wall="terrace_wall"),
 st("the goat path",4.0,[[240,107,9.2],[262,107,18.2]]),
 st("the west ledge",2.2,[[114,117.4,V3],[114,126,13.4]]),
 st("the gorge",2.0,[[44.2,134.6,8.4],[44.2,141,11.4]]),
 st("the gorge",2.0,[[68.4,86.6,6.1],[68.4,80,8.5]]),
 st("the gorge",2.0,[[112,42.4,3.3],[106,42.4,6.3]]),
]
P["zones"]=[["the gorge",0,60,110,130],["the gorge",60,30,52,60],["the roadblock",106,36,26,20],["Canyon Road",132,34,58,28],["the terrace road",186,50,26,66],["the terrace",190,110,44,39],["the wadi",212,-10,75,120],["the plateau",246,78,30,31],["the cliff path",226,103,36,7]]
# ---------------------------------------------------------------- houses
SW=[0.72,0.50,0.36]
P["styles"]={
 "stone":{"make":"village","fh":3.2,"daylight":0.42,"wall":[0.70,0.49,0.35,"masonry"],"stone":True,"trim":[0.12,0.34,0.42,"paint"],"inside":[[0.74,0.60,0.47],[0.66,0.55,0.45],[0.72,0.66,0.55]],"floor0":[0.68,0.50,0.35,"ashlar"],"floor1":[0.58,0.44,0.33,"concrete"],"terrace":[0.64,0.47,0.35,"concrete"],"shutters":True,"pots":False,"lit":0.25,"blank":0.12,"hall":0,"roles":[["majlis","village_kitchen"],["bed","living"],["store","bed"]],"roof_things":["carpets","tank","lowwall","jars_roof","laundry"]},
 "plaster":{"like":"stone","stone":False,"wall":[0.78,0.60,0.45],"trim":[0.10,0.30,0.46,"paint"],"band":[0.52,0.24,0.15]},
 "rose":{"like":"plaster","wall":[0.76,0.49,0.38],"trim":[0.13,0.36,0.30,"paint"],"band":[0.80,0.66,0.50]},
 "sand":{"like":"plaster","wall":[0.82,0.69,0.52],"trim":[0.44,0.20,0.10,"paint"],"band":[0.60,0.34,0.20]},
 "post":{"like":"stone","fh":3.0,"flat":True,"shutters":False,"trim":[0.24,0.25,0.18,"paint"],"roles":[["post"]],"room":999,"lit":1.0,"blank":0.0},
}
P["buildings"]=[
 ["Tea House",120,74,14,10,1,1,{"style":"sand","shop":True,"room0":999,"roles":[["teahouse"]],"sign":"TEA","sign_col":[0.12,0.30,0.34],"awning":[0.52,0.14,0.09],"lit":1.0,"back_floor":-1,"open":[[0,"E",1,"door"]],"roof_things":["cushions","cushions","pergola","jars_roof","lowwall"],"roof_way":2}],
 ["Pottery",139,74,11,10,1,1,{"style":"stone","room0":999,"roles":[["pottery"]],"sign":"POTTERY","sign_col":[0.45,0.20,0.09],"lit":1.0,"back_floor":-1,"open":[[0,"S",1,"wide"],[0,"E",1,"door"]],"roof_things":["jars_roof","jars_roof","lowwall","carpets"],"roof_way":1}],
 ["Weaver's House",154,74.5,10,9.5,2,1,{"style":"rose","roles":[["weaver","store"],["bed","living"]],"awning":[0.16,0.36,0.40],"back_floor":1}],
 ["Spice Shop",169,74,12,10,1,1,{"style":"plaster","shop":True,"roles":[["spices","store"]],"sign":"SPICES","sign_col":[0.50,0.28,0.06],"awning":[0.62,0.40,0.10],"lit":1.0,"back_floor":-1,"open":[[0,"W",0,"door"]],"roof_things":["carpets","tank","lowwall","jars_roof"],"roof_way":2}],
 ["Baker's House",122,100,11,10,2,1,{"style":"plaster","roles":[["bakehouse","village_kitchen"],["bed","living"]],"back_floor":1}],
 ["Carpet House",138,100,12,10,1,1,{"style":"rose","shop":True,"room0":999,"roles":[["carpets_shop"]],"sign":"CARPETS","sign_col":[0.44,0.10,0.10],"awning":[0.44,0.10,0.12],"lit":1.0,"back_floor":-1,"open":[[0,"E",1,"door"]],"roof_things":["carpets","carpets","lowwall","cushions"],"roof_way":1}],
 ["Tall House",153,100.5,10,9.5,3,1,{"style":"stone","roles":[["majlis","village_kitchen"],["bed","living"],["radio","bed"]],"back_floor":1,"roof_things":["lowwall","crates","jars_roof"],"roof_clear":[[4.6,1.2,5,7.2]]}],
 ["Potter's Home",170,100,11,10,2,1,{"style":"sand","roles":[["majlis","village_kitchen"],["bed","bed"]],"back_floor":1}],
 ["Cave House",107,90,11.5,10,1,0,{"style":"stone","flat":True,"doors":False,"back_floor":-1,"room0":60,"z0":V2,"roles":[["majlis","store"]],"open":[[0,"E",0,"door"],[0,"E",2,"door"],[0,"E",1,"window"]]}],
 ["Elder's House",119,141,11,10,2,1,{"style":"sand","grand":False,"surround":[0.70,0.50,0.37,"concrete"],"roles":[["majlis","village_kitchen"],["bed","books"]],"back_floor":-1,"open":[[0,"E",0,"door"]]}],
 ["School Room",134,142,12,9.5,1,0,{"style":"rose","flat":True,"fh":3.4,"room0":999,"roles":[["school"]],"sign":"SCHOOL","sign_col":[0.12,0.26,0.40],"back_floor":-1}],
 ["Smithy",150,141.5,10,10,2,1,{"style":"stone","room0":999,"roles":[["workshop"],["store","bed"]],"back_floor":-1,"open":[[0,"S",1,"wide"]]}],
 ["Teacher's House",140,118,11,10,2,1,{"style":"plaster","roles":[["living","village_kitchen"],["bed","books"]],"back_floor":0}],
 ["Water House",122,118,8,8,1,0,{"style":"stone","flat":True,"room0":999,"roles":[["pump"]],"back_floor":0}],
 ["Guest House",172,113,12,10,2,1,{"style":"rose","face":"N","roles":[["majlis","store"],["hotel","hotel"]],"back_floor":0,"awning":[0.12,0.30,0.38]}],
 ["Canyon Post",53,124.4,6,5,1,0,{"style":"post","z0":7.9,"back_floor":0}],
 ["Bend Post",83.4,75.4,6,5,1,0,{"style":"post","z0":6.0,"back_floor":0}],
]
P["things"]=[]
P["edges"]=[[[3,162],[3,184]],[[240,1],[292,1]]]
P["drums"]=[[58.6,128.6],[88.6,81.4],[101.4,55.0],[123.4,54.0],[172.4,57.4],[207.4,130.2],[222.0,118.8],[229.0,143.6],[199.2,126.0],[248.6,49.4],[251.4,89.6]]
P["sandbags"]=[[114.6,53.6,0],[121.6,44.2,90],[127.6,56.6,90],[208.8,122.4,0],[213.8,120.4,0],[223.0,122.6,0],[201.0,133.6,90],[208.4,137.2,0],[219.6,137.6,0],[226.8,132.8,90],[214.2,127.6,0],[180.6,140.2,90],[161.0,60.6,0],[251.0,93.6,90]]
P["aa"]=[[203.4,141.6,180]]
P["mounts"]=[[212.4,124.0,180],[222.6,126.6,195]]
P["trucks"]={"gorge":[[75,81],[80,62.6],[94,53.4],[109,50.8],[124,50.8],[142,49.4],[160,50],[176,51.6],[188.6,57.2],[197.4,69.4],[201.6,85],[203.8,100],[204.2,109.6],[203.2,118.2]],
 "wadi":[[262,6],[252.4,29],[243.6,49],[235.6,67],[228,85],[222,101],[218.4,109.4]]}
P["car"]=[[263,4],[252.8,29],[244,49],[236.2,67],[229.2,85],[225.5,105.5]]
P["waves"]={"gorge":{"from":[126,48],"to":[208,118]},"plateau":{"from":[262,90],"to":[226,118]},"wadi":{"from":[251.6,31],"to":[222,118]}}
P["route"]=[[117,46],[140,53],[150,66],[166,75],[166,88],[166.4,100],[164,116],[180,142],[200,142],[214,143]]
P["guards"]={
 "gorge":[[46,146,11.4],[66.4,76,8.5],[60.4,123.4],[100.6,41.4,6.3],[121.8,48.6]],
 "village":[[142,66],[160,92],[176,90],[150,133]],
 "storm":[[168,126],[179,144],[195,142.4],[206,134]],
 "cliff":[],"hangar_out":[],"hangar":[]}
P["groups"]={"gorge":["Canyon Post","Bend Post"],"village":["Tea House","Weaver's House","Baker's House","Tall House","Potter's Home","Elder's House","Teacher's House","Guest House"],"cliff":[],"hangar":[]}
P["spots"]={
 "road":[[6,173.4],[21,167.6],[31,160],[37.4,149],[39.6,136],[47,125],[59,117],[70.6,112],[78.6,99.6],[76.6,88],[74.8,77],[80.4,61.8],[94,52],[112,46.6]],
 "gate":[116,45.6],
 "village":[154,64],
 "masts":[[160.2,103.7,15.8],[109.6,130.9,13.4]],
 "storm":[152,113.6],
 "cliff_door":[214,145.6],
 "terrace":[214,132],
 "camel":[186.6,141.6],
 "camel_way":[[186.6,141.6],[195,142.6],[205,140.2],[215,134.6],[222,130],[228.6,127]],
 "hangar_door":[228.8,127],
 "exit":[166,49.4],
 "goodbye":[263,12.4],
 "crates":[[57.2,121.8],[119.4,43.6],[152.4,71.4],[170.6,88.4],[163.4,113],[200.4,145.6],[230.2,135.6],[256.4,84.4]],
}
P["spoken"]={}
P["views"]={
 "gorge1":[10,172,2.2,40,150,14,78],
 "gorge2":[36,155,2.2,40,130,15,78],
 "gorge3":[52,120.4,2.2,76,106,14,78],
 "gorge_up":[74,84,1.7,80,60,28,85],
 "gorge4":[78.6,97,1.7,74,74,12,78],
 "gorge_out":[90,55,1.7,122,49,8,74],
 "gate":[104,50,1.7,135,50,7,74],
 "village":[150,52,1.7,150,100,14,80],
 "village_up":[122,66,1.7,170,96,14,80],
 "middle":[180,93,1.7,130,100,10,80],
 "upper":[126,126,1.7,200,146,18,80],
 "cliff":[206,112,1.7,206,150,20,84],
 "cliff_far":[150,64,8,204,150,20,60],
 "terrace":[199,121,1.7,226,146,16,84],
 "terrace_s":[214,145,1.7,218,100,12,80],
 "wadi":[262,8,1.7,236,70,14,74],
 "desert":[262,16,2.4,300,-80,8,74],
 "plateau":[262,86,1.7,226,120,12,78],
 "path":[222,112,1.7,250,106,16,74],
 "air":[150,10,95,170,120,5,70],
 "air2":[20,60,120,150,110,5,70],
}

# ---------------------------------------------------------------- the cliff
F0,F1,F2=9.4,13.8,18.2
G=1.5
SY=149.2
def lamps(w,d,nu,nv,h=None):
    o=[]
    for i in range(nu):
        for j in range(nv):
            e=[round(w*(i+.5)/nu,2),round(d*(j+.5)/nv,2)]
            if h: e.append(h)
            o.append(e)
    return o
def room(nm,x,y,w,d,z,h,storey,**k):
    e={"name":nm,"rect":[x,y,w,d],"z":z,"h":h,"storey":storey}
    e.update(k)
    return e
R=[]
R.append(room("Great Hall",204,SY,20,16,F0,7.6,0,look="concrete",carved=True,pillars=[[5,4.6],[15,4.6],[5,11.4],[15,11.4]],pillar=1.25,niches=[["W",3.0],["W",12.6],["E",3.0],["E",12.6]],
  lamps=[[5,8,5.6],[10,3.4,5.6],[15,8,5.6],[10,12.6,5.6]],light="warm",power=1.0,reach=9.0,dark=0.26,trays=[["N",4.6]],pipes=False,roles=["none"],
  stuff=[["bigcrates",1.0,0.6,0],["crates",17.6,0.3,0],["sandbags",7.2,6.2,0],["sandbags",10.6,9.4,0],["desk",0.2,6.6,1],["files",0.2,8.6,1],["crates",18.7,7.0,3],["bench",13.0,15.5,2],["bigcrates",16.9,14.4,0],["locker",2.6,15.45,2],["locker",4.0,15.45,2],["rack",6.0,15.4,2],["cart",12.4,0.6,1]]))
R.append(room("Mess",186,SY,14,10.8,F0,3.7,0,look="concrete",carved=True,light="warm",lamps=lamps(14,10.8,2,2),real=[0,3],dark=0.26,roles=["mess"],pipes=False,niches=[["N",3.0]]))
R.append(room("Store",167,SY,15,10.8,F0,3.7,0,look="rock",light="warm",lamps=lamps(15,10.8,2,1),dark=0.24,roles=["pantry"],stuff=[["bigcrates",6.2,4.2,0],["bigcrates",9.6,6.6,0]],pipe_side="W"))
R.append(room("Guard Room",228,SY,12,10.8,F0,3.7,0,look="mixed",lamps=lamps(12,10.8,2,1),dark=0.24,roles=["guard","office"],pipes=False,trays=[["E",2.75]]))
R.append(room("Power Room",208,169.2,14,10,F0,3.8,0,look="mixed",lamps=lamps(14,10,2,2),real=[0,3],power=1.0,dark=0.24,roles=["none"],stuff=[["generator",4.4,1.2,0],["generator",4.4,6.4,0],["barrels",0.2,0.3,0],["locker",12.6,0.15,0]],pipe_side="N",red=[["W",8.6]]))
R.append(room("Drone Repair",167,SY,15,10.8,F1,3.7,1,look="concrete",carved=True,lamps=lamps(15,10.8,2,2),real=[0,3],dark=0.26,roles=["repair"],trays=[["W",2.75]],pipes=False))
R.append(room("Officers' Room",186,SY,14,10.8,F1,3.7,1,look="concrete",carved=True,light="warm",lamps=lamps(14,10.8,2,1),dark=0.28,roles=["plans","office"],niches=[["W",9.0],["E",9.0]],pipes=False))
R.append(room("Bunk Room",167,169.2,15,10,F1,3.7,1,look="rock",light="warm",lamps=lamps(15,10,2,1),dark=0.24,roles=["bunk","bunk"],pipe_side="N"))
R.append(room("Server Room",185,168.2,14,11,F1,3.7,1,look="mixed",lamps=lamps(14,11,2,2),real=[0,3],dark=0.22,roles=["servers","office"],trays=[["N",2.8],["W",2.8]],pipes=False))
R.append(room("Radio Room",206,169.2,17,10,F1,3.6,1,look="mixed",lamps=lamps(17,10,3,1),dark=0.24,roles=["radio","office"],trays=[["N",2.75]],pipes=False,red=[["S",15.8]]))
R.append(room("Map Room",228,169.2,12,10,F1,3.7,1,look="concrete",carved=True,light="warm",lamps=lamps(12,10,2,1),dark=0.26,roles=["map","books","office"],pipes=False,niches=[["N",3.0],["N",9.0]]))
R.append(room("Watch Room",167,SY,15,10.8,F2,3.8,2,look="rock",light="warm",lamps=lamps(15,10.8,2,1),dark=0.28,roles=["bunk","store"],pipes=False))
R.append(room("Upper Hall",186,SY,14,10.8,F2,4.3,2,look="concrete",carved=True,pillars=[[4.6,5.4],[9.4,5.4]],pillar=0.95,light="warm",lamps=[[2.2,5.4,3.6],[7,2.6,3.6],[11.8,5.4,3.6]],dark=0.28,roles=["none"],pipes=False,niches=[["N",9.6]],
  stuff=[["crates",0.2,0.2,0],["bench",5.6,10.3,2],["ammo",12.5,0.4,3],["ammo",12.5,2.0,3],["desk",0.2,7.6,1],["longtable",9.6,7.2,1],["cabinet",2.0,0.05,0],["bookcase",4.2,10.35,2]]))
R.append(room("Control Room",204,SY,20,13.8,F2,4.6,2,look="concrete",carved=True,lamps=[[5,4.6,3.9],[5,10,3.9],[11,4.6,3.9],[11,10,3.9]],power=0.62,dark=0.24,roles=["screens"],trays=[["N",3.2],["W",3.2]],pipes=False,red=[["W",2.0]],
  stuff=[["longtable",3.0,5.6,0],["files",1.6,13.25,2],["files",2.7,13.25,2]]))
R.append(room("Falconer's Room",228,SY,12,10.8,F2,3.8,2,look="concrete",carved=True,light="warm",lamps=lamps(12,10.8,2,1),dark=0.28,roles=["office","living"],pipes=False,niches=[["E",3.0]]))
HX,HY=236.0,114.0
R.append(room("Hangar",HX,HY,40,26,F0,10.0,0,look="rock",pillars=[[11,7.2],[29,7.2],[11,18.8],[29,18.8]],pillar=1.7,lamps=lamps(40,26,4,2,8.8),real=[1,2,4,7],power=1.25,reach=15.0,dark=0.24,pipes=False,trays=[["N",3.3],["S",3.3]],roles=["hangar"],
  stuff=[["bigcrates",1.0,5.4,0],["bigcrates",1.2,19.4,0],["bigcrates",36.6,8.2,1],["crates",38.8,17.6,3],["bigcrates",24.2,19.8,0],["bigcrates",13.6,4.2,0]]))
R.append(room("Drone Workshop",246,144,16,10,F0,4.0,0,look="concrete",carved=True,lamps=lamps(16,10,2,2),real=[0,3],dark=0.26,roles=["repair"],trays=[["N",2.9]],pipes=False))
R.append(room("Battery Room",266,144,12,10,F0,3.8,0,look="mixed",lamps=lamps(12,10,2,1),dark=0.24,roles=["batteries"],trays=[["N",2.8]],pipes=False))
R.append(room("Office",280,121,12,12,F0,3.8,0,look="concrete",carved=True,light="warm",lamps=lamps(12,12,2,2),real=[0,3],dark=0.28,roles=["safe","office"],safe=True,pipes=False,niches=[["E",3.0],["E",9.0]]))
R.append(room("Parts Store",282,137,11,12,F0,3.8,0,look="rock",lamps=lamps(11,12,1,2),dark=0.24,roles=["store","store"],pipe_side="E"))
D=[
 ["","Great Hall",214,3.4,3.8,"great","S",G],
 ["","Store",171,1.7,2.4,"carved","S",G],
 ["","Officers' Room",193,1.8,2.5,"carved","S",G,[6.0,2.2]],
 ["","Watch Room",174.5,1.8,2.5,"carved","S",G,[7.0,2.2]],
 ["","Control Room",207.4,1.8,2.5,"carved","S",G,[5.6,2.4]],
 ["","Control Room",220.6,1.8,2.5,"carved","S",G,[5.6,2.4]],
 ["","Hangar",127,9.0,7.0,"rock","W",4.0],
 ["Store","Mess",154.4,1.7,2.4,"steel"],["Mess","Great Hall",156.4,2.0,2.6,"carved"],["Great Hall","Guard Room",155.0,1.7,2.4,"steel"],["Great Hall","Power Room",214,2.2,2.6,"yellow"],
 ["Store","Bunk Room",171,2.0,2.7,"carved"],["Power Room","Server Room",172.4,2.0,2.7,"yellow"],["Guard Room","Map Room",231,2.0,2.7,"carved"],
 ["Drone Repair","Officers' Room",155.0,1.7,2.4,"carved"],["Drone Repair","Bunk Room",178.4,1.8,2.4,"carved"],["Bunk Room","Server Room",174.6,1.7,2.4,"steel"],["Officers' Room","Server Room",196.6,1.8,2.4,"carved"],
 ["Server Room","Radio Room",177.0,1.8,2.4,"steel"],["Radio Room","Map Room",174.2,1.8,2.4,"steel"],
 ["Server Room","Upper Hall",189,2.0,2.7,"carved"],["Map Room","Falconer's Room",237,2.0,2.7,"carved"],
 ["Watch Room","Upper Hall",154.6,1.8,2.5,"carved"],["Upper Hall","Control Room",157.4,2.0,2.6,"steel"],["Control Room","Falconer's Room",151.4,1.7,2.5,"steel"],
 ["Hangar","Drone Workshop",254,2.6,2.8,"yellow"],["Hangar","Battery Room",271.4,1.8,2.4,"steel"],["Drone Workshop","Battery Room",149.4,1.8,2.4,"steel"],
 ["Hangar","Office",127,1.8,2.5,"steel"],["Office","Parts Store",287,1.7,2.4,"steel"],["Battery Room","Parts Store",146.4,1.7,2.4,"steel"],
]
WN=[
 ["Mess","S",189.4,1.7,1.0,2.5,G],["Mess","S",196.8,1.7,1.0,2.5,G],["Store","S",178.6,1.6,1.1,2.4,G],["Guard Room","S",229.8,1.4,1.0,2.4,G],
 ["Great Hall","S",207.0,1.8,3.9,6.2,G],["Great Hall","S",221.0,1.8,3.9,6.2,G],
 ["Drone Repair","S",170.6,1.8,1.0,2.6,G],["Drone Repair","S",178.4,1.8,1.0,2.6,G],["Officers' Room","S",188.6,1.7,1.0,2.6,G],["Officers' Room","S",197.4,1.7,1.0,2.6,G],
 ["Watch Room","S",169.4,1.7,1.0,2.6,G],["Watch Room","S",179.6,1.7,1.0,2.6,G],["Upper Hall","S",189.0,1.8,1.0,2.9,G],["Upper Hall","S",197.0,1.8,1.0,2.9,G],
 ["Control Room","S",214.0,8.0,0.95,3.0,G],["Falconer's Room","S",229.8,1.4,1.0,2.5,G],
]
P["inside"]={"rooms":R,"doors":D,"windows":WN}
P["front"]={"x":[162,232],"y":147.7,"h":[F0,28.6],"floors":[F0,F1,F2],"wing_top":23.6,"bay":[202.4,225.6],
 "wings":[[166.4,F0,12.6],[174.9,F0,12.6],[183.2,F0,12.6],[193.1,F0,12.6],[200.6,F0,12.6],[227.4,F0,12.6,0.7],[166.4,F1,17.0],[174.5,F1,17.0],[183.2,F1,17.0],[200.6,F1,17.0],[227.4,F1,17.0,0.7],[166.4,F2,22.6],[183.2,F2,22.6],[193.0,F2,22.6],[200.6,F2,22.6],[227.4,F2,22.6,0.7]]}
P["hangar_gate"]=[232.2,127,F0,9.0,7.0]
P["racks"]=[[252.6,121.6,F0,1],[260.0,121.6,F0,1],[252.6,132.4,F0,-1],[260.0,132.4,F0,-1]]
P["aerials"]=[{"at":{"in":"Tall House","floor":3,"u":7.4,"v":5.0},"fall":150,"down":82,"cable":[176.6,147.6,24.6,3.2],"guys":[[154.2,101.2,16.8],[162.4,101.2,16.8],[162.4,109.4,16.8],[154.2,109.4,16.8]]},
 {"at":[108.6,132.4,13.4],"fall":100,"down":83,"cable":[162.6,147.4,25.0,3.6],"guys":[[105.6,127.6,13.6],[112.4,127.6,13.6],[112.4,134.6,13.6]]}]
P["guards"]["cliff"]=[[210,160,F0],[214,175,F1],[191,176,F1]]
P["guards"]["hangar_out"]=[[225.4,124.4],[227.0,133.0],[222.0,129.0]]
P["guards"]["hangar"]=[[244,127,F0],[266,130.6,F0],[266,115.3,F0+4.6]]
P["groups"]["cliff"]=["Great Hall","Mess","Officers' Room","Radio Room","Control Room"]
P["groups"]["hangar"]=["Hangar","Drone Workshop","Battery Room","Office"]
P["spots"]["control"]=[221.6,156.0,F2]
P["map_words"]=[["the gorge",40,146,22],["the village",150,64,40],["the terrace",214,130,30],["the wadi",247,42,18],["the plateau",261,91,20]]
P["views"].update({
 "front":[212,124,1.7,214,150,19,80],
 "hall":[214,151,11.1,214,170,12.5,86],"hall2":[206,163,11.1,222,150,13,86],"mess":[199,151,11.0,187,158,10.6,88],"power":[209,178,11.0,221,170,10.4,88],
 "repair":[180.6,158.6,15.4,168,150,14.8,88],"server":[198,169.4,15.4,186,178,14.8,88],"officers":[199,158.6,15.4,188,150,14.8,88],"balcony":[193,146.4,15.5,170,100,6,84],
 "control":[205.4,151,19.9,224,158,19.6,88],"control2":[222,161.6,19.9,206,150,19.4,88],"control_out":[214,150.6,19.9,206,100,8,84],
 "hangar_door":[216,124,1.7,233,127,12.6,76],"hangar":[238.6,127,11.1,276,127,12.5,88],"hangar2":[274,115,15.7,240,134,10.5,88],"office":[281,132,11.0,291,122,10.4,88],
 "tea":[121.4,83,1.6,132,75,4.4,88],"carpets":[139.4,109,1.6,149,101,7.6,88],"majlis":[177,118,1.6,183,121,10.4,88],
})
for k in ("hall","hall2","mess","power","repair","server","officers","balcony","control","control2","control_out","hangar","hangar2","office"): P["views"][k].append("abs")
P["things"]=[
 ["well",155,65.4],["awning",127,70.8,0,7,4.4,2.9,0],["tea",125.2,70.6,10],["tea",129.4,70.8,-8],["awning",144.5,71.4,0,5,3,2.7,2],["jars",141,72.4],["jars",148.2,72.2],
 ["awning",174.6,70.8,0,7,4.0,2.8,3],["spice_table",172.6,70.6],["spice_table",177,70.8],["pen",121.0,62,0,9,7],["washing_rug",138.4,63.6,20,4.8],["washing_rug",166.8,64.4,-35,4.8],
 ["cart",147.6,61.4],["palm",151.2,69.8,1.05],["palm",160.4,70.6,0.9],["palm",134.4,58.8,1.15],["palm",180.8,64.2,1.0],["palm",133.2,60.4,0.85],["trough",157.8,62.2],["bales",130.6,59.8,40],
 ["jars",163.6,72.6],["sacks",182.8,80.0],["wood",152.0,81.6],["barrels",183.6,72.0],
 ["awning",144,97.4,0,8,3.6,2.8,0],["washing_rug",129.0,93.8,0,6.4],["washing_rug",152.4,93.2,90,4.8],["rug",147.6,90,4],["rug",150.4,90.6,-6],["tea",139.6,90.6,30],["fig",162.0,94.0],["olive",124.0,89.4],
 ["awning",177.4,96.8,0,6,4,2.8,1],["jars",171.2,97.6],["cart",181.4,89.0],["crates",131.0,98.6],["sacks",134.6,87.0],["trough",158.6,86.4],["palm",184.2,86.6,1.0],["palm",119.6,86.8,1.1],["crates",168.8,86.0],["jars",145.4,86.2],["barrels",172.6,86.6],["wood",120.4,97.6],
 ["ring:fig",150.4,131.6],["ring:olive",133.6,133.4],["palm",160.6,133.2,1.1],["palm",129.6,137.0,0.95],["palm",173.0,136.8,1.05],["awning",163.8,140.0,0,5,3.4,2.8,4],["jars",131.6,139.8],["tea",155.4,137.2,0],["washing_rug",137.0,137.4,8,4.8],["cart",147.6,138.4],
 ["crates",134.6,124.4],["sacks",153.6,127.0],["barrels",164.6,120.2],["wood",137.6,115.4],["crates",168.6,133.0],["trough",158.0,112.6],["jars",156.6,121.6],["crates",183.4,128.2],["bench",145.2,133.0],
 ["tether",186.6,143.6,180],["bales",190.6,146.0,20],
 ["pole_gate",121.4,45.0,90,6.5],["block",119.0,55.0,10],["block",124.8,43.8,-8],["block",130.6,55.6,20],["floodlight",117.4,57.0,200],["crates_big",126.0,57.2,8],["netting",117.0,42.4,0,7,5],
 ["netting",202.6,129.6,0,8,7],["floodlight",197.6,119.0,130],["floodlight",226.8,130.4,-130],["floodlight",230.6,142.4,-40],["drone_crates",203.2,130.6,90],["drone_crates",226.2,137.6,20],["crates_big",198.2,138.8,85],["crates_big",221.2,143.8,4],
 ["cooler",199.8,146.6,0],["cooler",226.6,146.6,0],["solar",209.6,144.0,0],["dish",229.8,137.6,40,1.7],["dish",197.8,134.4,220,1.3],["block",217.8,129.4,30],["crates",206.4,125.4],["tyres",198.4,123.4],
 ["solar",266.8,95.6,0],["dish",271.4,87.6,190,1.9],["crates_big",252.4,83.6,40],["drone_crates",268.4,83.6,-15],["netting",257.6,86.6,0,7,6],["floodlight",250.4,96.6,120],
]
P["boulders"]=[[115.6,58.6,2.9],[115.8,61.4,2.2],[17.0,173.4,1.7],[30.2,165.4,1.5],[47.0,131.6,1.4],[64.8,111.2,1.5],[82.4,104.8,1.9],[70.2,95.6,1.4],[83.6,56.6,1.6],[107.0,55.2,1.5],[134.4,43.4,1.8],[151.4,42.8,2.2],[168.2,45.0,1.9],[183.0,49.6,1.7],[203.8,77.2,1.6],[206.6,95.8,1.7],
 [250.6,15.4,2.4],[272.6,5.0,2.8],[248.2,24.8,1.9],[254.4,41.0,1.7],[238.8,52.4,1.7],[238.2,74.6,1.8],[219.4,90.4,1.6],[216.4,101.0,1.5],[254.6,95.6,1.8],[270.4,92.4,1.6],[60.6,130.0,1.3],[89.6,73.6,1.5]]
P["shrubs"]=[[258,16,9,14],[250,34,6,9],[240,58,6,8],[232,82,5,6],[224,98,5,5],[146,46,16,12],[178,50,8,6],[200,74,5,5],[114,48,6,5],[30,161,5,4],[58,125,5,5],[84,78,5,4],[262,90,9,7],[270,-14,14,20]]
P["cables"]=[[[204.4,147.4,17.0],[204.2,146.8,9.6],0.1],[[229.8,137.8,10.8],[231.6,133.4,12.6],0.3]]
P["dust"]=[[18,169,46,22,34,-15,0.012],[38,146,24,50,34,0,0.014],[62,115,52,22,34,20,0.012],[77,92,24,44,34,0,0.014],[84,60,46,26,32,30,0.010],[214,136,60,46,26,0,0.0025]]
P["walls"]=[["parapet",139.4,84.2,143.0,84.2],["parapet",146.2,84.2,150.0,84.2],["parapet",150.4,84.2,153.6,84.2],["parapet",182.0,84.2,185.6,84.2],["parapet",149.8,110.2,152.6,110.2],["parapet",116.6,84.2,119.6,84.2],["parapet",117.0,110.2,121.6,110.2],
 ["parapet",115.0,126.2,115.0,135.4],["parapet",115.16,118.2,115.16,126.0]]
P["spoken"]={'Tea House': 'tea house', 'Pottery': 'pottery', "Weaver's House": "weaver's house", 'Spice Shop': 'spice shop', "Baker's House": "baker's house", 'Carpet House': 'carpet house', 'Tall House': 'tall house', "Potter's Home": "potter's home", 'Cave House': 'cave house', "Elder's House": "elder's house", 'School Room': 'school room', 'Smithy': 'smithy', "Teacher's House": "teacher's house", 'Water House': 'water house', 'Guest House': 'guest house', 'Great Hall': 'great hall', 'Guard Room': 'guard room', 'Power Room': 'power room', "Officers' Room": "officers' room", 'Bunk Room': 'bunk room', 'Server Room': 'server room', 'Radio Room': 'radio room', 'Map Room': 'map room', 'Watch Room': 'watch room', 'Upper Hall': 'upper hall', 'Control Room': 'control room', 'Hangar': 'hangar', 'Drone Workshop': 'drone workshop', 'Battery Room': 'battery room', 'Office': 'office', 'Parts Store': 'parts store', 'Canyon Post': 'first guard post', 'Bend Post': 'second guard post', 'Mess': 'mess hall', 'Store': 'store room', 'Drone Repair': 'drone repair shop', "Falconer's Room": "Falconer's room"}


P["steps"]=[{"n":1,"at":[116,45.6],"title":"Down the gorge","enemies":7},{"n":2,"at":[154,64],"title":"Take down his aerials","enemies":20},{"n":3,"at":[152,113.6],"title":"Go through the storm","enemies":4},
 {"n":4,"at":[214,145.6],"title":"Switch off the control room","enemies":23},{"n":5,"at":[214,132],"title":"Take the terrace","enemies":59},{"n":6,"at":[186.6,141.6],"title":"Send Duchess to the hangar","enemies":3},{"n":7,"at":[228.8,127],"title":"Finish the hangar","enemies":27}]

import math
def seg(p,a,b):
    ax,ay=a[:2];bx,by=b[:2];dx,dy=bx-ax,by-ay
    t=max(0,min(1,((p[0]-ax)*dx+(p[1]-ay)*dy)/(dx*dx+dy*dy)))
    return math.hypot(p[0]-ax-t*dx,p[1]-ay-t*dy)
R_={"boulder":0.62,"well":1.6,"awning":3.5,"cart":1.2,"block":0.8,"crates_big":1.4,"drone_crates":1.8,"floodlight":0.4,"netting":4.4,"palm":0.35,"washing_rug":2.5,"dish":0.8,"pen":5.7}
things=[("boulder",b[0],b[1],b[2]*0.62) for b in P["boulders"]]+[(t[0],t[1],t[2],R_.get(t[0],1.0)) for t in P["things"]]+[("sandbags",b[0],b[1],2.0 if len(b)>2 and b[2]%180 not in (0,) else 0.4) for b in P["sandbags"]]+[("drum",d[0],d[1],0.4) for d in P["drums"]]
for nm,w,half in [("truck gorge",P["trucks"]["gorge"],1.25),("truck wadi",P["trucks"]["wadi"],1.25),("car",P["car"],1.5),("jeep",P["spots"]["road"],1.0)]:
    for t in things:
        d=min(seg((t[1],t[2]),w[i],w[i+1]) for i in range(len(w)-1))
        if d<half+t[3]+0.35 and t[0]!="rug": print("IN THE WAY of",nm,t,round(d,1))
ends=[(k,w[-1]) for k,w in P["trucks"].items()]+[("car",P["car"][-1])]
for i in range(len(ends)):
    for j in range(i): print("stop",ends[i][0],"-",ends[j][0],round(math.dist(ends[i][1],ends[j][1]),1),"m apart")
out="{\n"
keys=list(P)
for i,k in enumerate(keys):
    v=P[k]
    if isinstance(v,list) and v and isinstance(v[0],(dict,list)) and len(json.dumps(v))>160 and k not in("mines",):
        s="[\n"+",\n".join("    "+json.dumps(e,ensure_ascii=False) for e in v)+"\n  ]"
    elif isinstance(v,dict) and len(json.dumps(v))>160:
        s="{\n"+",\n".join("    "+json.dumps(kk)+": "+json.dumps(e,ensure_ascii=False) for kk,e in v.items())+"\n  }"
    else: s=json.dumps(v,ensure_ascii=False)
    out+="  "+json.dumps(k)+": "+s+(",\n" if i<len(keys)-1 else "\n")
out+="}\n"
json.loads(out)
open('design/canyon.json','w').write(out)
print(len(out))
