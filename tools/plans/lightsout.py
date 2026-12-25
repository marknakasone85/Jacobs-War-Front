# The map of "lightsout": writes design/lightsout.json. Run it from the project folder: python3 tools/plans/lightsout.py
# Afterwards bake the walking map again (scripts/dev/place_check.gd --bake) and run its checks.
import json, math
OUT='design/lightsout.json'
L=2.4; ST=0.7
p={}
p['id']='lightsout'; p['name']='Lights Out'
p['about']=("Level 12, a base on a frozen fjord in the polar night. Metres; x = east, y = north, (0,0) = the bottom left corner. The sea ice (height 0) lies north and west of a "
 "flat shore (2.4). The submarine is in the north, the base behind its fence in the middle, the lab with the great tank in the south-west, and from there somebody very big "
 "goes west through two walls and over the ice to a round hole. third = which generator feeds a house. Every house says its floor (z0). Explained in place_lightsout*.gd.")
p['size']=[240,240]; p['rim']=16; p['water']=-0.35; p['heights']=[-1.5,30.0]; p['map']=[8,14,230,232]; p['wind']=[0.9,0.25,0.45]
p['land']={'north':[[-400,176],[20,178],[60,186],[84,190],[112,186],[140,182],[170,181],[205,184],[240,187],[420,196],[900,215]],
           'west':[[-900,20],[-60,30],[0,35],[60,36],[110,37],[150,42],[190,52],[260,60]],'reach':780}
p['ice_hole']=[30,128,5.4]; p['holes']=[[21,119,39,137]]
def lane(n,w,pts,pack=0.8,banks=False): return {'name':n,'w':w,'pack':pack,'pts':pts,'banks':banks}
p['lanes']=[lane('Gap Lane',5.5,[[112,176],[112,156],[112,92]],0.8,True),
 lane('North Lane',5.5,[[60,125],[112,125],[146,125],[194,125],[218,125]],0.85,True),
 lane('Middle Lane',5.5,[[58,95.5],[92.7,95.5],[146,95.5],[194,95.5],[218,95.5]],0.85,True),
 lane('Hangar Lane',5.5,[[146,125],[146,95.5],[146,64],[146,45],[146,24]],0.8,True),
 lane('East Lane',5.0,[[194,125],[194,95.5],[194,50],[194,26]],0.7,True),
 lane('South Lane',5.0,[[93,46],[146,45],[194,46]],0.7,True),
 lane('the track to the sea',3.0,[[103,205],[108,190],[112,176]],0.55),]
p['yards']=[
 {'name':'the ice','kind':'quay','rect':[90,190,40,34],'h':0.0,'soft':4,'pack':0.1},
 {'rect':[21,119,18,18],'h':0.0,'soft':3,'pack':0.05},
 {'name':'the lab yard','kind':'yard','rect':[54.4,50,11.4,40],'h':L,'soft':2,'pack':0.55},
 {'name':'the lab door','kind':'yard','rect':[84,87,20,6],'h':L,'soft':2,'pack':0.7},
 {'name':'the crossing','kind':'square','rect':[137,89,18,14],'h':L,'soft':2,'pack':0.75},
 {'name':'the hangar yard','kind':'yard','rect':[138,56,17,20],'h':L,'soft':2,'pack':0.7},
 {'name':'the garage yard','kind':'yard','rect':[168,119,28,12],'h':L,'soft':2,'pack':0.7},
 {'rect':[48,60,6,18],'h':L,'soft':4,'pack':0.2},
 {'rect':[106,150,12,12],'h':L,'soft':4,'pack':0.5},
]
RED=[0.52,0.13,0.08,'boards']; OCH=[0.62,0.42,0.12,'boards']; TEAL=[0.10,0.33,0.38,'boards']; BLUE=[0.14,0.27,0.44,'boards']; GREEN=[0.16,0.34,0.20,'boards']; CREAM=[0.66,0.60,0.46,'boards']; RUST=[0.50,0.24,0.10,'boards']
W=[0.76,0.77,0.74,'paint']
wood=[[0.62,0.52,0.38,'boards'],[0.58,0.54,0.46,'boards'],[0.66,0.60,0.50,'boards']]
base={'fh':3.0,'face':'S','front_floor':0,'back_floor':0,'wall':RED,'trim':W,'inside':wood,'floor0':[0.47,0.38,0.27,'boards'],'floor1':[0.47,0.38,0.27,'boards'],'beams':True,'pots':False,'shutters':False,'blank':0.06,'lit':1.0,
      'hall':0,'daylight':0.16,'ridge':'ew','pitch':0.78,'eaves':0.6,'past':0.55,'snow':0.38,'icicles':0.9,'stilt':ST,'room':60}
