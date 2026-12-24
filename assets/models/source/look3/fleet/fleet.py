# The whole fleet after the owner's reference sheet, at the sizes the game uses. Ground at z=0, y = the game's z, -y = front.
# The pickup and the stake truck wear the approved Comanche cab (comanche6.py); the three heavy ones a taller one with its face (heavycab). blender -b --factory-startup -P fleet.py -- <outdir> <name> <view,view> <width> <samples>
import os
HERE=os.path.dirname(os.path.abspath(__file__)); c6=open(HERE+'/comanche6.py').read().rpartition("LIN={"); exec(c6[0].replace("c=V((-.38,-.66,1.19))","c=V((.38,-.66,1.19))"))
GAME=globals().get('GAME',False) # set by export.py: parts that move in the game are left at rest or out
NODE=['Body']; obj0=obj
def obj(n,v,f): o=obj0(n,v,f); o['node']=NODE[0]; return o
YEL='CF9A2B'; OLV='6B7350'; GRY='3E4247'
def grp(f,s,ty,tz):
    a=set(COL.objects); f()
    for o in set(COL.objects)-a: o.matrix_basis=Matrix.Translation((0,ty,tz))@Matrix.Scale(s,4)@o.matrix_basis
def cabonly(beacons=(),strips=True):
    p=dict(MJ,dome=1); W=p['W']; curve(p,.31); shell(p); face3(p); cab3(p)
    if strips:
        for s in(-1,1):
            for q0,q1 in((-1.09,-1.015),(-.985,-.035),(-.005,.215)): B('black',(s*(W+.006),(q0+q1)/2,.665),(.022,q1-q0,.055),bev=.006); B('grid',(s*(W+.018),(q0+q1)/2,.665),(.006,q1-q0-.02,.012),bev=.002)
    WARP[0]=ID; bxm((0,-1.6,.50),(.6,.8,.2),'dark',.03); axle(-1.64,HUB,.80)
    for x in beacons: F(lathe([(.075,0),(.075,.03),(.062,.035)],(x,-.22,ROOF+.012),(0,0,1),20),'black'); F(lathe([(.058,.03),(.056,.12),(.040,.150),(0,.158)],(x,-.22,ROOF+.012),(0,0,1),20),'amb')
def front_end(s,Fz,r,w=None,**k):
    grp(lambda:cabonly(**k),s,Fz+1.64*s,r-.385*s)
    for e in(-1,1): wheel3((e*.815*s,Fz,r),e,r,w or .26*s)
def dual(x,y,r,w=.24):
    for e in(-1,1): wheel3((e*x,y,r),e,r,w); wheel((e*(x-w*1.12),y,r),e,r,w,'dark',cap=None,ri=.58,tyre='road')
def chassis(y0,y1,z,x=.45,h=.16): 
    for e in(-1,1): bxm((e*x,(y0+y1)/2,z),(.09,y1-y0,h),'iron')
    for i in range(6): bxm((0,y0+(y1-y0)*(i+.5)/6,z),(2*x,.08,h*.7),'iron')
def tailbar(y,z,hw=.95):
    bxm((0,y,z),(2*hw,.10,.14),'iron',.015); [bxm((e*(hw-.18),y+.055,z),(.20,.02,.085),'red',.008) for e in(-1,1)]; bxm((0,y+.10,z-.05),(.09,.22,.08),'iron'); F(lathe([(0,.05),(.04,.03),(.05,0),(0,-.05)],(0,y+.17,z+.03),(0,0,1),16),'steel')
def flaps(x,y,z0,z1,w=.5): [bxm((e*x,y,(z0+z1)/2),(w,.02,z1-z0),'dark',.004) for e in(-1,1)]
def fender(x0,x1,y0,y1,z0,z1,m='body',t=.035,k=.20):
    a=[(y0,z0),(y0+k,z1),(y1-k,z1),(y1,z0)]; b=[(y1-t*1.2,z0),(y1-k-t*.5,z1-t),(y0+k+t*.5,z1-t),(y0+t*1.2,z0)]
    for e in(-1,1): F(prism(a+b,*sorted((e*x0,e*x1))),m,.008); [F(prism([(q[0],q[1]) for q in(a+b)],*sorted((e*x1,e*(x1+.012)))),m)]
def planks(y0,y1,hw,z,n,m='wood',t=.05): [bxm((-hw+(i+.5)*2*hw/n,(y0+y1)/2,z-t/2),(2*hw/n-.012,y1-y0,t),m,.006) for i in range(n)]
def drawbar(tip,y,hw,z,m='body',jackx=0.):
    for e in(-1,1): F(tube([(e*hw,y+.35,z),(e*.05,tip+.30,z)],.055,4),m,.006)
    bxm((0,tip+.22,z),(.13,.36,.11),m,.01); F(lathe([(.075,-.05),(.085,0),(.07,.05),(0,.06)],(0,tip+.02,z+.02),(0,0,1),18),'iron'); bxm((0,tip+.10,z+.06),(.10,.16,.05),'iron',.01)
    NODE[0]='Stand'; y2=tip+(.45 if GAME else .62); F(cyl((jackx,y2,.10),(jackx,y2,z+.34),.035,14),'iron'); F(cyl((jackx,y2,z-.08),(jackx,y2,z+.26),.050,14),'steel'); F(cyl((jackx,y2,.0),(jackx,y2,.03),.09,16),'iron'); T([(jackx,y2,z+.32),(jackx+.14,y2,z+.32),(jackx+.14,y2,z+.40)],.012,'steel',6); NODE[0]='Body'
def slats(y0,y1,hw,z,rows,m,post,ny,nx,gate='Tailgate',t=.035):
    """Open sided stake body: rows=[(height,board)], posts outside."""
    H_=max(h+b/2 for h,b in rows); wx='woodx' if m=='wood' else m; pz='woodz' if post=='wood' else post
    for e in(-1,1):
        for h,b in rows: bxm((e*(hw+t/2),(y0+y1)/2,z+h),(t,y1-y0,b),m,.008)
        for i in range(ny): y=y0+.06+(y1-y0-.12)*i/(ny-1); bxm((e*(hw+t+.028),y,z+H_/2-.04),(.055,.085,H_+.16),pz,.012); [F(lathe([(.016,0),(.012,.01),(0,.012)],(e*(hw+t+.055),y,z+h),(e,0,0),6),'iron') for h,b in rows]
    for y,e in((y0,-1),(y1,1)):
        NODE[0]=gate if e>0 and gate else 'Body'
        for h,b in rows: bxm((0,y+e*t/2,z+h),(2*hw+2*t,t,b),wx,.008)
        for i in range(nx): bxm((-hw+.06+(2*hw-.12)*i/(nx-1),y+e*(t+.028),z+H_/2-.04),(.085,.055,H_+.16),pz,.012)
    NODE[0]='Body'
