# The map of "fortress": writes design/fortress.json. Run it from the project folder: python3 tools/plans/fortress.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
import json, math
P={}
P["id"]="fortress"; P["name"]="The Fortress"
P["about"]=("Level 13, Scorn's volcano island. Metres; x = east, y = north, (0,0) = the bottom left corner, heights above the sea. From south to north: the black beach (0 to 4), "
 "the first wall (y 54-56), ring 2: the barracks' yard (4) and the gun terrace (7.5), ring 3: the machine terrace (17), the upper court (28) with the Keep, and level with its roof the "
 "landing pad (47). Five roads come up to the pad out of tunnels in the mountain. How it works: scripts/line/place_fortress_ground.gd (island, terraces, lamps), place_fortress_props.gd "
 "(ramparts, fronts, parapets, steel, pipes3, things, rocks), place_fortress_house.gd (skins, roles), town_rooms.gd config() (houses), place_base.gd (spots).")
P["size"]=[320,280]; P["water"]=0.0; P["rim"]=30; P["heights"]=[-1.4,62.0]; P["map"]=[8,0,316,280]
P["lamps_lit"]=True; P["wind"]=[0.86,-0.36,0.5]; P["walkers"]=26

ROADS=[
 ("the crater road",[(16,283),(30,273.5),(46,265),(63,258.5),(80,253),(96,248.5),(111,244),(125,239.5),(138,233.5),(148,227),(153,219.4)]),
 ("the smoke road",[(310,282),(305,266),(298,253),(285,246),(266,241.5),(246,239),(226,237),(206,235),(187,232),(174,227),(168,219.4)]),
 ("the west road",[(58,107),(41,118),(30,138),(37,161),(54,174),(72,182.5),(90,189),(107,194.5),(121,198.5),(132,201.8),(140.5,204)]),
 ("the harbour road",[(238,110),(261,111.5),(284,123),(290,143),(275,157),(257,167.5),(239,177),(222,185.4),(205,191.6),(189.5,193),(179.5,193)]),
 ("the sunrise road",[(312,150),(315,165),(314,185),(303,198.5),(285,204),(265,205.5),(245,205.8),(225,205.5),(206,205),(189,204.4),(179.5,204)]),
]
P["island"]={
 "pad":[140,186,40,34],
 "hill":[[0,42.5],[5,39.0],[40,28.5],[100,19.0],[150,14.5],[260,9.0],[600,4.0]],
 "coast":[[90,4],[83,20],[81,44],[80,72],[77,94],[60,98],[36,99],[16,107],[4,126],[-6,152],[-14,192],[-20,232],[-60,272],[-160,332],[-300,430],[-380,640],[-300,900],[-60,1090],[260,1090],[480,920],[550,660],[480,430],[390,316],[346,268],[336,226],[332,186],[328,156],[318,129],[300,109],[272,98],[250,96],[243,72],[241,44],[239,20],[232,4]],
 "beach":[92,232,8.0,0.1,4.0],
 "volcano":[60,640,430,255.0],
 "front":279,
 "heads":[[84,30,17,9.0],[238,30,17,9.0],[82,8,14,5.0],[240,8,14,5.0]],
 "flats":[[97,25,15,12,2.3],[208,26,11,11,2.3],[139,35,13,9,3.2],[171,35,13,10,3.2]],
 "road":[[0,47.0],[8,46.2],[45,34.5],[110,23.0],[150,17.5],[220,12.5]],
 "roads":[{"name":n,"pts":[list(p) for p in w]} for n,w in ROADS],
}
P["surfaces"]={
 "cliff":[0.5,0.5,0.5,"basalt","stone"],"yard":[0.33,0.33,0.335,"cast","concrete"],"terrace":[0.36,0.36,0.36,"cast","concrete"],"lane":[0.27,0.27,0.28,"cast","concrete"],
 "tread":[0.30,0.31,0.32,"tread","metal"],"court":[0.205,0.20,0.21,"slab","stone"],"stairs":[0.25,0.245,0.255,"slab","stone"],"padtop":[0.38,0.38,0.385,"pad","concrete"],
 "wall1":[0.265,0.258,0.262,"masonry","stone"],"wall2":[0.32,0.32,0.325,"cast","concrete"],"wall3":[0.27,0.29,0.31,"plate","metal"],"wall4":[0.20,0.195,0.205,"slab","stone"],
 "slabs":[0.33,0.33,0.34,"cast","stone"],"masonry":[0.265,0.258,0.262,"masonry","stone"],"paving":[0.33,0.33,0.34,"cast","stone"],
 "step_edge":[0.58,0.42,0.14,"metal","metal"],
}
A=[]
def area(name,kind,rect,h,surface,wall,**k):
    a={"rect":rect,"h":h,"surface":surface,"wall":wall}
    if name:a["name"]=name
    if kind:a["kind"]=kind
    a.update(k);A.append(a)
area("the barracks yard","yard",[92,56,140,16],4,"yard","wall1")
area("the gun terrace","terrace",[92,72,140,24],7.5,"terrace","wall2")
area("the yard ramp","street",[154,62,12,10],[4,7.5],"lane","wall2",climbs="n")
area("the west steps","",[103,66,3,6],[4,7.5],"terrace","wall2",climbs="n",steps=True)
area("the east steps","",[214,66,3,6],[4,7.5],"terrace","wall2",climbs="n",steps=True)
area("the machine terrace","terrace",[92,96,140,40],17,"tread","wall3")
area("the second gate","street",[206,96,8,6],7.5,"lane","wall2")
area("the great ramp","street",[206,102,8,28],[7.5,17],"lane","wall2",climbs="n")
area("the upper court","yard",[116,136,88,50],28,"court","wall4")
area("the third gate","street",[154,136,12,6],17,"stairs","wall4")
area("the grand stair","street",[154,142,12,18],[17,28],"stairs","wall4",climbs="n",steps=True)
area("the pad stairs","street",[140,152,5,16],[28,37.5],"stairs","wall4",climbs="n",steps=True)
area("the pad stairs","street",[140,168,5,2],37.5,"stairs","wall4")
area("the pad stairs","street",[140,170,5,16],[37.5,47],"stairs","wall4",climbs="n",steps=True)
area("the landing pad","square",[140,186,40,34],47,"padtop","wall2")
area("the north-west gun","",[140,212,8,8],49,"terrace","wall2")
area("","",[141,208.6,3,3.4],[47,49],"terrace","wall2",climbs="n",steps=True)
area("the north-east gun","",[172.5,212,7.5,8],49,"terrace","wall2")
area("","",[176,208.6,3,3.4],[47,49],"terrace","wall2",climbs="n",steps=True)
P["areas"]=A
P["zones"]=[["the black beach",92,8,140,46]]