p['styles']={'hut':base,
 'low':{'like':'hut','stilt':0.0,'pitch':0.42,'fh':4.4,'room':999,'floor0':[0.42,0.42,0.42,'concrete'],'inside':[[0.56,0.57,0.56,'metal'],[0.52,0.53,0.50,'metal']],'beams':False},
 'flat':{'like':'hut','terrace':[0.44,0.46,0.47,'metal'],'roof_things':['crates','skylight']},
 'lab':{'make':'lab','fh':4.5,'run':6.0,'face':'N','front_floor':0,'back_floor':0,'doors':False,'wall':[0.60,0.67,0.71,'metal'],'wall2':[0.68,0.73,0.76,'metal'],'trim':[0.16,0.34,0.46,'paint'],'band':[0.16,0.34,0.46,'metal'],'hall':8,'pots':False,'shutters':False,
   'blank':0.0,'beams':False,'lit':1.0,'stilt':0.0,'terrace':[0.46,0.49,0.50,'metal'],'roof_things':['skylight','crates','skylight','crates'],'tall':1.12}}
def B(n,x,y,w,d,fl,style,third,roles,z=None,roof=0,**kw):
    o={'style':style,'third':third,'z0':round((L+ST) if z is None else z,3),'roles':roles}; o.update(kw); return [n,x,y,w,d,fl,roof,o]
H=[]
H.append(B('Barracks',62,133,20,11,2,'hut',0,[['bunk','bunk','dining'],['bunk','bed']],wall=RED,open=[[0,'E',2,'door']],chimney=0.7))
H.append(B('Weather Station',88,133,14,11,2,'flat',0,[['weather','store'],['map','weather']],roof=1,wall=OCH,hall=-1,open=[[0,'W',2,'door'],[0,'S',0,'door']],dome=[4.6,5.4,2.0],sign='WEATHER',sign_at=0.42,sign_col=[0.10,0.20,0.30]))
H.append(B('Mess',62,105,20,11,1,'hut',0,[['messhall','kitchen']],wall=BLUE,room=130,open=[[0,'E',1,'door'],[0,'S',4,'door']],sign='MESS',sign_at=0.5,sign_col=[0.44,0.16,0.08]))
H.append(B('Wash House',88,105,12,11,1,'hut',0,[['wash','sauna']],wall=TEAL,open=[[0,'W',1,'door'],[0,'S',2,'door']],chimney=0.3))
H.append(B('Radio House',122,133,14,11,2,'hut',1,[['radio','office'],['radio','bunk']],wall=GREEN,hall=0,open=[[0,'E',2,'door']],sign='RADIO',sign_at=0.6,sign_col=[0.10,0.16,0.22]))
H.append(B('Workshop',144,133,16,11,1,'hut',1,[['workshop','sledges']],wall=RUST,room=100,open=[[0,'W',2,'door'],[0,'S',3,'door']]))
H.append(B('Garage',170,132,24,15,1,'low',1,[['garage']],z=L,wall=[0.52,0.40,0.14,'metal'],open=[[0,'S',1,'gate'],[0,'S',3,'gate'],[0,'S',5,'gate'],[0,'E',1,'door'],[0,'W',1,'door'],[0,'N',3,'door']],doors=False,sign='GARAGE',sign_at=0.5,sign_col=[0.10,0.12,0.14]))
H.append(B('Ice Store',202,133,14,11,1,'hut',1,[['icehouse']],wall=TEAL,room=999))
sh=[[0,'S',i,'shop'] for i in (1,2,4,5)]+[[0,'N',i,'shop'] for i in (1,2,3,4,5)]+[[0,'E',i,'shop'] for i in (0,1,2,3)]+[[0,'W',i,'shop'] for i in (0,1,2,3)]
H.append(B('Greenhouse',122,103,20,14,1,'hut',1,[['greens']],z=L,stilt=0.0,wall=[0.70,0.73,0.72,'paint'],trim=[0.70,0.73,0.72,'paint'],glass=True,room=999,blank=0.0,floor0=[0.40,0.38,0.34,'concrete'],inside=[[0.70,0.73,0.70,'paint']],doors=False,back_floor=0,
   open=sh+[[0,'S',0,'door'],[0,'S',3,'wide'],[0,'N',0,'door']],beams=False,pitch=0.55))
