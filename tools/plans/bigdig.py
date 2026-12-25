# The map of "bigdig": writes design/bigdig.json. Run it from the project folder: python3 tools/plans/bigdig.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
import json, math
R="design/bigdig.json"
P={}
P["id"]="bigdig"; P["name"]="The Big Dig"
P["about"]=("Level 8, an open pit copper mine in the Atacama desert, 400 m deep. Metres; x = east, y = north, (0,0) = the bottom left corner. "
 "Terraces run from south to north and go down 9 m each towards the west: the rim 49, the top terrace 40 (station, miners' village), the second 31, the third 22 (lift platform), "
 "the fourth 13 (only north of the office), the pit floor 4 (store, great digger); then the edge. The haul road goes down in four ramps. How the ground is made: place_bigdig_ground.gd (pit, roads). "
 "Everything else: scripts/line/site_props.gd, place_bigdig_props.gd (rails, towers, belts, lift, heaps, guard, lookout, things), town_rooms.gd config() and place_bigdig_house.gd (houses), place_base.gd (spots). "
 "Made by hand; round numbers are easiest to change.")
P["size"]=[280,260]
P["rim"]=36
P["heights"]=[2.5,62.0]
P["lamps_lit"]=False
P["wind"]=[0.9,0.4,0.55]
P["wet"]=0.0
P["map"]=[4,4,276,256]
P["walkers"]=24
P["pit"]={
 "levels":[49,40,31,22,13,4,-5],
 "rims":[
  {"pts":[[236,-60],[243,0],[245,10],[245,62],[245.5,86],[245,124],[244.5,148],[244.5,200],[243,250],[236,320]],"still":[[8,64],[148,160]],"clean":[[14,28]],"open":[[11,60.4],[151,157]]},
  {"pts":[[192,-60],[199,0],[200,10],[200,98],[199.5,130],[198,160],[197.5,200],[199,260],[194,320]],"still":[[10,98]],"clean":[[12,95]],"open":[[18.6,30.4]]},
  {"pts":[[177,-60],[162,-12],[160,4],[159,60],[160,104],[160,117.75],[166,118],[166,140],[160,140.25],[158.5,154],[158.5,244],[158,262],[152,320]],"still":[[110,148],[154,244]],"sheer":[[117.5,140.5]],"clean":[[110,150],[154,244]],"open":[[116,142],[224.6,235.6]]},
  {"pts":[[163,-60],[124,-14],[113,8],[113,60],[111.4,78],[111.4,150],[114,158],[114,176],[114,254],[113,264],[108,320]],"still":[[78,151],[178,254]],"sheer":[[83,150]],"clean":[[78,162],[182,254]],"open":[[84,151],[240,250]]},
  {"pts":[[103,-60],[103,151],[97,161],[88.5,171],[84.5,179],[84.5,250],[84,264],[78,320]],"still":[[149.5,151],[176,250]],"clean":[[168,250]],"open":[[228.6,239.6]]},
  {"pts":[[150,-60],[92,-18],[70,2],[61,22],[61,44],[54,58],[34,84],[15,110],[10,128],[10.5,180],[9,230],[5,320]],"still":[[23,43]],"open":[[25,41]]},
 ],
 "pinch":[[4,-70,150]],
 "ramps":[
  {"name":"the first ramp","rim":1,"low":92,"high":32,"land":16,"w":9.5},
  {"name":"the second ramp","rim":2,"low":158,"high":222,"land":238,"w":9.8},
  {"name":"the third ramp","rim":3,"low":188,"high":238,"land":252,"w":9.0},
  {"name":"the fourth ramp","rim":4,"low":172,"high":226,"land":242,"w":9.5}],
 "rim_floor":[245.1,13.2,262,58.2]
}
# the haul road, terrace by terrace
P["roads"]=[
 [9,[[219,-60],[219,120],[219,172]]],
 [9,[[219,26],[200,24.5],[192,25]]],
 [9,[[192,90],[186,104],[174,116],[171,150],[170,236]]],
 [8,[[165.4,108],[165.4,60],[170,20],[184,-60]]],
 [9,[[171,320],[170,236],[160,230],[151,230]]],
 [9,[[151,160],[142,146],[137,124],[136,60],[140,10],[168,-60]]],
 [8,[[142,146],[132,176],[130,240],[116,245],[106,245]]],
 [8,[[130,240],[130,320]]],
 [8,[[106,190],[96,190],[93,232],[84,234],[76,234]]],
 [9,[[76,174],[74,158],[84,120],[90,92],[76,64],[80,34],[92,6],[130,-60]]],
 [8,[[74,158],[62,164],[56,190],[60,230],[60,320]]],
]
# ---------------------------------------------------------------- the little train's track
def rails():
    pts=[]
    y=250.0
    while y>176.0: pts.append((266.0,y)); y-=4.6
    n=38
    for i in range(n+1):
        f=math.pi*i/n
        pts.append((244+22*math.cos(f),176-22*math.sin(f)))
    y=180.0
    while y<=224.5: pts.append((222.0,y)); y+=4.6
    pts.append((222.0,226.0))
    s=[0]
    for a,b in zip(pts,pts[1:]): s.append(s[-1]+math.dist(a,b))
    i0=min(range(len(pts)),key=lambda i:abs(pts[i][0]-242.6)+abs(pts[i][1]-154))
    i1=min(range(len(pts)),key=lambda i:abs(pts[i][0]-222)+abs(pts[i][1]-213))
    out=[]
    for p,q in zip(pts,s):
        t=min(1,max(0,(q-s[i0])/(s[i1]-s[i0])))
        e=0.12
        if t<e: k=t*t/(2*e*(1-e))
        elif t>1-e: k=1-(1-t)**2/(2*e*(1-e))
        else: k=(t-e/2)/(1-e)
        out.append([round(p[0],2),round(p[1],2),round(49.13-9.0*k,3)])
    print("track",round(s[-1],1),"m",len(out),"points, down over",round(s[i1]-s[i0],1))
    return out