# ---------------------------------------------------------------- houses
def h(nm,x,y,w,d,f,roof,**c): return [nm,x,y,w,d,f,roof,c]
B=[]
B.append(h("Boat House",98,26,13,10,1,0,skin="stone",tin=True,fh=4.2,pitch=0.5,room=999,roles=[["boats_in"]],lit=1.0,back_floor=-1,doors=False,open=[[0,"S",1,"gate"],[0,"E",2,"door"],[0,"E",0,"window"],[0,"W",2,"window"],[0,"W",0,"window"],[0,"N",1,"window"],[0,"N",3,"window"]],wall_lamps=[["S",0.7,3.1],["E",4.8,3.0]]))
B.append(h("Winch House",209,27,9,9,1,0,skin="stone",tin=True,fh=4.2,pitch=0.5,room=999,roles=[["winding"]],lit=1.0,back_floor=-1,doors=False,open=[[0,"S",1,"wide"],[0,"W",2,"door"],[0,"W",0,"window"],[0,"E",0,"window"],[0,"E",2,"window"],[0,"N",1,"window"]],wall_lamps=[["S",1.2,3.1]]))
B.append(h("Beach Bunker",140,36,11,7,1,1,skin="cast",fh=2.9,room=999,roles=[["watch"]],lit=1.0,back_floor=-1,doors=False,roof_way=1,open=[[0,"S",0,"window"],[0,"S",1,"window"],[0,"S",2,"window"],[0,"E",0,"door"],[0,"W",0,"door"],[0,"E",1,""],[0,"W",1,"window"],[0,"N",0,""],[0,"N",1,""],[0,"N",2,""]],roof_things=["sandbagnest"],number="1",number_on="S",number_at=10.0))
B.append(h("Watch House",172,36,11,8,2,1,skin="stone",fh=3.0,room=60,roles=[["watch","landing_store"],["crew"]],lit=0.9,back_floor=-1,doors=False,hall=0,open=[[0,"S",0,"door"],[0,"S",1,"window"],[0,"S",2,"window"],[0,"E",0,"door"],[1,"S",0,"window"],[1,"S",1,"window"],[1,"S",2,"window"],[1,"N",1,"window"]],roof_things=["crates"],wall_lamps=[["S",1.8,2.7]]))
def tw(nm,x,away):
    # away = the side with the stairs (towards the end of the wall); the door is on the other side, both behind the wall
    door="E" if away=="W" else "W"; nb=1 if away=="W" else 0
    o=[[0,"S",0,""],[0,"S",1,""],[0,"W",0,""],[0,"E",0,""],[0,"W",1,""],[0,"E",1,""],[0,"N",nb,"door"],[0,"N",1-nb,""],[0,door,2,"door"],[0,away,2,"slit"]]
    for k in (1,2): o+=[[k,"S",0,"window"],[k,"S",1,"window"],[k,door,0,"window"],[k,"N",nb,"window"],[k,door,2,"window"]]
    return h(nm,x,50,8,9,3,1,skin="stone",fh=3.2,room=999,open_hall=True,lit=0.9,back_floor=-1,doors=False,hall=0 if away=="W" else -1,stone_stairs=True,roles=[["watch"],["shells_room"],["watch"]],open=o,roof_things=["sandbagnest"])
