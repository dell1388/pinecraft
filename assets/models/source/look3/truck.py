import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from build import *
pi=math.pi
def rr(w,d,r,y,n=6,p=0.): # rounded rectangle ring, seen from above; p pushes the front face forward
    P=[]
    for cx,cz,a0 in((w-r,d-r,0),(-w+r,d-r,pi/2),(-w+r,-d+r,pi),(w-r,-d+r,1.5*pi)):
        for t in np.linspace(0,pi/2,n): P.append((cx+math.cos(a0+t)*r,y,cz+math.sin(a0+t)*r))
    return P
def wheel(kind='road',r=.47,w=.22,seg=40):
    m=M(70); X=R(0,0,-pi/2); h=w/2; ri=r*.68
    m.lathe('rubber',[(ri,-h*.8),(r*.86,-h*1.06),(r*.96,-h*.93),(r,-h*.70),(r,h*.70),(r*.96,h*.93),(r*.86,h*1.06),(ri,h*.8)],rot=X,seg=seg)
    n=26 if kind!='dune' else 18
    for i in range(n):
        a=i/n*2*pi
        for s in(-1,1):
            b=a+(pi/n if s>0 else 0); q=V(0,math.cos(b),math.sin(b)); B=np.stack([V(1,0,0),q,np.cross(V(1,0,0),q)],1)
            if kind=='dune': m.box('rubber',(h*1.12,.085,.075),q*(r+.028)+V(s*h*.50,0,0),B@R(0,s*.55,0),ch=.014,tint=1.25)
            else: m.box('rubber',(h*.82,.034,.062),q*(r+.006)+V(s*h*.52,0,0),B@R(0,s*.30,0),ch=.008,tint=1.2)
    m.lathe('iron',[(ri*.90,-h*.7),(ri*1.03,-h*.86),(ri*1.03,-h*.86),(ri*1.03,h*.86),(ri*1.03,h*.86),(ri*.90,h*.7),(ri*.90,-h*.7)],rot=X,seg=32,tint=1.2)
    for i in range(12): a=i/12*2*pi; q=V(0,math.cos(a),math.sin(a)); m.tube('wood',[q*.09,q*ri*.5,q*ri*.93],[.030,.022,.026],8,(1.15,.9,.65),ell=1.5)
    m.lathe('brass',[(0,h*.95),(.05,h*.93),(.075,h*.75),(.075,h*.75),(.11,h*.6),(.11,h*.6),(.11,-h*.5)],rot=X@R(pi),seg=20); m.lathe('brass',[(0,h*.95),(.05,h*.93),(.075,h*.75),(.075,h*.75),(.11,h*.6),(.11,h*.6),(.11,-h*.5)],rot=X,seg=20)
    for i in range(6): a=i/6*2*pi; [m.ball('iron',(s*h*.62,math.cos(a)*.088,math.sin(a)*.088),.013,6) for s in(-1,1)]
    if kind=='chain':
        for s in(-1,1): m.tube('iron',[(s*h*1.12,math.cos(a)*r*.86,math.sin(a)*r*.86) for a in np.linspace(0,2*pi,49)],.013,6,1.9)
        for i in range(14):
            a=i/14*2*pi; b=a+pi/14
            for a0,a1 in((a,b),(a,a-pi/14)):
                q=[]
                for t in np.linspace(-1,1,15): c=a0+(a1-a0)*(t+1)/2; rad=r*(.86 if abs(t)>.98 else 1.045 if abs(t)<.75 else .97); q.append((t*h*1.12,math.cos(c)*rad,math.sin(c)*rad))
                m.tube('iron',q,.012,5,1.9); [m.box('iron',(.05,.024,.034),q[j],ch=.006,tint=2.1) for j in(3,5,7,9,11)]
    return m