H.append(B('Clinic',150,105,14,11,2,'hut',1,[['clinic','clinic'],['living','bed']],wall=CREAM,open=[[0,'E',1,'door']],sign='CLINIC',sign_at=0.62,sign_col=[0.10,0.34,0.24]))
H.append(B('Store',172,105,16,11,1,'hut',1,[['store','parcels']],wall=OCH,open=[[0,'W',1,'door'],[0,'S',4,'door']],room=100))
H.append(B('Reading Room',200,105,12,11,1,'hut',1,[['games']],wall=RED,room=999,open=[[0,'S',2,'door']]))
H.append(B('Crew House',120,74,16,11,2,'hut',2,[['living','kitchen'],['bed','bed','bunk']],wall=TEAL,chimney=0.35))
H.append(B('Sledge Shed',120,51,16,11,1,'low',2,[['sledges']],z=L,fh=3.6,wall=[0.44,0.28,0.17,'boards'],inside=wood,open=[[0,'S',1,'gate'],[0,'E',1,'door'],[0,'W',1,'door'],[0,'N',3,'door']],doors=False))
H.append(B("Officers' House",120,27,16,11,2,'hut',2,[['dining','office'],['bed','office']],wall=BLUE,hall=-1))
H.append(B('Pump House',72,28,14,11,1,'hut',2,[['pump','store']],wall=GREEN,open=[[0,'E',1,'door']] if False else []))
H.append(B('Hangar',156,53,34,26,1,'low',2,[['hangar']],z=L,fh=6.6,pitch=0.34,snow=0.30,wall=[0.30,0.38,0.44,'metal'],open=[[0,'W',3,'gate'],[0,'W',4,'gate'],[0,'S',2,'gate'],[0,'S',7,'gate'],[0,'E',4,'gate'],[0,'N',2,'door'],[0,'N',7,'door']],doors=False,sign='HANGAR 1',sign_at=0.5,sign_col=[0.52,0.34,0.06],past=0.4,icicles=0.7))
H.append(B('Tool Shed',201,64,12,10,1,'hut',2,[['workshop']],wall=RUST,room=999))
H.append(B('Ski Room',201,30,12,11,1,'hut',2,[['sledges']],wall=CREAM,room=999))
H.append(B('Lab',66,52,44,34,2,'lab',2,[['tankhall','fish','feed','seals','pumps','scopes','computers','lobby'],['deck','drawings','books','bunk','radio','office','map','games']],z=L,roof=1,
   open=[[0,'N',8,'wide'],[0,'S',8,'wide'],[0,'E',8,'wide'],[0,'N',1,'door'],[0,'S',1,'wide'],[0,'S',6,'door'],[0,'E',1,'door']],sign='LAB',sign_at=0.605,sign_col=[0.10,0.30,0.42]))
H.append(B('Guard House',127,161,11,9,1,'hut',0,[['bunk','office']],wall=RED,face='N',back_floor=0))
H.append(B('Boat House',68,163,16,12,1,'low',0,[['boatshed']],z=L,fh=3.9,wall=[0.46,0.15,0.09,'boards'],inside=wood,face='N',open=[[0,'N',1,'gate'],[0,'N',3,'gate'],[0,'S',2,'door'],[0,'E',1,'door'],[0,'W',1,'door']],doors=False))
H.append(B('Fishing Hut',172,190,10,9,1,'hut',1,[['living']],z=0.5,stilt=0.5,wall=OCH,room=999,open=[[0,'S',2,'door']]))
p['buildings']=H
def hall(a,b,yc,th):
    A=[h for h in H if h[0]==a][0]; C=[h for h in H if h[0]==b][0]
    return [A[1]+A[3],yc-1.25,C[1],yc+1.25,A[7]['z0'],th]