B.append(tw("West Tower",94,"W")); B.append(tw("East Tower",218,"E"))
B.append(h("Barracks",108,61,15,10,2,1,skin="cast",fh=3.2,room=999,roles=[["barrack"],["crew"]],lit=0.9,back_floor=-1,doors=False,hall=0,open=[[0,"S",0,"door"],[0,"S",3,"door"],[0,"E",0,"door"],[1,"S",1,"window"],[1,"S",2,"window"],[1,"S",3,"window"],[1,"N",2,"window"]],roof_things=["crates","sandbagnest"],wall_lamps=[["S",3.6,2.75],["S",9.6,2.75]],number="2",number_at=6.2))
B.append(h("Garage",171,61,16,10,1,0,skin="cast",tin=True,fh=4.4,pitch=0.30,room=999,roles=[["motor_pool"]],lit=1.0,back_floor=-1,doors=False,open=[[0,"S",1,"gate"],[0,"S",3,"gate"],[0,"E",0,"door"],[0,"W",0,"door"],[0,"W",2,"window"],[0,"E",2,"window"],[0,"S",0,"window"],[0,"S",2,"window"],[0,"S",4,"window"]],glow=[["S",1.0,15.0,3.45,0.55]],wall_lamps=[["S",3.2,3.2],["S",9.7,3.2]],number="3",number_on="E",number_at=5.0))
B.append(h("Armoury",97,79,13,11,1,1,skin="cast",fh=3.3,room=999,roles=[["armoury"]],lit=1.0,back_floor=-1,doors=False,roof_way=2,open=[[0,"S",1,"wide"],[0,"E",1,"door"],[0,"E",0,"window"],[0,"E",2,"window"],[0,"S",0,"window"],[0,"S",3,"window"],[0,"W",0,""],[0,"W",1,"window"],[0,"W",2,""]],roof_things=["crates","sandbagnest"],sign="ARMOURY",sign_col=[0.30,0.07,0.05],wall_lamps=[["S",6.6,2.8]]))
B.append(h("Mess Hall",131,80,15,10,1,0,skin="cast",tin=True,fh=3.4,pitch=0.36,room=95,roles=[["messroom","galley"]],lit=1.0,back_floor=0,open=[[0,"S",1,"wide"],[0,"S",3,"door"],[0,"E",1,"door"],[0,"N",2,"door"]],glow=[["S",5.0,9.4,2.75,0.40]],wall_lamps=[["S",3.0,2.8]]))
B.append(h("Signal House",218,79,11,10,2,1,skin="cast",fh=3.3,room=999,roles=[["signals"],["signals_up"]],lit=1.0,back_floor=-1,doors=False,hall=0,open=[[0,"S",0,"door"],[0,"W",2,"door"],[0,"S",1,"window"],[0,"S",2,"window"],[1,"S",0,"window"],[1,"S",1,"window"],[1,"S",2,"window"],[1,"W",2,"window"]],roof_things=["crates"],number="5",number_at=9.8))
B.append(h("Power House",96,100,30,20,1,0,skin="plate",tin=True,fh=6.4,pitch=0.24,room=999,roles=[["turbines"]],lit=1.0,back_floor=-1,doors=False,open=[[0,"S",2,"wide"],[0,"S",6,"wide"],[0,"E",2,"gate"],[0,"E",4,"door"],[0,"N",4,"door"],[0,"N",7,"window"],[0,"N",1,"window"]],glow=[["S",1.0,29.0,4.3,1.1],["E",1.0,19.0,4.3,1.1],["N",1.0,29.0,4.3,1.1]],pipes_up=[["N",16.7],["E",18.4]],wall_lamps=[["E",3.4,3.7],["N",11.6,3.2]],number="7",number_on="E",number_at=1.8))
B.append(h("Pump Room",133,100,12,10,1,1,skin="plate",fh=3.4,room=999,roles=[["steam_room"]],lit=1.0,back_floor=-1,doors=False,roof_way=1,open=[[0,"W",1,"door"],[0,"E",1,"door"],[0,"S",1,"window"],[0,"S",2,"window"],[0,"E",0,"window"],[0,"N",3,""],[0,"W",0,"window"],[0,"E",2,"window"]],roof_things=["crates","tank"],wall_lamps=[["E",2.9,2.8]]))
B.append(h("Workshop",151,99,15,11,1,0,skin="plate",tin=True,fh=4.4,pitch=0.30,room=999,roles=[["works"]],lit=1.0,back_floor=-1,doors=False,open=[[0,"N",1,"gate"],[0,"N",3,"door"],[0,"W",1,"door"],[0,"E",1,"door"],[0,"S",0,"window"],[0,"S",2,"window"],[0,"S",4,"window"]],glow=[["N",1.0,14.0,3.45,0.55],["S",1.0,14.0,3.45,0.55]],wall_lamps=[["N",3.0,3.5]]))
B.append(h("Officers' Quarters",172,99,13,12,3,1,skin="cast",fh=3.1,room=60,roles=[["dining_room","officers"],["hotel","bedroom"],["officers","books"]],lit=0.9,back_floor=0,face="N",hall=0,open=[[0,"N",2,"wide"],[0,"N",0,"door"],[0,"W",3,"door"],[1,"S",1,"window"],[1,"S",2,"window"],[2,"S",1,"window"],[2,"S",2,"window"],[2,"S",3,"window"],[1,"N",1,"window"],[2,"N",1,"window"],[2,"N",2,"window"],[0,"S",0,"door"]],roof_things=["crates","sandbagnest"],wall_lamps=[["N",4.4,2.7]]))
B.append(h("Switch House",191,100,10,11,2,1,skin="plate",fh=3.2,room=999,roles=[["power"],["server_hall"]],lit=1.0,back_floor=-1,doors=False,hall=0,open=[[0,"N",0,"door"],[0,"N",2,"door"],[0,"E",1,"door"],[0,"S",1,"window"],[1,"S",0,"window"],[1,"S",1,"window"],[1,"N",1,"window"],[1,"N",2,"window"],[1,"E",1,"window"]],roof_things=["crates"],pipes_up=[["E",9.6]],wall_lamps=[["N",3.4,2.8]],number="9",number_on="N",number_at=5.4))
B.append(h("Cable House",218.5,104,11,10,1,1,skin="plate",fh=3.3,room=999,roles=[["mill_top"]],lit=1.0,back_floor=-1,doors=False,roof_way=1,open=[[0,"W",1,"wide"],[0,"S",1,"door"],[0,"S",0,"window"],[0,"S",2,"window"],[0,"E",1,"window"],[0,"N",0,""],[0,"W",2,"window"],[0,"E",2,"window"]],roof_things=["crates"],wall_lamps=[["W",3.2,2.8]]))
B.append(h("Guardhouse",118,141,11,10,2,1,skin="slab",fh=3.3,room=60,roles=[["guards_hall","watch"],["crew","watch"]],lit=0.9,back_floor=-1,doors=False,hall=0,floor1=[0.30,0.24,0.19,"boards"],open=[[0,"E",1,"door"],[0,"N",0,"door"],[0,"S",1,"window"],[0,"S",2,"window"],[1,"S",1,"window"],[1,"S",2,"window"],[1,"E",1,"window"],[1,"E",0,"window"],[0,"N",2,"window"]],roof_things=["crates","sandbagnest"],wall_lamps=[["E",3.2,2.9]]))
B.append(h("Radio Room",187,146,13,11,2,1,skin="slab",fh=3.3,room=70,roles=[["radio_room","files_room"],["planning","trophies"]],lit=1.0,back_floor=-1,doors=False,hall=0,floor1=[0.30,0.24,0.19,"boards"],open=[[0,"W",2,"door"],[0,"N",2,"door"],[0,"S",1,"window"],[0,"S",2,"window"],[0,"S",3,"window"],[1,"S",0,"window"],[1,"S",1,"window"],[1,"S",3,"window"],[1,"W",2,"window"],[1,"E",1,"window"],[0,"E",2,"window"]],roof_things=["crates"],wall_lamps=[["W",6.2,2.9]]))
B.append(h("The Keep",145,170,30,16,5,1,make="keep",skin="slab",fh=3.8,run=5.6,hall=0,room=112,open_floors=[0,4],stone_stairs=True,tall=1.15,lit=1.0,big_lamp=True,back_floor=-1,doors=False,blank=0.0,daylight=0.34,
 roles=[["hall_of_scorn"],["guards_hall","armoury","crew","wine"],["war_room","server_hall","signals_up","files_room"],["dining_room","bedroom","trophies","books"],["control"]],
 roof_gaps=[["N",15.0,28.6]],roof_clear=[[8,5.4,20,10.4]],roof_things=["sandbagnest","sandbagnest","crates"],
 open=[[0,"S",4,"gate"],[0,"S",1,"door"],[0,"S",7,"door"],[0,"E",1,"door"],[0,"S",2,"slit"],[0,"S",6,"slit"],[0,"S",0,""],[0,"S",3,""],[0,"S",5,""],[0,"S",8,"slit"],[0,"E",3,"window"],
  [1,"S",0,""],[2,"S",0,""],[3,"S",0,""],[4,"S",0,"shop"]]+[[4,"S",i,"shop"] for i in range(1,9)]+[[4,"E",i,"shop"] for i in range(5)]+[[k,"S",4,""] for k in (1,2)]))
