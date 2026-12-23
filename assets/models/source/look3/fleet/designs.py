# Six kinds of vehicle in ONE look (Age of Empires III colour and detail: rich worn materials, golden light).
# blender -b --factory-startup -P designs.py -- <outdir> <name> <view,view> <width> <samples>
import os
HERE=os.path.dirname(os.path.abspath(__file__)); s_=open(HERE+'/styles.py').read().rpartition("if __name__=='__main__':")[0]; s_=s_.replace("exec(src)","src=src.replace(\"def wells(p,y,tint='dark'):\",\"def wells(p,y,tint='dark'):\\n    if p.get('nowell'): return\"); exec(src)",1); exec(s_)
ID=lambda v:v
def ap(name,h,wear=.3,metal=0.,rough=.36,dust=.7):
    """Rich, hand-finished paint: varied tone, bright worn edges, a little rust, dust low down."""
    q=graph(name); bv=q.bevel(.016); c=hexc(h); n=q.nz(1.6,6,.6); base=q.mix(q.r(n,.3,.7),tuple(x*.72 for x in c),tuple(min(1,x*1.18+.008) for x in c)); base=q.mix(q.r(q.nz(24,5,.7,(1,1,.12)),.5,.85,0,.30),base,tuple(x*.35 for x in c))
    e=q.mth('MULTIPLY',q.edge(bv,.99,.92),q.r(q.nz(8,5),.36,.58)); base=q.mix(e,base,(.38,.30,.22) if not metal else (.85,.75,.6)); ru=q.r(q.nz(4.4,11,.74),.70-.12*wear,.735-.12*wear); base=q.mix(ru,base,q.mix(q.r(q.nz(20,6),.35,.65),(.09,.032,.014),(.25,.10,.035)))
    d=q.mth('MULTIPLY',q.r(q.z,1.0,.25),q.r(q.nz(5,8,.7),.30,.72,0,dust)); col=q.mix(d,base,(.25,.165,.09)); ro=q.mth('MAXIMUM',q.r(ru,0,1,rough,.9),q.r(d,0,1,0,.95)); return q.put(col=col,rough=ro,metal=q.mth('MULTIPLY',q.r(q.mth('MAXIMUM',ru,d),0,1,1,.1),metal),coat=0 if metal else q.r(d,0,.5,.45,0),n=q.bump(q.nz(18,6,.7),.10,.006,bv))
def aw(name,h,axis=1):
    q=graph(name); sc=[6,6,6]; sc[axis]=.5; f=q.nz(2.6,9,.68,tuple(sc),.6); c=hexc(h); return q.put(col=q.mix(q.r(q.nz(1.4,4),.35,.7,0,.35),q.mix(q.r(f,.30,.66),tuple(min(1,x*1.15) for x in c),tuple(x*.30 for x in c)),(.20,.17,.13)),rough=.8,n=q.bump(f,.55,.012,q.bevel(.01)))
def base_mats():
    STYLE.update(bevel=.014,flat=False,wear=.25,gloss=.6); WARP[0]=ID
    ap('iron','3A3836',.25,.85,.5); ap('steel','77777A',.2,.9,.38); ap('chrome','D9D6CC',.12,1.,.16,.45); ap('brass','D29A35',.0,1.,.22,.4); ap('black','211F20',.2,0,.5); ap('dark','151414',0,0,.8)
    q=graph('rubber'); d=q.r(q.nz(8,8,.7),.40,.66,0,.75); q.put(col=q.mix(d,(.022,.021,.02),(.20,.135,.08)),rough=.92,n=q.bump(q.nz(30,5),.35,.01)); aw('wood','B9763A'); aw('woodz','A9682F',2); aw('woodx','B9763A',0)
    ap('white','EFE3C4',.15); ap('red','C22016',0); mat('lamp',(1,.86,.55),.08,coat=1.,emit=.35); mat('glass',(.70,.80,.78),.02,alpha=.3); q=graph('seat'); q.put(col=q.mix(q.r(q.nz(5,6),.35,.65),(.30,.12,.05),(.15,.055,.025)),rough=.5,n=q.bump(q.nz(40,4),.25,.006))
    q=graph('canvas'); w=q.nz(90,2,.5); q.put(col=q.mix(q.r(q.nz(2.2,7,.65),.3,.7),(.40,.34,.20),(.24,.21,.12)),rough=.95,n=q.bump(w,.3,.004,q.bump(q.nz(3.5,4),.5,.05)))
    q=graph('bark'); f=q.nz(5,10,.7,(3,.4,3),.4); q.put(col=q.mix(q.r(f,.32,.66),(.05,.028,.016),(.27,.165,.095)),rough=.95,n=q.bump(f,1.,.07)); q=graph('end'); q.put(col=q.mix(q.r(q.nz(12,7),.3,.7),(.78,.52,.26),(.52,.31,.14)),rough=.8,n=q.bump(q.nz(50,4),.3,.004))
def F(o,m,bev=0,ang=35): return fin(o,m,0,False,bev=bev,ang=ang)
def bxm(c,s,m,bev=.008,rot=None): return F(bx(c,s,rot),m,min(bev,min(s)*.45))
def T(pts,r,m,seg=10,fr=0,closed=False): return F(tube(fillet(pts,fr,6) if fr else pts,r,seg,closed),m,ang=60)
def rv(a,b,n,d,m='iron',r=.017):
    for i in range(n): F(lathe([(r,-.003),(r*.8,r*.5),(0,r*.8)],V(a).lerp(V(b),i/max(1,n-1)),d,8),m,ang=60)
def lampy(c,r,shell,d=(0,-1,0),deep=1.): c=V(c); dv=V(d).normalized(); F(lathe([(0,r*1.25*deep),(r*.55,r*1.12*deep),(r*.95,r*.45*deep),(r*1.06,0),(r*1.06,-r*.16),(r*.93,-r*.16),(r*.93,-r*.02)],c,-dv,36),shell,ang=50); F(lathe([(r*.93,.0),(r*.6,r*.10),(0,r*.15)],c+dv*r*.03,dv,32),'lamp',ang=60)
def spokew(c,s,r,w,m,n=12,tyre=.07,hub='brass',rm=None,sw=.045):
    c=V(c); d=(s,0,0); F(lathe([(r-tyre,-w/2),(r-.015,-w/2),(r,-w*.3),(r,w*.3),(r-.015,w/2),(r-tyre,w/2)],c,d,64,True),'rubber'); F(lathe([(r-tyre-.06,-w*.42),(r-tyre,-w*.42),(r-tyre,w*.42),(r-tyre-.06,w*.42)],c,d,64,True),rm or m)
    for i in range(n): a=2*pi*i/n; u=V((0,math.cos(a),math.sin(a))); F(tube([c+u*.07,c+u*(r*.45),c+u*(r-tyre-.04)],[sw*.8,sw*.62,sw*.72],8),m)
    F(lathe([(.13,-w*.45),(.13,w*.35),(.09,w*.55),(.09,w*.85),(.07,w*1.0),(0,w*1.0)],c,d,24),hub); [F(lathe([(.014,0),(.014,.02)],c+V((s*w*.36,math.cos(a)*.105,math.sin(a)*.105)),d,6),'iron') for a in[i*pi/4 for i in range(8)]]