# The three heavy trucks' cab: a proper medium-duty truck with the Comanche's face. Tall and upright, a short high
# bonnet between square fenders, steps up to the door. Made at the crane bobtail's size, nose at y=0 and the axle at .80;
# HEAVY says how big each truck wears it, where its front axle is, and its wheel.
HEAVY=dict(log_truck=(1.,-2.2,.5),dump_truck=(1.04,-2.95,.55),crane_truck=(1.18,-3.7,.64)); HW=1.14; HROOF=2.64
HSEAT=dict(hips=(.46,2.38,1.52),wheel=(.46,1.88,1.85),rim=(.25,1.88,1.85),rim_top=(.46,1.96,2.05),eye=(.46,2.46,2.20),smoke=(-1.05,1.25,2.80))
def hplace(who,q): s,Fz,r=HEAVY[who]; return(q[0]*s,Fz+(q[1]-.80)*s,r+(q[2]-.5)*s)
def heavycab(beacons=(),carrier=False):
    """carrier: the mobile crane's, low enough for the boom to lie over it, and blunter and thicker everywhere."""
    W=HW; R=2.50 if carrier else HROOF; b=1.80; f0,f1=1.34,1.56; bk=3.10; az=.5; a=.64
    def lean(v): # the cab draws in a little above the belt, and the roof is crowned
        x,y,z=v; u=x/W; s=1-.075*max(0,z-b); return V((x*s,y,z+.030*(1-min(1,u*u))*max(0,min(1,(z-R+.19)/.12))))
    WARP[0]=lean; yf=lambda z:f0+(f1-f0)*(z-b)/(R-b); yb=lambda z:bk-.05*max(0,(z-b))/(R-b)
    o=prism(rpoly([(f0,.96),(f0,b),(f1,R-.03),(f1+.12,R),(yb(R)-.10,R),(yb(R),R-.10),(bk,b),(bk,.96)],[.02,.02,.04,.05,.06,.05,.02,.03],3),-W,W); z0,z1=b+.05,R-.17; d0,d1=1.46,2.56; t=.07
    cs=[prism([(yf(1.1)+.16,1.12),(yf(b)+.10,b-.04),(yf(z1+.05)+t,z1+.05),(yb(z1+.05)-t,z1+.05),(bk-t,1.12)],-W+t,W-t),prism(rpoly([(yf(z0)+.15,z0-.05),(yf(z1)+.13,z1),(d1-.07,z1),(d1-.07,z0-.05)],.03,3),-2,2)]
    for y,w,q,lo in((yf,.09,.16,0),(yb,.24,.12,.06)): cs.append(prism([(y(z0+lo)-q,z0+lo),(y(z1)-q,z1),(y(z1)+q,z1),(y(z0+lo)+q,z0+lo)],-W+w,W-w))
    for s in(-1,1):
        cs+=[bx((s*W,y,(1.02+z1)/2+.02),(.03,.012,z1-1.0)) for y in(d0,d1)]+[bx((s*W,(d0+d1)/2,1.03),(.03,d1-d0,.012)),bx((s*W,2.2,1.60),(.024,1.9,.018))]
        cs.append(prism([(d1+.09,z0+.02),(d1+.09,z1-.02),(bk-.17,z1-.02),(bk-.14,z0+.02)],*sorted((s*(W-.13),s*(W+.1)))))
    cut(o,cs); fin(o,'body',.10,ang=30); i=.03
    fin(prism([(yf(b)+i,b),(yf(z1+.03)+i,z1+.03),(yb(z1+.03)-i,z1+.03),(bk-i,b)],-W+i,W-i),'glass',.2)
    for s in(-1,1):
        fin(prism([(d1+.07,z0),(d1+.07,z1),(bk-.13,z1),(bk-.10,z0)],*sorted((s*(W-.10),s*(W-.075)))),'dark')
        for k in range(8): zz=z0+.05+(z1-z0-.10)*k/7; B('black',(s*(W-.035),(d1+bk)/2-.02,zz),(.05,bk-d1-.26,.030),bev=.004) # the slotted pillar
        B('black',(s*(W-.03),1.86,(z0+z1)/2-.02),(.03,.022,z1-z0+.05),bev=.004); B('black',(s*(W+.014),d1-.16,1.68),(.035,.18,.045),bev=.010); B('black',(s*(W+.008),2.20,1.42),(.024,1.66,.07),bev=.008)
        T([(s*(W+.02),d1+.045,1.30),(s*(W+.07),d1+.045,1.34),(s*(W+.07),d1+.045,1.98),(s*(W-.01),d1+.045,2.02)],.016,'steel',8)
        T([(s*(W-.02),1.50,2.36),(s*(W+.24),1.42,2.36),(s*(W+.24),1.42,1.80),(s*(W-.0),1.46,1.76)],.014,'black',6,.05); bxm((s*(W+.24),1.40,2.10),(.20,.07,.42),'black',.02); bxm((s*(W+.24),1.438,2.10),(.165,.008,.37),'steel',.003)
    for x in(-.80,.08): T([(x,yf(z0)-.03,z0),(x+.62,yf(z0+.10)-.02,z0+.10)],.010,'dark',6)
    B('black',(0,yf(b)-.03,b-.005),(1.80,.07,.035),bev=.01); B('black',(0,1.62,1.70),(1.98,.34,.18),bev=.04)
    B('seat',(0,2.36,1.33),(1.90,.54,.20),bev=.05); B('seat',(0,2.70,1.66),(1.90,.16,.62),bev=.05); c=V((.46,1.88,1.85)); T([c+V((math.cos(q)*.21,math.sin(q)*.09,math.sin(q)*.195)) for q in[2*pi*k/28 for k in range(28)]],.016,'dark',8,0,True); T([c,(.46,1.66,1.72)],.022,'dark',6)
    WARP[0]=ID; bxm((0,2.25,1.08),(1.96,1.6,.07),'dark')
    for x in(-.62,-.22,0,.22,.62): bxm((x,1.70,R+.045-.022*abs(x)),(.11,.06,.045),'amb',.012)
    for x in beacons: F(lathe([(.085,0),(.085,.035),(.07,.04)],(x,2.25,R+.018),(0,0,1),20),'black'); F(lathe([(.066,.035),(.064,.14),(.045,.17),(0,.18)],(x,2.25,R+.018),(0,0,1),20),'amb')
    # Bonnet: high and square, wider toward the cab, with the raised middle of the pickup's.
    up=.10 if carrier else 0; hw=.22 if carrier else 0
    girder([(.02,1.50+hw,.86,1.58+up),(.09,1.54+hw,.86,1.655+up),(f0+.03,1.84+hw*.6,.86,1.785+up*.2)],'body',.022); girder([(.12,.92+hw,1.60,1.682+up),(f0-.02,1.18+hw,1.70,1.808+up*.2)],'body',.016)
    for s in(-1,1):
        for k in range(5): bxm((s*(.838+.012*k+hw*.45),.78+.085*k,1.53),(.02,.05,.13),'black',.004)
        F(tube([(s*.70,.62,1.635),(s*.74,.68,1.635)],.02,6),'black')
    # Fenders, squared off like the pickup's arches.
    for s in(-1,1):
        o=prism(rpoly([(.02,.80),(.0,1.32),(.10,1.40),(1.34,1.43),(1.45,1.36),(1.45,.80)],[.01,.03,.04,.05,.05,.01],3),*sorted((s*.70,s*W))); t_=trap(.80,az,a); t_[0]=(t_[0][0],-.5); t_[-1]=(t_[-1][0],-.5)
        cut(o,[prism(rpoly(t_,[0,.04,.05,.05,.04,0],3),*sorted((s*.60,s*1.5)))]); fin(o,'body',0,ang=20,bev=.014); flare('body',s,W,.80,az,a,out=.06,w=.06,foot=.17); bxm((s*.69,.80,.98),(.03,1.38,.50),'dark')
    # The face: ten tall slots, square lamps, corner markers.
    bxm((0,.012,1.24+up/2),(1.24,.05,.64+up),'dark'); bxm((0,-.012,1.575+up),(1.30,.05,.045),'steel',.010); bxm((0,-.012,.905),(1.30,.05,.045),'body',.010)
    for k in range(11): bxm((-.60+.12*k,-.016,1.24+up/2),(.042+up*.12,.05,.63+up),'grid',.010)
    for s in(-1,1):
        bxm((s*.875,-.010,1.17),(.44,.05,.31),'black',.012); bxm((s*.875,-.030,1.215),(.40,.03,.20),'steel',.012); bxm((s*.875,-.040,1.215),(.37,.03,.17),'lamp',.014); bxm((s*.875,-.030,1.068),(.40,.03,.07),'amb',.008); bxm((s*(W+.002),.10,1.19),(.03,.13,.24),'amb',.010)
    # A heavy square bumper, tow eyes, and a valance behind it.
    if carrier: carrierfront()
    else:
        F(prism(rpoly([(-.24,.50),(-.27,.55),(-.27,.80),(-.24,.84),(-.12,.84),(-.12,.50)],.012,2),-.86,.86),'black',.015)
        for s in(-1,1): F(obj('be',[(s*.86,-.27,.50),(s*1.19,-.12,.52),(s*1.19,.10,.52),(s*.86,-.12,.50),(s*.86,-.27,.84),(s*1.19,-.12,.82),(s*1.19,.10,.82),(s*.86,-.12,.84)],[(0,1,2,3),(4,5,6,7),(0,1,5,4),(1,2,6,5),(2,3,7,6),(3,0,4,7)]),'black',.012); bxm((s*.42,.05,.70),(.10,.40,.18),'iron'); T([(s*.42,-.29,.60),(s*.42,-.36,.60),(s*.42,-.36,.70),(s*.42,-.29,.70)],.020,'iron',6)
    carrier or bxm((0,-.276,.67),(1.20,.014,.07),'grid',.004); bxm((0,.10,.84),(1.36,.18,.10),'dark',.01)
    # Steps, tanks, and the stack up beside the windscreen.
    for s in(-1,1):
        for z in(.52,.79): bxm((s*1.03,1.90,z),(.26,.78,.045),'grid',.010); bxm((s*1.155,1.90,z-.02),(.02,.78,.07),'black',.006)
        [bxm((s*.97,y,.72),(.05,.05,.50),'black') for y in(1.55,2.25)]
        F(cyl((s*.87,2.36,.70),(s*.87,3.04,.70),.265,24),'steel'); [F(cyl((s*.87,y,.70),(s*.87,y+.05,.70),.275,24),'black') for y in(2.48,2.86)]; F(cyl((s*.95,2.62,.92),(s*.95,2.62,1.0),.04,10),'black')
    for e in((-1,1) if carrier else (-1,)):
        k=-.16 if carrier else 0; g=1.25 if carrier else 1
        F(cyl((e*1.05,1.25,1.40),(e*1.05,1.25,1.52),.055*g,14),'iron'); F(cyl((e*1.05,1.25,1.50),(e*1.05,1.25,2.14+k),.085*g,16),'steel'); F(cyl((e*1.05,1.25,2.12+k),(e*1.05,1.25,2.66+k),.048*g,14),'iron'); T([(e*1.05,1.25,2.62+k),(e*1.05,1.25,2.72+k),(e*1.05,1.33,2.80+k)],.048*g,'iron',8); bxm((e*1.01,1.31,2.0),(.05,.14,.04),'black')
    bxm((0,.9,.66),(.9,1.3,.36),'dark',.03); [bxm((e*.45,1.5,.68),(.09,3.1,.18),'iron') for e in(-1,1)]; axle(.80,.5,.80)
def carrierfront():
    """A bumper as deep as a kerb stone, with its lamps let in, big hooks, a thick brow over the glass and heavy arches."""
    vs=[(x,y,z) for z in(.44,.92) for x,y in((-1.20,.12),(-1.20,-.16),(-.94,-.36),(.94,-.36),(1.20,-.16),(1.20,.12))]; F(obj('cb',vs,[(5,4,3,2,1,0),(6,7,8,9,10,11)]+[(q,(q+1)%6,6+(q+1)%6,6+q) for q in range(6)]),'black',.022)
    bxm((0,-.372,.90),(1.90,.05,.07),'iron',.012); bxm((0,-.368,.52),(1.80,.03,.10),'iron',.01); bxm((0,-.372,.71),(.62,.03,.20),'grid',.01)
    for e in(-1,1):
        for x in(.50,.74): bxm((e*x,-.366,.71),(.20,.03,.20),'steel',.012); bxm((e*x,-.378,.71),(.165,.02,.165),'lamp',.012)
        T([(e*.36,-.36,.60),(e*.36,-.47,.60),(e*.36,-.47,.76),(e*.36,-.36,.76)],.034,'iron',8); bxm((e*1.07,.02,.95),(.26,.24,.03),'grid',.006)
        F(prism(rpoly([(.02,1.36),(.10,1.46),(1.36,1.49),(1.48,1.40),(1.48,1.32),(.02,1.28)],.02,2),*sorted((e*.76,e*1.21))),'body',.016)
    F(prism(rpoly([(1.30,2.30),(1.26,2.38),(1.52,2.50),(1.62,2.50),(1.62,2.42)],.01,2),-1.04,1.04),'black',.010)
def heavy(who,w=None,**k):
    s,Fz,r=HEAVY[who]; grp(lambda:heavycab(**k),s,Fz-.80*s,r-.5*s)
    for e in(-1,1): wheel3((e*.90*s,Fz,r),e,r,w or .30*s)
# ------------------------------------------------------------------ trucks
def v_hauler():
    mats('AC4526'); pm('lampgrey','B9BDB8',0,.3,0,.2); front_end(1.2,-2.34,.46); y0,y1,hw,z=.08,3.06,1.15,1.28; chassis(-1.6,3.15,.86,.5,.18); axle(1.75,.46,1.0); dual(1.04,1.75,.46,.27)
    planks(y0,y1,hw,z,10); [bxm((0,y0+(y1-y0)*(i+.5)/6,z-.10),(2*hw,.10,.10),'iron') for i in range(6)]; [bxm((e*(hw+.03),(y0+y1)/2,z-.05),(.07,y1-y0+.08,.17),'wood',.012) for e in(-1,1)]; [bxm((0,y,z-.05),(2*hw+.13,.07,.17),'woodx',.012) for y in(y0-.01,y1+.01)]
    slats(y0,y1,hw,z,[(.12,.18),(.32,.18),(.52,.18),(.74,.11),(.96,.11)],'wood','wood',4,4); flaps(.95,2.42,.42,1.14,.56); tailbar(3.18,.90)
    for e in(-1,1): bxm((e*.86,.62,.86),(.42,.75,.30),'black',.03)
    F(cyl((-.5,-.02,.95),(-.5,-.02,2.15),.05,16),'steel')
    if GAME: [bxm((e*1.0,q,1.10),(.24,.26,.26),'black',.012) for e in(-1,1) for q in(.12,2.85)]; bxm((0,-.03,1.05),(.5,.16,.5),'iron'); T([(0,-.03,1.1),(0,-.03,2.05)],.10,'black',4)
def knuckle(x,y,z0,m='body'):
    """Folding service crane, standing up and reaching back with its hook down."""
    F(lathe([(0,0),(.30,0),(.30,.14),(.22,.18),(.22,.42),(0,.42)],(x,y,z0),(0,0,1),24),'iron'); T([(x,y,z0+.3),(x,y,z0+1.55)],.17,m,4)
    if GAME: T([(x,y,z0+.3),(x,y,z0+1.80)],.20,m,4); F(cyl((x-.24,y,z0+1.78),(x+.24,y,z0+1.78),.13,18),'iron'); return
    a=V((x,y+.05,z0+1.6)); b=V((x,y+1.55,z0+2.75)); c=V((x,y+2.75,z0+2.45)); d=V((x,y+3.35,z0+2.30))
    F(tube([a,b],[.17,.13],4),m,.01); F(tube([b,c],[.125,.10],4),m,.01); F(tube([c,d],.065,4),'steel'); [F(cyl(q-V((.17,0,0)),q+V((.17,0,0)),.09,18),'iron') for q in(a,b)]
    F(cyl((x,y+.22,z0+.95),(x,y+.75,z0+1.85),.075,14),'black'); F(cyl((x,y+.75,z0+1.85),(x,y+1.0,z0+2.25),.042,14),'steel'); F(cyl(b+V((0,-.35,-.42)),c.lerp(b,.45)+V((0,0,-.12)),.05,12),'steel'); hook(d,1.0)