P["buildings"]=B
P["styles"]={}

# ---------------------------------------------------------------- walls
P["wall_y"]=[54,56]
GW=(125.35,130.65); GE=(189.35,194.65)
P["ramparts"]=[[92,94.1,4,10,0,0],[101.9,GW[0],4,10,0,1],[GW[1],GE[0],4,10,1,1],[GE[1],218.1,4,10,1,0],[225.9,232,4,10,0,0]]
P["weak"]=[{"id":"west","at":[128,55],"name":"the patched wall"},{"id":"east","at":[192,55],"name":"the old breach"}]
P["side_walls"]=[[90.4,54,92.15,72,-1,10],[90.4,72,92.15,96,0,12.6],[231.85,54,233.6,72,-1,10],[231.85,72,233.6,96,0,12.6]]
P["gates"]=[["gate2",210,97.2,8,5.9,7.5],["gate3",160,136.9,8,6.1,17]]
P["gate2_at"]=[210,96,8,6,7.5,17]
P["gate3_at"]=[160,136,8,6.2,17,28,12,142,160]
P["fronts"]=[[92,232,96,7.5,17,3,[[203.0,217.0],[96.5,110.6],[130.6,146.6],[217.5,229.6]]],[116,204,136,17,28,4,[[151.2,168.8]]]]
def par(x0,y0,x1,y1,h_,up=1.0): return [x0,y0,x1,y1,h_,up]
P["parapets"]=[
 # the gun terrace, over the yard
 par(92,72,103,72,7.5,0.95),par(106,72,154,72,7.5,0.95),par(166,72,214,72,7.5,0.95),par(217,72,232,72,7.5,0.95),
 # the machine terrace
 par(92,96,202.6,96,17),par(217.4,96,232,96,17),par(206,97.4,206,103.4,17),par(206,107.6,206,130,17),par(214,97.4,214,103.4,17),par(214,107.6,214,130,17),
 par(92,96,92,136,17),par(232,96,232,136,17),
 # the upper court
 par(116,136,151.4,136,28),par(168.6,136,204,136,28),par(154,139,154,159.4,28),par(166,139,166,159.4,28),par(116,136,116,186,28),par(204,136,204,186,28),
 # the landing pad
 par(140,186.2,140,199.5,47),par(140,208.5,140,212,47),par(140,212,140,220,49),par(140,220,148,220,49),par(148.2,220,148.5,220,47),par(157.5,220,163.5,220,47),par(172.5,220,180,220,49),
 par(180,220,180,212,49),par(180,212,180,208.5,47),par(180,199.5,180,197.5,47),par(180,188.5,180,186.2,47),par(175,186,180,186,47),
 par(148,213.4,148,220,49,0.9),par(144.2,212,148,212,49,0.9),par(172.5,213.4,172.5,220,49,0.9),par(172.5,212,175.8,212,49,0.9),
]
P["parapets"]=[p for p in P["parapets"] if max(abs(p[2]-p[0]),abs(p[3]-p[1]))>0.6]
P["mouths"]=[[139.8,199.4],[139.8,208.6],[148.4,220.2],[157.6,220.2],[163.4,220.2],[172.6,220.2],[180.2,188.4],[180.2,197.6],[180.2,199.4],[180.2,208.6]]
P["stringers"]=[[154,62,4,72,7.5],[166,62,4,72,7.5],[103,66,4,72,7.5],[106,66,4,72,7.5],[214,66,4,72,7.5],[217,66,4,72,7.5],[141,208.6,47,212,49],[144,208.6,47,212,49],[176,208.6,47,212,49],[179,208.6,47,212,49]]
P["steel"]=[
 ["deck",206,103.4,214,107.6,17.0,[["W"],["E"]]],
 ["rail",140.1,152.2,28.1,140.1,168.0,37.5,1],["rail",140.1,168.0,37.5,140.1,170.0,37.5,1],["rail",140.1,170.0,37.5,140.1,186.0,47.0,1],
]
# edges: where nobody goes on
P["edges"]=[
 [[92,55],[93.5,53.8],[93.5,49],[95.2,46],[95.2,3.4],[228.8,3.4],[228.8,52],[232,55]],
 [[232.2,55],[232.2,136.2],[204.2,136.2],[204.2,186.2],[180.2,186.2],[180.2,188.4]],
 [[180.2,197.6],[180.2,199.4]],[[180.2,208.6],[180.2,220.2],[172.6,220.2]],[[163.4,220.2],[157.6,220.2]],[[148.4,220.2],[139.8,220.2],[139.8,208.6]],
 [[139.8,199.4],[139.8,186.2],[115.8,186.2],[115.8,136.2],[91.8,136.2],[91.8,55]],
]
P["rims"]=[[92,96,205.8,96,17],[214.2,96,232,96,17],[206,97.6,206,103.3,17],[206,107.7,206,130,17],[214,97.6,214,103.3,17],[214,107.7,214,130,17],[116,136,154,136,28],[166,136,204,136,28],[154,136,154,159.6,28],[166,136,166,159.6,28],[175,186,180,186,47]]
P["homes"]=[[160,20],[160,60],[180,122],[160,165],[160,194]]
P["big_way"]=[[160,59],[160,73.4],[171,76.2],[198,76.8],[208,84],[210,89.6]]
P["map_walls"]=[[92,55,125.4,55,3],[130.6,55,189.4,55,3],[194.6,55,232,55,3],[91.4,54,91.4,136,1.6],[232.6,54,232.6,136,1.6],[92,96,206,96,1.6],[214,96,232,96,1.6],[116,136,156,136,1.8],[164,136,204,136,1.8],[116,136,116,186,1.6],[204,136,204,186,1.6],[140,186,140,199.5,1.6],[140,208.5,140,220,1.6],[180,186,180,188.5,1.6],[180,208.5,180,220,1.6]]
P["map_words"]=[["the black beach",160,24,60],["the volcano",60,276,60],["to the boats",160,6,50]]