P["rails"]=rails()
P["towers"]=[{"at":[238.4,17.2],"from":40,"to":58,"off":[9],"east":246.0},{"at":[104.9,122.2],"from":4,"to":22,"off":[3,6,9,12,15],"east":112.3}]
P["decks_steel"]=[{"rect":[238.4,23.0,7.2,1.8],"h":49,"open":[["S",0.0,4.0],["E"]]},{"rect":[246.0,21.3,4.6,1.7],"h":58,"open":[["W"],["N",0.6,4.6]]},{"rect":[246.6,23.0,9.6,9.6],"h":58,"open":[["S",0.0,4.0]],"legs":49,"roof":True}]
P["belts"]=[
 {"from":[41.6,118.6,5.9],"to":[148.4,130,42.2],"w":2.6,"roof":True,"legs":[9,34,56,86],"hopper":[40,119.6,5.4]},
 {"from":[165.8,126,41.0],"to":[254,126,53.6],"w":2.4,"roof":True,"legs":[15.4,41.6,66.0],"bin":[256.5,126]}]
P["lift"]={"x":101.6,"y":96.5,"w":6.6,"d":9.0,"low":4.0,"high":22.0,"top":38.0,"edge":111.4,"bridge":[98.0,104.0],"winch":[121.5,82.4,27.2]}
P["digger"]=[40,150]
P["heaps"]=[[40,190,13.5,11.5,8.2],[26,192,10,10,6.2],[55,193,10,10,6.0],[40,205,16,10,6.6],[46,92,8,7.6,4.8],[69,50,7.4,8,4.7],[74,14,6.4,6.4,4.0],[33,112,6,6,3.8],[30,228,10,9,5.8],[58,242,8,7.4,4.8],
  [98,28,7,7,4.4],[134,236,5,5,3.2],[122,20,6,6,3.8],[147,24,5,5.4,3.3],[182,22,4.8,5.2,3.1],[166,60,3.6,4.4,2.3]]