p['halls']=[hall('Barracks','Weather Station',142.17,0),hall('Mess','Wash House',110.5,0),hall('Radio House','Workshop',142.17,1),hall('Clinic','Store',110.5,1)]
p['fence']={'lines':[[[54,96],[54,128],[56,156],[222,156]],[[222,156],[222,18],[140,18],[54,18],[54,44]]],'gap':[112,156,2.8]}
p['shore_wall']={'x':54.0,'from':44.0,'to':96.0,'gap':[69.0,7.0],'high':4.6}
p['edges']=[[[54,17.4],[11,17.4],[11,229],[226,229],[226,155.4],[221.9,155.4]]]
p['searchlights']=[[63,152.6,0,335,42,62,0.23],[121.5,152.4,0,10,38,66,0.19],[164.5,152.4,1,340,40,62,0.21],[217,151,1,315,42,60,0.17],[116.4,64,2,60,60,46,0.20],[198,84,2,300,55,48,0.18]]
p['generators']=[[104.6,119.0,0,0],[168.2,119.3,0,1],[140.4,79.6,270,2]]
p['sub']=[104,213,90]
p['den']=[64,197]
p['lamps']=[[108.4,150,0],[108.4,131,0],[84,128.6,0],[64,121.6,0],[108.4,103,0],[84.5,99.2,0],[62,99,0],
 [142.4,130,1],[164,121.6,1],[184,121.4,1],[198,130,1],[142.6,100.2,1],[168,99,1],[190.6,111,1],[210,99,1],
 [112.6,90.6,2,1],[98.6,89.4,2,1],[86.8,89.4,2,1],[60,90,2,1],[60,50,2,1],[142.6,70,2],[142.4,49.2,2],[116,48,2],[149.8,33,2],[190.6,84,2],[197.8,50,2],[93.6,42,2],[172,49.2,2]]
p['ridges']=[[86,184.5,99,181.5],[118,184,134,180.5],[142,193,156,199],[70,206,80,214],[124,216,140,219],[150,178.5,160,176],[178,205,192,209],[202,192,214,196],[44,176,56,186],[24,206,40,214],[14,170,26,176],[38,150,46,158],[14,104,18,92],[34,42,40,30],[16,48,26,54]]
p['things']=[
 ['slab',96.6,199.2,20],['slab',110.8,198.6,-25],['slab',104.6,193.4,8],['slab',117.4,205,75],['slab',88.6,209,70],['slab',107,176.4,-10],['slab',117.6,173,20],['slab',104.6,164,-15],['slab',119.6,163.4,40],
 ['slab',22,140,30],['slab',41,122,95],['slab',19.6,116,60],['slab',36.4,140.6,-20],['slab',44,100,80],['slab',14.4,72,85],['slab',35,86,60],['slab',30.6,59,-30],['slab',44.6,60,80],['slab',45,80,95],
 ['snowmobile',99.4,175.4,30],['snowmobile',96.8,174.2,42],['snowmobile',166,186,-60],['snowmobile',140,151,90],['snowmobile',178,127.6,70],['snowmobile',90,48.6,20],['snowmobile',204,78,30],['snowmobile',154.4,41,80],
 ['snowcat',201.6,119.6,75],['snowcat',152,86.4,20],['snowcat',178.6,86.6,95],
 ['container',208.6,86,12],['container',214.4,85.4,10],['container',66,36,90],['container',214.6,48,5],['container',166,31,80],['container',172.6,32.6,96],['container',106,30,0],
 ['dish',128,149.4,150],['dish',204,151,200],['dish',218.6,119.6,170],
 ['pennants',160.6,205,20],['pennants',98.4,152.4,0],['pennants',136.6,112.6,90] if False else ['pennants',150.4,21.8,0],
 ['fishrack',78,186,10],['fishrack',181,185.6,60],['boat_up',88.4,170,70],['boat_up',92.8,166.6,95],['boat_up',62.6,170.8,85],
 ['snowman',131.6,175,200],['snowman',92.4,129.6,170],['snowman',206.4,101.4,150],['snowman',116.8,87.6,300],
 ['barrier',106.6,147.4,0],['barrier',117.6,140.4,90],['barrier',106.8,112,90],['barrier',117.2,99.6,45],['barrier',139.6,121.4,90],['barrier',152.4,120.6,90],['barrier',188.4,99.4,0],['barrier',152.6,64.4,90],['barrier',140,60.4,90],['barrier',139.4,50,0],['barrier',100.4,49,0],['barrier',84.6,48.8,0],['barrier',178,48.8,0],
 ['bigcrates',60.4,130,0],['bigcrates',105.6,130.4,0],['bigcrates',86,120.6,0],['bigcrates',104.4,99.8,0],['bigcrates',118.4,120.4,0],['bigcrates',158,129.6,0],['bigcrates',166.4,103,0],['bigcrates',196.4,103.4,0],['bigcrates',153.4,99.6,0],['bigcrates',114.4,84,0],['bigcrates',106,91.2,0],['bigcrates',82.4,91.6,0],['bigcrates',60.4,86.4,0],['bigcrates',57,57,0],['bigcrates',153.6,81,0],['bigcrates',152.4,53,0],['bigcrates',114.4,44,0],['bigcrates',100,88.6,0],['bigcrates',198.4,60,0],['bigcrates',160,49,0],['bigcrates',62,47,0],
 ['heap',74,129,0],['heap',96,129.4,0],['heap',122.4,129.4,0],['heap',156,121.6,0],['heap',178,101.4,0],['heap',206,128,0],['heap',70,100.6,0],['heap',96.6,101.6,0],['heap',126,99.6,0],['heap',162,99.6,0],['heap',118.6,92,0],['heap',132,91.4,0],['heap',116,71,0],['heap',138.8,46.8,0] if False else ['heap',114.8,58,0],['heap',152,60,0] if False else ['heap',196.6,72,0],['heap',198,42,0],['heap',180,42.4,0],['heap',128,43,0],['heap',104,43,0],['heap',78,44.4,0],['heap',112,34,0],['heap',150,29,0],['heap',58.6,64 if False else 80.4,0],['heap',58.4,56.6,0] if False else ['heap',58,49,0],['heap',160,25.4,0],['heap',186,30,0],
 ['sledge',141,140 if False else 130.8,30],['sledge',116.6,50,70],['sledge',198.6,36,80],['sledge',90.6,160.6,40],['sledge',137.8,51.4,95],['sledge',185.6,196.6,20],
 ['rock',100,24,1.6],['rock',90,22,2.0],['rock',182,23,1.8],['rock',214,24,2.2],['rock',60,24,1.7],['rock',216,72,1.6],['rock',216,108,1.5]]