# ---------------------------------------------------------------- people
P["groups"]={"ring1":["Boat House","Winch House","Beach Bunker","Watch House","West Tower","East Tower"],"ring2":["Barracks","Garage","Armoury","Mess Hall","Signal House"],"ring3":["Power House","Pump Room","Workshop","Officers' Quarters","Switch House","Cable House"],"keep":["The Keep"],"court":["Guardhouse","Radio Room"]}
F=[28.0+3.8*k for k in range(5)]
P["guards"]={
 "ring1":[[119,43],[134,49],[151,49.5],[164,46],[186.6,44],[203,43],[211,48],[112,49]],
 "ring2":[[136,60],[145.4,67.6],[176,58.6],[201,64],[209.5,60],[128,77.5],[151,84],[173,78],[197,80],[208,86],[114,76]],
 "ring3":[[200,126],[189,116.5],[181,121],[170,115],[158,124],[149.8,115],[141,126.4],[128.4,123],[222,121],[112,127]],
 "keep":[[151,165],[169,165],[160,166.6],[132,158],[182,164],[164.4,176.4,F[0]],[152.6,182.6,F[1]],[147.2,182.8,F[2]],[147.2,182.6,F[3]],[156,177.8,F[4]],[167.6,178.4,F[4]]],
}
P["waves"]={"stairs":{"from":[127,176],"to":[150,192]},"west":{"from":None,"to":[150,204]},"east":{"from":None,"to":[171,204]}}
P["aa"]=[[121,79.5,0],[187,84,0]]
P["mounts"]=[[144.2,216.4,330],[176.2,216.4,35],[142.8,197.4,270],[177.2,198.6,90]]
P["sandbags"]=[[146.6,204,90],[153,213.6,0],[168,213.6,0],[173.4,193,90],[173.4,204,90],[152,193.4,20],[168.4,190,-25],[155.4,188.6,0],[163.8,188.2,0],[143.4,189.6,0],
 [150,76.4,15],[173.6,80.6,-15],[143,69,90],[160,84.6,0],[203.6,88.2,60],[139,65,30],[198.4,61.2,20],
 [196.6,121,70],[184,126.6,20],[173,121,-20],[150.4,121.6,30],[163,117.4,0],[137.6,121.4,80],
 [148.6,163.2,-10],[171.4,163.2,10],[176.8,157.6,40],[143.4,147.4,-20]]