P["guard"]=[[3,4,97.4],[3,104.6,126.0],[3,128.2,151.0]]
P["lookout"]=[245.0,13.2,262.0,58.2]
P["slabs"]=[[113.0,86.0,30.0,26.0],[90.5,166.5,14.0,14.0]]
P["motors"]=[{"in":"Crusher","floor":2,"u":15.3,"v":18.3,"turn":0},{"in":"Crusher","floor":4,"u":3.6,"v":17.6,"turn":0},{"in":"Crusher","floor":0,"u":15.2,"v":17.2,"turn":0}]
# ---------------------------------------------------------------- houses
TURQ=[0.10,0.36,0.36,"paint"]; RUSTY=[0.52,0.34,0.22,"metal"]
P["styles"]={
 "tin":{"make":"mine","corr":True,"tin":True,"feel":"metal","wall":[0.52,0.42,0.33,"metal"],"trim":TURQ,"gable":[0.50,0.38,0.29,"metal"],"inside":[[0.60,0.50,0.38,"wood"],[0.50,0.52,0.45,"wood"]],
   "roof_col":[0.46,0.27,0.18,"metal"],"shutters":False,"pots":False,"beams":False,"fh":3.0,"daylight":0.32,"room":999,"floor0":"BARE","back_floor":0,"lit":0.95,"blank":0.0,"hall":0},
 "adobe":{"like":"tin","corr":False,"feel":"concrete","wall":[0.74,0.45,0.28],"band":[0.14,0.40,0.40],"gable":[0.70,0.42,0.26],"inside":[[0.76,0.66,0.52],[0.62,0.66,0.60],[0.74,0.56,0.42]],"roof_col":[0.50,0.29,0.19,"metal"],
   "floor0":[0.47,0.33,0.25,"floortile"],"room":46,"flowers":True},
 "ochre":{"like":"adobe","wall":[0.80,0.60,0.32],"band":[0.46,0.16,0.09],"trim":[0.44,0.14,0.08,"paint"]},
 "blue":{"like":"adobe","wall":[0.42,0.56,0.58],"band":[0.62,0.36,0.16],"trim":[0.60,0.34,0.12,"paint"]},
 "rose":{"like":"adobe","wall":[0.70,0.40,0.34],"band":[0.16,0.36,0.40]},
 "steel":{"like":"tin","wall":[0.46,0.36,0.27,"metal"],"trim":[0.60,0.36,0.06,"paint"]},
 "block":{"like":"adobe","wall":[0.56,0.47,0.39,"concrete"],"band":[0.62,0.42,0.06],"trim":[0.52,0.32,0.06,"paint"],"inside":[[0.60,0.56,0.48],[0.52,0.54,0.50]],"floor0":"BARE","flowers":False},
}
B=[]
def H(nm,x,y,w,d,fl,roof,**k): B.append([nm,x,y,w,d,fl,roof,k])
# the top terrace
H("Station",226,206,11,15,1,0,style="ochre",room=90,hall=0,roles=[["tickets","store"]],sign="STATION",sign_at=0.5,veranda=[["W",2.0]],face="S",open=[[0,"W",1,"door"],[0,"W",3,"wide"],[0,"E",2,"door"],[0,"S",1,"window"]],fh=3.3,big_lamp=True)
H("Stone Hut",203.4,217.5,7.6,7.6,1,0,style="adobe",wall=[0.52,0.42,0.33,"masonry"],gable=[0.52,0.42,0.33,"masonry"],stone=True,roles=[["hut"]],open=[[0,"S",0,"door"],[0,"E",1,"door"]],doors=False,back_floor=-1,flowers=False,fh=2.9,roof_col=[0.55,0.40,0.22,"scrub"])
H("Workshop",203.4,134,11.6,18,1,0,style="steel",fh=4.4,roles=[["hauler_shop"]],sign="WORKSHOP",open=[[0,"E",1,"gate"],[0,"E",3,"gate"],[0,"N",1,"door"],[0,"S",1,"door"]],doors=False,back_floor=-1)
H("Canteen",225,132,12,16,2,1,style="ochre",hall=-1,room=70,room0=110,roles=[["canteen","galley2"],["games","dining"]],sign="CANTEEN",sign_at=0.5,terrace=[0.55,0.40,0.29,"floortile"],roof_things=["tank","chairs","laundry","lowwall"],open=[[0,"W",1,"wide"],[0,"W",3,"door"],[0,"W",2,"shop"],[0,"W",0,"shop"],[1,"W",2,"window"]],face="S",big_lamp=True)
H("Bunk House 1",225,104,12,15,2,0,style="adobe",hall=0,roles=[["bunk","living"],["bunk","bunk"]],open=[[0,"W",3,"door"],[0,"E",2,"door"]])
H("Wash House",225,89,11,9.6,1,0,style="blue",roles=[["washroom"]],sign="WASH HOUSE",open=[[0,"W",1,"door"]])
H("Bunk House 2",225,67,12,16,2,1,style="rose",hall=-1,roles=[["bunk","living","bunk"],["bunk","bunk","bed"]],terrace=[0.55,0.40,0.29,"floortile"],roof_things=["laundry","crates","lowwall"],open=[[0,"W",1,"door"],[0,"W",3,"door"]])
H("Pay Office",225,46,11,14,2,0,style="blue",hall=0,roles=[["pay","store"],["office","office"]],sign="PAY OFFICE",open=[[0,"W",2,"door"],[0,"W",1,"shop"]])
H("Lamp Room",203.6,107,10.2,13,1,0,style="tin",roles=[["lamps"]],sign="LAMPS",open=[[0,"E",1,"wide"],[0,"E",3,"door"]])
H("Bunk House 3",203.6,84,10.2,17,2,1,style="ochre",hall=0,roles=[["living","kitchen","bunk"],["bunk","bed","bunk"]],terrace=[0.55,0.40,0.29,"floortile"],roof_things=["crates","lowwall","tank"],open=[[0,"E",1,"door"],[0,"E",3,"door"]])
H("Water Tower",205,69.6,7.6,7.6,3,1,style="block",wall=[0.60,0.44,0.32,"ashlar"],stone=True,stone_stairs=True,open_floors=[0,1,2],hall=0,roles=[["pump"],["store"],["tank"]],fh=3.1,open=[[0,"E",1,"door"],[0,"S",1,"door"]],doors=False,back_floor=-1)
H("Mine Stores",203.6,49,10.4,13.6,1,0,style="tin",roles=[["drill"]],sign="STORES",open=[[0,"E",1,"wide"],[0,"E",2,"door"]])
# the second terrace
H("Crusher",148,118,18,22,5,0,make="crusher",z0=22.0,fh=4.5,run=5.9,hall=0,open_floors=[0,1,2,3,4],well=[6.0,8.0,6.0,6.0,4],corr=True,tin=True,feel="metal",wall=[0.50,0.31,0.19,"metal"],gable=[0.46,0.28,0.17,"metal"],trim=[0.60,0.36,0.06,"paint"],
  inside=[[0.44,0.38,0.31,"metal"]],roof_col=[0.42,0.24,0.16,"metal"],pitch=0.34,shutters=False,pots=False,beams=True,daylight=0.85,room=999,floor0="BARE",floor1=[0.47,0.41,0.34,"concrete"],floor_surface="concrete",stone_stairs=True,lit=1.0,big_lamp=True,blank=0.0,doors=False,back_floor=-1,roles=[["mill"],["mill"],["mill"],["mill"],["mill_top"]],
  open=[[0,"W",3,"gate"],[0,"W",5,"door"],[0,"S",1,"door"],[2,"E",3,"gate"],[2,"E",5,"door"],[4,"W",3,""],[4,"W",4,""],[4,"E",2,""],[3,"E",2,""],[1,"N",2,""],[3,"S",3,""]],
  glow=[["W",2.0,20.0,7.75,0.75],["W",2.0,20.0,12.25,0.75],["W",2.0,20.0,16.75,0.75],["S",1.0,17.0,7.75,0.75],["S",1.0,17.0,12.25,0.75],["S",1.0,17.0,16.75,0.75],["N",1.0,17.0,12.25,0.75],["N",1.0,17.0,16.75,0.75],["E",2.0,20.0,16.75,0.75],["E",2.0,20.0,12.25,0.75]])