def logs3(y0,y1,z,hw,r,rows=(3,2)): pile(y0,y1,z,hw,r,'bark','end',rows,30,.08)
def stakebed(y0,y1,hw,z,h,m='wood',post='iron',rows=3,ny=4):
    n=9; [bxm((-hw+(i+.5)*2*hw/n,(y0+y1)/2,z),(2*hw/n-.012,y1-y0,.045),'wood') for i in range(n)]; [bxm((0,y0+(y1-y0)*(i+.5)/4,z-.06),(2*hw,.09,.09),'woodx') for i in range(4)]
    for s in(-1,1):
        bxm((s*(hw+.012),(y0+y1)/2,z-.01),(.035,y1-y0+.03,.10),post)
        for i in range(rows): bxm((s*(hw-.03),(y0+y1)/2,z+.10+(h-.08)*(i+.4)/rows),(.035,y1-y0,(h-.08)/rows-.045),m)
        for i in range(ny): y=y0+.10+(y1-y0-.2)*i/(ny-1); bxm((s*(hw+.012),y,z+h/2),(.04,.075,h+.06),'woodz'); [F(lathe([(.016,0),(.012,.012),(0,.015)],(s*(hw+.032),y,z+.10+(h-.08)*(j+.4)/rows),(s,0,0),8),'iron') for j in range(rows)]
    for i in range(rows): bxm((0,y0+.03,z+.10+(h-.08)*(i+.4)/rows),(2*hw-.1,.035,(h-.08)/rows-.045),'woodx')
def rails(y0,y1,z,x=.42,h=.15):
    for s in(-1,1): bxm((s*x,(y0+y1)/2,z),(.07,y1-y0,h),'iron')
    for i in range(6): bxm((0,y0+(y1-y0)*(i+.5)/6,z),(2*x,.08,h*.7),'iron')
def axle(y,z,hw,leaf=.9):
    F(cyl((-hw,y,z),(hw,y,z),.05,16),'iron'); F(lathe([(0,-.17),(.11,-.12),(.16,0),(.11,.12),(0,.17)],(0,y,z),(1,0,0),20),'iron')
    for s in(-1,1): [F(tube([(s*.52,y-leaf*(.5-.07*i),z+.17-.03*i),(s*.52,y,z+.09-.03*i+.02),(s*.52,y+leaf*(.5-.07*i),z+.17-.03*i)],.018,6),'iron') for i in range(4)]
def cab(y0,y1,W,z0,belt,roof,mats,rake=.10,back=.03,**k):
    p=dict(W=W,nose=y0,tail=9,yf=-60,yr=60,wz=.3,ar=.2,sill=z0,chin=z0+.02,belt=belt,hood0=belt-.02,hood1=belt,cowl=y0+.05,cabb=y1,ws=(y0+.03,y0+.03+rake,y1-.05-back,y1-.03),roof=roof,doors=(y0+.20,y1-.12),track=.8,r=.4,tw=.2,round=.04,nowell=1,mats=mats,floor=z0+.08); w=dict(crown=0,tum=.10,nose=0,front=.03,roofc=.03,lowin=.02); w.update(k.pop('warp',{})); p.update(k); bend(p,**w); body(p); return p
def pine_plate(y,z,back): plate(y,z,back,'PINE 1')
# ------------------------------------------------------------------ the designs
def rig():
    """1970s long-nose log hauler: tall chrome nose, stacks, twin rear axles."""
    base_mats(); a=ap('p_a','A3201A',.12); c=ap('p_c','EBD9AE',.12); g=ap('p_g','D8952A',.1); rails(-2.75,3.0,.82)
    p=cab(-1.10,.12,.84,.86,1.72,2.42,[a,c],rake=.08,post=.07,postb=.13,planes=[((0,0,1.36),(0,0,1)),((0,0,1.44),(0,0,1))],paintf=lambda q:1 if 1.36<q.z<1.44 else 0); WARP[0]=ID
    hood=prism(rpoly([(-2.82,1.02),(-2.82,1.68),(-1.06,1.80),(-1.06,1.02)],[.02,.07,.02,.02],6),-.56,.56); cut(hood,[bx((s*.56,-1.35-.09*i,1.42),(.03,.035,.34)) for s in(-1,1) for i in range(6)]+[bx((0,-2,1.8),(.012,2.2,.3))]+[bx((s*.56,-1.95,1.60),(.02,2,.010)) for s in(-1,1)]); fin(hood,[a,c],.12,False,planes=[((0,0,1.36),(0,0,1)),((0,0,1.44),(0,0,1))],paintf=lambda q:1 if 1.36<q.z<1.44 and q.y>-2.8 else 0)
    # radiator shell
    sh=prism(rpoly([(-2.98,.90),(-2.98,1.80),(-2.80,1.80),(-2.80,.90)],[.03,.05,.02,.02],5),-.62,.62); cut(sh,[bx((0,-2.98,1.33),(1.04,.12,.74))]); F(sh,'chrome',.012); bxm((0,-2.93,1.33),(1.05,.02,.75),'dark'); [bxm((-.48+.064*i,-2.955,1.33),(.022,.035,.74),'chrome',.004) for i in range(16)]; bxm((0,-2.985,1.72),(.26,.03,.06),g); text('PINE','dark',(0,-3.003,1.72),.055); T([(0,-2.90,1.80),(0,-2.88,1.92),(0,-2.80,1.90)],.018,'chrome')
    # flat-topped fenders, lamps on brackets, deep bumper
    for s in(-1,1):
        vs=[];P=fillet([(0,-2.88,.62),(0,-2.76,1.06),(0,-2.10,1.16),(0,-1.52,1.04),(0,-1.18,.62)],.34,9); n=len(P); X=[.52,1.02,1.10,1.10]; Z=[0,0,-.03,-.10]
        for q in P: vs+=[(s*x,q.y,q.z+z) for x,z in zip(X,Z)]
        fin(obj('fd',vs,[(i*4+j,i*4+j+1,i*4+j+5,i*4+j+4) for i in range(n-1) for j in range(3)]),a,0,False,thick=.022,ang=50); T([V((s*1.105,q.y,q.z-.10)) for q in P],.013,'chrome',8)
        T([(s*.60,-2.70,1.12),(s*.86,-2.74,1.26)],.02,'iron'); [ (F(bx((s*(.79+.19*j),-2.80,1.36),(.19,.16,.20)),'chrome',.03),F(lathe([(.075,0),(.05,.012),(0,.018)],(s*(.79+.19*j),-2.882,1.36),(0,-1,0),24),'lamp')) for j in(0,1)]; F(lathe([(.045,-.03),(.045,.02),(0,.04)],(s*1.0,-2.45,1.17),(0,-1,.2),16),'red' if 0 else ap('amb','F08A18',0) if s<0 else 'amb')
        # air cleaner, stack, tank, steps
        F(lathe([(.10,0),(.17,.03),(.17,.42),(.13,.48),(.13,.56),(.19,.58),(.19,.66),(0,.72)],(s*.74,-1.30,1.42),(0,0,1),32),'chrome'); T([(s*.98,.30,.95),(s*.98,.30,3.05),(s*1.0,.42,3.18)],.062,'chrome',18,.12); F(lathe([(.085,0),(.095,.02),(.095,.98),(.085,1.0)],(s*.98,.30,1.45),(0,0,1),24,True),'steel'); [F(bx((s*1.02+s*.055*0,.215,1.56+.10*i),(.10,.03,.035)),'dark') for i in range(9)]
        F(lathe([(0,0),(.27,0),(.29,.03),(.29,.97),(.27,1.0),(0,1.0)],(s*.86,-.95,.66),(0,1,0),40),'chrome'); [F(lathe([(.293,-.03),(.303,-.03),(.303,.03),(.293,.03)],(s*.86,y,.66),(0,1,0),40,True),'iron') for y in(-.70,-.20)]; bxm((s*1.02,-.45,.93),(.24,.62,.03),'steel'); handle(p,s,'chrome',.16)
        T([(s*.84,-.95,1.90),(s*1.10,-1.02,1.92),(s*1.10,-1.02,2.30),(s*.84,-.95,2.32)],.012,'chrome',8,.04); F(bx((s*1.10,-1.03,2.11),(.16,.05,.36)),'chrome',.02); bxm((s*1.02,-1.30,.40),(.02,.02,.02),'dark')
    bumper('chrome',-3.10,.62,.34,1.12,-1,.12,.05); [bxm((s*.36,-3.165,.62),(.10,.02,.10),'dark') for s in(-1,1)]; bxm((0,-1.16,2.38),(1.66,.26,.025),a,rot=('X',.35)); [F(lathe([(.045,0),(.04,.04),(.0,.055)],(x,-.90,2.44),(0,0,1),16),'amb') for x in(-.5,-.25,0,.25,.5)]
    for s in(-1,1): wheel((s*.90,-2.10,.50),s,.50,.27,'white',cap='chrome',tyre='road',ri=.56)
    for y in(1.35,2.42):
        axle(y,.50,.95); 
        for s in(-1,1): wheel((s*.98,y,.50),s,.50,.26,a,cap='chrome',tyre='mud',ri=.56); wheel((s*.68,y,.50),s,.50,.24,'dark',cap=None,ri=.56)
        bxm((0,y,1.02),(2.2,.16,.18),'iron'); [ (bxm((s*1.05,y,1.55),(.10,.10,1.0),g),T([(s*1.05,y,1.95),(s*.98,y,2.02)],.02,'iron')) for s in(-1,1)]
    axle(-2.10,.50,.85); logs3(.62,3.35,1.11,1.0,.31,(3,2)); [T([(-1.0,y,1.75),(-.62,y,2.02),(-.30,y,2.27),(.30,y,2.27),(.62,y,2.02),(1.0,y,1.75)],.018,'steel',8,.18) for y in()]
    [bxm((s*.55,3.02,.80),(.14,.04,.14),'red',.02) for s in(-1,1)]; bxm((0,3.0,.80),(1.4,.05,.18),'iron')