p['sandbags']=[[108,152.8,-20],[115.8,151.6,15],[108.6,141,90],[115.4,127.9,90],[100.6,122.4,0] if False else [99.8,119.2,90],[86.4,97.8,90],[97.6,98.6,12],[88.2,91.8,0],[97.4,92.0,0],[139.6,99.6,90],[150.6,91.6,40],[141.4,89.4,0],[163.4,119.6,90],[173.4,122.4,60],[186,121 if False else 119.4,0],[144.4,83.4,60] if False else [145.4,85.4,20],[137,83.4 if False else 86.6,0],[149.6,70.6,80],[143,57,0],[97.2,50.0,0],[88.8,49.6,0],[59.6,61.4,10],[59.4,76.6,-10],[196,126.6 if False else 107.4,90],[151,44.6 if False else 49.4,90],[131.4,46.8,0],[99.6,204.2,60],[110.6,206.2,110]]
p['drums']=[[103.4,174],[122.6,158.4],[107.6,121.8],[100.2,126.4 if False else 129.8],[86.2,103],[119.6,130.6],[163.8,127.8],[172.6,117.4],[197.8,119],[190.2,100.4],[143.0,105.4],[154.6,93.4],[137.6,76.6],[153.8,70.4],[154.4,46.8],[139,42.4],[116.2,79.4],[113.2,54.6],[64.4,94],[57,85],[180,51.2],[198,54]]
p['mounts']=[[118.4,147.8,350],[143,107.4,180] if False else [137.4,93 if False else 91.6,300],[151.6,98.6 if False else 102.0,10] if False else [153.4,87.4 if False else 78.2,250],[84.2,63.2 if False else 60.6,60]]
p['groups']={'outside':['Guard House','Boat House','Fishing Hut'],
 'base':['Barracks','Weather Station','Mess','Radio House','Workshop','Garage','Greenhouse','Clinic','Store','Crew House','Hangar',"Officers' House"],
 'lab':['Lab']}