H("Assay Lab",177,150,12,13,2,1,style="adobe",hall=0,roles=[["assay","office"],["assay","store"]],sign="ASSAY LAB",terrace=[0.55,0.40,0.29,"floortile"],roof_things=["crates","tank","lowwall"],open=[[0,"W",2,"door"],[0,"S",2,"shop"]])
H("Power House",174,58,11.4,13,1,0,style="steel",fh=3.8,roles=[["power"]],sign="POWER",open=[[0,"W",1,"gate"],[0,"E",2,"door"]])
H("Truck Shop",177.4,187,14.6,17,1,0,style="steel",fh=4.8,roles=[["hauler_shop"]],sign="TRUCKS",open=[[0,"W",1,"gate"],[0,"W",3,"gate"],[0,"S",1,"gate"],[0,"N",2,"door"]],doors=False,back_floor=-1)
# the third terrace
H("Winding House",117,69,12.6,13,2,1,style="block",hall=-1,room=80,room0=140,roles=[["winding","store"],["winding_up","office"]],sign="WINDING HOUSE",terrace=[0.52,0.44,0.36,"concrete"],roof_things=["crates","lowwall"],face="N",open=[[0,"E",1,"door"],[0,"W",1,"door"],[0,"N",1,"wide"]],back_floor=0)
H("Compressor House",139.6,62,12,12,1,0,style="tin",roles=[["power"]],open=[[0,"W",1,"wide"],[0,"N",2,"door"]])
H("Drill Store",117,166,12,14,1,0,style="tin",roles=[["drill"]],sign="DRILLS",open=[[0,"E",1,"wide"],[0,"E",3,"door"]])
# the fourth
H("Blasting Hut",87.4,206,9.6,10,1,0,style="block",roles=[["guardroom"]],sign="BLASTING",open=[[0,"E",1,"door"]])
# the pit floor
H("Explosives Store",60,126,11,11,1,0,style="block",sealed=True,roles=[["blasting"]],sign="DANGER",sign_col=[0.58,0.10,0.05],face="S",doors=False,back_floor=-1,open=[[0,"W",1,"wide"],[0,"N",1,"door"],[0,"E",0,"slit"]],roof_col=[0.40,0.36,0.31,"concrete"])
H("Guard Hut",84,84,8.6,8.6,1,0,style="tin",roles=[["guardroom"]],open=[[0,"E",1,"door"],[0,"W",1,"door"]])
H("Foreman's Cabin",80,56,11,10,1,0,style="ochre",room=60,roles=[["living","office"]],open=[[0,"W",1,"door"],[0,"E",1,"door"]])
H("Pump House",62,74,10,10,1,0,style="block",roles=[["pump"]],sign="PUMPS",open=[[0,"E",1,"door"]])
H("Pit Office",102.85,128,8.4,22,4,1,make="office",z0=7.0,fh=3.0,hall=-1,corr=True,tin=True,feel="metal",wall=[0.60,0.42,0.26,"metal"],trim=[0.42,0.20,0.10,"paint"],inside=[[0.62,0.46,0.30,"boards"],[0.66,0.58,0.46]],shutters=False,pots=False,beams=False,
  daylight=0.42,lit=1.0,big_lamp=True,room=48,floor0=[0.40,0.30,0.21,"boards"],floor1=[0.40,0.30,0.21,"boards"],terrace=[0.42,0.38,0.33,"metal"],roof_things=["crates","sandbagnest"],blank=0.0,doors=False,back_floor=-1,safe=True,
  roles=[["store","guardroom","winding_up","office"],["store","bunk","dining","radio"],["store","planning","office","guardroom"],["store","planning","office","boss"]],roof_gaps=[["S",4.2,1.7]],
  open=[[k,"S",1,"door"] for k in range(4)]+[[2,"N",1,"door"]]+[[k,"W",i,"shop"] for k in range(4) for i in range(7)]+[[k,"S",0,"window"] for k in range(4)])