def army():
    """Army-surplus carrier: slab fenders, barred nose, canvas roof."""
    base_mats(); o_=ap('p_o','6B6B34',.38); d_=ap('p_d','4F5229',.3); rails(-2.3,2.5,.80); 
    hood=prism(rpoly([(-2.10,.95),(-2.10,1.46),(-2.0,1.52),(-.72,1.60),(-.72,.95)],[.01,.04,.06,.01,.01],5),-.52,.52); cut(hood,[bx((0,-1.4,1.58),(.012,1.4,.3))]+[bx((s*.52,-1.0-.10*i,1.34),(.03,.045,.20)) for s in(-1,1) for i in range(6)]); F(hood,o_,.01)
    bxm((0,-2.14,1.18),(1.10,.03,.64),'dark'); [bxm((-.50+.111*i,-2.18,1.20),(.034,.05,.68),o_,.01) for i in range(10)]; [bxm((0,-2.18,z),(1.12,.055,.05),o_,.012) for z in(.88,1.53)]
    for s in(-1,1):
        fp=[(-2.30,.86),(-2.12,1.16),(-1.02,1.16),(-.62,.74),(-.62,.70),(-1.04,1.125),(-2.10,1.125),(-2.27,.84)]; F(prism(fp,s*.52,s*1.02) if s>0 else prism(fp,-1.02,-.52),o_,.006); F(prism([(-2.30,.86),(-2.12,1.16),(-1.02,1.16),(-.62,.74),(-.68,.72),(-1.05,1.09),(-2.09,1.09),(-2.24,.84)],s*1.0,s*1.025),o_,.004)
        lampy((s*.77,-2.12,1.32),.12,d_,deep=.9); T([(s*.60,-2.10,1.16),(s*.60,-2.32,1.16),(s*.60,-2.32,1.50),(s*.94,-2.32,1.50),(s*.94,-2.32,1.16),(s*.94,-2.10,1.16)],.014,'iron',8,.05); T([(s*.77,-2.32,1.16),(s*.77,-2.32,1.50)],.010,'iron',8)
        # tub sides with a dipped doorway
        F(prism(rpoly([(-.74,.84),(-.74,1.56),(-.52,1.56),(-.40,1.12),(.02,1.12),(.14,1.56),(.42,1.56),(.42,.84)],[.02,.05,.10,.10,.10,.10,.05,.02],6),s*.84-.02,s*.84+.02),o_,.006); bxm((s*.95,-.16,.72),(.24,.88,.04),'iron'); rv((s*.865,-.68,.90),(s*.865,.36,.90),9,(s,0,0),d_)
        T([(s*.80,-.70,1.56),(s*.80,-.62,2.10)],.024,o_); T([(s*.80,.38,1.56),(s*.80,.36,2.14)],.022,o_)
        F(bx((s*.98,.55,1.12),(.18,.34,.46)),d_,.03); T([(s*.98,.45,1.36),(s*.98,.45,1.41),(s*.98,.65,1.41),(s*.98,.65,1.36)],.012,d_,8,.02); bxm((s*.98,.55,.86),(.22,.40,.04),'iron'); bxm((s*.98,.55,1.12),(.19,.02,.47),'seat',.004)
        T([(s*.86,-.68,1.60),(s*1.10,-.74,1.72)],.010,'iron'); F(lathe([(.09,0),(.09,.015),(0,.03)],(s*1.12,-.74,1.78),(0,-1,0),24),o_)
    bxm((0,.42,1.20),(1.66,.04,.72),o_); bxm((0,-.72,1.30),(1.64,.05,.50),o_); bxm((0,-.15,.88),(1.6,1.1,.04),'iron')
    for z in(1.60,2.08): bxm((0,-.70+.08*(z-1.6)/.48,z),(1.64,.05,.05),o_)
    for x in(-.80,0,.80): bxm((x,-.66,1.84),(.05,.05,.50),o_,rot=('X',-.16))
    for s in(-1,1): bxm((s*.40,-.66,1.84),(.74,.008,.44),'glass',0,('X',-.16))
    # canvas roof with a sag
    vs=[];nx,ny=14,10
    for i in range(nx+1):
        for j in range(ny+1): u=-1+2*i/nx; t=j/ny; vs.append((u*.88,-.72+1.22*t,2.13+.07*(1-abs(u)**4)-.03*math.sin(t*pi)*(1-u*u)-(.16 if abs(u)>.99 else 0)))
    fin(obj('cv',vs,[(i*(ny+1)+j,i*(ny+1)+j+1,(i+1)*(ny+1)+j+1,(i+1)*(ny+1)+j) for i in range(nx) for j in range(ny)]),'canvas',0,False,thick=.02,ang=60); bxm((0,.44,1.88),(1.62,.02,.52),'canvas'); bxm((0,.455,1.90),(.60,.012,.24),'glass',0)
    [ (F(bx((x,.08,1.10),(.52,.46,.14)),'seat',.05),F(bx((x,.30,1.36),(.52,.12,.48)),'seat',.05)) for x in(-.38,.38)]; T([V((-.38,-.34,1.50))+V((math.cos(a)*.20,math.sin(a)*.09,math.sin(a)*.18)) for a in[2*pi*i/32 for i in range(32)]],.014,'black',8,0,True); T([(-.38,-.34,1.50),(-.38,-.66,1.30)],.02,'iron')
    # box, hoops and rolled cover
    y0,y1=.78,2.62; bxm((0,(y0+y1)/2,1.0),(1.84,y1-y0,.06),o_); n=8; [bxm((-.80+.229*i,(y0+y1)/2,1.045),(.215,y1-y0-.04,.03),'wood') for i in range(n)]
    for s in(-1,1): b=bx((s*.91,(y0+y1)/2,1.26),(.045,y1-y0,.50)); cut(b,[bx((s*.94,y0+(y1-y0)*(i+.5)/5,1.26),(.03,.27,.34)) for i in range(5)]); F(b,o_,.006); [bxm((s*.90,(y0+y1)/2,1.60+.13*i),(.035,y1-y0,.09),'wood') for i in(0,1)]; [bxm((s*.935,y0+.12+(y1-y0-.24)*i/3,1.58),(.03,.06,.36),'iron') for i in range(4)]
    bxm((0,y0+.02,1.32),(1.8,.045,.62),o_); b=bx((0,y1,1.26),(1.84,.045,.50)); cut(b,[bx((x,y1+.03,1.26),(.46,.03,.32)) for x in(-.58,0,.58)]); F(b,o_,.006); text('PINE 07','white',(0,y1+.012,1.26),.16,True,.003)
    for y in(y0+.12,): T([(-.90,y,1.5),(-.90,y,2.10),(-.60,y,2.34),(.60,y,2.34),(.90,y,2.10),(.90,y,1.5)],.022,'iron',10,.30)
    F(tube([(-.86,y0+.0,1.76),(.86,y0+.0,1.76)],.12,24),'canvas'); [T([V((x,y0+.0+math.cos(a)*.125,1.76+math.sin(a)*.125)) for a in[2*pi*j/20 for j in range(20)]],.012,'seat',6,0,True) for x in(-.6,0,.6)]
    logs3(1.05,2.95,1.06,.8,.24,(3,2)); bxm((0,-2.42,.80),(1.96,.10,.20),'iron',.01); [T([(s*.60,-2.44,.90),(s*.60,-2.50,.96),(s*.60,-2.44,1.02)],.02,'iron') for s in(-1,1)]; F(cyl((-.24,-2.52,.96),(.24,-2.52,.96),.075,24),'steel'); [F(cyl((s*.26,-2.52,.96),(s*.29,-2.52,.96),.12,24),d_) for s in(-1,1)]; bxm((.40,-2.52,.96),(.18,.18,.18),d_,.03); text('07 PINE','white',(.0,-2.475,.80),.10,False,.002)
    for y in(-1.56,1.70): axle(y,.50,.9); [wheel((s*.90,y,.50),s,.50,.29,d_,tyre='mud',ri=.50,cap='hub') for s in(-1,1)]
    [bxm((s*.80,2.66,.86),(.10,.04,.10),'red',.02) for s in(-1,1)]; T([(.78,-1.0,1.36),(.78,-1.0,1.36)],.01,'iron') if 0 else None; bxm((.0,-1.35,1.60),(.10,.9,.03),'woodz') if 0 else None; F(tube([(-.40,-1.95,1.60),(-.40,-.85,1.64)],.022,10),'wood'); bxm((-.40,-1.98,1.60),(.24,.05,.05),'steel',.01)