P["drums"]=[[114.6,38.6],[115.6,39.4],[148.6,46.4],[206.4,35.6],[206,33.4],[203.6,68],[204.6,69.2],[147.4,62],[116.6,91.6],[172.6,93],[173.6,92.2],[203.4,92.6],[148.4,112.6],[187,115.4],[216.6,117.4],[130.4,122.6],[131.4,123.6],[184.8,168.4],[185.8,169.4],[134.4,166]]
P["route"]=[[160,20],[155.4,35.8],[137,50.6],[128,51],[128,60],[150,59.4],[160,61],[160,74],[197,77.4],[209,88],[210,92],[210,104],[210,131],[182,132.6],[160,132],[160,140],[160,158],[160,167.4],[142.4,150],[142.4,184],[150,190]]
P["steps"]=[{"n":1,"at":[160,20],"title":"The first gate","enemies":20},{"n":2,"at":[160,77],"title":"The second gate","enemies":22},{"n":3,"at":[193,120],"title":"The third gate","enemies":22},{"n":4,"at":[160,133],"title":"Get Scorn","enemies":17},{"n":5,"at":[155,190.6],"title":"To the landing pad","enemies":8},{"n":6,"at":[160,194],"title":"Hold the line","enemies":500}]
P["spots"]={
 "beach":[160,20],"lotus":[141,22],"duchess":[133,24],"bruno":[172,24],"carmen":[177.4,21.6],"matilda":[182.6,24.6],"snowball":[189,22],"barnaby":[148,17],
 "ring2":[160,79],"gate2":[210,97.2],"ring3":[192.6,118.4],"gate3":[160,136.9],"pad":[160,191.6],"pickup":[160,203],"stairs":[142.4,150],"goodbye":[160,203],
 "bananas":[[147,27],[171,29],[142,61.6],[199,73.8],[152.4,80.4],[198,124],[176,130]],
 "crates":[[152,30.6],[186,48],[137.4,62.2],[178,76],[146,92],[187.6,124],[146,125.6],[150.4,158],[172,158],[147,190],[176.6,190.6],[150.6,216.6],[170,216.6]],
}
# lamps: [kind, x, y, degrees, how high, how bright, how far]
L=[]
def lamp(*a): L.append(list(a))
for x in (113,139,151.5,168.5,181,205,214): lamp("wall",x,53.45,180,4.3,1.0,11)
for x,y,d in ((98.8,24.6,180),(212.2,25.6,180),(174,34.9,180)): lamp("wall",x,y,d,3.1,0.9,9)
for x,y,d,hh in ((104,57.4,0,7.5),(149,57.0,0,7.5),(171,56.45,0,7.5),(213,57.0,0,7.5)): lamp("flood",x,y,d,hh,1.6,20)
lamp("flood",126,70.0,180,7.5,1.6,19); lamp("flood",196,70.0,180,7.5,1.6,19)
lamp("post",150.8,68.6,90,4.0,1.1,11); lamp("post",169.2,68.6,270,4.0,1.1,11)
for x,y,d in ((112.4,76,90),(147.6,78,90),(172.6,87,0),(216.6,76.4,90),(127.4,92,180)): lamp("post",x,y,d,4.4,1.2,13)
lamp("wall",203.4,94.2,180,4.6,1.3,13); lamp("wall",216.6,94.2,180,4.6,1.3,13)
for y in (105,113,121): lamp("wall",206.45,y,90,3.2,0.9,9); 
for y in (109,117,125): lamp("wall",213.55,y,270,3.2,0.9,9)
for x,y,d in ((129.2,110,90),(148.4,117.6,90),(169,117,270),(188,113.4,0),(203.4,117.6,270),(216.6,124,90),(120,124.6,0),(180,130.4,180)): lamp("post",x,y,d,4.4,1.2,13)
for x in (147,173): lamp("strip",x,134.6,180,5.4,1.3,13)
for y in (144.5,150.5,156.5): lamp("wall",154.4,y,90,3.1,1.3,12); lamp("wall",165.6,y,270,3.1,1.3,12)
for x,y,d in ((134,143,270),(180.6,143.6,90),(149.4,156,90),(171.4,156,270),(181.4,166.4,270),(122,166,90)): lamp("post",x,y,d,4.2,1.2,12)
for x in (151,157,163,169): lamp("strip",x,168.2,180,5.2,1.1,12)
for y in (156,163,173,181): lamp("wall",144.8,y,270,2.6,0.8,8)
for x,y,d in ((141.4,188,45),(178.6,187.6,315),(149.4,218.6,180),(171.2,218.6,180)): lamp("post",x,y,d,4.6,1.1,13)
for k in range(5): pass
for x,y,d in ((92.8,97.4,0),(231.2,97.4,0),(117,185,0),(203,185,0)): lamp("red",x,y,d,3.0,1.0,10)
P["lamps"]=L
P["searchlights"]=[[98,52,14.8,190,34,0.16,4],[222,52,14.8,168,36,0.13,5],[145.25,170.3,51.65,200,60,0.09,-14],[174.75,170.3,51.65,150,62,0.075,-18]]
P["radar_at"]=[193,176,0]
# steam: [x, y, h, size, lamp light]
T=[]
def th(*a): T.append(list(a))
# the beach
for x,y,d in ((104,15,10),(112,14,40),(121,15.4,0),(130,13.6,25),(196,14,15),(205,15.4,50),(214,14,5),(222,15.6,30),(151,34,20),(166,33,70)): th("hedgehog",x,y,d)
for x,y,d in ((108,20.6,3),(118,21.4,-4),(203,21,4),(213,20.4,-3),(158,41.4,2),(118.4,36.6,4)): th("teeth",x,y,d)
for x,y,d in ((103,45.6,0),(116.4,46.6,-6),(158.6,47,3),(178,49,0),(205.4,47.4,4),(222,46,-5)): th("wire",x,y,d)
th("crates_big",121,29,20); th("crates_big",197.6,28,75); th("crates_big",166.4,40,10); th("barrier",136,43.4,80); th("barrier",184.6,41,95); th("block",176,31,30); th("block",145,30.4,-20); th("scope",187,46.6,180)
# the yard
th("flatbed",206,62.6,90); th("van",224.4,64,0); th("tractor",128,68.2,190); th("crates_big",134.8,69.4,0); th("tyres",190,69.6); th("forklift",190.6,66.4,20)
th("block",147.4,65.4,0); th("barrier",199.4,67.2,85); th("speaker",153,71); th("drumstack",212.4,62.6); th("generator",228.6,69,90); th("cable_drum",96.6,63.6,10); th("crates_big",98,69.6,90)
# the gun terrace
th("missiles",150,90,90); th("missiles",178,90.4,90); th("flatbed",196,91.6,270); th("crates_big",126,91,0); th("crates_big",214.6,88,90); th("block",141,76.6,0); th("block",179,81.6,10); th("block",196.4,82,60); th("block",168.6,84,0); th("block",154.4,77.4,90)
th("transformer",226.6,92.6,0); th("tyres",213.6,76.6); th("speaker",115,94.4); th("barrier",213.6,81,90); th("scope",128,73.4,0); th("scope",192,73.4,0); th("flagpole",150.6,73.4,90); th("flagpole",169.4,73.4,90); th("crates",200.6,86.2)
# the machine terrace
th("transformer",197,127,0); th("transformer",201.4,131.6,90); th("fan",148,130,0); th("fan",143,130,0); th("tank_round",129,132,0); th("tank_round",124.4,131.4,0); th("tank_round",133.6,132.4,0); th("generator",187,130.6,90)
th("cable_drum",217.4,125.6,30); th("crates_big",226,122,0); th("crates_big",168,128,20); th("block",176.6,116.6,0); th("block",155,115,90); th("block",189.6,121.6,45); th("block",165.4,122.6,20); th("block",153,126,-30); th("block",142.4,117,0); th("block",203,122.4,90)
th("tractor",133.4,116.6,90); th("forklift",169,103,98); th("pipes_rack",110,131,0) ; th("transformer",224,130.6,90); th("transformer",219.4,130.6,90); th("vent",116,126); th("vent",174.4,132.6); th("vent",208.6,133.4) ; th("tyres",148.6,107.4); th("drumstack",148.2,101.2); th("speaker",171.4,133)
# the upper court
for x,y in ((151,161.6),(169,161.6),(148.2,167.6),(171.8,167.6)): th("flagpole",x,y,90 if x<160 else 90)
th("block",146.6,155.4,30); th("block",174,154.6,-30); th("block",160,164.2,0); th("generator",199,166,0); th("generator",199,171.6,0); th("crates_big",186,183,0); th("crates_big",137,165.6,90); th("missiles",196.4,161.6,90) ; th("van",123.6,157,90); th("crates_big",120,181.6,0); th("block",133.4,150,90); th("speaker",178.6,183); th("transformer",200.6,181,90); th("crates",134.6,183)
# the landing pad
for q in range(16):
    a=q*math.tau/16; th("padlight",round(160+9.4*math.cos(a),2),round(203+9.4*math.sin(a),2))