P["buildings"]=B
# ---------------------------------------------------------------- walls along x or y
P["walls"]=[
 ["railing",245.55,13.4,245.55,22.8],["railing",245.55,24.9,245.55,58.0],["railing",245.6,13.4,261.8,13.4],["railing",245.6,58.0,261.8,58.0],["railing",261.8,13.4,261.8,58.0],
 ["railing",111.95,84.0,111.95,97.8],["railing",111.95,104.2,111.95,126.2],["railing",111.95,128.2,111.95,150.6],
 ["railing",61.35,25.2,61.35,40.8],
 ["stone",203.2,205.4,214.6,205.4],["stone",214.6,205.4,214.6,209.6],["stone",214.6,212.4,214.6,227.2],["stone",203.2,227.2,214.6,227.2]]
# ---------------------------------------------------------------- what stands about
P["things"]=[
 ["silo",169.4,84,0,12.5],["silo",175.6,85.4,0,13.5],["silo",181.8,84,0,12.0],
 ["crates_big",194.8,38.5,0],["crates_big",190.2,48,0],["barrier",194.6,57,0],["crates_big",190.4,66,0],["barrier",195.2,75,0],["crates_big",190.6,84,0],["crates_big",195.6,29.6,0],["barrier",190.6,30.6,0],
 ["hauler",226,18,-60],["hauler",133,203,8],["hauler",80,104,250],["hauler",86,24,95],["hauler",186,226,0],["hauler",124,40,10],
 ["lamp_mast",223.6,164,260],["lamp_mast",214.6,80,90],["lamp_mast",223.8,64,270],["lamp_mast",212,40,60],["lamp_mast",186,112,250],["lamp_mast",164.4,164,90],["lamp_mast",115.2,113.4,135],["lamp_mast",143.8,85,315],["lamp_mast",92,112,300],["lamp_mast",60,110,330],["lamp_mast",88,192,200],["lamp_mast",58,156,270],["lamp_mast",140,166,220],
 ["cactus",250,132,0,1.1],["cactus",256,84,0,0.9],["cactus",268,24,0,1.2],["cactus",266,100,0,1.2],["cactus",272,122,0,1.0],["cactus",253,68,0,1.0],["cactus",270,60,0,1.3],["cactus",266,44,0,1.0],["cactus",270,34,0,0.8],["cactus",274,150,0,0.9],["cactus",276,206,0,1.1],["cactus",254,196,0,1.0],["cactus",252,176,0,0.8],["cactus",254,6,0,1.2],["cactus",212.6,224.4,0,0.6],
 ["washing",231,85.2,0,7],["washing",219.4,99.6,90,4],["washing",208.6,103.6,0,5],
 ["sign",206.6,33,90,"SLOW: RAMP"],["sign",183,98,250,"CRUSHER"],["sign",146,160,200,"LIFT"],["sign",99,186.4,200,"NO ENTRY"],["sign",74,120,300,"NO SMOKING"],["sign",64,43.6,90,"DEEP"],["sign",218,203,180,"MIND THE TRAIN"],
 ["cones",168.6,144,0],["cones",112.8,164,90],["cones",96,156.6,20],["cones",70,166,30],
 ["spool",236,196,30],["spool",212,196,70],["spool",146.4,96,10],["spool",131,84,80],["spool",166.4,104,40],["spool",96,146,60],["spool",80,130,20],
 ["pipes",208,176,5],["pipes",234,176,90],["pipes",190,132,2],["pipes",126,156,88],["pipes",150,50,4],["pipes",92,128,80],["pipes",60,100,20],["pipes",92,238,2],["pipes",168,34,3],
 ["goal",212,10,180],["goal",212,34,0],["telescope",247.2,28.4,285],["telescope",247.2,37,300],["flag",260,16],["flag",236.6,203.6],["flag",141.6,113.6],
 ["pallets",73,133],["pallets",73.4,129.6],["pallets",57.6,123.4],["pallets",98.4,204.6],["pallets",133,170],
 ["crates_big",217.6,176.4,20],["crates_big",215.6,128,80],["crates_big",222.6,122.6,5],["crates_big",192,108,40],["crates_big",170.4,112.6,10],["crates_big",173,170,75],["crates_big",116,117,15],["crates_big",144.6,116.4,70],["crates_big",139.6,86.8,5],["crates_big",128,148,30],["crates_big",120,130,85],["crates_big",127.6,140.6,20],["crates_big",88,164.6,70],["crates_big",96,222,10],["crates_big",80,146,35],["crates_big",66,150,80],["crates_big",88,104,20],["crates_big",56,112,60],["crates_big",70,100,10],["crates_big",116,220,80],["crates_big",146,240,0],
 ["crates",223.4,182.6],["crates",236.4,155],["crates",216,58],["crates",223.2,42.6],["crates",202.8,40],["crates",188,146],["crates",162.8,150],["crates",186,72],["crates",187.6,100.4],["crates",163.4,172],["crates",116.4,90],["crates",127.6,113.8],["crates",114.4,132],["crates",124,190],["crates",116,204],["crates",106,166],["crates",92,152],["crates",104,170],["crates",62,142],["crates",90,122],["crates",84,136],["crates",72,112],
 ["tyres",217.4,152.8],["tyres",216,143],["tyres",175,184.6],["tyres",194,182],["tyres",137,214],["tyres",126,214],["tyres",58,88],["tyres",76,92],["tyres",74,38],
 ["barrels",223.6,150.6],["barrels",237.4,130.4],["barrels",202.8,46.6],["barrels",190,166],["barrels",117.4,84.4],["barrels",82,96.4],
 ["sacks",224,100.6],["sacks",215.6,104],["sacks",171,56],["sacks",114.6,184],["sacks",99,214],
 ["bench",249.4,32],["bench",258.6,30],["bench",222.8,140],["bench",215.4,92],["bench",225.6,204.6],["table",220.8,130],["table",220.6,86],
 ["barrier",205,38.6,10],["barrier",189,99.6,0],["barrier",166.4,218,90],["barrier",146,146,60],["barrier",136.6,146.8,8],["barrier",110,184.6,0],["barrier",92,184,10],["barrier",84,166,40],["barrier",68,170,0],["barrier",94,96,80],["barrier",76,142,20],
 ["rock",170,20],["rock",190,240],["rock",118,238],["rock",128,250],["rock",142,14],["rocks",98,14],["rocks",100,44],["rock",50,80],["rock",18.6,209.3],["rocks",74,212],["rock",56,210],["rock",100,60],["rock",178,140],["rock",116,56],["rock",22,116],["rocks",230,8],["rock",236,28]]