def snub():
    """1950s snub-nose: round cab over the engine, fat fenders, waterfall grille."""
    base_mats(); a=ap('p_a','1F5A4C',.2); c=ap('p_c','EDDDB4',.12); rails(-1.8,2.75,.72)
    p=cab(-1.92,-.36,.84,.62,1.52,2.32,[a,c],rake=.30,back=.05,round=.30,wr=.10,post=.10,postb=.15,head=.14,wscurve=.10,doors=(-1.42,-.52),planes=[((0,0,1.38),(0,0,1))],paintf=lambda q:0,paintc=lambda q:1 if q.z>2.17 else 0,planesc=[((0,0,2.17),(0,0,1))],warp=dict(crown=.10,tum=.16,nose=.30,front=.34,roofc=.12,lowin=.10,barrel=.07)); w=WARP[0]
    bxm_=lambda *k,**q:None
    for i in range(-5,6): # bars fall down the nose
        x=i*.075; h=.50-.035*abs(i); P=[w(V((x,-1.925,z))) for z in[.74+h*1.2*j/8 for j in range(9)]]; T(P,.019,'chrome',8)
    P=[w(V((.47*math.sin(t),-1.93,.98-.36*math.cos(t)))) for t in[2*pi*i/40 for i in range(40)]]; T(P,.026,'chrome',8,0,True); T([w(V((x,-1.935,1.44))) for x in[-.55+.11*i for i in range(11)]],.018,'chrome',8); T([w(V((0,-1.93,z))) for z in(1.36,1.44,1.51)],.022,'chrome')
    WARP[0]=ID
    for s in(-1,1):
        pontoon(a,s,.54,.52,-1.20,.44,.49,.30,a0=-.02,a1=pi+.20,tail=.12); pontoon(a,s,.72,.40,1.60,.44,.50,.17,a0=-.18,a1=pi+.18,tail=.2); lampy((s*.80,-1.98,1.02),.145,a,deep=2.); F(lathe([(.148,-.02),(.165,-.02),(.165,.03),(.148,.03)],(s*.80,-1.99,1.02),(0,-1,0),40,True),'chrome'); F(lathe([(.045,0),(.035,.02),(0,.03)],(s*.92,-1.93,.76),(0,-1,0),18),ap('amb','F08A18',0) if s<0 else 'amb')
        bxm((s*.92,.18,.56),(.30,1.75,.045),a,.02); [bxm((s*(.82+.05*i),.18,.588),(.022,1.6,.012),'rubber') for i in range(5)]; T([(s*.80,-1.46,1.62),(s*1.06,-1.60,1.68),(s*1.10,-1.60,1.86)],.011,'chrome',8,.05); F(lathe([(0,.03),(.06,.02),(.095,-.012),(0,-.012)],(s*1.10,-1.60,1.92),(0,-1,0),28),'chrome'); F(lathe([(.07,0),(.06,.03),(0,.04)],(s*.90,2.16,.80),(0,1,0),20),'red')
        bxm((s*.875,-.66,1.40),(.03,.17,.03),'chrome',.01)
    # split screen, visor
    p0,p1=w(V((0,-1.90,1.53))),w(V((0,-1.62,2.19))); T([p0+V((0,-.01,0)),p1+V((0,-.01,0))],.022,a)
    vs=[]; n=16
    for i in range(n+1): u=-1+2*i/n; q=w(V((u*.80,-1.62,2.22))); vs+=[q+V((0,.02,0)),q+V((0,-.20*(1-.35*u*u),-.05))]
    fin(obj('vis',vs,[(2*i,2*i+1,2*i+3,2*i+2) for i in range(n)]),c,0,False,thick=.018,ang=60)
    [F(lathe([(.04,0),(.035,.05),(0,.07)],(x,-1.32+.1*abs(x),2.43-.06*abs(x)),(0,0,1),16),'amb') for x in(-.36,0,.36)]
    [bxm((s*.42,-2.0,.56),(.07,.42,.08),'iron') for s in(-1,1)]; bumper('chrome',-2.20,.56,.18,1.0,-1,.26,.06); [F(lathe([(.05,-.12),(.06,0),(.05,.12),(0,.13)],(s*.45,-2.28,.58),(0,0,1),16),'chrome') for s in(-1,1)]; pine_plate(-2.27,.56,False)
    stakebed(-.20,2.70,.94,1.02,.62); logs3(.02,2.95,1.05,.82,.27,(3,2)); bxm((0,2.70,.92),(1.88,.05,.12),'iron'); pine_plate(2.735,.92,True); bxm((0,.9,.86),(1.1,3.2,.16),'iron')
    for y in(-1.20,1.60): axle(y,.44,.9)
    for s in(-1,1): wheel((s*.86,-1.20,.44),s,.44,.24,c,cap='chrome',ri=.56); wheel((s*.92,1.60,.44),s,.44,.26,c,cap='chrome',ri=.56)