p['guards']={'outside':[[107.6,170.2],[122.8,172.8],[93.6,171.2],[140.6,174.6],[86,179] if False else [80,180.4],[133,187]],
 'base':[[109.4,137],[96.4,125.8],[115.4,116.4],[76.6,124.4],[158,125.6],[180.4,124.2],[146.6,112],[131.6,95.6],[165.6,95.8],[193.6,110.6],[146.4,72.6],[146,52.6]],
 'lab':[[92.9,80.6,L],[83.4,76.7,L],[84.8,58 if False else 71.6,L],[74.4,76.2,L],[100.6,69.8,L],[102.8,80.4,L],[92.9,61.6,L],[80.6,61.9,L],[70.8,61.0,L]],
 'way':[[59.4,73.4],[58.8,64.2],[47.6,67.2] if False else [47.8,72.2],[41.6,65.6],[29,77.4],[20.6,92.6],[27.6,107]]}
p['waves']={'base':{'from':[146,99.4],'to':[93,82]},'hangar':{'from':[146.4,60.4],'to':[93,56]}}
p['spots']={'hatch':[103,206.6],'den':[64,197],'fence':[112,153.4],'generators':[[104.6,116.5],[168.2,116.8],[143.0,79.6]],'lab_door':[92.7,89.6],'tank':[85.6,69.0],'ice':[30,128,-0.3],
 'creature_way':[[78.5,69],[66,69],[54,69],[44,69.4],[34,73],[26.4,81],[22.6,92],[22.4,104],[25,116],[30,128,-0.3]],
 'goodbye':[90,197.6],
 'crates':[[106.4,203.4],[115.6,154.2 if False else 149.4],[101.6,113.6],[164.6,113.8 if False else 129.2],[140.6,86.0 if False else 74.4],[89.4,92.6 if False else 88.4],[86.4,74.6,L],[89.0,59.6,L] if False else [100.4,82.6,L],[60.4,71.6 if False else 80 if False else 58.2],[34,119 if False else 112.4],[126,176.6]]}