P["sandbags"]=[[216.4,164,0],[222,114.6,0],[216.4,72,0],[212.4,54.4,0],[207.4,28.6,60],
 [184,96,20],[173.4,108.4,0],[170,134,90],[168.6,158,0],
 [120,111,0],[131,111,0],[140.8,106,90],[140.8,95.6,90],[126,87.6,0],[115.4,94,90],[134.6,99,90],[122.6,96.6,0],
 [96,160.4,20],[104.6,180.4,0],[91,201,0],
 [90.6,109.4,40],[98,112.6,0],[80,112,70],[70,142.6,0],[56,146,90],[60,118.4,0],[94,134,90]]
P["drums"]=[[223.6,190],[215,160.6],[223.8,102],[215.2,64.6],[214,44],[187.4,116],[175.4,146.8],[169.4,176],[142.8,122],[146,133],[116,155],[136,182],[108,164.4],[98.6,196],[86.6,152],[62.6,121.6],[73.6,136.4],[56.6,139],[90,98],[76,72]]
P["mounts"]=[[203.5,65.6,268],[118.4,109.0,50],[139.6,101.0,62],[121.0,88.6,120],[92.6,106.6,322]]
P["trucks"]={"ramp":[[170,288],[170,233],[150.7,230.6],[150.7,160],[146,153.4],[134,152.6]]}
P["car"]=[[173.8,288],[173.8,226.8],[153.9,226.8],[153.9,154],[144.6,140.6]]
P["waves"]={"above":{"from":[177,106],"to":[132,104]},"below":{"from":[89,143],"to":[118,104]},"north":{"from":[128,238],"to":[128,112]}}
C=lambda f,u,v:{"in":"Crusher","floor":f,"u":u,"v":v}
P["spots"]={"station":[218.4,215.4],"llama":[209.4,211.4],"ramp":[204.0,24.6],"crusher":[C(2,13.3,18.0),C(4,5.7,17.4),C(0,13.2,17.0)],"lift":[128,100],"bottom":[97.6,101],
 "store":[[58.6,131.5]],"exit":[97.6,173.4],"goodbye":[253.6,46.0],"lookout":[251.4,28,58],
 "crates":[[224.4,200.6],[214.8,122.6],[223.8,86.4],[213,47.6],[188.6,92.6],[168.4,115.4],[163.2,120.6,31.03],[127,114.4],[141.4,89.4],[93.4,103.4],[78,138],[99.6,160.8]]}