def hook(p,L,s=1.):
    p=V(p); F(cyl(p,p-V((0,0,L)),.010*s,6),'dark'); q=p-V((0,0,L)); F(lathe([(0,.02),(.07,0),(.085,-.10),(.05,-.20),(0,-.22)],q,(0,0,1),16),'iron') if s<1.5 else [bxm(q-V((0,0,.12*s)),(.10*s,.16*s,.24*s),'body',.02),bxm(q-V((0,0,.12*s)),(.14*s,.05*s,.26*s),'iron',.01)]
    q=q-V((0,0,.24*s)); T([q+V((0,.0,.02)),*[q+V((0,.075*s*math.sin(t),-.075*s+.075*s*math.cos(t))) for t in(.3,.9,1.6,2.3,3.0,3.7,4.3)]],[.018*s]*1 and .018*s,'steel',8)
def v_service():
    mats(YEL); pm('lampgrey','B9BDB8',0,.3,0,.2); heavy('log_truck',beacons=(-.55,.55)); chassis(-1.4,3.1,.92,.5,.18); y0,y1,hw=.22,3.1,1.18; R_=(1.35,2.4); r=.5
    for e in(-1,1):
        o=bx((e*.95,(y0+y1)/2,1.38),(.46,y1-y0,1.26)); t=[(R_[0]-.72,.3),(R_[0]-.60,1.02),(R_[0]-.36,1.20),(R_[1]+.36,1.20),(R_[1]+.60,1.02),(R_[1]+.72,.3)]; cs=[prism(t,*sorted((e*.5,e*1.4)))]
        X=e*1.18
        for y in(.80,1.62,2.45): cs.append(bx((X,y,1.62),(.024,.012,.66)))
        cs+=[bx((X,(y0+y1)/2,1.95),(.024,y1-y0-.1,.012)),bx((X,1.9,1.29),(.024,2.3,.012)),bx((X,y0+.05,1.4),(.024,.012,1.1)),bx((X,y1-.05,1.6),(.024,.012,.7)),bx((X,.42,.82),(.024,.7,.012))]
        cut(o,cs); F(o,'body',.0); bxm((e*.95,(y0+y1)/2,2.02),(.50,y1-y0+.04,.035),'body',.010)
        for y,z in((.52,1.45),(1.2,1.62),(2.03,1.62),(2.78,1.62)): F(lathe([(.055,0),(.055,.012),(.035,.016),(.03,.03),(0,.03)],(X,y,z),(e,0,0),16),'steel')
        F(prism(rpoly([*[(q[0]-.05 if q[0]<1.9 else q[0]+.05,q[1]+(.05 if q[1]>.9 else 0)) for q in t],*reversed(t)],0),*sorted((X,X+e*.05))),'body')
        GAME or (bxm((e*1.0,3.19,1.02),(.22,.18,.95),'iron',.012),F(cyl((e*1.0,3.2,.30),(e*1.0,3.2,.7),.05,14),'steel'),bxm((e*1.0,3.2,.27),(.30,.26,.05),'iron',.01)); bxm((e*1.1,y1+.012,1.5),(.13,.03,.26),'red',.01); T([(e*.62,.25,2.02),(e*.62,3.05,2.02)],.02,'black')
    planks(y0,y1,.72,1.35,9,'grid',.04); bxm((0,y0+.03,1.7),(1.44,.05,.7),'body'); bxm((0,2.95,1.52),(1.44,.05,.36),'body'); bxm((0,2.2,1.48),(.9,.7,.26),'black',.03); tailbar(3.16,.86,.8)
    for y in R_: axle(y,r,1.0,.45); [wheel3((e*1.02,y,r),e,r,.30) for e in(-1,1)]
    knuckle(0,.62,1.36); NODE[0]='Body'
def tub(y0,y1,hw,z,h,m='body',ribs=5,gate=True,shield=0.,lean=0.,t=.05):
    """Ribbed steel tipping body; inside clear of hw, y0..y1, from z up to z+h."""
    NODE[0]='Tub'; o=bx((0,(y0+y1)/2,z+h/2-.04),(2*hw+2*t,y1-y0+2*t,h+.08)); cut(o,[bx((0,(y0+y1)/2,z+h/2+.5),(2*hw,y1-y0,h+1.0))]); F(o,[M(m),M('tubin')],.0); 
    fin(o,[M(m),M('tubin')],0,False,paintf=lambda c:1 if abs(c.x)<hw+.01 and y0-.01<c.y<y1+.01 and c.z<z+h-.02 and c.z>z-.02 else 0)
    for e in(-1,1):
        X=e*(hw+t); bxm((X+e*.02,(y0+y1)/2,z+h),(.17,y1-y0+.22,.11),m,.015); bxm((X+e*.02,(y0+y1)/2,z+.02),(.12,y1-y0+.12,.13),m,.012)
        for i in range(ribs): bxm((X+e*.03,y0+.12+(y1-y0-.24)*i/(ribs-1),z+h/2),(.09,.10,h-.05),m,.012)
        for y in(y0-.02,y1+.02): bxm((X+e*.0,y,z+h/2+.03),(.16,.15,h+.22),m,.015)
    for y,e in((y0-t,-1),(y1+t,1)):
        bxm((0,y+e*.02,z+h),(2*hw,.10,.11),m,.012); [bxm((x,y+e*.03,z+h/2),(.09,.07,h-.08),m,.01) for x in(-hw*.6,-hw*.2,hw*.2,hw*.6)]; bxm((0,y+e*.02,z+.06),(2*hw,.08,.12),m,.012)
    if shield:
        o=prism([(y0-t-shield,z+h+.10),(y0-t-shield,z+h+.17),(y0+.05,z+h+.17),(y0+.05,z+h+.10)],-hw-.08,hw+.08); F(o,m,.012); [bxm((e*(hw+.05),y0-t-shield/2,z+h+.05),(.08,shield,.13),m,.012) for e in(-1,1)]; bxm((0,y0-t-shield,z+h+.08),(2*hw+.18,.07,.18),m,.012); bxm((0,y0-.03,z+h+.05),(2*hw+.1,.09,.2),m,.01)
    NODE[0]='Body'
def tubpaint(): q=graph('tubin'); n=q.nz(3.2,9,.72,(1,.5,1)); c=hexc(YEL); q.put(col=q.mix(q.r(n,.34,.64),tuple(x*.55 for x in c),(.13,.075,.045)),rough=.8,metal=.1,n=q.bump(n,.15,.01))
def v_dump():
    mats(YEL); tubpaint(); pm('lampgrey','B9BDB8',0,.3,0,.2); heavy('dump_truck'); chassis(-2.1,3.95,1.05,.5,.22); tub(-.33,3.87,1.2,1.47,1.3,ribs=6,shield=1.15)
    for y in(1.75,2.95): axle(y,.55,1.0,.5); dual(1.14,y,.55,.30)
    [bxm((e*.5,1.8,1.27),(.12,4.1,.17),'iron',.01) for e in(-1,1)]; F(cyl((0,.2,1.0),(0,1.4,1.35),.10,16),'steel'); flaps(1.04,3.62,.5,1.3,.62); tailbar(3.98,1.02,1.0)
    for e in(-1,1): bxm((e*.88,.35,1.0),(.46,1.0,.38),'black',.03); [bxm((e*.88,.35+.3*k,1.0),(.48,.04,.40),'steel',.004) for k in(-1,1)]
    fender(.84,1.32,1.10,3.60,.90,1.24,'black')
def leg(x,y,z,e,out=.55):
    if GAME: bxm((e*x,y,z),(.30,.30,.30),'black',.015); return # the legs are parts of the crane there
    bxm((e*(x+out/2-.2),y,z),(out+.5,.20,.22),'iron',.012); X=e*(x+out); F(cyl((X,y,z-.35),(X,y,z+.48),.12,18),'body'); F(cyl((X,y,z-.36),(X,y,z-.30),.13,18),'iron'); F(cyl((X,y,.06),(X,y,z-.3),.07,16),'steel'); bxm((X,y,.04),(.42,.42,.07),'iron',.012)
def v_crane():
    mats(YEL); pm('lampgrey','B9BDB8',0,.3,0,.2); heavy('crane_truck',w=.40,carrier=True); chassis(-2.6,4.9,1.24,.55,.44); top=1.66
    bxm((0,2.02,top-.07),(2.76,5.84,.14),'body',.02); bxm((0,2.02,top-.20),(2.6,5.8,.16),'iron',.01); bxm((0,2.02,top+.004),(2.44,5.6,.012),'grid')
    for y in(-.70,4.66): bxm((0,y,1.28),(2.74,.44,.46),'body',.03); [bxm((e*1.375,y,1.28),(.03,.36,.38),'black',.01) for e in(-1,1)] # the boxes the legs run out of
    for y in(-.25,1.1,2.45,3.8): axle(y,.64,1.0,.4); [wheel3((e*1.16,y,.64),e,.64,.40) for e in(-1,1)]
    fender(.92,1.42,-.92,4.50,1.10,1.52,'body',t=.07,k=.16); NODE[0]='Legs'; [leg(1.35,y,1.30,e) for y in(-.86,4.78) for e in(-1,1)]; NODE[0]='Body'
    [bxm((e*1.0,4.96,1.42),(.35,.04,.12),'red',.01) for e in(-1,1)]; tailbar(5.0,1.05,.9)
    house(0,1.2,1.66)