def wagon():
    """The first motor wagons: open bench, brass radiator, wooden wheels, chain drive."""
    base_mats(); a=ap('p_a','27406B',.2); r_=ap('p_r','A92B1C',.15); aw('woodd','7A431F'); [bxm((s*.40,.2,.86),(.10,5.0,.17),'woodd',.012) for s in(-1,1)]; [bxm((0,y,.86),(.8,.10,.12),'woodx') for y in(-2.0,-1.1,-.2,.8,1.8,2.6)]
    h=prism(rpoly([(-2.12,.96),(-2.12,1.50),(-1.22,1.62),(-1.22,.96)],[.01,.02,.02,.01]),-.36,.36); cut(h,[bx((s*.36,-1.42-.09*i,1.22),(.03,.03,.28)) for s in(-1,1) for i in range(7)]); F(h,a,.05); [T([(-.37,y,1.0),(-.37,y,1.47+.12*(y+2.12)/.9),(.37,y,1.47+.12*(y+2.12)/.9),(.37,y,1.0)],.012,'brass',8,.05) for y in(-2.06,-1.28)]
    sh=prism(rpoly([(-2.26,.92),(-2.26,1.62),(-2.12,1.62),(-2.12,.92)],[.02,.03,.02,.02]),-.43,.43); cut(sh,[bx((0,-2.26,1.24),(.70,.12,.52))]); F(sh,'brass',.03); bxm((0,-2.21,1.24),(.71,.02,.53),'dark'); [bxm((-.33+.0367*i,-2.235,1.24),(.010,.03,.52),'brass',0) for i in range(19)]; [bxm((0,-2.232,1.0+.045*i),(.70,.02,.008),'brass',0) for i in range(12)]; F(lathe([(.06,0),(.06,.05),(.09,.07),(.09,.10),(.03,.13),(.03,.17),(0,.18)],(0,-2.19,1.62),(0,0,1),24),'brass')
    F(tube([(-.30,-2.30,.90),(-.30,-2.44,.70),(-.05,-2.44,.62)],.02,8),'iron') ; T([(0,-2.26,.80),(0,-2.46,.80),(0,-2.46,.62),(0,-2.56,.62)],.018,'iron',8)
    # dashboard, floor, bench, canopy
    bxm((0,-1.16,1.38),(1.36,.05,.72),'woodx',.012); bxm((0,-1.19,1.74),(1.40,.03,.03),'brass'); bxm((0,-.68,1.02),(1.50,1.02,.05),'woodx'); bxm((0,-.16,1.24),(1.44,.52,.40),a,.02); F(bx((0,-.20,1.50),(1.40,.52,.15)),'seat',.06); F(bx((0,.06,1.80),(1.40,.13,.52),('X',-.14)),'seat',.05); [F(lathe([(.017,0),(.012,.012),(0,.014)],(-.56+.16*i,-.03+.0*j,1.70+.17*j),(0,-1,.1),8),'brass') for i in range(8) for j in(0,1)]
    for s in(-1,1): T([(s*.70,-.42,1.50),(s*.74,-.42,1.74),(s*.74,.04,1.84)],.018,'brass',10,.08); [T([(s*.72,y,z),(s*.72,y,2.60)],.020,'brass') for y,z in((-1.14,1.0),(.20,1.0))]; lampy((s*.60,-2.02,1.36),.135,'brass',deep=1.2); T([(s*.40,-2.0,1.06),(s*.60,-2.0,1.06),(s*.60,-2.0,1.24)],.016,'iron',8,.05); [F(lathe([(.02,-.12),(.065,-.10),(.065,.08),(.075,.09),(.03,.15),(.03,.18),(0,.19)],(s*.78,-1.18,1.52),(0,0,1),18),'brass')]; F(lathe([(.045,0),(.0,.02)],(s*.78,-1.246,1.51),(0,-1,0),16),'lamp')
    bxm((0,-.47,2.63),(1.60,1.62,.05),'canvas',.02); [bxm((s*.80,-.47,2.60),(.03,1.62,.10),'woodd') for s in(-1,1)]; [bxm((0,y,2.60),(1.60,.03,.10),'woodx') for y in(-1.28,.34)]; [F(lathe([(0,-.0),(.035,.02),(0,.05)],(-.76+.095*i,-1.30,2.55),(0,0,-1),8),r_) for i in range(17)]
    c=V((-.34,-.62,1.76)); nrm=V((0,.45,.89)); T([c+V((math.cos(t)*.22,math.sin(t)*.22*.89,-math.sin(t)*.22*.45)) for t in[2*pi*i/36 for i in range(36)]],.017,'woodd',10,0,True); [T([c,c+V((math.cos(t)*.21,math.sin(t)*.21*.89,-math.sin(t)*.21*.45))],.010,'brass',8) for t in(.5,2.6,4.7)]; T([c,(-.34,-.98,1.05)],.02,'brass'); T([(-.76,-.30,1.0),(-.80,-.46,1.62)],.014,'iron'); F(lathe([(0,0),(.028,.03),(0,.06)],(-.80,-.46,1.60),(0,-.2,1),12),'brass'); T([(.76,-1.0,1.55),(.86,-1.1,1.62),(.86,-1.42,1.62)],.014,'brass',8,.05); F(lathe([(.012,0),(.03,.12),(.085,.22)],(.86,-1.42,1.62),(0,-1,0),24),'brass'); F(lathe([(0,0),(.05,.03),(.06,.08),(0,.13)],(.76,-.96,1.55),(0,.6,.2),14),'black')
    # wheels, thin mudguards, chain
    for s in(-1,1):
        spokew((s*.80,-1.66,.50),s,.50,.12,r_,12,rm=r_); spokew((s*.90,1.62,.60),s,.60,.18,r_,14,rm=r_,sw=.052)
        for y,z,r in((-1.66,.50,.58),(1.62,.60,.68)): x=.80 if y<0 else .90; w_=.13 if y<0 else .17; vs=[]; n=22; [vs.extend([(s*(x-w_),y-math.cos(t)*r,z+math.sin(t)*r),(s*(x+w_),y-math.cos(t)*r,z+math.sin(t)*r)]) for t in[.35+(pi-.55)*i/n for i in range(n+1)]]; fin(obj('mg',vs,[(2*i,2*i+1,2*i+3,2*i+2) for i in range(n)]),a if y<0 else 'iron',0,False,thick=.018,ang=60)
        F(lathe([(.10,-.015),(.26,-.015),(.26,.015),(.10,.015)],(s*.74,1.62,.60),(s,0,0),40,True),'iron'); F(lathe([(0,-.02),(.11,-.02),(.11,.02),(0,.02)],(s*.74,.32,.78),(s,0,0),24),'iron'); n=30
        for sg in(-1,1):
            for i in range(n): t=i/(n-1); bxm((s*.74,.32+1.30*t,(.78+sg*.115)*(1-t)+(.60+sg*.265)*t-.03*math.sin(pi*t)*(1 if sg<0 else .3)),(.030 if i%2 else .042,.040,.022),'steel',.004)
        bxm((s*.74,-.68,.70),(.22,.62,.035),'woodd'); [T([(s*.60,y,.90),(s*.74,y,.71)],.012,'iron') for y in(-.9,-.45)]
        T([(s*.50,-2.05,.80),(s*.50,-1.66,.62),(s*.50,-1.27,.80)],.022,'iron'); T([(s*.50,1.15,.82),(s*.50,1.62,.70),(s*.50,2.09,.82)],.026,'iron')
    F(cyl((-.8,-1.66,.50),(.8,-1.66,.50),.04,14),'iron'); F(cyl((-.9,1.62,.60),(.9,1.62,.60),.045,14),'iron'); F(lathe([(0,0),(.17,.02),(.17,.62),(0,.64)],(.0,.35,.62),(0,1,0),28),'brass'); stakebed(.36,2.90,.88,1.30,.52,rows=2); logs3(.58,3.15,1.33,.76,.25,(3,2)); [bxm((s*.40,1.6,1.08),(.12,2.5,.26),'woodd',.012) for s in(-1,1)]; lampy((.60,2.92,.98),.055,'brass',(0,1,0))