def truck(kit=''):
    m=M(71); r=.47; big=kit=='dune'; rw=.60 if big else r; ww=.36 if big else .22; lift=(rw-r); y0=.16+lift; Z1,Z2=-1.62,1.42; X=.86 if not big else .95; w=wheel({'dune':'dune','snow':'chain'}.get(kit,'road'),rw,ww)
    for s in(-1,1): m.use(w,(s*X,rw,Z1),R(.3,-.0,0)); m.use(w,(s*X,rw,Z2),R(.7,0,0))
    G=lambda *a: V(a[0],a[1]+lift,a[2])
    for s in(-1,1): m.beam('iron',G(s*.38,.60,-2.25),G(s*.38,.60,2.5),.09,.16); [m.tube('iron',[G(s*.62,.52,z-.5),G(s*.62,.40+k*.028,z),G(s*.62,.52,z+.5)],.014,6,1.2) for z in(Z1,Z2) for k in range(4)]
    for z in(Z1,Z2): m.cyl('iron',(-X,rw,z),(X,rw,z),.05); m.ball('iron',(0,rw,z),(.16,.16,.18)) if z>0 else None
    # bonnet: rounded loft from the scuttle to the radiator
    def sec(z,w_,h,b=.70):
        q=[(-w_,b)]+[(-w_*abs(math.cos(t))**.62*(1 if t<pi/2 else -1),b+(h-b)*(.60+.40*math.sin(t)**.62)) for t in np.linspace(0,pi,17)]+[(w_,b)]; return [G(x,y,z) for x,y in q]
    zz=np.linspace(-.62,-2.02,8); m.grid('paint',[sec(z,.60-.17*((z+.62)/-1.4)**1.1,1.42-.10*((z+.62)/-1.4)) for z in zz],flip=False)
    c0=sec(-.625,.60,1.42); m.grid('paint',[c0,[G(p[0]*.05,1.0,-.625) for p in c0]],None,.8,both=True)
    m.box('brass',(.022,.02,1.40),G(0,1.395,-1.31),R(-.068)); 
    for s in(-1,1):
        for i in range(9): z=-.82-i*.115; x=.60-.17*((z+.62)/-1.4)**1.1; m.box('paint',(.03,.27,.045),G(s*(x+.006),1.0,z),R(0,-s*.35,0),ch=.012,tint=.80)
        m.box('brass',(.02,.02,1.36),G(s*.545,1.235,-1.30),R(0,s*.12,0)@R(-.05)); m.box('leather',(.02,.14,.05),G(s*.55,1.20,-1.0),R(0,s*.12,0))
    # radiator shell and grille
    a=np.linspace(0,2*pi,41); ov=lambda s_,z:[G(math.copysign(abs(math.cos(t))**.7,math.cos(t))*.40*s_,1.0+math.copysign(abs(math.sin(t))**.75,math.sin(t))*.40*s_,z) for t in a]
    m.grid('brass',[ov(1.06,-1.98),ov(1.10,-2.04),ov(1.08,-2.11),ov(.94,-2.14),ov(.88,-2.10)]); m.grid('iron',[ov(.92,-2.085),ov(.02,-2.085)],None,.25,both=True)
    for i in range(15): x=-.32+i*.0457; h=.35*(1-(abs(x)/.37)**3.0); m.box('brass',(.013,2*h,.022),G(x,1.0,-2.115),ch=.004)
    m.lathe('brass',[(.05,0),(.05,.03),(.03,.05),(.03,.08),(.0,.09)],G(0,1.41,-2.05)); m.tri=None; m.tube('brass',[G(0,1.50,-2.05),G(0,1.57,-2.02),G(0,1.58,-1.92)],[.018,.022,.004],8)
    m.grid('paint',[ov(1.05,-1.985),ov(.02,-1.985)],None,.7,both=True)
    # lamps
    m.tube('brass',[G(-.74,.98,-2.0),G(-.45,1.03,-2.06),G(.45,1.03,-2.06),G(.74,.98,-2.0)],.018,8)
    for s in(-1,1): m.lathe('brass',[(0,-.20),(.07,-.18),(.13,-.09),(.155,.0),(.155,.0),(.165,.015),(.165,.03),(.145,.04)],G(s*.66,1.10,-2.08),R(-pi/2),26); m.lathe('glow',[(.145,.02),(.08,.048),(0,.055)],G(s*.66,1.10,-2.08),R(-pi/2),22,(1,.92,.75)); m.cyl('brass',G(s*.66,.92,-2.05),G(s*.66,.98,-2.05),.02)
    # wings: one sweep over the front wheel into the running board, one over the back
    def wing(s,zc,a0,a1,rad,wd,xi,tail=None):
        P=[]
        for t in np.linspace(a0,a1,22): P.append([V(s*(xi+u*wd),rw+lift*0+math.sin(t)*(rad-.13*max(0,(u-.62)/.38)**2-.05*max(0,(.15-u)/.15)),zc-math.cos(t)*(rad-.13*max(0,(u-.62)/.38)**2-.05*max(0,(.15-u)/.15))) for u in np.linspace(0,1,10)])
        if tail is not None:
            e=np.array(P[-1]); 
            for q in np.linspace(.15,1,8): k=q*q*(3-2*q); y=e[:,1]*(1-k)+tail[0]*k; z=e[:,2]*(1-q)+tail[1]*q; P.append([V(e[i,0],y[i],z[i]) for i in range(10)])
        P=np.array(P); m.grid('paint',P,None,.86,both=True); m.tube('paint',P[:,-1],.013,6,.7)
    wd=ww+.18; xi=X-ww/2-.10
    for s in(-1,1): wing(s,Z1,-.15,2.35,rw+.17,wd,xi,(.55+lift,-.55)); wing(s,Z2,.35,pi-.25,rw+.17,wd,xi); m.box('wood',(wd-.02,.05,1.62),G(s*(xi+wd/2),.555,.18),vary=.1); [m.box('brass',(.02,.012,1.58),G(s*(xi+wd*(.2+.2*i)),.587,.18)) for i in range(4)]; m.box('iron',(wd,.03,.05),G(s*(xi+wd/2),.525,.18))
    # cab
    CW,CD,zc=.80,.60,-.02
    def ring(w_,d,y,rd=.13,dz=0.): return [G(*p)+V(0,0,zc+dz) for p in rr(w_,d,rd,y)]
    m.grid('paint',[ring(.74,CD-.03,.62),ring(.78,CD,.70),ring(CW,CD,1.0),ring(CW-.005,CD,1.32),ring(CW-.03,CD-.02,1.36)],closed=True); m.grid('brass',[ring(CW+.008,CD+.008,1.265),ring(CW+.012,CD+.012,1.28),ring(CW+.008,CD+.008,1.295)],closed=True)
    m.box('wood_dark',(1.5,.04,1.1),G(0,.70,zc),tint=.7); top=2.10
    for x in(-1,1):
        for z,l in((-1,-.10),(1,.0)): m.beam('paint',G(x*(CW-.07),1.33,zc+z*(CD-.07)),G(x*(CW-.12),top,zc+z*(CD-.07)-l),.085,.085,ch=.02)
        m.beam('paint',G(x*(CW-.05),top,zc-CD+.16),G(x*(CW-.05),top,zc+CD-.05),.06,.10); m.box('paint',(.05,.05,CD*2-.2),G(x*(CW-.045),1.36,zc))
        m.tube('iron',[G(x*(CW+.003),y,z) for y,z in((1.33,zc-.38),(.74,zc-.38),(.74,zc+.30),(1.33,zc+.30))],.006,5,.4); m.tube('brass',[G(x*(CW+.01),1.18,zc+.12),G(x*(CW+.045),1.18,zc+.13),G(x*(CW+.045),1.18,zc+.25)],.012,7)
    m.box('paint',(2*CW-.2,.09,.07),G(0,top,zc-CD+.17)); m.box('paint',(2*CW-.2,.09,.07),G(0,top,zc+CD-.07)); m.beam('paint',G(0,1.36,zc-CD+.07),G(0,top,zc-CD+.17),.035)
    m.sheet('glass',[G(-CW+.1,1.37,zc-CD+.08),G(CW-.1,1.37,zc-CD+.08),G(CW-.13,top,zc-CD+.17),G(-CW+.13,top,zc-CD+.17)],1.,0,3); 
    m.box('paint',(2*CW-.24,.24,.04),G(0,1.46,zc+CD-.05)); m.box('paint',(2*CW-.24,.16,.04),G(0,2.0,zc+CD-.05)); [m.box('paint',(.32,.5,.04),G(s*.52,1.72,zc+CD-.05)) for s in(-1,1)]
    m.grid('paint_roof',[ring(CW-.0,CD+.05,top-.02,.16,-.02),ring(CW+.035,CD+.10,top+.03,.18,-.02),ring(CW+.0,CD+.07,top+.09,.2,-.02),ring(CW-.16,CD-.10,top+.155,.2,-.02),ring(.3,.22,top+.185,.15,-.02),ring(.02,.02,top+.19,.01,-.02)],None,(.92,.84,.66),closed=True); m.box('wood',(2*CW-.1,.03,2*CD-.05),G(0,top+.0,zc-.02))
    # inside
    m.box('leather',(1.35,.16,.46),G(0,.98,zc+.22),ch=.05); m.box('leather',(1.35,.55,.13),G(0,1.28,zc+.47),R(-.12),ch=.05); m.box('wood_dark',(1.4,.3,.05),G(0,1.24,zc-CD+.09),R(.12),tint=1.35); 
    for x,s_ in((-.52,.055),(-.38,.075),(-.21,.055)): g_=G(x,1.27,zc-CD+.125); m.lathe('brass',[(s_,0),(s_*1.1,.008),(s_*.95,.016)],g_,R(pi/2+.12),20); m.lathe('paint_w',[(s_*.95,.006),(0,.007)],g_,R(pi/2+.12),20,(.95,.9,.78)); m.beam('paint_w',g_+V(0,0,.012),g_+V(s_*.55,s_*.5,.006),.008,.004,tint=(.7,.08,.04))
    c=G(-.38,1.34,zc-.16); Q=R(-1.05); m.tube('wood_dark',[c+Q@V(math.cos(t)*.205,0,math.sin(t)*.205) for t in np.linspace(0,2*pi,33)],.0165,9,1.5); [m.tube('brass',[c+Q@V(0,-.02,0),c+Q@V(math.cos(t)*.2,0,math.sin(t)*.2)],.009,6) for t in(.5,pi-.5,1.5*pi)]; m.cyl('iron',c+Q@V(0,-.02,0),c+Q@V(0,-.55,0),.018); m.ball('brass',c,.034,10); m.cyl('iron',G(-.02,.7,zc-.15),G(.02,1.12,zc-.02),.012); m.ball('leather',G(.02,1.14,zc-.02),.03,10)
    # bed: planked floor and stake sides
    B0,B1,W=.68,2.62,.98 if not big else 1.0; by=.93
    for x in(-.6,0,.6): m.beam('wood_dark',G(x,by-.10,B0),G(x,by-.10,B1),.09,.12)
    for i in range(12): m.box('wood',(2*W/12-.006,.045,B1-B0),G(-W+(i+.5)*2*W/12,by-.01,(B0+B1)/2),vary=.18)
    for s in(-1,1):
        for z in np.linspace(B0+.08,B1-.08,4): m.box('wood_dark',(.07,.72,.09),G(s*(W+.02),by+.24,z),tint=1.2)
        for k in range(3): m.box('wood',(.035,.145,B1-B0),G(s*(W-.03),by+.12+k*.18,(B0+B1)/2),vary=.16)
        m.box('iron',(.02,.05,B1-B0+.02),G(s*(W+.005),by-.01,(B0+B1)/2)); [m.ball('iron',G(s*(W+.06),by+.12+k*.18,z),.014,6) for z in np.linspace(B0+.08,B1-.08,4) for k in range(3)]
    for z in(B0,B1):
        for k in range(3 if z==B1 else 4): m.box('wood',(2*W-.04,.145,.035),G(0,by+.12+k*.18,z),vary=.16)
        for x in(-.62,.62): m.box('wood_dark',(.09,.68,.05),G(x,by+.26,z+.03*(1 if z==B1 else -1)),tint=1.2)
    for s in(-1,1): m.tube('iron',[G(s*(W-.02),by+.44,B1+.01),G(s*(W-.1),by+.30,B1+.09),G(s*(W-.25),by+.42,B1+.05)],.009,5,1.6); m.lathe('brass',[(0,-.05),(.05,-.04),(.055,0)],G(s*.78,.80,B1+.02),R(pi/2),14); m.lathe('paint_w',[(.05,0),(0,.02)],G(s*.78,.80,B1+.02),R(pi/2),14,(.75,.06,.03))
    m.tube('iron',[G(-.98,.72,-2.22),G(-.80,.72,-2.40),G(.80,.72,-2.40),G(.98,.72,-2.22)],.045,10,1.5); m.box('wood',(1.5,.13,.05),G(0,.72,-2.455),vary=0); [m.beam('iron',G(s*.38,.62,-2.2),G(s*.5,.70,-2.4),.05) for s in(-1,1)]; m.box('iron',(.09,.14,.12),G(0,.66,B1+.05)); m.ball('iron',G(0,.76,B1+.10),.04)
    m.tube('iron',[G(.52,.62,-1.0),G(.72,.62,-.3),G(.80,.60,.62),G(.80,.60,.70),G(.80,2.3,.68),G(.80,2.42,.76)],.036,9,1.3) if kit!='dune' else None; m.lathe('iron',[(.055,0),(.055,.75)],G(.80,1.25,.68),None,14,.8) if kit!='dune' else None
    m.lathe('brass',[(.015,-.2),(.02,0),(.06,.12),(.085,.15)],G(-.90,1.42,-.62),R(-pi/2),16); m.ball('rubber',G(-.90,1.42,-.38),(.045,.045,.07),10)
    lantern(m,G(.88,1.42,-.66),s=.75); x=-(xi+wd/2)
    if kit!='dune': m.box('wood_dark',(.26,.24,.55),G(x,.71,.42),tint=1.2); [m.box('iron',(.27,.25,.03),G(x,.71,.42+z)) for z in(-.18,.18)]
    if kit=='':
        for i in range(5): m.use(LG,G([-.56,0,.56,-.28,.28][i],by+.20+(i>2)*.33,1.72),R(0,.0,0),.62)
        for z in(1.1,2.2): m.tube('canvas',[G(-W+.02,by+.45,z),G(-.62,by+.62,z),G(-.28,by+.79,z),G(.28,by+.79,z),G(.62,by+.62,z),G(W-.02,by+.45,z)],.014,6)
        m.tube('canvas',[G(-W-.07+.0*t,by+.18+.13*math.cos(t),.95+.13*math.sin(t)) for t in np.linspace(0,18.8,60)],.016,6)
    if kit=='dune':
        # cooling: a second radiator with a fan over the bed, copper tank on the roof, piping, nose screen, shade
        cu=(1.0,.62,.42); m.box('iron',(1.3,.92,.14),G(0,2.02,.86),ch=.03); [m.box('brass',(1.16,.018,.165),G(0,1.66+i*.055,.86),ch=.003,tint=cu) for i in range(14)]
        m.lathe('iron',[(.40,0),(.43,.02),(.43,.12),(.40,.12)],G(0,2.02,.93),R(pi/2),30,1.2); [m.box('brass',(.10,.35,.012),G(0,2.02,1.0)+R(0,0,k*pi/3)@V(0,.20,0),R(0,0,k*pi/3)@R(0,.5,0)) for k in range(6)]; m.ball('brass',G(0,2.02,1.02),.06); [m.tube('iron',[G(math.cos(t)*q,2.02+math.sin(t)*q,1.055) for t in np.linspace(0,2*pi,25)],.006,5,1.4) for q in(.14,.26,.40)]
        for s in(-1,1): m.beam('iron',G(s*.62,by,.80),G(s*.62,2.45,.80),.06); m.tube('brass',[G(s*.66,2.30,.86),G(s*.86,2.30,.80),G(s*.88,2.0,.6),G(s*.88,1.50,.45),G(s*.74,1.42,-.66),G(s*.60,1.26,-1.1)],.026,9,cu)
        m.lathe('brass',[(0,-.55),(.10,-.54),(.17,-.48),(.17,-.48),(.17,.48),(.17,.48),(.10,.54),(0,.55)],G(0,2.48,-.05),R(0,0,pi/2),22,(.62,.36,.22)); [m.tube('iron',[G(x,2.30,-.24),G(x,2.52,-.225),G(x,2.66,-.05),G(x,2.52,.125),G(x,2.30,.14)],.012,6,1.4) for x in(-.35,.35)]; m.lathe('brass',[(.05,0),(.05,.05),(0,.06)],G(.2,2.64,-.05))
        m.box('iron',(.86,.52,.05),G(0,1.0,-2.26)); [m.box('brass',(.80,.014,.07),G(0,.79+i*.047,-2.26),ch=.003,tint=cu) for i in range(10)]
        P=[G(-1.02,2.42,.62),G(1.02,2.42,.62),G(1.02,2.30,-1.02),G(-1.02,2.30,-1.02)]; 
        for s in(-1,1):
            m.beam('wood_new',G(s*(W+.13),1.48,.80),G(s*(W+.13),1.48,2.55),.05,.40); [m.box('iron',(.062,.26,.09),G(s*(W+.135),1.48,.98+i*.23),tint=.7) for i in range(7)]
            for i in range(2): c0=G(s*(xi+wd/2),.59,.02+i*.36); m.box('paint_w',(.30,.44,.20),c0+V(0,.22,0),ch=.03,tint=(.40,.43,.27),vary=.05); m.lathe('brass',[(.03,0),(.03,.04),(0,.05)],c0+V(.08,.44,0)); m.tube('iron',[c0+V(-.1,.44,0),c0+V(-.1,.50,0),c0+V(.02,.50,0),c0+V(.02,.44,0)],.010,6)
            m.tube('leather',[G(s*(xi+wd/2)+.17*q,.80,.0+.02) for q in(-1,1)],.008,5)
        m.tube('iron',[G(.70,1.05,-1.0),G(.86,1.1,-.75),G(.90,1.4,-.66),G(.86,2.55,-.55)],.036,9,1.2); m.lathe('iron',[(.05,0),(.09,.02),(.09,.12),(.0,.16)],G(.86,2.55,-.55)); barrel(m,G(-.55,by,1.35),s=.8); barrel(m,G(.55,by,1.45),s=.8); crate(m,G(0,by,2.2),(1.1,.4,.5))
    if kit=='snow':
        for s in(-1,1): # V plough
            m.grid('iron',[[G(s*u*1.12,.10+v*.62,-3.05+u*.55-.18*math.sin(v*2.6)) for u in np.linspace(0,1,9)] for v in np.linspace(0,1,9)],None,1.5,both=True); m.beam('iron',G(s*.05,.13,-3.05),G(s*1.12,.13,-2.52),.03,.08,tint=2.2); m.beam('iron',G(s*.4,.60,-2.2),G(s*.45,.45,-2.85),.07); m.beam('paint_w',G(s*1.1,.70,-2.5),G(s*1.1,1.15,-2.5),.03,tint=(.8,.12,.06))
        for x in(-.5,0,.5): m.lathe('brass',[(0,-.14),(.08,-.11),(.105,0),(.115,.01),(.10,.025)],G(x,2.37,-.60),R(-pi/2),20); m.lathe('glow',[(.10,.01),(0,.035)],G(x,2.37,-.60),R(-pi/2),20,(1,.93,.78)); m.cyl('iron',G(x,2.2,-.58),G(x,2.30,-.58),.014)
        a=np.linspace(0,pi,13); c=lambda z,q=0:[G(-math.cos(t)*(W+.02),by+.55+math.sin(t)**.7*(.95+q),z) for t in a]; Z=np.linspace(B0,B1,13); m.grid('canvas',[c(z,-.035*math.sin((z-B0)/(B1-B0)*4*pi)**2) for z in Z],None,(.86,.84,.72),both=True); [m.tube('wood',[p+V(0,-.02,0) for p in c(z)],.022,7) for z in np.linspace(B0+.02,B1-.02,5)]
        m.grid('snow',[[p+V(0,.05+.02*math.sin(i*2),0) for p in c(z)[4:9]] for i,z in enumerate(Z)]); [m.cyl('bark_oak',G(x,by+.14+k*.23,B1-1.2),G(x,by+.14+k*.23,B1-.06),.115,.11,10,caps='ends') for k in range(3) for x in np.arange(-.75,.8,.25)]
        m.grid('snow',[ring(CW-.06,CD+.04,top+.10,.2,-.02),ring(CW-.16,CD-.08,top+.20,.2,-.02),ring(.3,.22,top+.235,.15,-.02),ring(.02,.02,top+.24,.01,-.02)],None,closed=True)
    return m
from nature_log import log
LG=log('bark_pine',3,2.75,.42)
if __name__=='__main__':
    k=sys.argv[-1]; truck({'home':'','dune':'dune','snow':'snow','race':'x'}[k]).save('truck_'+k)