def house(x,y,z,luff=.42,L=9.5):
    """Turntable, operator's cab, engine box, boom."""
    NODE[0]='House'; F(lathe([(0,0),(1.05,0),(1.05,.16),(.92,.18),(.92,.34),(0,.34)],(x,y,z),(0,0,1),40),'iron'); bxm((0,y+.30,z+.46),(2.3,2.8,.30),'body',.02); Pz=z+2.1; p=V((0,y,Pz))
    for e in(-1,1): F(prism(rpoly([(y-.55,z+.55),(y-.22,Pz+.22),(y+.28,Pz+.22),(y+1.0,z+.55)],.06,3),*sorted((e*.40,e*.56))),'body',.015); F(lathe([(.24,0),(.24,.05),(.16,.07),(0,.07)],(e*.56,y,Pz),(e,0,0),20),'iron')
    F(cyl((-.60,y,Pz),(.60,y,Pz),.14,20),'iron')
    # operator's cab on the driver's side
    cx,w=.98,.84; pr=[(y-1.15,z+.58),(y-1.15,z+1.05),(y-.82,z+2.12),(y+.35,z+2.12),(y+.42,z+.58)]; o=prism(rpoly(pr,[.03,.03,.08,.06,.03],3),cx-w/2,cx+w/2); cs=[prism([(y-1.05,z+.7),(y-1.05,z+1.08),(y-.76,z+2.04),(y+.28,z+2.04),(y+.34,z+.7)],cx-w/2+.06,cx+w/2-.06),prism([(y-1.3,z+1.10),(y-1.0,z+2.0),(y-.5,z+2.0),(y-.5,z+1.10)],cx-w/2+.09,cx+w/2-.09)]
    cs+=[prism(rpoly([(y-1.0,z+1.12),(y-.75,z+1.98),(y-.42,z+1.98),(y-.42,z+1.12)],.03,2),cx-1,cx+1),prism(rpoly([(y-.34,z+1.12),(y-.34,z+1.98),(y+.22,z+1.98),(y+.26,z+1.12)],.03,2),cx-1,cx+1),bx((cx+w/2,y-.38,z+1.35),(.02,.010,1.45))]; cut(o,cs); F(o,'body',0,ang=25)
    F(prism([(y-1.10,z+1.02),(y-.79,z+2.06),(y+.31,z+2.06),(y+.37,z+1.02)],cx-w/2+.025,cx+w/2-.025),'glass'); bxm((cx,y-.05,z+1.0),(.5,.5,.5),'seat',.05); bxm((cx,y-.25,z+2.14),(.5,.5,.05),'black',.015); bxm((cx+w/2+.01,y-.28,z+1.02),(.02,.14,.03),'black')
    bxm((-.82,y+.10,z+1.10),(.90,2.0,.96),'body',.03); [bxm((-1.28,y-.55+.13*q,z+1.14),(.02,.05,.60),'black') for q in range(9)]; bxm((-.82,y+.10,z+1.60),(.62,1.5,.05),'grid',.01)
    def slab(r0,z0,z1,m,hw=1.34,y0=.98,bev=.03):
        a0=math.asin(hw/r0); pl=[(hw,y0),*[(r0*math.sin(a0*(1-q/5)),r0*math.cos(a0*(1-q/5))) for q in range(11)],(-hw,y0)]; n=len(pl); F(obj('cw',[(px,y+py,zz) for zz in(z0,z1) for px,py in pl],[tuple(range(n)),tuple(range(2*n-1,n-1,-1))]+[(q,(q+1)%n,n+(q+1)%n,n+q) for q in range(n)]),m,bev,ang=28)
    slab(2.02,z+.34,z+.74,'iron'); slab(2.10,z+.76,z+1.20,'iron'); slab(2.10,z+1.22,z+1.66,'body'); slab(1.98,z+1.67,z+1.74,'black',1.24,1.06,.01)
    for e in(-1,1): F(cyl((e*.9,y+1.35,z+1.70),(e*.9,y+1.35,z+1.86),.07,12),'iron'); T([(e*.9-.09,y+1.35,z+1.84),(e*.9-.09,y+1.35,z+1.98),(e*.9+.09,y+1.35,z+1.98),(e*.9+.09,y+1.35,z+1.84)],.025,'iron',6)
    F(cyl((-.36,y+1.15,z+1.5),(.36,y+1.15,z+1.5),.27,24),'iron'); F(cyl((-1.05,y+.75,z+1.5),(-1.05,y+.75,z+2.25),.07,14),'black')
    if GAME: NODE[0]='Body'; return
    NODE[0]='Boom'; d=V((0,-math.cos(luff),math.sin(luff))); n=V((0,math.sin(luff),math.cos(luff)))
    def seg(a,b,w0,h0,m):
        vs=[]; 
        for q in(a,b): c=p+d*q; vs+=[c+V((-w0/2,0,0))-n*h0/2,c+V((w0/2,0,0))-n*h0/2,c+V((w0/2,0,0))+n*h0/2,c+V((-w0/2,0,0))+n*h0/2]
        F(obj('bm',vs,[(0,1,2,3),(4,5,6,7)]+[(i,(i+1)%4,4+(i+1)%4,4+i) for i in range(4)]),m,.02)
    seg(-.5,L*.62,.54,.66,'body'); seg(L*.60,L*.64,.60,.72,'body'); seg(L*.62,L*.84,.42,.52,'black'); seg(L*.83,L*.86,.47,.57,'black'); seg(L*.84,L,.32,.40,'body'); seg(L-.05,L+.35,.40,.62,'body')
    a=p+d*(L*.30)-n*.36; b=V((0,y-.55,z+.72)); m_=b.lerp(a,.55); [F(cyl(b+V((e*.2,0,0)),m_+V((e*.2,0,0)),.11,18),'black') for e in(-1,1)]; [F(cyl(m_+V((e*.2,0,0)),a+V((e*.2,0,0)),.065,16),'steel') for e in(-1,1)]; tip=p+d*(L+.2)-n*.3; F(cyl(p+d*.2+n*.45,p+d*(L+.1)+n*.38,.012,6),'dark'); hook(tip,1.5,2.4); NODE[0]='Body'
# ------------------------------------------------------------------ crane arms: each part on its own, its root pin at the origin, running along +y
def girder(st,m,bev=.012):
    """A box beam through stations (y, width, bottom, top)."""
    vs=[]; [vs.extend([(-w/2,y,a),(w/2,y,a),(w/2,y,b),(-w/2,y,b)]) for y,w,a,b in st]; n=len(st); fs=[(0,1,2,3),tuple(range(4*n-4,4*n))]
    for k in range(n-1): fs+=[(4*k+i,4*k+(i+1)%4,4*k+4+(i+1)%4,4*k+4+i) for i in range(4)]
    F(obj('gd',vs,fs),m,bev,ang=25)
def pin(y,z,w,r,m='iron'): F(cyl((-w/2,y,z),(w/2,y,z),r,18),m); [F(cyl((e*w/2,y,z),(e*(w/2+.025),y,z),r*.55,8),'steel') for e in(-1,1)]
def sheave(x,y,z,r,w=.06): F(lathe([(0,-w/2),(r,-w/2),(r,-w*.3),(r*.84,0),(r,w*.3),(r,w/2),(0,w/2)],(x,y,z),(1,0,0),22),'black'); F(cyl((x-w*.7,y,z),(x+w*.7,y,z),r*.3,10),'steel')
def ram(y1,r,m='black',tw=0.):
    """A ram's barrel, eye at the origin; the rod is its own part, one metre long, and is stretched to reach."""
    for x in((-tw,tw) if tw else (0,)):
        F(cyl((x,.06,0),(x,y1,0),r,18),m); [F(cyl((x,q,0),(x,q+.07,0),r*1.18,18),'iron') for q in(.05,y1-.07)]; F(cyl((x-r*.8,0,0),(x+r*.8,0,0),r*.95,14),'iron'); T([(x,.2,r*1.05),(x,y1-.1,r*1.05)],r*.16,'steel',6)
def rod(r,tw=0.): [F(cyl((x,0,0),(x,1.,0),r,14),'steel') for x in((-tw,tw) if tw else (0,))]
def foot_and_beam(s=1.):
    NODE[0]='Outrigger'; bxm((-.35*s,0,0),(.95*s,.28*s,.28*s),'iron',.012); F(cyl((.15*s,0,-.32*s),(.15*s,0,.52*s),.150*s,18),'body'); [F(cyl((.15*s,0,q*s),(.15*s,0,(q+.06)*s),.175*s,18),'iron') for q in(-.34,.46)]; bxm((.15*s,0,.56*s),(.12*s,.12*s,.06*s),'black')
    NODE[0]='Foot'; F(cyl((0,0,0),(0,0,.75*s),.095*s,14),'steel'); F(lathe([(.0,.12),(.10,.12),(.14,.04),(0,.04)],(0,0,0),(0,0,1),14),'iron'); bxm((0,0,.02),(.60*s,.60*s,.05),'iron',.012); [bxm((0,e*.12*s,.06),(.36*s,.03,.06),'iron') for e in(-1,1)]
def grapple():
    """Yellow block with its rope wheels, a rotator, and two pairs of curved tines."""
    NODE[0]='Block'
    for e in(-1,1): F(prism(rpoly([(-.17,.80),(-.10,1.02),(.10,1.02),(.17,.80),(.10,.62),(-.10,.62)],.04,2),*sorted((e*.085,e*.115))),'body',.008); sheave(e*.045,0,.84,.15,.06)
    pin(0,.84,.24,.05); F(lathe([(0,.62),(.13,.62),(.13,.56),(.17,.55),(.17,.46),(0,.46)],(0,0,0),(0,0,1),20),'iron'); girder([(-.24,.30,.36,.46),(-.16,.46,.34,.49),(.16,.46,.34,.49),(.24,.30,.36,.46)],'body',.015); [F(cyl((e*.2,-.26,.4),(e*.2,.26,.4),.05,14),'iron') for e in(-1,1)]; F(cyl((-.17,.0,.43),(.17,.0,.43),.055,14),'black')
    NODE[0]='Claw'; o=[(-.03,.05),(.10,.06),(.25,-.12),(.29,-.36),(.20,-.62),(.02,-.80),(-.10,-.84),(.06,-.68),(.14,-.52),(.18,-.34),(.13,-.14),(.0,-.05)]
    for y in(-.17,.17): c=prism([(q[0],q[1]) for q in rpoly(o,.03,1)],-.035,.035); c.data.transform(Matrix.Rotation(-pi/2,4,'Z')); c.data.transform(Matrix.Translation((0,y,0))); F(c,'iron',.010)
    F(cyl((.24,-.17,-.30),(.24,.17,-.30),.035,10),'steel'); bxm((.20,0,-.52),(.03,.34,.14),'iron',.008,('Y',.42))
def v_knuckle():
    """The folding elbow crane, at the service truck's size."""
    mats(YEL); NODE[0]='Column'
    F(lathe([(0,-.62),(.27,-.62),(.27,-.50),(.21,-.46),(0,-.46)],(0,0,0),(0,0,1),24),'iron'); F(prism(rpoly([(-.17,-.5),(-.20,-.1),(-.12,.14),(.12,.14),(.20,-.05),(.30,-.36),(.17,-.5)],[.02,.05,.06,.06,.05,.04,.02],2),-.20,-.13),'body',.01); F(prism(rpoly([(-.17,-.5),(-.20,-.1),(-.12,.14),(.12,.14),(.20,-.05),(.30,-.36),(.17,-.5)],[.02,.05,.06,.06,.05,.04,.02],2),.13,.20),'body',.01); bxm((0,-.12,-.30),(.30,.10,.40),'body'); pin(0,0,.44,.09); pin(.24,-.36,.44,.05)
    T([(.23,-.10,-.45),(.25,-.14,-.1),(.20,.05,.16),(.14,.35,.20)],.018,'black',6,.08)
    NODE[0]='Main'; A=4.2; girder([(-.16,.22,-.14,.13),(.35,.24,-.20,.17),(1.45,.24,-.23,.17),(3.6,.20,-.12,.13),(A-.12,.20,-.10,.12)],'body')
    for e in(-1,1): F(prism(rpoly([(A-.55,-.10),(A-.50,.12),(A-.05,.15),(A+.13,.06),(A+.13,-.06),(A-.05,-.15)],.04,2),*sorted((e*.105,e*.145))),'body',.008); F(prism(rpoly([(1.05,-.16),(1.30,-.36),(1.55,-.36),(1.95,-.14)],.04,2),*sorted((e*.09,e*.13))),'body',.008); F(prism(rpoly([(A-1.75,-.12),(A-1.5,-.28),(A-1.3,-.28),(A-1.0,-.08)],.04,2),*sorted((e*.08,e*.12))),'body',.008); T([(e*.06,.2,.20),(e*.06,2.,.205),(e*.06,A-.3,.165)],.014,'black',5); [bxm((0,q,.185),(.20,.07,.03),'iron') for q in(.8,1.9,3.0)] if e>0 else 0
    pin(1.42,-.29,.32,.045); pin(A-1.4,-.21,.30,.04); pin(A,0,.36,.085)
    NODE[0]='Fore'; C=3.0; girder([(-.13,.17,-.09,.09),(.25,.18,-.15,.13),(1.1,.19,-.16,.13),(C-.05,.19,-.115,.115)],'body'); girder([(C-.10,.24,-.14,.14),(C+.03,.24,-.14,.14)],'iron',.01); [F(prism(rpoly([(.80,-.12),(1.0,-.27),(1.2,-.27),(1.45,-.12)],.04,2),*sorted((e*.07,e*.11))),'body',.008) for e in(-1,1)]; pin(1.1,-.20,.28,.04); T([(0,.1,.16),(0,1.2,.17),(0,C-.2,.15)],.014,'black',5); [bxm((0,q,.15),(.16,.06,.03),'iron') for q in(.6,1.7,2.6)]
    for k,(w,m) in enumerate(((.155,'steel'),(.120,'steel'),(.088,'steel'))): NODE[0]=f'Slide{k+1}'; girder([(-2.9,w,-w*.6,w*.6),(0,w,-w*.6,w*.6)],m,.008); girder([(-.07,w+.035,-w*.6-.018,w*.6+.018),(.02,w+.035,-w*.6-.018,w*.6+.018)],'black',.006)
    NODE[0]='Tip'; girder([(-.26,.12,-.08,.08),(-.10,.15,-.12,.11),(.06,.13,-.12,.08)],'body',.012); pin(0,-.05,.2,.045); sheave(0,.0,-.07,.09,.05)
    NODE[0]='Barrel1'; ram(1.00,.075); NODE[0]='Rod1'; rod(.042); NODE[0]='Barrel2'; ram(1.25,.060); NODE[0]='Rod2'; rod(.034); grapple(); foot_and_beam(.85); NODE[0]='Body'