th("windsock",179.0,219.0) ; th("block",157,212.6,0); th("block",164.4,212.8,0); th("block",147.6,199.4,90); th("block",172.8,198.6,90); th("block",150.8,187.6,0); th("block",169.6,187.4,0); th("crates_big",145.6,191.8,90); th("crates_big",175.4,206.6,90); th("block",160.4,195.2,0)
T=[t for t in T if t[0]!="pipes_rack"]
P["things"]=T
P["rocks"]=[[125,34,1.5,1.9],[130.6,29,1.7,2.3],[156,28.4,1.3,1.5],[166.6,25.6,1.4,1.7],[181,31,1.8,2.4],[195,34,1.5,2.0],[201,26,1.3,1.6],[111,41,1.4,1.7],[122.4,24,1.6,2.1],[218.6,42,1.6,2.0],[152.4,22.4,1.2,1.25],[168,17.4,1.3,1.3]]
P["cliff_rocks"]=[[93.4,40,2.6,6.0],[92.6,31,3.0,8.0],[93.2,20,2.6,5.5],[92.4,12,2.4,4.0],[230.8,42,2.6,6.0],[231.4,32,3.0,8.5],[230.8,22,2.6,6.0],[231.6,12,2.4,4.2],[88,50,3.0,7.0],[236,50,3.0,7.0],[86,66,3.0,6.0],[238,68,3.0,6.0],[84,86,3.4,8.0],[240,88,3.4,8.0],[88.6,110,3.0,5.0],[88,124,3.2,6.0],[236,126,3.4,7.0],[112,150,3.0,5.0],[111,170,3.0,5.0],[209,150,3.0,5.0],[210,172,2.8,4.0]]
P["beached"]=[["landing",153.6,9.6,2],["landing",163.6,9.2,-3],["raft",174.25,11.0,1],["caique",121,8.0,20],["longtail",128.6,8.4,-14],["raft",186.4,11.6,-12],["caique",200,7.6,-18],["longtail",208,8.6,12]]
FL=[["caique",112,-4,15],["longtail",134,-9,-8],["patrol",146,-14,4],["trawler",176,-16,-10],["longtail",166,-7,6],["ferry",196,-26,-14],["caique",214,-8,-24],["tug",228,-24,-20],["junk",98,-24,24],["caique",124,-30,12],["trawler",150,-40,2],["longtail",186,-36,-8],["raft",140,-2,0],["raft",191,-3,-10],["junk",250,-46,-30],["patrol",80,-48,26]]
P["fleet"]=FL+[[k,x,y,d,"late"] for k,x,y,d in (("caique",60,-20,40),("longtail",44,-52,34),("ferry",120,-78,10),("trawler",210,-70,-14),("caique",176,-66,-4),("junk",290,-84,-34),("longtail",240,-88,-24),("caique",150,-104,2),("tug",96,-108,14),("longtail",20,-96,36),("trawler",330,-120,-38),("caique",270,-10,-50),("junk",-20,-40,60),("ferry",250,-150,-22),("longtail",196,-120,-8),("caique",360,-60,-58),("patrol",130,-140,4),("trawler",60,-160,18),("caique",372,20,-78),("longtail",384,84,-90),("junk",400,-10,-70),("caique",-40,60,80),("longtail",-52,20,70),("trawler",364,130,-100))]
# pipes on the machine terrace, out of the rock behind it: radius, colour, points
P["pipes3"]=[
 [0.55,1,[100,138,21.4],[100,127,21.4],[100,122.4,21.4],[100,119.0,21.4]],
 [0.42,2,[108,138,20.6],[108,125.6,20.6],[116,125.6,20.6],[116,119.4,20.6]],
 [0.30,3,[121,119.4,20.9],[121,128.6,20.9],[137,128.6,20.9],[137,138,20.9]],
 [0.22,0,[125.8,101.4,19.75],[133.2,101.4,19.75]],[0.22,1,[125.8,102.2,19.75],[133.2,102.2,19.75]],
 [0.24,2,[144.8,107.6,19.8],[151.2,107.6,19.8]],
 [0.40,1,[139,138,22.7],[139,122.6,22.7],[146,122.6,22.7],[146,109.4,22.7],[142.6,109.4,22.7],[142.6,109.4,20.2]],
 [0.30,3,[215.6,138,20.8],[215.6,127.6,20.8],[230.6,127.6,20.8],[230.6,113.6,20.8]],
]
P["steam"]=[[116,126,17.1,1.5,0.8],[174.4,132.6,17.1,1.4,0.9],[208.6,133.4,17.1,1.3,0.6],[129,132,24.0,1.7,0.5],[124.4,131.4,24.0,1.4,0.5],[133.6,132.4,24.0,1.5,0.5],[148,130,19.9,1.8,0.7],[143,130,19.9,1.8,0.7],[112.7,120.6,24.7,1.6,0.4],[126.6,118.4,24.7,1.4,0.5],
 [54,196,24,2.6,0.0],[86,214,30,2.4,0.0],[228,216,31,2.6,0.0],[262,184,24,2.8,0.0],[210,166,30,2.2,0.0],[104,172,31,2.2,0.0],[60,232,24,3.0,0.0],[250,252,24,3.0,0.0],[122,252,27,2.4,0.0]]