def buggy():
    """Backwoods crawler: a tube frame, big tyres, engine out in the open."""
    base_mats(); o_=ap('p_o','D9551A',.15); y_=ap('p_y','E4B32C',.12); R_=.036; tb=lambda P,r=R_,fr=.14,m=o_: T(P,r,m,14,fr)
    for s in(-1,1):
        tb([(s*.36,-2.12,.80),(s*.50,-1.0,.72),(s*.72,-.55,.72),(s*.72,.72,.72),(s*.52,1.2,.86),(s*.52,2.35,.98)]); tb([(s*.36,-2.12,1.16),(s*.50,-1.05,1.26),(s*.74,-.62,1.34),(s*.64,-.22,2.10),(s*.64,.62,2.14),(s*.74,.98,1.40),(s*.52,1.25,1.16)],fr=.18); tb([(s*.74,-.62,1.34),(s*.76,.98,1.40)]); tb([(s*.72,-.55,.72),(s*.74,-.62,1.34)]); tb([(s*.72,.72,.72),(s*.64,.62,2.14)]); tb([(s*.36,-2.12,.80),(s*.36,-2.12,1.16)]); tb([(s*.72,-.50,.74),(s*.74,.66,1.38)],.026); tb([(s*.36,-1.55,.78),(s*.48,-1.15,1.24)],.026); tb([(s*.64,.62,2.10),(s*.52,2.25,1.04)],.030); tb([(s*.40,-1.75,1.20),(s*.74,-.62,1.34)],.022)
    for P in([(-.36,-2.12,1.16),(.36,-2.12,1.16)],[(-.36,-2.12,.80),(.36,-2.12,.80)],[(-.64,-.22,2.10),(.64,-.22,2.10)],[(-.64,.62,2.14),(.64,.62,2.14)],[(-.74,-.62,1.34),(.74,-.62,1.34)],[(-.72,.72,.72),(.72,.72,.72)],[(-.72,-.55,.72),(.72,-.55,.72)],[(-.64,-.22,2.10),(.64,.62,2.14)],[(-.64,.62,2.10),(.72,.72,.80)]): tb(P,fr=0)
    bxm((0,.20,2.165),(1.24,.86,.018),y_,.004,('X',.045)); rv((-.58,-.18,2.165),(-.58,.58,2.20),6,(0,0,1)); rv((.58,-.18,2.165),(.58,.58,2.20),6,(0,0,1)); bxm((0,.08,.73),(1.40,1.24,.02),'steel'); bxm((0,-.72,1.14),(1.30,.02,.40),y_,.004,('X',-.10)); bxm((0,-.60,1.36),(1.2,.18,.05),'black',.02); [F(lathe([(.055,0),(.055,.03),(.045,.03),(0,.022)],(-.40+.13*i,-.52,1.40),(0,.8,.5),20),'chrome') for i in range(3)]
    for x in(-.34,.34): F(bx((x,.10,.90),(.50,.50,.16)),'seat',.06); F(bx((x,.36,1.28),(.48,.14,.74),('X',-.18)),'seat',.06); F(bx((x,.44,1.70),(.28,.11,.18),('X',-.18)),'seat',.04); [bxm((x+e*.10,.275,1.30),(.045,.012,.66),'red' ,.003,('X',-.18)) for e in(-1,1)]
    T([V((-.34,-.30,1.42))+V((math.cos(a)*.18,math.sin(a)*.09,math.sin(a)*.155)) for a in[2*pi*i/32 for i in range(32)]],.017,'black',8,0,True); T([(-.34,-.30,1.42),(-.34,-.62,1.26)],.018,'steel')
    # V-eight in the nose
    bxm((0,-1.45,.98),(.34,.72,.34),'iron',.03); F(cyl((0,-1.86,.96),(0,-1.80,.96),.15,28),'steel'); bxm((0,-1.45,.76),(.30,.62,.14),'steel',.04)
    for s in(-1,1):
        o=bx((0,0,0),(.17,.66,.24)); o.data.transform(Matrix.Translation((s*.20,-1.45,1.17))@Matrix.Rotation(s*.75,4,'Y')); F(o,'iron',.015); o=bx((0,0,0),(.19,.66,.075)); o.data.transform(Matrix.Translation((s*.305,-1.45,1.275))@Matrix.Rotation(s*.75,4,'Y')); F(o,y_,.03)
        for i in range(4): y=-1.70+.165*i; T([(s*.32,y,1.10),(s*.50,y,1.12),(s*.60,y+.06,1.0),(s*.60,-.92,.86)],.028,'chrome',10,.10)
        T([(s*.60,-1.0,.86),(s*.80,-.75,.62),(s*.82,.70,.62),(s*.92,.86,.64)],.048,'chrome',14,.12)
    bxm((0,-1.45,1.28),(.26,.52,.08),'steel',.02); F(lathe([(.09,0),(.09,.10),(.20,.12),(.20,.20),(.05,.22),(0,.24)],(0,-1.45,1.31),(0,0,1),36),'chrome'); F(lathe([(.202,.125),(.206,.125),(.206,.195),(.202,.195)],(0,-1.45,1.31),(0,0,1),36,True),o_); bxm((0,-2.02,1.00),(.62,.07,.40),'black',.01); [bxm((0,-2.06,.84+.032*i),(.58,.01,.010),'steel',0) for i in range(11)]; T([(-.10,-1.88,1.10),(-.14,-1.98,1.18)],.03,'rubber'); F(lathe([(.03,0),(.16,.0),(.16,.012),(.03,.012)],(0,-1.93,.99),(0,-1,0),28),'dark')
    # long arms, coils, tyres
    for y,yb in((-1.62,-.55),(1.62,.72)):
        F(cyl((-.95,y,.58),(.95,y,.58),.055,16),'iron'); F(lathe([(0,-.18),(.12,-.13),(.18,0),(.12,.13),(0,.18)],(.0,y,.58),(1,0,0),22),'iron'); F(lathe([(.12,0),(.13,.05),(.09,.10),(0,.12)],(0,y,.58),(0,1 if y>0 else -1,0),18),y_)
        for s in(-1,1):
            tb([(s*.60,y,.52),(s*.60,yb,.72)],.026); tb([(s*.34,y,.72),(s*.44,yb,.86)],.022); a=V((s*.66,y,.66)); b=V((s*.54,y+(.10 if y<0 else -.10),1.30)); T([a,b],.022,'steel'); T([a.lerp(b,.12),a.lerp(b,.55)],.042,y_,14); N=60; T([a.lerp(b,.18+.70*i/N)+V((math.cos(i*2*pi/9),math.sin(i*2*pi/9),0))*.075 for i in range(N+1)],.013,o_,6)
            wheel((s*1.0,y,.58),s,.58,.40,'black',tyre='mud',ri=.44,cap='hub'); F(lathe([(.262,.20),(.275,.215),(.235,.225),(.225,.205)],(s*1.0,y,.58),(s,0,0),40,True),'steel'); [F(lathe([(.012,0),(.012,.012)],(s*1.217,y+math.cos(t)*.252,.58+math.sin(t)*.252),(s,0,0),6),y_) for t in[2*pi*i/16 for i in range(16)]]
    for x in(-.48,-.24,0,.24,.48): lampy((x,-.27,2.23),.082,'black',deep=.8)
    for s in(-1,1): lampy((s*.36,-2.20,1.02),.115,'black',deep=.7)
    tb([(-.62,-2.18,.84),(-.30,-2.36,.84),(.30,-2.36,.84),(.62,-2.18,.84)],.045); tb([(-.30,-2.34,.84),(-.26,-2.32,1.14),(.26,-2.32,1.14),(.30,-2.34,.84)],.03); bxm((0,-2.38,.84),(.30,.05,.16),y_,.02); F(cyl((-.12,-2.27,.96),(.12,-2.27,.96),.05,20),'steel')
    # a small deck for the load
    stakebed(.98,2.72,.70,1.24,.10,rows=1,ny=2); [ (tb([(s*.66,1.06,1.24),(s*.66,1.06,1.78)],.03,0),tb([(s*.66,2.62,1.24),(s*.66,2.62,1.78)],.03,0)) for s in(-1,1)]; [tb([(s*.52,2.2,.98),(s*.52,2.2,1.2)],.03,0) for s in(-1,1)]; logs3(1.10,2.95,1.28,.6,.205,(3,2)); [T([(-.66,y,1.62),(-.36,y,1.84),(0,y,2.04),(.36,y,1.84),(.66,y,1.62)],.018,'seat',8,.12) for y in()]; bxm((0,2.75,1.16),(1.1,.03,.10),y_); [F(lathe([(.04,0),(.03,.02),(0,.025)],(s*.44,2.765,1.16),(0,1,0),16),'red') for s in(-1,1)]