def v_forks():
    """What goes on the wheel loader's arms besides its bucket: the log forks, and the clamps that shut on either.
    Hinge at the origin, the mouth toward -y; W, D and H are the loader's own (data/vehicles.json)."""
    mats(YEL); W,D,H=2.6,1.2,.85; xs=[W*.42*q for q in(-1,-1/3,1/3,1)]; top=H*1.35
    NODE[0]='Rack'; L=D*1.35
    for x in xs:
        F(prism(rpoly([(.10,.02),(.10,-.15),(-.10,-.17),(-L*.7,-.13),(-L+.02,-.055),(-L-.05,.10),(-L-.015,.155),(-L+.075,.03),(-L*.8,0),(-.05,0)],[.02,.05,.04,.03,.03,.01,.01,.03,.02,.01],2),x-.07,x+.07),'iron',.010)
        F(prism(rpoly([(0,-.02),(.17,-.10),(.19,.30),(.12,top-.05),(.0,top+.02)],[.01,.03,.03,.03,.01],2),x-.06,x+.06),'body',.012)
        F(prism([(0,top-.02),(.10,top-.02),(.05,top+.17)],x-.05,x+.05),'iron',.008)
        bxm((x,-.16,-.085),(.19,.22,.13),'iron',.012); [F(cyl((x+e*.095,-.16,-.085),(x+e*.112,-.16,-.085),.035,6),'steel') for e in(-1,1)]
    for z,h in((.10,.20),(H*.72,.13),(top-.10,.15)): bxm((0,.075,z),(W*.95,.11,h),'body',.015)
    for e in(-1,1): F(prism(rpoly([(.02,-.10),(.20,-.10),(.22,.25),(.14,top),(.02,top)],.03,2),*sorted((e*W*.475,e*(W*.475+.05)))),'body',.01)
    # lugs behind for the arms' pins, and the hydraulic lines up to the clamp
    for e in(-1,1): [F(prism(rpoly([(.10,-.10),(.36,-.09),(.36,.09),(.20,.34),(.10,.34)],.05,2),e*.7+o-.025,e*.7+o+.025),'body',.008) for o in(-.13,.13)]; F(cyl((e*.7-.18,.27,0),(e*.7+.18,.27,0),.06,16),'steel'); T([(e*.30,.24,.05),(e*.30,.26,.45),(e*.34,.20,.80),(e*.40,.12,top-.02)],.020,'black',6,.08)
    bxm((0,.137,H*.42),(.46,.012,.16),'black',.004)
    def clamp(name,reach,hook,s):
        NODE[0]=name; F(cyl((-W*.45,0,0),(W*.45,0,0),.065,18),'iron'); xc=[W*.38*q for q in(-1,-1/3,1/3,1)]
        for x in xc:
            F(prism(rpoly([(.05,-.05),(.07,.08),(-.10,.15*s),(-reach*.55,.20*s),(-reach*.92,.10*s),(-reach-.06,-hook*.45),(-reach+.01,-hook),(-reach+.09,-hook*.5),(-reach*.80,-.03),(-reach*.45,.04*s),(-.10,-.05)],[.03,.03,.05,.08,.10,.05,.005,.04,.08,.08,.03],2),x-.05,x+.05),'iron',.010); F(cyl((x-.075,0,0),(x+.075,0,0),.095,16),'body')
        for q,z in((.42,.115*s),(.82,.05*s)): F(cyl((-W*.38,-reach*q,z),(W*.38,-reach*q,z),.042,12),'iron')
        for a,b in((0,1),(2,3)):
            x=(xc[a]+xc[b])/2; F(cyl((x,.03,.12),(x,-reach*.24,.17*s+.03),.052,14),'black'); F(cyl((x,-reach*.24,.17*s+.03),(x,-reach*.42,.13*s+.02),.030,12),'steel'); [bxm((x+e*.06,.02,.07),(.03,.12,.17),'body',.01) for e in(-1,1)]
    clamp('Clamp',D*1.25,.50,1.); clamp('Thumb',D*.95,.28,.7); NODE[0]='Body'
def v_boom():
    """The mobile crane's telescope: a yellow outer box and five dark ones inside it."""
    mats(YEL); NODE[0]='Outer'; Y1=8.4; W=.70
    girder([(-.95,.56,-.24,.30),(-.35,.66,-.36,.46),(.6,W,-.40,.50),(Y1-.1,W,-.39,.48)],'body',.03)
    for q in(1.9,3.7,5.5,7.2): girder([(q-.07,W+.07,-.42,.53),(q+.07,W+.07,-.42,.53)],'body',.012)
    girder([(Y1-.34,W+.15,-.47,.57),(Y1,W+.15,-.47,.57)],'body',.02); girder([(Y1-.02,W+.02,-.42,.50),(Y1+.04,W+.02,-.42,.50)],'black',.01)
    for e in(-1,1): F(prism(rpoly([(2.0,-.36),(2.45,-.62),(3.25,-.62),(3.9,-.36)],.06,2),*sorted((e*.23,e*.31))),'body',.01); F(prism([(2.3,-.10),(2.3,.10),(6.9,.10),(6.9,-.10)],*sorted((e*W/2,e*(W/2+.008)))),'black'); T([(e*.22,.1,.55),(e*.22,Y1-.4,.55)],.016,'black',5)
    pin(2.85,-.50,.74,.09); pin(0,0,.80,.15); [bxm((0,q,.53),(.52,.08,.05),'iron') for q in(.5,2.8,4.6,6.4)]; sheave(0,Y1-.12,.66,.11,.07); bxm((0,Y1-.12,.60),(.16,.10,.12),'iron')
    for k in range(5):
        w,h=.60-.070*k,.74-.080*k; NODE[0]=f'Slide{k+1}'; girder([(-9.15,w,-h/2,h/2),(0,w,-h/2,h/2)],'black',.02); girder([(-.13,w+.05,-h/2-.03,h/2+.03),(0,w+.05,-h/2-.03,h/2+.03)],'body',.012)
    NODE[0]='Tip'
    girder([(-.42,.34,-.24,.24),(-.10,.40,-.30,.27),(.02,.40,-.30,.27)],'body',.02)
    for e in(-1,1): F(prism(rpoly([(-.25,.26),(.02,.44),(.30,.36),(.42,.10),(.30,-.30),(.02,-.40),(-.25,-.28)],.05,2),*sorted((e*.20,e*.25))),'body',.012); F(lathe([(.10,0),(.10,.02),(0,.02)],(e*.25,.14,.12),(e,0,0),14),'iron'); F(lathe([(.10,0),(.10,.02),(0,.02)],(e*.25,.0,-.14),(e,0,0),14),'iron')
    for e in(-1,0,1): sheave(e*.12,.14,.12,.24,.08); sheave(e*.12,.0,-.14,.18,.08)
    bxm((0,.44,.02),(.42,.05,.10),'red',.01)
    NODE[0]='Barrel1'; ram(2.25,.13,'black',.20); NODE[0]='Rod1'; rod(.075,.20); grapple(); foot_and_beam(1.); NODE[0]='Body'
# ------------------------------------------------------------------ machines
def bigtyre(c,s,r,w,rim='body'):
    c=V(c); d=(s,0,0); h=w/2; q=r*.52; F(lathe([(q,-h*.8),(q+.03,-h),(r*.90,-h),(r*.97,-h*.8),(r*.97,h*.8),(r*.90,h),(q+.03,h),(q,h*.8)],c,d,48,True),'rubber',ang=40); n=18
    for i in range(n):
        for e in(-1,1): a=2*pi*(i+(.5 if e>0 else 0))/n; b=bx((0,0,0),(h*1.02,r*.13,r*.10)); b.data.transform(Matrix.Translation(c)@Matrix.Rotation(a,4,'X')@Matrix.Translation((e*h*.50,0,r*.95))@Matrix.Rotation(e*.55,4,'Z')); F(b,'rubber',.008)
    F(lathe([(0,h*.1),(q+.01,h*.1),(q+.012,h*.86),(q-.015,h*.95),(q-.03,h*.55),(q*.62,h*.34),(q*.55,h*.62),(q*.34,h*.70),(q*.30,h*.95),(0,h*.98)],c,d,40),rim,ang=40); [F(lathe([(.022,0),(.022,.025),(0,.025)],c+V((s*h*.64,math.cos(a)*q*.44,math.sin(a)*q*.44)),d,6),'iron') for a in[2*pi*i/8 for i in range(8)]]