p['route']=[[103,206.6],[107.4,192],[112,177],[112,160],[112,153.4],[112,140],[112,125.4],[105,125],[104.6,116.5],[112,122],[146,125],[160,125],[168.2,116.8],[178,124],[194,124],[194,96],[170,95.6],[146,95.4],[146,86],[143,79.6],[146,90],[118,95.4],[92.7,94],[92.7,89.6],[92.9,82,L],[88.8,79.2 if False else 73.8 if False else 74.0,L],[84.8,74.6,L]]
p['steps']=[{'n':1,'at':[112,153.4],'title':'Get into the base','enemies':8},{'n':2,'at':[104.6,116.5],'title':'Turn off the lights','enemies':24},{'n':3,'at':[92.7,89.6],'title':'Into the lab','enemies':9},{'n':4,'at':[86,75.4,L],'title':'Hold the lab','enemies':26},{'n':5,'at':[59,69],'title':"Don't shoot it!",'enemies':7},{'n':6,'at':[103,206.6],'title':'Back to the submarine','enemies':8}]
p['zones']=[['the shore',11,17,43,180],['the ice',11,176,216,54],['the base',54,18,168,138]]
def v(x,y,h,tx,ty,th,f=76,ab=False): return [x,y,h,tx,ty,th,f]+(['abs'] if ab else [])
p['views']={
 'arrive':v(103.4,205.4,1.65,112,150,9,80),'sky':v(103,204,1.65,118,150,34,86),'sub':v(94,199,1.65,105,212,3.4,70),'goodbye':v(85.5,193.0,1.7,92,200,3.4,64),
 'den':v(71.4,191.6,1.65,63.4,198,1.0,72),'boats':v(90,181,1.65,76,168,3.4,74),'gap':v(112.6,166,1.65,111,140,4.2,76),'gap_in':v(112.4,150.6,1.65,109,122,4.4,78),
 'north_lane':v(116,125.4,1.65,76,128,5,76),'north_east':v(148,124.6,1.65,186,134,4.6,76),'barracks':v(74,121.8,1.65,84,137,4.6,80),'corridor':v(84.8,142.2,4.75,90,142.17,4.4,80,True),
 'greenhouse':v(143.6,99.2,1.65,130,110,4.0,78),'greens':v(124,115.4,4.0,138,106,3.2,84,True),'garage':v(194.6,120.4,1.65,178,134,4,78),
 'gen0':v(110,113.4,1.65,103.6,119.6,3.4,72),'gen1':v(160.8,114,1.65,169.4,119.8,3.6,72),'gen2':v(147.4,75.2,1.65,139.6,80,3.6,72),
 'crossing':v(150.8,103.4,1.65,122,84,5.4,78),'middle_lane':v(140,94,1.65,96,84,6.4,76),'lab_front':v(98,99.4,1.65,88,84,7.4,82),'hangar':v(141,56.6,1.65,164,68,5.6,80),'hangar_in':v(159,56,4.1,182,70,3.6,84,True),
 'lab_corridor':v(93.6,84.6,4.05,92.8,60,3.6,80,True),'tank':v(90.2,76.4,4.05,78.6,69,6.0,84,True),'tank_north':v(76,79.4 if False else 77.2,4.0,84,64,5.4,88,True),'tank_up':v(88.4,77.0 if False else 74.6,8.55,77,68.4,4.6,84,True),
 'aquarium':v(80,74.3,4.0,74.4,79.0,4.0,78,True),'fish':v(77.6,80.4,4.0,69,84.6,3.8,84,True),'seals':v(76.6,53.2,4.1,69.6,57.0,3.2,84,True),'feed':v(80,85.2,4.05,90,80,3.6,84,True),'computers':v(95.6,63.4,4.05,108,74.6,3.6,86,True),'scopes':v(95.4,53.2,4.05,108,61,3.6,86,True),'lobby':v(96,85,4.05,108,77,3.6,86,True),
 'office':v(77.4,85,8.55,68,80,7.9,86,True),'roof':v(106,56,13.05,60,120,14,82,True),'roof_sea':v(70,82,13.05,20,130,8,82,True),
 'yard':v(60.4,86,1.65,57,66,3.6,80),'way':v(60.6,71.6,1.65,40,68,2.0,80),'way_back':v(38,74,1.65,70,68,5,78),'shore':v(40,96,1.65,30,128,3,78),'hole':v(41,118,1.65,28,130,2.4,76),'hole_sky':v(36.6,118.6,1.65,24,150,16,84),
 'ice_east':v(60,215,1.65,130,196,7,76),'above':v(214,226,46,100,96,2,72,True),'above_west':v(-14,176,44,84,92,2,70,True)}
sp={}
for h in H: sp[h[0]]=h[0].lower().replace("'",'')
sp.update({'the ice':'ice','the shore':'shore','the lab yard':'lab yard','the lab door':'lab door','the crossing':'crossing','the hangar yard':'hangar yard','the garage yard':'garage yard','Gap Lane':'gap lane','North Lane':'north lane','Middle Lane':'middle lane','Hangar Lane':'hangar lane','East Lane':'east lane','South Lane':'south lane'})
sp.pop('the shore')
p['spoken']=sp
p['walkers']=30
json.dump(p,open(OUT,'w'),ensure_ascii=False,indent=1) if False else None
# compact: one row per line for lists of lists
def dump(o):
    out=['{']
    ks=list(p)
    for i,k in enumerate(ks):
        val=p[k]
        end=',' if i<len(ks)-1 else ''
        if isinstance(val,list) and val and isinstance(val[0],(list,dict)) :
            out.append(' %s: ['%json.dumps(k)); 
            for j,e in enumerate(val): out.append('  '+json.dumps(e,ensure_ascii=False)+(',' if j<len(val)-1 else ''))
            out.append(' ]'+end)
        elif isinstance(val,dict) and k in('styles','spots','views','guards','groups','waves'):
            out.append(' %s: {'%json.dumps(k)); kk=list(val)
            for j,e in enumerate(kk): out.append('  '+json.dumps(e)+': '+json.dumps(val[e],ensure_ascii=False)+(',' if j<len(kk)-1 else ''))
            out.append(' }'+end)
        else: out.append(' '+json.dumps(k)+': '+json.dumps(val,ensure_ascii=False)+end)
    out.append('}'); return '\n'.join(out)+'\n'
open(OUT,'w').write(dump(p)); json.load(open(OUT))
print('ok',len(H))