def coupe():
    """1970s car-truck: low, long bonnet, sloping back, stripes and fat rear tyres."""
    base_mats(); a=ap('p_a','B8341B',.08,0,.22,.5); k=ap('p_k','1B1A1C',.05,0,.3,.4); p=dict(W=.94,nose=-2.55,tail=2.45,yf=-1.60,yr=1.42,wz=.36,ar=.43,sill=.30,chin=.36,belt=.90,hood0=.82,hood1=.90,cowl=-.62,cabb=.62,ws=(-.58,.02,.42,1.10),roof=1.34,doors=(-.52,.52),bed0=.66,bedtop=.94,bedfloor=.55,creases=(.62,),track=.82,r=.355,tw=.27,round=.07,wr=.05,post=.09,postb=.12,head=.07,wscurve=.12,hoodcut=.05,mats=[a,k],rearpost=.10)
    st=lambda c:1 if .09<abs(c.x)<.30 and (c.z>.70) else 0; p['paintf']=lambda c:st(c) if c.y<.5 else 0; p['paintc']=st; pl=[((q,0,0),(1,0,0)) for q in(-.30,-.09,.09,.30)]; p['planes']=pl; p['planesc']=pl
    bend(p,crown=.05,tum=.42,nose=.07,front=.16,roofc=.04,lowin=.09,flare=.03,barrel=.03); w0=WARP[0]
    def hip(v):
        q=w0(v); y=v.y; q.z+=.075*math.exp(-((y-1.35)/.75)**2)*max(0,min(1,(v.z-.45)/.4))*(1 if v.z<1.0 else 0)+.03*math.exp(-((y+1.6)/.6)**2)*max(0,min(1,(v.z-.45)/.4))*(1 if v.z<1. else 0); q.x*=1-.035*math.exp(-((y-.05)/.5)**2)*(1 if v.z<.92 else 0); return q
    WARP[0]=hip; body(p); bedbox(p,paintf=lambda c:0); under(p); N=p['nose']
    # bonnet scoop, slit nose with twin lamps
    F(prism(rpoly([(-1.62,.90),(-1.55,1.0),(-1.05,1.02),(-.80,.92)],[.02,.03,.08,.02]),-.26,.26),k,.03); bxm((0,-1.60,.965),(.44,.03,.055),'dark'); B('dark',(0,N-.004,.68),(1.62,.03,.15)); B('chrome',(0,N-.02,.765),(1.68,.035,.018)); B('chrome',(0,N-.02,.60),(1.68,.035,.018)); [B('steel',(0,N-.014,.63+.026*i),(.72,.02,.007),bev=0) for i in range(5)]
    mir(lambda s:([headlight((s*(.50+.20*i),N-.005,.683),.070,deep=.035) for i in(0,1)],B(ap('amb','F08A18',0) if s<0 else 'amb',(s*.60,N-.01,.42),(.20,.03,.05)),B('chrome',(s*.965,p['doors'][1]-.16,.80),(.02,.15,.02)),mirror(p,s,a,False,.12),B(k,(s*.955,.0,.375),(.012,2.0,.05),bev=.003),[B('red',(s*(.52+.20*i),2.458,.72),(.17,.02,.12)) for i in(0,1)],B('chrome',(s*.62,2.452,.72),(.44,.014,.16)),T([(s*.55,1.9,.30),(s*.62,2.52,.27)],.038,'chrome',14)))
    bumper('chrome',N-.09,.50,.10,.92,-1,.24,.05); bumper('chrome',2.53,.50,.11,.92,1,.20,.05); pine_plate(2.60,.50,True); B(k,(0,2.458,.72),(.74,.012,.14)); text('PINE','chrome',(0,2.468,.72),.10,True)
    for y,r,w in((-1.60,.355,.25),(1.42,.385,.32)):
        for s in(-1,1):
            c=(s*.83,y,r); wheel(c,s,r,w,'dark',ri=.62,cap=None); q=r*.62; [F(prism([(-.045,.05),(.045,.05),(.060,q-.012),(-.060,q-.012)],0,.05),'chrome',.012) for _ in()]
            for i in range(5): t=2*pi*i/5+.3; o=prism([(-.040,.03),(.040,.03),(.058,q-.012),(-.058,q-.012)],-.03,.03); o.data.transform(Matrix.Translation((s*(.83+w*.36),y,r))@Matrix.Rotation(t,4,'X')); F(o,'chrome',.014)
            F(lathe([(q+.004,w*.42),(q+.006,w*.52),(q-.02,w*.50),(q-.03,w*.30)],c,(s,0,0),48),'chrome'); F(lathe([(.065,w*.3),(.06,w*.48),(0,w*.52)],c,(s,0,0),24),'chrome')
    WARP[0]=ID; logs3(1.20,2.85,.60,.74,.215,(3,2))