def v_loader():
    mats(YEL); r=.7; [bigtyre((e*1.27,y,r),e,r,.55) for e in(-1,1) for y in(-1.05,1.15)]; [F(cyl((-1.1,y,r),(1.1,y,r),.13,20),'iron') for y in(-1.05,1.15)]
    bxm((0,.0,1.0),(.95,3.3,.55),'iron',.03); 
    # nose between the arms, grille to the front
    o=prism(rpoly([(-1.72,1.05),(-1.72,1.86),(-1.55,1.98),(-.40,2.10),(-.40,1.05)],[.03,.05,.08,.02,.02],3),-.50,.50); cut(o,[bx((0,-1.72,1.52),(.78,.08,.62))]); F(o,'body',.015); bxm((0,-1.69,1.52),(.78,.02,.62),'dark'); [bxm((0,-1.71,1.25+.09*i),(.78,.05,.035),'black',.006) for i in range(7)]
    # rear engine box
    o=prism(rpoly([(1.0,1.05),(1.0,2.22),(1.86,2.12),(2.0,1.95),(2.0,1.05)],[.02,.04,.08,.06,.04],3),-.72,.72); cut(o,[bx((e*.72,1.45,1.85),(.03,.55,.24)) for e in(-1,1)]+[bx((0,2.0,1.55),(1.0,.05,.6))]); F(o,'body',.018); [bxm((e*.705,1.24+.09*i,1.85),(.02,.03,.24),'black') for e in(-1,1) for i in range(6)]; [bxm((0,1.985,1.32+.09*i),(1.0,.03,.03),'black') for i in range(6)]
    bxm((0,2.08,1.05),(2.0,.30,.42),'body',.04); [bxm((e*.75,2.24,1.12),(.22,.03,.10),'red',.01) for e in(-1,1)]; T([(.45,1.35,2.1),(.45,1.35,2.75),(.45,1.50,2.92)],.055,'black',14,.12)
    # glass cab
    y0,y1,z0,z1,w=-.42,1.02,1.75,3.18,.76; o=prism(rpoly([(y0-.05,z0),(y0+.12,z1),(y1-.08,z1),(y1,z0)],[.02,.05,.05,.02],3),-w,w); cs=[prism([(y0+.03,z0+.06),(y0+.19,z1-.06),(y1-.15,z1-.06),(y1-.07,z0+.06)],-w+.06,w-.06),prism([(y0-.3,z0+.22),(y0-.1,z1-.13),(y0+.3,z1-.13),(y0+.3,z0+.22)],-w+.08,w-.08),bx((0,y1,z0+.95),(2*w-.2,.4,.75))]
    cs+=[prism(rpoly([(y0+.09,z0+.10),(y0+.20,z1-.13),(y0+.78,z1-.13),(y0+.78,z0+.10)],.03,2),-2,2),prism(rpoly([(y0+.86,z0+.55),(y0+.86,z1-.13),(y1-.17,z1-.13),(y1-.11,z0+.55)],.03,2),-2,2)]; cut(o,cs); F(o,'body',0,ang=25); F(prism([(y0-.02,z0+.03),(y0+.15,z1-.04),(y1-.11,z1-.04),(y1-.03,z0+.03)],-w+.025,w-.025),'glass')
    bxm((0,.33,z1+.05),(1.72,1.55,.13),'body',.04); bxm((0,.2,z1+.13),(.42,.42,.06),'black',.02); bxm((0,.45,z0+.25),(.5,.5,.16),'seat',.05); bxm((0,.70,z0+.6),(.48,.12,.62),'seat',.05); T([(0,-.30,z0+.1),(0,-.12,z0+.62)],.025,'dark'); F(tube([V((.19*math.cos(a),-.12+.06*math.sin(a),z0+.64+.17*math.sin(a))) for a in[2*pi*k/20 for k in range(20)]],.014,8,True),'dark')
    for e in(-1,1):
        T([(e*.78,-.35,3.0),(e*1.02,-.42,3.02),(e*1.02,-.42,2.85)],.014,'black'); bxm((e*1.02,-.43,2.72),(.17,.05,.30),'black',.02); bxm((e*.60,-.40,z1+.0),(.18,.10,.12),'lamp',.02)
        fender(.98,1.52,.42,1.88,1.35,1.58,'body',k=.28); fender(.98,1.52,-1.78,-.32,1.35,1.55,'body',k=.28)
        bxm((e*.93,.02,1.32),(.44,.55,.05),'black'); [bxm((e*1.16,.05,z),(.10,.42,.04),'black',.006) for z in(.62,.92,1.22)]; [bxm((e*1.16,.05+q*.21,.95),(.05,.03,.75),'body',.006) for q in(-1,1)]
        F(prism(rpoly([(-1.55,1.35),(-1.42,2.35),(-1.0,2.35),(-.75,1.35)],.06,3),*sorted((e*.56,e*.64))),'body',.01)
    NODE[0]='Arms'; pv=V((0,-1.2,2.22)); drop=1.72; hy=-1.2-math.sqrt(2.7**2-drop**2); hz=2.22-drop
    for e in(-1,1):
        X=e*.7; F(prism([(-1.05,2.10),(-1.12,2.36),(-1.30,2.36),(-2.2,1.98),(hy-.02,hz+.20),(hy-.10,hz-.02),(hy+.10,hz-.08),(-2.15,1.62),(-1.4,2.05)],*sorted((X-e*.06,X+e*.06))),'body',.014)
        F(cyl((X-e*.12,-1.2,2.22),(X+e*.12,-1.2,2.22),.09,18),'iron'); GAME or (F(cyl((X-e*.14,-1.25,1.45),(X-e*.14,-1.72,1.62),.07,14),'black'),F(cyl((X-e*.14,-1.72,1.62),(X-e*.14,-2.1,1.76),.04,14),'steel'))
    F(cyl((-.7,-2.3,1.62),(.7,-2.3,1.62),.08,18),'body'); F(prism(rpoly([(-2.42,1.98),(-2.30,1.98),(-2.22,1.62),(-2.34,1.22),(-2.46,1.22),(-2.40,1.62)],.03,2),-.05,.05),'body',.01); F(cyl((0,-1.60,1.98),(0,-1.98,1.96),.075,14),'black'); F(cyl((0,-1.98,1.96),(0,-2.36,1.94),.042,14),'steel'); F(tube([(0,-2.40,1.26),(0,hy+.04,hz+.12)],.055,4),'body',.01); bxm((0,hy+.05,hz+.08),(.22,.14,.16),'body',.01)
    NODE[0]='Bucket'; W_,D_,H_=1.3,1.2,.85; pr=[(0,0),(0,H_*.62),(-.22,H_),(-.26,H_-.02),(-.07,H_*.60),(-.07,.10),(-.16,.05),(-D_,.05),(-D_,0)]; F(prism([(hy+a,hz-.38+b) for a,b in pr],-W_,W_),'body',.008)
    for e in(-1,1): F(prism([(hy+a,hz-.38+b) for a,b in((0,0),(0,H_*.62),(-.22,H_),(-.42,H_-.03),(-D_+.02,.14),(-D_,0))],*sorted((e*W_,e*(W_+.05)))),'body',.008)
    bxm((0,hy-D_-.02,hz-.355),(2.7,.14,.05),'steel',.008); [bxm((-1.2+2.4*i/7,hy-D_-.14,hz-.35),(.10,.20,.055),'steel',.012) for i in range(8)]; [bxm((x,hy+.06,hz-.05),(.08,.18,.45),'body',.01) for x in(-.76,-.64,.64,.76)]; NODE[0]='Body'
def tubepts(P,r,m,fr=.08,seg=10): T(P,r,m,seg,fr)
def v_quad():
    mats(OLV); r=.32; pm('knob','2C2C2D',0,.9)
    for e in(-1,1):
        for y in(-.72,.72):
            wheel((e*.67,y,r),e,r,.26,'dark',tyre='mud',ri=.50,cap=None); q=r*.5; F(lathe([(0,.03),(q+.01,.03),(q+.01,.11),(q-.02,.12),(q*.7,.075),(q*.5,.10),(q*.3,.12),(0,.12)],(e*.67,y,r),(e,0,0),32),'steel',ang=40); T([(e*.16,y*.86,.42),(e*.56,y,r)],.028,'iron'); T([(e*.16,y*.70,.36),(e*.56,y,r-.03)],.022,'iron'); F(cyl((e*.20,y*.86,.78),(e*.48,y,.40),.038,12),'body')
    bxm((0,.0,.46),(.34,1.15,.26),'dark',.04); bxm((0,.05,.50),(.42,.42,.30),'iron',.05); T([(-.16,-.9,.40),(-.16,.8,.38)],.024,'black'); T([(.16,-.9,.40),(.16,.8,.38)],.024,'black'); [bxm((e*.40,.0,.36),(.34,.56,.045),'black',.012) for e in(-1,1)]; [bxm((e*.40,-.18+.12*i,.387),(.28,.03,.015),'dark') for e in(-1,1) for i in range(4)]
    # one angular shell: tank, nose, tail
    F(prism(rpoly([(-.98,.70),(-1.0,.80),(-.66,.92),(-.30,1.00),(-.10,.98),(.02,.80),(-.10,.62),(-.55,.60)],[.03,.04,.06,.08,.05,.03,.05,.05],4),-.20,.20),'body',.05)
    F(prism(rpoly([(.02,.60),(.05,.80),(.45,.86),(1.0,.86),(1.03,.78),(.70,.62)],[.03,.03,.04,.03,.03,.05],4),-.24,.24),'body',.04)
    F(prism(rpoly([(-.12,.86),(-.10,.94),(.12,.90),(.55,.96),(.60,.88),(.10,.80)],[.03,.04,.10,.05,.03,.05],4),-.17,.17),'black',.045)
    for e in(-1,1):
        for y,z in((-.72,.74),(.72,.78)):
            o=[(y-.36,z-.13),(y-.26,z+.05),(y-.08,z+.10),(y+.22,z+.09),(y+.38,z-.06),(y+.42,z-.24)] if y<0 else [(y-.42,z-.26),(y-.37,z-.06),(y-.20,z+.09),(y+.16,z+.10),(y+.30,z+.05),(y+.38,z-.10)]; q=rpoly(o,[0,.05,.05,.05,.05,0],3); b=[(p_[0]*.985+y*.015,p_[1]-.030) for p_ in reversed(q)]; f=prism(q+b,*sorted((e*.18,e*.79))); drop=lambda x:-.13*max(0,(abs(x)-.42)/.37)**1.6
            bm=bmesh.new(); bm.from_mesh(f.data); bmesh.ops.triangulate(bm,faces=[g for g in bm.faces if len(g.verts)>4]); [bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=(e*x,0,0),plane_no=(1,0,0)) for x in(.42,.52,.62,.71)]
            for vv in bm.verts: k=max(0,(abs(vv.co.x)-.42)/.37); vv.co.z+=drop(vv.co.x); vv.co.y=y+(vv.co.y-y)*(1-.10*k)
            bm.to_mesh(f.data); bm.free(); F(f,'body',0,ang=30); T([(e*.79,y+(p_[0]-y)*.90,p_[1]-.015-.13) for p_ in o],.016,'black',8,.05)
    bxm((0,-.98,.62),(.50,.10,.16),'black',.02); [bxm((0,-1.03,.57+.05*i),(.40,.02,.018),'grid') for i in range(3)]; [(bxm((e*.32,-1.03,.70),(.22,.14,.15),'body',.03),bxm((e*.32,-1.10,.70),(.17,.03,.10),'black',.02),bxm((e*.32,-1.115,.70),(.14,.02,.075),'lamp',.015),bxm((e*.60,-1.03,.62),(.05,.06,.04),'amb',.01),bxm((e*.40,1.12,.78),(.13,.03,.07),'red',.01)) for e in(-1,1)]
    for e in(-1,1): T([(e*.22,-1.05,.44),(e*.24,-1.16,.55),(e*.24,-1.14,.90),(e*.24,-1.02,.97)],.020,'black',10,.06)
    [T([(-.24,-1.15,z),(.24,-1.15,z)],.018,'black') for z in(.55,.72,.90)]
    def rack(y0,y1,hw,z,n,rail=0.):
        T([(-hw,y0,z),(hw,y0,z),(hw,y1,z),(-hw,y1,z),(-hw,y0,z)],.018,'black',10,.06); [T([(-hw+2*hw*(i+1)/(n+1),y0,z),(-hw+2*hw*(i+1)/(n+1),y1,z)],.012,'black',8) for i in range(n)]; T([(-hw,(y0+y1)/2,z-.01),(hw,(y0+y1)/2,z-.01)],.014,'black',8); [T([(e*hw*.55,q,z),(e*hw*.42,q,z-.16)],.014,'black',8) for e in(-1,1) for q in(y0+.1,y1-.1)]
        if rail: T([(-hw,y0+.12,z),(-hw,y0+.16,z+rail),(-hw,y1,z+rail),(hw,y1,z+rail),(hw,y0+.16,z+rail),(hw,y0+.12,z)],.016,'black',10,.05); [T([(e*hw*.5,y1,z),(e*hw*.5,y1,z+rail)],.012,'black',8) for e in(-1,1)]
    rack(-1.05,-.52,.42,.96,5); rack(.42,1.06,.50,.98,6,.16)
    T([(0,-.42,.95),(0,-.30,1.16)],.034,'black'); T([(-.40,-.12,1.20),(-.16,-.27,1.22),(.16,-.27,1.22),(.40,-.12,1.20)],.016,'black',10,.06); [T([(e*.40,-.12,1.20),(e*.27,-.205,1.212)],.026,'dark') for e in(-1,1)]; F(prism(rpoly([(-.44,1.05),(-.47,1.15),(-.38,1.24),(-.26,1.22),(-.26,1.08)],.03,3),-.10,.10),'body',.03); bxm((0,-.27,1.22),(.13,.03,.09),'dark',.02,('X',-.4))