P["route"]=[[218.4,215.4],[217.6,190],[219,150],[219,104],[217,66],[213,30],[204,24.6],[192,26],[192,60],[190,97],[174,112],[169.4,129],[170,160],[170,230],[152,230],[151,190],[150,156],[134,122],[128,100],[131,150],[130,200],[122,245],[107,244],[106,210],[104,185],[97.6,173.4],[93,196],[92,234],[77,234],[77,200],[76,170],[66,146],[82,118],[97.6,101]]
P["groups"]={"top":["Canteen","Bunk House 1","Bunk House 3","Bunk House 2","Pay Office"],"crusher":["Crusher","Assay Lab"],"bottom":["Guard Hut","Foreman's Cabin","Blasting Hut"],"office":["Pit Office"]}
P["guards"]={
 "top":[[219.4,186],[247.8,30.4,58],[217,156],[220.4,118],[215.8,96],[220.8,60],[214.4,36],[208,122.6],[206.6,43]],
 "crusher":[[193,97.6],[177,103],[171.4,124],[162.6,121.4,31.03],[151.2,130,31.03],[160.4,136.6,40.03],[152.6,121,35.53],[161.4,121,22.03],[142,128],[173,142.6]],
 "lift":[[119,94],[125,107],[136.6,96.6],[131,90],[137.6,108.6],[122,101],[114.8,120]],
 "bottom":[[90,116],[84,99],[66,121],[52,140],[53,158],[44.7,150.6,9.9],[42.25,166,11.0],[40.6,146,13.2],[79,151],[63,148],[86,72],[95,140],[100.4,122]]}