P["cams_wanted"]=[[70,232,30],[258,258,33],[38,196,34],[168,203,53.5],[181,217,53.5],[70,232,28],[258,258,31],[160,116,21],[156,6,5],[117,204.6,57]]
P["views"]={
 "beach":[160,20,1.65,158,70,16,76],"beach_low":[150,13,1.65,170,90,24,70],"behind":[160,26,1.65,152,-14,1.0,78],"boats":[168,17,1.65,120,4,1.0,72],"patched":[128,41,1.65,128,55,5.5,66],"breach":[188,44,1.65,192,55,5.5,66],"tower":[112,46,1.65,96,54,11,66],"bunker":[158,33,1.65,144,39,4.6,70],
 "yard":[127,59.5,1.65,176,70,8,78],"yard_east":[204,58.6,1.65,150,68,8,78],"terrace":[110,74.4,1.65,205,94,13,76],"terrace_sea":[160,78,1.65,150,-20,4,76],"gate2":[199,77,1.65,210,98,13,70],"wall3":[160,74,1.65,176,97,14,78],"garage_in":[173,62.6,1.65,184,69,5.4,80],"armoury_in":[98.6,80.6,1.65,108,88,8.8,80],
 "ramp":[210,99,1.65,208,132,20,76],"bridge":[204,105.4,1.65,216,112,17,78],"machines":[202,127,1.65,118,114,21,76],"pipes":[142,121,1.65,112,132,20,78],"power_in":[122.4,103,1.65,100,114,19,80],"gate3":[180,117,1.65,158,138,24,72],"dawn_court":[201,150,1.65,300,124,20,70],
 "stair":[160,138.4,1.65,160,171,45,74],"court":[122,155,1.65,176,172,38,76],"keep":[160,161,1.65,160,170,38,80],"keep_east":[196,152,1.65,160,172,40,74],"pad_stairs":[142.5,148,1.65,142.5,186,46,74],
 "hall":[160,171.4,29.65,150,181,30,82,"abs"],"hall_east":[151,182,29.65,170,173,29.6,80,"abs"],"control":[150.6,178.4,44.85,174,177.4,44.8,80,"abs"],"screens":[161,174,44.85,162,185.6,45.4,78,"abs"],"chair":[166.4,179.6,44.85,174.6,177.4,44.6,66,"abs"],"window":[171,176,44.85,215,150,26,72,"abs"],
 "pad":[142.5,215,1.65,170,194,46.5,80],"pad_north":[160,212,1.65,140,300,40,76],"pad_west":[150,206,1.65,40,150,20,72],"sunrise":[166,196,1.65,260,172,47,66],"roof":[160,166,48.65,160,60,6,76,"abs"],"bastion":[144,214,1.65,70,250,24,74],
 "film0":[70,232,28,63,258,24.7,50,"abs"],"film1":[258,258,31,285,246,21.2,46,"abs"],"cam0":[70,232,30,106,242,34.4,52,"abs"],"cam1":[258,258,33,229,236,32.4,40,"abs"],"cam2":[38,196,34,86,182,33.4,34,"abs"],"cam3":[168,203,53.5,238,168,28.8,46,"abs"],"cam4":[181,217,53.5,245,201,32.4,52,"abs"],"cam9":[117,204.6,57,160,191.6,48.5,46,"abs"],
 "from_sea":[150,-70,16,160,120,34,58,"abs"],"from_east":[330,60,60,170,180,34,58,"abs"],"from_above":[60,30,120,170,170,20,60,"abs"],"volcano":[90,240,34,60,640,150,60,"abs"]}
P["spoken"]={"Boat House":"boat house","Winch House":"winch house","Beach Bunker":"beach bunker","Watch House":"watch house","West Tower":"west tower","East Tower":"east tower","Barracks":"barracks","Garage":"garage","Armoury":"armoury","Mess Hall":"mess hall","Signal House":"signal house","Power House":"power house","Pump Room":"pump room","Workshop":"workshop","Officers' Quarters":"officers' quarters","Switch House":"switch house","Cable House":"cable house","Guardhouse":"guardhouse","Radio Room":"radio room","The Keep":"the keep","the black beach":"the beach","the barracks yard":"the yard","the gun terrace":"the gun terrace","the machine terrace":"the machine terrace","the great ramp":"the ramp","the upper court":"the upper court","the grand stair":"the grand stair","the pad stairs":"the pad stairs","the landing pad":"the landing pad","the west road":"the west road","the sunrise road":"the east road","the crater road":"the crater road","the smoke road":"the smoke road","the harbour road":"the harbour road"}
if __name__=="__main__":
    import fortress_check
    fortress_check.finish(P)