def spoke(c,r,w,m='steel'):
    c=V(c); t=.075; F(lathe([(r-t,-w*.40),(r-.03,-w*.5),(r-.006,-w*.30),(r-.006,w*.30),(r-.03,w*.5),(r-t,w*.40)],c,(1,0,0),64,True),'rubber'); n=30
    for i in range(n):
        for e in((-1,1) if i%2 else (0,)): a=2*pi*i/n; b=bx((0,0,0),(w*.30,.030,.024)); b.data.transform(Matrix.Translation(c)@Matrix.Rotation(a,4,'X')@Matrix.Translation((e*w*.32,0,r+.002-abs(e)*.012))); F(b,'rubber')
    F(lathe([(r-t-.022,-w*.34),(r-t+.004,-w*.36),(r-t+.004,w*.36),(r-t-.022,w*.34),(r-t-.012,0)],c,(1,0,0),64,True),m); F(lathe([(0,-.055),(.045,-.055),(.045,-.045),(.028,-.04),(.028,.04),(.045,.045),(.045,.055),(0,.055)],c,(1,0,0),18),'iron')
    for i in range(16): a=2*pi*i/16; e=-1 if i%2 else 1; b=a+(.35 if i%4<2 else -.35); F(tube([c+V((e*.045,math.cos(b)*.04,math.sin(b)*.04)),c+V((0,math.cos(a)*(r-t-.01),math.sin(a)*(r-t-.01)))],.0035,4),'steel')
    F(lathe([(.05,0),(.115,0),(.115,.005),(.05,.005)],c+V((-.052,0,0)),(1,0,0),28,True),'steel')
def v_bike():
    mats(OLV); r=.36; w=.115; f,b=(0,-.72,r),(0,.70,r); spoke(f,r,w); spoke(b,r,w)
    st=V((0,-.36,1.06)); ax=(V(f)-st).normalized()
    for e in(-1,1): x=e*.085; F(cyl((x,-.72,r-.03),V((x,0,0))+st*1+ax*.36-V((0,0,0)),.027,12),'steel'); F(cyl(V((x,0,0))+st+ax*.40,V((x,0,0))+st+ax*.0-ax*.06,.030,12),'black'); [F(lathe([(.034,-.008),(.040,0),(.034,.008)],V((x,0,0))+st+ax*(.10+.034*k),ax,12,True),'dark') for k in range(9)]; T([(x*.9,.70,r),(x*.8,.20,.46)],.024,'iron',4); F(lathe([(0,0),(.03,0),(.03,.02),(0,.02)],(e*.10,-.72,r),(e,0,0),10),'steel')
    for q in(.02,.16): bxm(st+ax*q,(.24,.07,.035),'black',.008)
    T([st+ax*.05,(0,-.22,.86),(0,-.14,.50),(0,.04,.34),(0,.22,.34)],.026,'dark',10,.08); T([st,(0,.10,.92),(0,.24,.80)],.026,'dark',10,.05); [T([(e*.02,.10,.92),(e*.10,.24,.66),(e*.10,.22,.36)],.020,'dark',8,.05) for e in(-1,1)]; [T([(e*.09,.18,.82),(e*.11,.86,.98)],.015,'dark',8) for e in(-1,1)]
    bxm((0,.05,.44),(.20,.30,.20),'iron',.04); F(lathe([(0,-.13),(.085,-.13),(.09,-.11),(.09,.11),(.085,.13),(0,.13)],(0,.05,.44),(1,0,0),24),'steel'); F(tube([(0,.0,.52),(0,-.04,.76)],.075,8),'iron'); [bxm((0,-.005-.006*k,.56+.030*k),(.20,.19,.010),'steel',.003) for k in range(6)]
    F(prism(rpoly([(-.14,.33),(-.20,.42),(-.17,.44),(-.10,.36),(.20,.32),(.20,.29)],.01,2),-.10,.10),'iron'); T([(.07,-.09,.66),(.12,-.17,.56),(.13,-.05,.36),(.13,.25,.40),(.13,.45,.62),(.13,.86,.80)],.020,'black',10,.07); F(tube([(.135,.42,.62),(.135,.88,.82)],[.040,.045],14),'iron')
    # tank, side panels, seat, fenders, headlight cowl: flat, creased pieces
    F(prism(rpoly([(-.34,.82),(-.36,1.02),(-.22,1.10),(.08,1.02),(.10,.90),(-.10,.74)],[.03,.05,.06,.04,.03,.05],4),-.13,.13),'body',.035); F(lathe([(0,.02),(.035,.018),(.035,0)],(0,-.18,1.095),(0,-.1,1),18),'dark'); [F(prism(rpoly([(-.38,.80),(-.36,.98),(-.20,.88),(-.14,.66)],.03,3),*sorted((e*.125,e*.155))),'body',.010) for e in(-1,1)]; [F(prism(rpoly([(.12,.74),(.14,.92),(.62,.97),(.46,.80)],.03,3),*sorted((e*.09,e*.13))),'body',.010) for e in(-1,1)]
    F(prism(rpoly([(-.04,.99),(.0,1.06),(.20,1.01),(.66,1.06),(.72,1.02),(.66,.96),(.10,.91)],[.03,.05,.10,.05,.03,.03,.03],4),-.11,.11),'black',.030)
    a=[(-1.16,.78),(-1.02,.86),(-.70,.88),(-.42,.80)]; F(prism(a+[(p_,q-.022) for p_,q in reversed(a)],-.075,.075),'body',.008,ang=20); a=[(.52,.95),(.80,.98),(1.04,.90)]; F(prism(a+[(p_,q-.022) for p_,q in reversed(a)],-.085,.085),'body',.008,ang=20)
    F(prism(rpoly([(-.62,.86),(-.60,1.10),(-.47,1.24),(-.42,1.20),(-.46,.90)],[.02,.03,.03,.02,.02],3),-.105,.105),'body',.02); bxm((0,-.622,.96),(.155,.03,.125),'black',.012); bxm((0,-.636,.96),(.13,.02,.10),'lamp',.012)
    T([(-.40,-.20,1.17),(-.24,-.30,1.17),(-.09,-.35,1.12),(.09,-.35,1.12),(.24,-.30,1.17),(.40,-.20,1.17)],.013,'black',10,.05); [T([(e*.40,-.20,1.17),(e*.285,-.272,1.17)],.021,'dark') for e in(-1,1)]; [T([(e*.27,-.30,1.17),(e*.38,-.27,1.175)],.006,'steel',6) for e in(-1,1)]; bxm((0,-.42,1.19),(.12,.05,.07),'dark',.015)
    [bxm((e*.17,-.50,.98),(.06,.035,.035),'amb',.01) for e in(-1,1)]; [bxm((e*.17,.98,.92),(.06,.035,.035),'amb',.01) for e in(-1,1)]; bxm((0,1.05,.93),(.12,.05,.07),'red',.015)
    T([(-.12,.56,1.07),(-.12,1.02,1.09),(.12,1.02,1.09),(.12,.56,1.07),(-.12,.56,1.07)],.011,'black',8,.03); [T([(-.12,.64+.12*i,1.08),(.12,.64+.12*i,1.08)],.009,'black',6) for i in range(3)]; [T([(e*.11,.72,1.08),(e*.09,.70,.95)],.010,'black',6) for e in(-1,1)]
    for e in(-1,1): F(bx((e*.205,.76,.83),(.13,.36,.29)),'canvas',.035); F(bx((e*.215,.76,.95),(.145,.38,.10)),'canvas',.03); [bxm((e*.285,.67+.18*k,.88),(.012,.03,.20),'seat',.004) for k in(0,1)]
    T([(.09,.20,.36),(.24,.30,.02)],.013,'iron'); [T([(e*.08,.12,.34),(e*.19,.13,.35)],.014,'iron') for e in(-1,1)]; F(tube([(-.075,.70,r+.07),(-.06,.18,.44+.03)],.008,6),'dark'); F(tube([(-.075,.70,r-.07),(-.06,.18,.44-.03)],.008,6),'dark'); F(cyl((0,.30,.52),(0,.42,.86),.035,12),'steel')
# ------------------------------------------------------------------ trailers
def tyres(x,ys,r,w): [wheel3((e*x,y,r),e,r,w) for e in(-1,1) for y in ys]; [F(cyl((-x,y,r),(x,y,r),.04,14),'iron') for y in ys]
def v_cage():
    mats(GRY); y0,y1,hw,z,h=-1.6,1.65,.9,.88,1.25; tyres(1.07,(.3,1.1),.36,.24); fender(.94,1.22,-.16,1.56,.52,.80); planks(y0,y1,hw,z,8); chassis(y0,y1,z-.14,.5,.10); drawbar(-2.6,y0,.62,.58)
    for e in(-1,1): bxm((e*(hw+.03),(y0+y1)/2,z+.08),(.05,y1-y0+.1,.36),'body',.008); bxm((e*(hw+.03),(y0+y1)/2,z+h),(.065,y1-y0+.12,.065),'body',.01); [bxm((e*(hw+.03),y,z+h/2),(.055,.055,h),'body',.008) for y in(y0,y0+(y1-y0)/3,y0+(y1-y0)*2/3,y1)]
    mesh=lambda a,b,ax: None; n=int((y1-y0)/.095)
    for e in(-1,1): [F(cyl((e*(hw+.03),y0+(y1-y0)*i/n,z+.26),(e*(hw+.03),y0+(y1-y0)*i/n,z+h),.006,4),'steel') for i in range(1,n)]; [F(cyl((e*(hw+.03),y0,z+.26+(h-.26)*i/10),(e*(hw+.03),y1,z+.26+(h-.26)*i/10),.006,4),'steel') for i in range(1,10)]
    for y,nd in((y0-.03,'Body'),(y1+.03,'Gate')):
        NODE[0]=nd; bxm((0,y,z+.08),(2*hw+.1,.05,.36),'body',.008); bxm((0,y,z+h),(2*hw+.12,.065,.065),'body',.01); [bxm((x,y,z+h/2),(.055,.055,h),'body',.008) for x in(-hw+.03,0,hw-.03)]; m=int(2*hw/.095); [F(cyl((-hw+2*hw*i/m,y,z+.26),(-hw+2*hw*i/m,y,z+h),.006,4),'steel') for i in range(1,m)]; [F(cyl((-hw,y,z+.26+(h-.26)*i/10),(hw,y,z+.26+(h-.26)*i/10),.006,4),'steel') for i in range(1,10)]
    NODE[0]='Body'; tailbar(y1+.12,.66,.92); [bxm((e*(hw+.06),y,z-.03),(.02,.09,.05),'amb' if y<0 else 'red',.004) for e in(-1,1) for y in(-1.4,1.6)]
def v_staketrailer():
    mats(GRY); pm('greyb','4A4A4C',.2,.8,0,.6,.25); y0,y1,hw,z=-1.05,1.05,.66,.72; tyres(.84,(.25,),.30,.19); fender(.74,.97,-.16,.66,.42,.67,k=.17); planks(y0,y1,hw,z,7,'greyb'); chassis(y0,y1,z-.13,.4,.09); drawbar(-1.9,y0,.45,.49)
    [bxm((e*(hw+.02),0,z-.04),(.06,y1-y0+.08,.12),'body',.008) for e in(-1,1)]; [bxm((0,y,z-.04),(2*hw+.1,.06,.12),'body',.008) for y in(y0-.01,y1+.01)]; slats(y0,y1,hw,z,[(.09,.14),(.25,.14),(.42,.09),(.56,.09)],'greyb','body',4,4,'Gate',t=.028); tailbar(y1+.12,.56,.66)