DES={'rig':rig,'army':army,'snub':snub,'wagon':wagon,'buggy':buggy,'coupe':coupe}
# ------------------------------------------------------------------ one meadow for all of them
def meadow():
    def H(x,y): r=max(0,abs(x)-1.5); return .10*min(1,r)*(1+noise.noise(V((x*.4,y*.4,0))))+.012*noise.noise(V((x*3,y*3,2)))+(.9*min(1,max(0,(math.hypot(x+2,y-2)-11)/14))**1.5*(.5+1.0*noise.noise(V((x*.05,y*.05,5)))))-.012
    q=graph('field'); ax=q.N.new('ShaderNodeMath'); ax.operation='ABSOLUTE'; q.L.new(q.x,ax.inputs[0]); e=q.mth('ADD',ax.outputs[0],q.r(q.nz(2.4,7,.7),.3,.7,-.45,.45)); g=q.mix(q.r(q.nz(.35,6),.35,.65),(.115,.155,.028),(.25,.225,.05)); d=q.mix(q.r(q.nz(3,9,.7),.3,.7),(.34,.205,.095),(.20,.115,.052)); q.put(col=q.mix(q.r(e,1.35,1.75),d,g),rough=.95,n=q.bump(q.nz(9,9,.72),.7,.04)); land(H,q.m,70,240)
    def blades(name,n,rad,h0,h1,cols,keep):
        vs=[];fs=[];co=[]
        for _ in range(n):
            a=RNG.uniform(0,6.283); d=rad*math.sqrt(RNG.random()); cx,cy=d*math.cos(a)-1.5,d*math.sin(a)+1
            if not keep(cx,cy): continue
            c=hexc(RNG.choice(cols))
            for _ in range(7): x,y=cx+RNG.gauss(0,.07),cy+RNG.gauss(0,.07); z=H(x,y)-.01; h=RNG.uniform(h0,h1); t=RNG.uniform(0,6.283); l=h*RNG.uniform(.1,.6); w=.006+.004*(h>.3); s=len(vs); X,Y=-math.sin(t)*w,math.cos(t)*w; vs+=[(x-X,y-Y,z),(x+X,y+Y,z),(x+l*.35*math.cos(t)+X*.7,y+l*.35*math.sin(t)+Y*.7,z+h*.6),(x+l*.35*math.cos(t)-X*.7,y+l*.35*math.sin(t)-Y*.7,z+h*.6),(x+l*math.cos(t),y+l*math.sin(t),z+h)]; fs+=[(s,s+1,s+2,s+3),(s+3,s+2,s+4)]; k=RNG.uniform(.75,1.2); q_=[min(1,v*k) for v in c]; co+=[v for m in(.5,.5,.9,.9,.9,.9,1.2) for v in(q_[0]*m,q_[1]*m,q_[2]*m,1)]
        me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); me.color_attributes.new('Col','FLOAT_COLOR','CORNER').data.foreach_set('color',co); o=bpy.data.objects.new(name,me); COL.objects.link(o); m,N,L,out=nodes(name); at=N.new('ShaderNodeVertexColor'); at.layer_name='Col'; b=N.new('ShaderNodeBsdfDiffuse'); t=N.new('ShaderNodeBsdfTranslucent'); x=N.new('ShaderNodeMixShader'); x.inputs[0].default_value=.4; L.new(at.outputs[0],b.inputs[0]); L.new(at.outputs[0],t.inputs[0]); L.new(b.outputs[0],x.inputs[1]); L.new(t.outputs[0],x.inputs[2]); L.new(x.outputs[0],out.inputs[0]); me.materials.append(m)
    off=lambda x,y:abs(x)>1.55+.35*noise.noise(V((y*1.1,x,3))); near=lambda x,y: not(x>1.2 and abs(y)<8.5)
    blades('gr',17000,17,.07,.22,['5F8F24','76A02E','4E7D1F','8FA83A'],off); blades('gold',2600,17,.30,.62,['D9A441','C98F33','E0B557'],lambda x,y:off(x,y) and near(x,y) and noise.noise(V((x*.35,y*.35,8)))>.12)
    fl=[mat('f%d'%i,hexc(h),.6) for i,h in enumerate(('FFFFFF','F4C92F','9B6BD0'))]
    for _ in range(170):
        x,y=RNG.uniform(-10,5),RNG.uniform(-6,10)
        if off(x,y) and (abs(x)>2.3): z=H(x,y)+RNG.uniform(.14,.26); F(lathe([(.034,0),(.02,.014),(0,.016)],(x,y,z),(RNG.uniform(-.5,.7),-.6,1),7),fl[int(RNG.random()*3)])
    # pines with real boughs, two moulds copied about
    tm=graph('ptrunk'); f=tm.nz(5,8,.7,(3,3,.5)); tm.put(col=tm.mix(tm.r(f,.3,.7),(.07,.04,.022),(.24,.14,.08)),rough=.95,n=tm.bump(f,1,.06))
    def pine(seed,cols):
        g=random.Random(seed); vs=[];fs=[];co=[]; Ht=6.2
        for i in range(620):
            t=g.random()**.8; z=.75+(Ht-.8)*t; L_=(1.75*(1-t)**.85+.10)*g.uniform(.75,1.1); a=g.uniform(0,6.283); u=V((math.cos(a),math.sin(a),0)); s_=V((-u.y,u.x,0)); c=hexc(g.choice(cols)); n=15; P=[u*L_*j/n+V((0,0,z+.10*L_*math.sin(j/n*2)-.42*L_*(j/n)**1.6)) for j in range(n+1)]
            for j in range(1,n):
                w=(.19*L_*(1-j/n)**.7+.03); dd=(P[j+1]-P[j-1])*.5; k=1.25*(.55+.6*j/n)*g.uniform(.8,1.2)
                for e in(-1,1):
                    q=len(vs); vs+=[P[j]-dd*.55,P[j]+dd*.55,P[j]+s_*e*w+dd*1.3-V((0,0,w*.42))]; fs.append((q,q+1,q+2)); co+=[v for _ in range(3) for v in(c[0]*k,c[1]*k,c[2]*k,1)]
        me=bpy.data.meshes.new('pine'); me.from_pydata(vs,[],fs); me.color_attributes.new('Col','FLOAT_COLOR','CORNER').data.foreach_set('color',co); me.materials.append(bpy.data.materials['gr']); return me
    ms=[pine(1,['2F5A2A','3A6B2E','284F2A']),pine(2,['365F2B','44732F','2C5528'])]; au=pine(3,['C8591B','D9772A','B8441A'])
    for i,(x,y,k) in enumerate([s for s in SPOTS[:-1] if math.hypot(s[0],s[1])>9.2]+[(-14,12,1.3),(-20,6,1.4),(-17,17,1.5),(-9,21,1.4),(0,20,1.3),(-25,14,1.6),(-22,-3,1.4),(-5,24,1.5),(6,18,1.2),(-28,24,1.8),(-14,27,1.7),(-32,10,1.8),(7.5,24,1.4),(-6,-8.5,.9)]):
        o=bpy.data.objects.new('p',au if i in(4,9,16) else ms[i%2]); COL.objects.link(o); o.location=(x,y,H(x,y)-.1); o.scale=(k*.95,k*.95,k*.95); o.rotation_euler=(0,0,i*1.7); F(tube([(x,y,H(x,y)-.2),(x,y,H(x,y)+3*k),(x,y,H(x,y)+5.6*k)],[.17*k,.10*k,.02],10),tm.m)
    for x,y,r in((-2.7,-3.0,.36),(-3.4,1.4,.42),(2.6,-3.45,.20),(-2.5,3.4,.3)):
        o=lathe([(0,-.1),(r,.0),(r*1.02,r*.35),(r*.66,r*.72),(0,r*.8)],(x,y,H(x,y)-.03),(.1,.1,1),20); 
        for v in o.data.vertices: v.co+=V((1,1,.7))*.35*r*noise.noise(v.co*2.6/r*.4)
        q=MATS.get('stone'); 
        if not q: q_=graph('stone'); q=q_.put(col=q_.mix(q_.r(q_.nz(3,9,.7),.3,.7),(.33,.27,.20),(.17,.145,.12)),rough=.9,n=q_.bump(q_.nz(8,9,.7),.8,.04))
        F(o,q,ang=70)
    sky([(0,'E9C58A'),(.05,'F4DCA8'),(.20,'A9CBE2'),(1,'3F7FC4')],.85,(5.4,.012,(1,.80,.54),(-.80,.30,-.50)),260); nt=SC.world.node_tree; N=nt.nodes; L=nt.links; r=N['Color Ramp']; bg=[n for n in N if n.type=='BACKGROUND'][0]; t=[n for n in N if n.type=='TEX_COORD'][0]; mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(1.5,1.5,6); L.new(t.outputs['Generated'],mp.inputs[0]); n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=1.7; n.inputs['Detail'].default_value=9; n.inputs['Roughness'].default_value=.6; L.new(mp.outputs[0],n.inputs['Vector']); m=N.new('ShaderNodeMapRange'); m.inputs[1].default_value=.50; m.inputs[2].default_value=.68; L.new(n.outputs[0],m.inputs[0]); x=N.new('ShaderNodeMix'); x.data_type='RGBA'; x.inputs[7].default_value=(1.,.93,.82,1); L.new(m.outputs[0],x.inputs[0]); L.new(r.outputs[0],x.inputs[6]); L.new(x.outputs[2],bg.inputs[0]); cyc(view='Khronos PBR Neutral',exp=-.12)
if __name__=='__main__':
    DES[WHO](); nf=sum(len(o.data.polygons) for o in meshes()); meadow(); print('truck faces',nf)
    K={'rig':1.30,'army':1.12,'snub':1.10,'wagon':1.12,'buggy':1.02,'coupe':.98}[WHO]; tz={'rig':1.25,'army':1.12,'snub':1.08,'wagon':1.15,'buggy':1.0,'coupe':.72}[WHO]
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); COL.objects.link(co); SC.camera=co; cam.lens=46; SC.render.resolution_x=RES; SC.render.resolution_y=int(RES*.5625); t=V((-.15,.05,tz))
    for v in VIEWS.split(','):
        d={'front':V((4.9,-6.2,1.0)),'rear':V((4.9,6.0,1.9)),'side':V((10.2,0,.45))}[v]; p=t+d*K; co.location=p; co.rotation_euler=(t-p).to_track_quat('-Z','Y').to_euler(); SC.render.filepath=f'{OUT}/{WHO}_{v}.png'; bpy.ops.render.render(write_still=True)