P["steps"]=[{"n":1,"at":[218.4,215.4],"title":"the station","enemies":12},{"n":3,"at":[128,100],"title":"the lift","enemies":12},{"n":4,"at":[97.6,101],"title":"the pit floor","enemies":14}]
P["edges"]=[]
P["zones"]=[["the station yard",203,196,36,58,"yard"],["the lift platform",113,86,30,26,"square"],["the lookout",245,13,17,45,"terrace"],["Miners' Street",213.6,44,11.4,150,"street"],["the helicopter terrace",86,160,26,27,"terrace"],["the haul yard",200,5,40,38,"yard"],["the great digger",32,118,16,68,"yard"]]
P["map_words"]=[["the rim",263,60,24],["the edge",24,128,14],["the great digger",41,170,26]]
P["spoken"]={"Station":"station","Stone Hut":"stone hut","Workshop":"workshop","Canteen":"canteen","Bunk House 1":"first bunk house","Bunk House 2":"second bunk house","Bunk House 3":"third bunk house","Wash House":"wash house","Pay Office":"pay office","Lamp Room":"lamp room","Water Tower":"water tower","Mine Stores":"mine stores",
 "Crusher":"crusher","Assay Lab":"assay lab","Power House":"power house","Truck Shop":"truck shop","Winding House":"winding house","Compressor House":"compressor house","Drill Store":"drill store","Blasting Hut":"blasting hut","Explosives Store":"explosives store","Guard Hut":"guard hut","Foreman's Cabin":"foreman's cabin","Pump House":"pump house","Pit Office":"office",
 "the lift platform":"lift platform","the lookout":"lookout","Miners' Street":"miners' street","the helicopter terrace":"helicopter terrace","the great digger":"great digger","the station yard":"station yard","the haul yard":"haul yard",
 "the top terrace":"top terrace","the second terrace":"second terrace","the third terrace":"third terrace","the fourth terrace":"fourth terrace","the pit floor":"pit floor","the first ramp":"first ramp","the second ramp":"second ramp","the third ramp":"third ramp","the fourth ramp":"fourth ramp"}
P["views"]={
 "rim":[247.3,28.2,59.7,40,130,-10,80,"abs"],
 "rim_down":[246.6,36,1.7,120,190,10,84],
 "rim_far":[247.4,29,59.7,-200,90,-60,74,"abs"],
 "train":[258,158,51.4,120,140,10,80,"abs"],
 "station":[218.4,219,1.65,220,150,43,76],
 "village":[219,170,1.65,219,60,44,72],
 "street":[219,58,1.65,221,150,44,74],
 "ramp_top":[206,24,1.65,170,110,30,78],
 "terrace2":[186,98,1.65,150,132,38,78],
 "crusher_in":[163.6,122,32.7,156,134,33,86,"abs"],
 "crusher_top":[163.4,120.5,41.7,150,136,41,86,"abs"],
 "lift":[139,89,1.65,106,112,26,80],
 "lift_over":[113.2,111.5,1.7,40,150,8,80],
 "bottom":[97.6,101,1.65,44,150,14,80],
 "digger":[62,166,1.65,38,146,15,82],
 "digger_top":[42.3,160,12.7,40,186,9,82,"abs"],
 "digger_roof":[38,146,14.9,62,120,8,82,"abs"],
 "office":[78,112,1.65,108,138,13,76],
 "office_up":[93,120,1.65,109,136,17,84],
 "boss":[107.7,144.6,17.65,103.6,149.6,16.7,86,"abs"],
 "terrace4":[92,186,1.65,108,152,16,76],
 "goodbye":[247.2,43,1.8,262,50,50,66],
 "goodbye_west":[260.6,49,1.8,200,38,36,70],
 "look_up":[70,120,1.65,170,150,36,82],
 "over":[-60,40,70,150,150,24,70,"abs"],
 "over_n":[60,300,90,160,90,20,70,"abs"],
 "far":[250,30,60,-400,300,-120,70,"abs"],
 "edge":[61.9,36,1.7,-120,120,-190,84],
 "abyss":[56,48,8,-300,180,-300,80,"abs"]}
json.dump(P,open(R,"w"),indent=1)
# one row a line: readable
def dump(o,ind=0):
    pass
s="{\n"
keys=list(P)
for i,k in enumerate(keys):
    v=P[k]
    if isinstance(v,list) and v and isinstance(v[0],(list,dict)):
        s+=" "+json.dumps(k)+": [\n"+",\n".join("  "+json.dumps(e) for e in v)+"\n ]"
    elif isinstance(v,dict) and k in("pit","styles","guards","views","spots","waves","trucks"):
        s+=" "+json.dumps(k)+": {\n"+",\n".join("  "+json.dumps(a)+": "+json.dumps(b) for a,b in v.items())+"\n }"
    else: s+=" "+json.dumps(k)+": "+json.dumps(v)
    s+=",\n" if i<len(keys)-1 else "\n"
s+="}\n"
json.loads(s)
open(R,"w").write(s)
print(len(s),"bytes")