def v_logs(load=True):
    mats(GRY); y0,y1,hw,z=-5.3,5.4,1.1,1.10; P=[y0+.3+(y1-y0-.6)*i/7 for i in range(8)]; S4=[P[0],P[2],P[5],P[7]]
    for e in(-1,1): bxm((e*.42,(y0+y1)/2,z-.27),(.12,y1-y0,.26),'body',.01); bxm((e*.42,(y0+y1)/2,z-.13),(.20,y1-y0,.03),'body',.006)
    for y in P: bxm((0,y,z-.07),(2*hw+.42,.17,.15),'body',.012)
    for y in S4:
        for e in(-1,1): bxm((e*(hw+.09),y,z+.70),(.13,.13,1.55),'iron',.014); bxm((e*(hw+.09),y,z+.05),(.21,.21,.26),'body',.012)
    tyres(1.17,(3.3,4.4),.48,.32); [axle(y,.48,1.0,.45) for y in(3.3,4.4)]; fender(.98,1.36,2.68,5.02,.62,1.05); drawbar(-6.4,y0-.02,.42,z-.26); bxm((0,y0-.03,z+.35),(2*hw+.3,.10,.10),'body',.01); [bxm((x,y0-.03,z+.15),(.08,.08,.45),'body') for x in(-.8,0,.8)]; tailbar(y1+.08,z-.27,1.05); [bxm((e*(hw+.22),y,z-.07),(.02,.10,.06),'amb',.004) for e in(-1,1) for y in P[1:7:2]]
    [F(cyl((e*.62,y,.10),(e*.62,y,z-.15),.05,14),'steel') for e in(-1,1) for y in(-4.2,)]; [bxm((e*.62,-4.2,.05),(.26,.26,.05),'iron') for e in(-1,1)]
    if load: NODE[0]='Load'; pile(y0+.1,y1-.1,z,hw,.235,'bark','end',(4,3,2),28,.05); NODE[0]='Body'
def logmats():
    q=graph('bark'); f=q.nz(5,10,.7,(3,.4,3),.4); q.put(col=q.mix(q.r(f,.32,.66),(.045,.026,.016),(.21,.115,.065)),rough=.95,n=q.bump(f,.6,.05)); pm('end','C08A55',0,.8,0,0,.2)
def v_dumptrailer():
    mats(YEL); tubpaint(); y0,y1,hw,z=-2.3,2.4,1.1,1.17; tub(y0,y1,hw,z,1.1,ribs=6); NODE[0]='Tub'
    vs=[(x,y,q) for q,x0,ya,yb in((z,hw+.04,y0,y1),(z-.30,.58,y0+.45,y1-.15)) for x,y in((-x0,ya),(x0,ya),(x0,yb),(-x0,yb))]; F(obj('v',vs,[(0,1,2,3),(4,5,6,7)]+[(i,(i+1)%4,4+(i+1)%4,4+i) for i in range(4)]),'body',.012); NODE[0]='Body'
    chassis(y0,y1+.05,.72,.42,.16); tyres(1.22,(.5,1.6),.50,.32); [axle(y,.5,.95,.4) for y in(.5,1.6)]; fender(1.02,1.42,-.16,2.26,.72,1.09); drawbar(-3.4,y0-.02,.42,.72); F(cyl((0,-1.9,.74),(0,-.9,.90),.08,16),'steel'); tailbar(y1+.16,.74,1.0)
def v_flat():
    mats('33363A'); y0,y1,hw,z=-3.5,3.8,1.45,.80; planks(y0,y1,hw,z,13); W_=hw+.05
    for e in(-1,1): bxm((e*W_,(y0+y1)/2,z-.08),(.10,y1-y0+.1,.22),'body',.014); bxm((e*(W_+.01),(y0+y1)/2,z+.06),(.07,y1-y0+.1,.06),'body',.01); [bxm((e*(W_+.055),y,z-.09),(.012,.12,.06),'amb' if y<2 else 'red',.004) for y in(-3.2,-1.6,0,3.55)]
    [bxm((0,y,z-.08),(2*hw+.2,.10,.22),'body',.014) for y in(y0-.04,y1+.04)]; chassis(y0,y1,z-.20,.6,.14); tyres(1.67,(1.9,2.9),.38,.27); fender(1.50,1.86,1.36,3.44,.52,.86,k=.22); drawbar(-4.8,y0-.02,.62,.60)
    for x in(-hw,-hw/3,hw/3,hw): bxm((x,y0-.02,z+.22),(.07,.07,.38),'body',.01)
    bxm((0,y0-.02,z+.40),(2*hw+.07,.07,.07),'body',.01); tailbar(y1+.14,.60,1.4)
    for x in(-1.0,1.0):
        NODE[0]='Ramp' if x>0 or not GAME else 'Skip'; L,tilt=(2.8,0.) if GAME else (2.1,.12); u=V((0,math.sin(tilt),math.cos(tilt))); b=V((x,y1+.05,z-.07)) if GAME else V((x,y1+.10,z+.02)); [F(tube([b+V((e*.40,0,0)),b+V((e*.40,0,0))+u*L],.045,4),'body') for e in(-1,1)]; [F(tube([b+V((-.40,0,0))+u*q,b+V((.40,0,0))+u*q],.040,4),'body') for q in[.08+(L-.16)*i/8 for i in range(9)]]
        NODE[0]='Body'; T([(math.copysign(1.47,x),y1-.75,z+.08),(math.copysign(1.42,x),y1+.16,z+1.0)],.03,'body',8)
def v_buggy():
    """Light utility buggy with the family nose, upright screen and roll cage."""
    mats(OLV); pm('lampgrey','B9BDB8',0,.3,0,.2); pm('tan','9C8158',.35); W=.92; r=.5
    p=dict(MJ,W=W,cabb=.42,cavity=1.18,end=1.30,endz=1.165,er=.05,doors=(-.80,.10),arches=[-1.64,.72],ar=.50,wz=.47,floor=.60,sill=.52,chin=.52,door=1,sh=.30)
    def body_():
        curve(p,.12); dip=[prism(rpoly([(-.72,1.9),(-.70,1.0),(-.32,.95),(.02,1.08),(.06,1.9)],[0,.08,.10,.06,0],4),*sorted((s*(W-.12),s*(W+.2)))) for s in(-1,1)]; shell(p,extra=dip); face3(p); WARP[0]=ID; a=lambda x,t:V((x*(1-.08*t),-.98+.20*t,1.16+.60*t))
        for s in(-1,1): T([a(s*.80,0),a(s*.80,1)],.036,'body',4); T([(s*.50,-2.33,.50),(s*.50,-2.52,.62),(s*.50,-2.52,1.0),(s*.42,-2.50,1.06)],.026,'black',12,.06)
        T([(-.45,-2.51,1.05),(.45,-2.51,1.05)],.026,'black'); T([(-.5,-2.52,.84),(.5,-2.52,.84)],.020,'black'); F(cyl((-.2,-2.47,.70),(.2,-2.47,.70),.055,18),'steel'); T([a(-.80,1),a(.80,1)],.038,'body',4); T([a(-.80,.03),a(.80,.03)],.038,'body',4); q=[a(-.78,.05),a(.78,.05),a(.78,.97),a(-.78,.97)]; F(obj('gl',q,[(0,1,2,3)]),'glass'); [T([a(x,.09)+V((0,-.03,0)),a(x+.36,.22)+V((0,-.03,0))],.008,'dark',6) for x in(-.44,.10)]
        k=.034; zt=1.80
        for s in(-1,1): T([(s*.74,-.78,1.76),(s*.72,-.66,zt),(s*.72,.10,zt+.02),(s*.74,.32,zt-.04),(s*.80,1.12,1.18)],k,'body',12,.08); T([(s*.87,.14,1.10),(s*.72,.14,zt)],k,'body',12); T([(s*.77,.16,1.30),(s*.77,.68,1.50)],.022,'body',10)
        for y,z in((-.64,zt),(.14,zt+.02)): T([(-.72,y,z),(.72,y,z)],k,'body',12)
        T([(-.72,.12,zt),(.0,.14,1.20)],.024,'body',10); T([(.72,.12,zt),(.0,.14,1.20)],.024,'body',10)
        for x in(-.38,.38): F(bx((x,-.28,.73),(.50,.50,.16)),'seat',.06); F(bx((x,-.02,1.08),(.48,.13,.72),('X',-.14)),'seat',.06); F(bx((x,.03,1.50),(.27,.10,.15),('X',-.14)),'seat',.04)
        bxm((0,-.86,1.09),(1.52,.20,.14),'black',.03); c=V((.38,-.62,1.20)); T([c+V((math.cos(a_)*.18,math.sin(a_)*.08,math.sin(a_)*.16)) for a_ in[2*pi*i/28 for i in range(28)]],.014,'dark',8,0,True)
        for s in(-1,1): bxm((s*.98,-.86,1.30),(.14,.08,.17),'black',.03); T([(s*.87,-.86,1.24),(s*.95,-.86,1.26)],.016,'black'); bxm((s*(W-.10),1.31,1.0),(.12,.03,.18),'red',.012); bxm((s*(W+.005),.0,1.0),(.025,.13,.03),'black',.01)
        bxm((0,1.42,.66),(1.62,.14,.17),'black',.03); rails(-2.1,1.35,.5,.42,.11)
    grp(body_,1.02,.55,.04)
    for e in(-1,1):
        for y in(-1.13,1.28): wheel((e*.96,y,r),e,r,.33,'body',tyre='mud',ri=.50,cap='hub')
    axle(-1.13,r,.9,.5); axle(1.28,r,.9,.5)
def v_pickup():
    comanche()
    if not GAME: return
    # The tailgate comes out of the bed as a part of its own.
    y1=2.835; box=lambda: bx((0,y1,.66+.50),(2*(.92-.115),.14,1.0))
    for o in list(COL.objects):
        if o.type=='FONT': o['node']='Tailgate'; continue
        P=[o.matrix_basis@v.co for v in o.data.vertices]; lo=[min(q[i] for q in P) for i in range(3)]; hi=[max(q[i] for q in P) for i in range(3)]
        if hi[1]-lo[1]>2 and hi[1]>y1-.01 and lo[1]<.4 and hi[2]>1.1 and hi[0]>.85:
            g=o.copy(); g.data=o.data.copy(); COL.objects.link(g); g['node']='Tailgate'; cut(g,[box()],'INTERSECT'); cut(o,[box()])
            for q in(o,g): q.data.set_sharp_from_angle(angle=math.radians(25))
        elif lo[1]>y1-.09 and hi[1]<y1+.05 and lo[2]>.7 and max(abs(lo[0]),abs(hi[0]))<.85: o['node']='Tailgate'
    bxm((0,3.0,.60),(.09,.16,.05),'iron'); F(lathe([(0,.07),(.035,.06),(.045,.03),(.025,0),(0,0)],(0,3.06,.62),(0,0,1),12),'steel')
LIN={'forks':(v_forks,3,0,0),'knuckle':(v_knuckle,3,0,0),'boom':(v_boom,6,3,0),'pickup':(v_pickup,3.1,.28,.80),'buggy':(v_buggy,2.35,.0,.80),'dirtbike':(v_bike,1.35,.0,.50),'quad':(v_quad,1.55,.0,.45),'hauler':(v_hauler,3.75,.0,1.05),'log_truck':(v_service,3.75,.0,1.45),'dump_truck':(v_dump,4.55,.0,1.35),'loader':(v_loader,3.6,-.95,1.10),'crane_truck':(v_crane,5.9,-.35,2.6),
 'trailer':(v_cage,2.5,-.35,.85),'mower_trailer':(v_staketrailer,1.75,-.25,.50),'log_trailer':(lambda:v_logs(),6.6,-.35,.9),'dump_trailer':(v_dumptrailer,3.35,-.35,1.0),'low_loader':(v_flat,4.9,-.35,.95)}
_m=mats
def mats(b): _m(b); logmats()
exec(c6[2].partition('\n')[2])
