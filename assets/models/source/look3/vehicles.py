# Builds the game's vehicles from data/vehicles.json, so the looks and the colliders share their numbers.
#   flatpak run --filesystem=<repo> org.blender.Blender -b --factory-startup -P <repo>/assets/models/source/look3/vehicles.py -- pickup
# Writes assets/models/look3/<id>.glb with nodes Body, Wheel and, where there is one, Tailgate.
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
pi=math.pi
ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','..'))
SAG=.12
def rr(w,d,r,y,n=5,p=0.): # rounded rectangle ring, seen from above
    P=[]
    for cx,cz,a0 in((w-r,d-r,0),(-w+r,d-r,pi/2),(-w+r,-d+r,pi),(w-r,-d+r,1.5*pi)):
        for t in np.linspace(0,pi/2,n): P.append((cx+math.cos(a0+t)*r,y,cz+math.sin(a0+t)*r))
    return P
CREAM=(.93,.87,.72); RED=(.72,.05,.03); AMB=(1.,.45,.06); VINYL=(.62,.36,.20)
def skin(m,mat,P,out,tint=1.,**k):
    """A panel whose outside faces `out`, whichever way its points run."""
    P=np.array(P,float); n=np.cross(np.gradient(P,axis=0),np.gradient(P,axis=1)).reshape(-1,3).sum(0); m.grid(mat,P,None,tint,flip=(n@np.array(out,float))<0,**k)
def wheel(r,w,tread=14,seg=22):
    """Steel wheel, chrome hub cap, thin white wall. Modelled on X, then stood on Y the way the game's wheels are."""
    m=M(70); h=w/2; ri=r*.62; k=r/.38
    for Q in(R(0,0,-pi/2),R(0,0,-pi/2)@R(pi)):
        m.lathe('rubber',[(ri,h*.80),(r*.74,h*1.0),(r*.80,h*1.02)][::-1],rot=Q,seg=seg); m.lathe('paint_w',[(r*.80,h*1.02),(r*.76,h*1.012)],rot=Q,seg=seg,tint=CREAM); m.lathe('rubber',[(r*.985,0),(r*.985,h*.72),(r*.95,h*.92),(r*.80,h*1.02)],rot=Q,seg=seg)
        m.lathe('chrome',[(ri*1.04,h*.80),(ri*.98,h*.88),(ri*.92,h*.80)],rot=Q,seg=seg); m.lathe('paint_w',[(ri*.92,h*.80),(ri*.84,h*.35),(ri*.62,h*.50),(ri*.50,h*.52)],rot=Q,seg=seg,tint=CREAM)
        m.lathe('chrome',[(ri*.50,h*.50),(ri*.48,h*.62),(ri*.34,h*.74),(ri*.12,h*.80),(0,h*.80)],rot=Q,seg=14)
        for i in range(8): a=i/8*2*pi; m.box('iron',(.034*k,.02,.034*k),Q@V(math.cos(a)*ri*.73,h*.43,math.sin(a)*ri*.73),Q@R(0,-a,0),ch=0,tint=.3)
    for i in range(tread):
        for s in(-1,1): a=(i+(.5 if s>0 else 0))/tread*2*pi; q=V(0,math.cos(a),math.sin(a)); B=np.stack([V(1,0,0),q,np.cross(V(1,0,0),q)],1); m.box('rubber',(h*.84,.024*k,r*3.6/tread),q*(r*.985)+V(s*h*.50,0,0),B@R(0,s*.30,0),ch=0,tint=1.2)
    Z=R(0,0,-pi/2); return m.warp(lambda P:P@Z.T)
def pickup_bed(m,b,floor,bz,steel):
    """Steel box bed with timber sideboards on top; inner faces lie on the colliders' inner faces."""
    W,z0,z1,H,head=b['half_width'],b['front'],b['back'],b['wall'],b.get('head',b['wall']); L=z1-z0; zc=(z0+z1)/2; n=9; top=floor+H
    for i in range(n): m.box('wood',(2*W/n-.026,.04,L),(-W+(i+.5)*2*W/n,floor-.02,zc),vary=.14,ch=.004)
    for i in range(1,n): m.box('chrome',(.022,.012,L),(-W+i*2*W/n,floor-.004,zc),ch=0,tint=.75)
    for x in(-.5*W,.5*W): m.beam('iron',(x,floor-.08,z0-.05),(x,floor-.08,z1+.05),.10,.08)
    for s in(-1,1):
        skin(m,'paint',[[(s*W,floor,z),(s*W,steel,z)] for z in(z0,z1+.1)],(-s,0,0),.82); m.box('paint',(.20,.03,z1-z0+.24),(s*(W+.10),steel+.012,zc+.03),ch=.010)
        for z in np.linspace(z0+.06,z1-.06,4): m.box('iron',(.05,top-steel+.08,.07),(s*(W+.075),(top+steel)/2,z),ch=.006,tint=.8); m.box('chrome',(.012,.03,.03),(s*(W+.104),(top+steel)/2,z),ch=0)
        m.box('wood',(.045,top-steel-.055,L+.10),(s*(W+.0235),(top+steel)/2+.024,zc),vary=.12,ch=.008)
    # headache rack: a tube frame with mesh behind the cab window
    z=z0-.06; hy=floor+head; m.box('paint',(2*W+.38,steel-floor+.02,.05),(0,(steel+floor)/2,z),tint=.82)
    m.tube('iron',[(-W-.06,steel,z),(-W-.06,hy-.07,z),(-W+.02,hy,z),(W-.02,hy,z),(W+.06,hy-.07,z),(W+.06,steel,z)],.030,8,1.); m.box('iron',(2*W+.08,.035,.035),(0,(steel+hy)/2+.03,z),ch=.005)
    for x in np.linspace(-W*.86,W*.86,9): m.box('iron',(.016,hy-steel,.016),(x,(steel+hy)/2,z),ch=0)
def pickup_gate(b,steel,word='PINECRAFT'):
    m=M(72); W,H=b['half_width'],b['wall']; hs=steel; o=-.12
    m.box('paint',(2*W-.01,hs-.01,.07),(0,hs/2,o+.035),ch=.012); m.box('paint_w',(2*W-.22,hs*.52,.014),(0,hs*.52,o+.074),ch=.006,tint=CREAM); [m.box('chrome',(2*W-.20,.016,.02),(0,hs*.52+q*hs*.27,o+.078),ch=.003) for q in(-1,1)]
    # raised block letters, made of bars so no font is needed
    F={'P':['l','t','m','ru'],'I':['c'],'N':['l','r','d'],'E':['l','t','m','b'],'C':['l','t','b'],'R':['l','t','m','ru','k'],'A':['l','r','t','m'],'F':['l','t','m'],'T':['t','c']}; w,h=.085,.115; y=hs*.52; z=o+.086
    for i,c in enumerate(word):
        x=(i-(len(word)-1)/2)*.135; q=.018; B=lambda sx,sy,dx,dy,a=0.: m.box('paint',(sx,sy,.012),(x+dx,y+dy,z),R(0,0,a),ch=0,tint=.8)
        for k in F[c]: {'l':lambda:B(q,h,-w/2,0),'r':lambda:B(q,h,w/2,0),'c':lambda:B(q,h,0,0),'t':lambda:B(w+q,q,0,h/2),'m':lambda:B(w,q,0,0),'b':lambda:B(w+q,q,0,-h/2),'ru':lambda:B(q,h/2,w/2,h/4),'d':lambda:B(q,h*1.1,0,0,.62),'k':lambda:B(q,h*.62,w*.22,-h/4,.72)}[k]()
    m.box('chrome',(.17,.035,.03),(0,hs-.045,o+.080),ch=.006)
    m.box('wood',(2*W-.02,H-hs-.02,.045),(0,(H+hs)/2,o+.03),vary=.1,ch=.008)
    for x in(-W*.72,W*.72): m.box('iron',(.07,H-hs+.05,.03),(x,(H+hs)/2-.02,o+.068),ch=.005,tint=.8)
    return m
def pickup(v):
    """A square-bodied 1970s pickup: two-tone paint, chrome bumpers and grille, steel wheels."""
    bx,by,bz=v['body']; top=by/2; wo=v['wheels']; r,w=v['wheel_radius'],v['wheel_width']; wx=abs(wo[0][0])+.12; wy=wo[0][1]-SAG; m=M(73); b=v['bed']
    cab=v['cab']; cb=cab['z']+cab['size'][2]/2-.03; roof=top+cab['size'][1]; N=-bz/2; T=bz/2; sill=wy-.02; steel=top+b['wall']*.60; belt=steel-.02; W=bx/2+.035
    zf=min(o[2] for o in wo); zr=max(o[2] for o in wo); ar=r+.10; ay=wy+.05; zd=zf+ar+.03; cowl=zd-.13
    ytop=lambda z: belt-(.13*min(1,max(0,(cowl-z)/(cowl-N)))**1.0 if z<cowl else 0)
    lines=(top-.29,top+.045) # the cream band lies between these heights
    def low(z):
        y=sill if zf-ar<z<zr+ar else top-.47
        for q in(zf,zr):
            if abs(z-q)<ar: y=max(y,ay+math.sqrt(ar*ar-(z-q)**2))
        return y
    def side(z,y):
        d=min(math.hypot(z-q,y-ay)-ar for q in(zf,zr)); f=.055*math.exp(-max(0,d)/.05) if y>sill-.01 else 0
        u=(y-sill)/(belt-sill); x=W-.045*(1-u)**2.2-.035*max(0,u-.5)**1.3*2; x+=.012*math.exp(-((y-top-.10)/.03)**2); return x+f-.10*max(0,1-(z-N)/.10)**2
    for s in(-1,1):
        for a,c in((N+.01,zd-.006),(zd+.006,cb-.10),(cb-.088,cb),(b['front']-.10,T-.01)):
            zs=sorted(set(np.linspace(a,c,max(3,int((c-a)/.085))).tolist()+[q+e*ar*g for q in(zf,zr) for e in(-1,1) for g in(.999,.97,.9) if a<q+e*ar*g<c]))
            for k,(mat,tint) in enumerate((('paint',.92),('paint_w',CREAM),('paint',1.))):
                y0=lambda z:max(low(z),[sill,lines[0],lines[1]][k]); y1=lambda z:max(y0(z),[lines[0],lines[1],ytop(z)-.03][k]); seg=5 if k!=1 else 4
                skin(m,mat,[[(s*side(z,y0(z)+(y1(z)-y0(z))*t),y0(z)+(y1(z)-y0(z))*t,z) for t in np.linspace(0,1,seg)] for z in zs],(s,0,0),tint)
            skin(m,'paint',[[(s*(side(z,ytop(z)-.03)-.10*(1-math.cos(t))),ytop(z)-.03+.03*math.sin(t),z) for t in np.linspace(0,pi/2,4)] for z in zs],(s,1,0))
            for y in lines:
                run=[]
                for z in zs+[1e9]:
                    if z<1e9 and low(z)<y-.005: run.append((s*(side(z,y)+.004),y,z))
                    else:
                        if len(run)>1: m.tube('chrome',run,.011,5)
                        run=[]
        for q in(zf,zr): # arch lip and the well behind it
            t=np.linspace(-.12,pi+.12,17); E=[(s*(side(q-math.cos(t_)*ar,ay+math.sin(t_)*ar)+.004),ay+math.sin(t_)*ar,q-math.cos(t_)*ar) for t_ in t]; m.tube('chrome',E,.013,5)
            skin(m,'iron',[[(s*x,ay+math.sin(t_)*(ar+.004),q-math.cos(t_)*(ar+.004)) for x in(wx-w/2-.10,W-.02)] for t_ in t],(0,-1,0),.30)
        # dark backing so door gaps read as gaps
        m.box('iron',(.03,belt-sill-.10,cb-zd+.10),(s*(W-.10),(belt+sill)/2,(cb+zd)/2),ch=0,tint=.25)
        # door furniture, mirrors, markers, sill
        m.box('chrome',(.028,.030,.15),(s*(side(cb-.20,belt-.10)+.018),belt-.10,cb-.20),ch=.008); m.lathe('chrome',[(0,.014),(.016,.010),(.018,0)],(s*side(cb-.16,belt-.17),belt-.17,cb-.16),R(0,0,-s*pi/2),10)
        x=s*(W+.03); [m.tube('chrome',[(s*(W-.07),y,zd+.10),(x+s*.10,y+.0,zd+.06)],.010,6) for y in(belt+.06,belt+.32)]; m.box('chrome',(.15,.30,.045),(x+s*.14,belt+.19,zd+.05),R(0,-s*.12,0),ch=.014); m.box('glassy',(.125,.27,.004),(x+s*.14-s*.003,belt+.19,zd+.0745),R(0,-s*.12,0),ch=0)
        m.box('paint_w',(.014,.05,.12),(s*(side(N+.24,top-.05)+.004),top+.12,N+.24),ch=.004,tint=AMB); m.box('paint_w',(.014,.05,.12),(s*(side(T-.16,top)+.004),top+.12,T-.16),ch=.004,tint=RED)
        m.box('rubber',(.02,.30,w+.06),(s*wx,wy-.06,zr+ar+.03),R(-.08),ch=.004)
    # nose panel, grille and lamps
    y0,y1=top-.42,ytop(N)-.03; hw=W-.10
    skin(m,'paint',[[(x*hw,y,N+.012+.05*abs(x)**6) for x in np.linspace(-1,1,15)] for y in np.linspace(y0,y1,5)],(0,0,-1)); crown=lambda x: .045*(1-x*x)+.018/(1+math.exp((abs(x)-.55)*40))
    nx=np.linspace(-1,1,25); lead=[(x*(hw*(1-t)+(W-.115)*t),y1+(.03+crown(x))*math.sin(t*pi/2),N+.012+.05*abs(x)**6*(1-t)+(1-math.cos(t*pi/2))*.05) for t in np.linspace(0,1,5) for x in nx]; skin(m,'paint',np.array(lead).reshape(5,25,3),(0,1,-1))
    gy0,gy1=top-.17,y1-.045; gc=(gy0+gy1)/2; gh=gy1-gy0; m.box('iron',(2*hw-.10,gh,.03),(0,gc,N),ch=0,tint=.18)
    for y in(gy0,gy1): m.box('chrome',(2*hw-.06,.032,.055),(0,y,N-.012),ch=.010)
    for s in(-1,1): m.box('chrome',(.032,gh+.03,.055),(s*(hw-.04),gc,N-.012),ch=.010); m.box('chrome',(.022,gh,.045),(s*(hw-.36),gc,N-.012),ch=.006)
    gx=hw-.38
    for i in range(1,5): m.box('chrome',(2*gx,.013,.035),(0,gy0+gh*i/5,N-.012),ch=.003)
    for x in np.linspace(-gx,gx,13)[1:-1]: m.box('chrome',(.010,gh,.022),(x,gc,N-.010),ch=0,tint=.8)
    m.box('chrome',(.26,.065,.02),(0,gc,N-.036),ch=.008); m.box('paint_w',(.22,.040,.02),(0,gc,N-.041),ch=.004,tint=RED)
    for s in(-1,1):
        c=V(s*(hw-.20),gc,N-.012); q=min(.115,gh*.42); m.box('iron',(.29,gh-.02,.02),c,ch=0,tint=.5); m.lathe('chrome',[(q*1.22,0),(q*1.20,.030),(q*1.02,.034),(q,.018)],c,R(-pi/2),26); m.lathe('glow',[(q,.018),(q*.62,.036),(0,.044)],c,R(-pi/2),22,(1,.96,.86))
        m.box('paint_w',(.24,.055,.02),(s*(hw-.20),gy0-.065,N-.004),ch=.006,tint=AMB)
    # bumpers: pressed chrome, wrapped round the corners
    def bumper(z,sg,y,h,x1):
        xs=np.r_[-1,np.linspace(-.93,.93,9),1]; prof=[(-.5,.0),(-.42,.035),(-.10,.045),(0,.030),(.10,.045),(.42,.035),(.5,.0)]
        P=[[(x*x1,y+e*h,z+sg*(o-.10*max(0,(abs(x)-.86)/.14)**2)) for x in xs] for e,o in prof]; skin(m,'chrome',P,(0,0,sg)); skin(m,'iron',[[(x,y_,z_-sg*.012) for x,y_,z_ in row] for row in P],(0,0,-sg),.4)
    bf=top-.375; bumper(N-.07,-1,bf,.17,wx+.10); [m.beam('iron',(s*.42,bf,N+.15),(s*.42,bf,N-.06),.06,.10) for s in(-1,1)]; [m.box('rubber',(.07,.20,.05),(s*.52,bf,N-.13),ch=.012) for s in(-1,1)]
    bumper(T+.05,1,bf,.17,W+.01); m.box('paint_w',(.30,.13,.01),(-.42,bf+.01,T+.105),ch=.003,tint=(.80,.82,.74)); m.box('iron',(2*W-.3,.02,.12),(0,bf+.085,T+.03),ch=0,tint=1.)
    g=v.get('rig')
    if g and g.get('winch'):
        y,z=bf+.165,N-.085; m.box('iron',(.66,.02,.15),(0,bf+.085,z),ch=.004); m.cyl('steel',(-.20,y,z),(.20,y,z),.036,seg=10); [m.tube('steel',[(-.15+i*.0335,y+math.cos(t)*.052,z+math.sin(t)*.052) for t in np.linspace(0,2*pi,9)],.017,4,.8) for i in range(10)]
        for s in(-1,1): m.lathe('iron',[(0,-.010),(.075,-.010),(.075,-.010),(.075,.010),(.075,.010),(0,.010)],(s*.19,y,z),R(0,0,pi/2),16)
        m.box('paint_w',(.12,.13,.13),(.27,y,z),ch=.015,tint=RED); m.box('iron',(.08,.12,.12),(-.25,y,z),ch=.012)
    # bonnet, with a raised centre
    zz=np.linspace(N+.060,cowl,9); xs=np.linspace(-1,1,25); hb=W-.115
    skin(m,'paint',[[(x*hb,ytop(z)+crown(x),z) for x in xs] for z in zz],(0,1,0)); skin(m,'paint',[[(x*hb,(belt+crown(x))*(1-t)+(belt-.01)*t,cowl+.03*t) for x in xs] for t in(0,.5,1)],(0,1,1),.8); m.box('iron',(2*hb-.1,.02,.13),(0,belt+.018,cowl+.07),ch=0,tint=.35); m.box('chrome',(.03,.018,.10),(0,ytop(N)+.07,N+.12),ch=.006)
    # greenhouse: pillars, glass, roof
    bw,rw=W-.115,W-.235; zt=cowl+.44; zb=cb-.03; ry=roof-.045
    A=lambda s,t:V(s*(bw+(rw-bw)*t),belt+(ry-belt)*t,cowl+.10+(zt-cowl-.10)*t); B=lambda s,t:V(s*(bw+(rw-bw)*t),belt+(ry-belt)*t,zb-.05*t)
    for s in(-1,1):
        m.beam('paint',A(s,0),A(s,1),.065,.075,ch=.018); m.beam('paint',B(s,0),B(s,1),.06,.17,ch=.018); m.beam('paint',A(s,1),B(s,1),.06,.06); m.beam('paint',A(s,0)+V(0,-.005,0),B(s,0)+V(0,-.005,0),.075,.05)
        q=.30; m.beam('chrome',A(s,.02)+(B(s,.02)-A(s,.02))*q,A(s,1)+(B(s,1)-A(s,1))*.10,.018,.022); C=[A(s,.04),B(s,.04),B(s,.96),A(s,.96)]; m.sheet('glass',C,1.,0,3); m.tube('chrome',[A(s,1.0)+V(s*.035,.025,-.02),B(s,1.0)+V(s*.035,.025,.0)],.010,5)
    m.sheet('glass',[A(-1,.03),A(1,.03),A(1,.97),A(-1,.97)],1.,0,3); m.beam('paint',A(-1,1),A(1,1),.06,.05); m.tube('rubber',[A(-1,.03)+V(.04,0,-.02),A(1,.03)+V(-.04,0,-.02)],.012,5)
    skin(m,'paint',[[(x*(bw+.03),y,cb-.012) for x in(-1,1)] for y in(sill+.08,belt+.03)],(0,0,1)); m.beam('paint',B(-1,1),B(1,1),.10,.07); m.sheet('glass',[B(-1,.05),B(1,.05),B(1,.95),B(-1,.95)],1.,0,3); m.box('paint',(2*bw,.07,.05),(0,belt+.03,zb),ch=.012)
    for s in(-1,1): [m.tube('rubber',[A(s,.0)*V(.55,1,1)+V(0,.02,-.03),A(s,.34)*V(.12,1,1)+V(-.18,.02,-.03)],.007,4)]
    zc=(zt+zb)/2; hd=(zb-zt)/2
    ring=lambda w_,d,y,rd: [V(*p)+V(0,0,zc) for p in rr(w_,d,rd,y)]
    m.grid('paint_w',[ring(rw+.035,hd+.05,ry-.01,.07),ring(rw+.045,hd+.06,ry+.02,.08),ring(rw+.02,hd+.035,ry+.052,.10),ring(rw-.12,hd-.08,ry+.078,.12),ring(.25,.12,ry+.088,.08),ring(.02,.02,ry+.089,.01)],None,CREAM,closed=True); m.box('paint_w',(2*rw,.02,2*hd),(0,ry-.015,zc),ch=0,tint=(.55,.48,.38))
    for x in(-.52,-.26,0,.26,.52): m.box('glow',(.085,.034,.055),(x,ry+.082,zt+.10),ch=.012,tint=AMB)
    # inside: bench seat, dash, column shift, thin-rimmed wheel
    fl=top-.36; m.box('leather',(2*bw,.03,cb-cowl-.15),(0,fl,(cb+cowl)/2+.05),ch=0,tint=.35); sy=fl+.36; sz=cb-.36
    m.box('leather',(2*bw-.14,.17,.48),(0,sy,sz),ch=.05,tint=VINYL); m.box('leather',(2*bw-.14,.52,.13),(0,sy+.30,cb-.135),R(-.14),ch=.05,tint=VINYL)
    for x in np.linspace(-.75,.75,9): m.box('leather',(.012,.012,.44),(x,sy+.087,sz-.01),ch=0,tint=.45)
    dz=cowl+.22; m.box('leather',(2*bw-.06,.07,.30),(0,belt-.02,dz-.06),ch=.03,tint=(.22,.16,.12)); m.box('paint',(2*bw-.10,.20,.05),(0,belt-.13,dz+.07),R(.12),ch=.012,tint=.9); m.box('chrome',(2*bw-.12,.012,.02),(0,belt-.045,dz+.095),ch=0)
    dx=-.42*bw/.97; f=belt-.125
    m.box('iron',(.52,.15,.02),(dx,f,dz+.095),R(.12),ch=.006,tint=.3)
    for x,q in((-.16,.052),(0,.066),(.16,.052)): c=V(dx+x,f,dz+.108); m.lathe('chrome',[(q*1.12,0),(q*1.08,.010),(q*.96,.010)],c,R(pi/2+.12),18); m.lathe('paint_w',[(q*.96,.005),(0,.006)],c,R(pi/2+.12),18,(.10,.10,.09)); m.beam('paint_w',c+V(0,0,.010),c+V(q*.5,q*.55,.006),.007,.004,tint=(1.,.35,.05))
    m.box('iron',(.24,.09,.02),(.22,f,dz+.097),R(.12),ch=.005,tint=.25); [m.lathe('chrome',[(.018,0),(.016,.025),(0,.027)],(.22+x,f,dz+.10),R(pi/2),10) for x in(-.09,.09)]; m.box('glow',(.10,.022,.01),(.22,f+.015,dz+.108),ch=0,tint=(1,.75,.4))
    c=V(dx,belt-.02,dz+.27); Q=R(.62+pi/2-.0)@R(0); Q=np.stack([V(1,0,0),nz(V(0,.50,.87)),nz(V(0,.87,-.50))],1); m.tube('leather',[c+Q@V(math.cos(t)*.195,0,math.sin(t)*.195) for t in np.linspace(0,2*pi,29)],.0125,7,(.16,.12,.10)); [m.tube('steel',[c+Q@V(0,-.025,0),c+Q@V(math.cos(t)*.19,0,math.sin(t)*.19)],.009,5) for t in(.15,pi-.15)]; m.lathe('chrome',[(.050,-.03),(.050,.0),(.030,.012),(0,.014)],c,Q,16); m.cyl('iron',c+Q@V(0,-.03,0),c+Q@V(0,-.50,0),.026,seg=9,tint=.5); m.tube('chrome',[c+Q@V(0,-.09,0),c+Q@V(.17,-.05,-.03)],.007,5); m.ball('rubber',c+Q@V(.18,-.047,-.03),.017,8)
    # chassis, springs, axles, exhaust, tail
    lo=-top+.02
    for s in(-1,1): m.beam('iron',(s*.42,lo,N+.05),(s*.42,lo,T),.08,.14,tint=.5)
    for z in(cowl,.2,T-.15): m.beam('iron',(-.42,lo,z),(.42,lo,z),.07,.09,tint=.5)
    for z in(zf,zr): m.cyl('iron',(-wx+w/2,wy,z),(wx-w/2,wy,z),.045,seg=9,tint=.6); z>0 and m.ball('iron',(0,wy,z),(.14,.14,.16),12,tint=.6); [m.tube('iron',[(s*.58,lo-.02,z-.45),(s*.58,wy+.04+k*.024,z),(s*.58,lo-.02,z+.45)],.012,4,.6) for k in range(2) for s in(-1,1)]
    m.box('iron',(1.1,.24,.75),(0,lo+.06,zf),ch=.03,tint=.35)
    ex=[(.30,lo,zf),(.30,lo-.06,0),(.62,lo-.05,zr-ar-.15),(W-.10,sill+.02,zr-ar-.10),(W+.035,sill+.0,zr-ar-.06)]; m.tube('steel',ex,.030,8); m.cyl('steel',(.30,lo-.07,-.55),(.30,lo-.07,.05),.075,seg=12,tint=.7)
    for s in(-1,1): x=s*(W-.085); m.box('chrome',(.155,.33,.03),(x,top+.04,T+.002),ch=.010); m.box('paint_w',(.115,.19,.03),(x,top+.09,T+.012),ch=.008,tint=RED); m.box('paint_w',(.115,.075,.03),(x,top-.065,T+.012),ch=.008,tint=(.95,.94,.90)); m.box('paint',(.20,steel-top+.40,.03),(s*(W-.10),(steel+top-.40)/2,T-.012),ch=.006)
    ze=b['back']+.05
    m.box('paint',(2*W-.10,.36,.04),(0,top-.19,ze+.03),ch=.008,tint=.9); m.box('paint',(2*W-.10,.03,T-ze),(0,bf+.10,(T+ze)/2),ch=.004,tint=.8)
    for s in(-1,1): m.box('paint',(W-.03-b['half_width'],steel-top+.42,T-ze-.0),(s*(W-.03+b['half_width'])/2,(steel+top-.42)/2,(T+ze)/2-.012),ch=.008)
    if v.get('hitch'): hx,hy,hz=v['hitch']; hy-=.10; m.beam('iron',(hx,hy,T-.3),(hx,hy,hz+.05),.10,.07,tint=.6); m.cyl('chrome',(hx,hy+.03,hz),(hx,hy+.10,hz),.022,seg=8); m.ball('chrome',(hx,hy+.14,hz),.048,12)
    pickup_bed(m,b,top,bz,steel)
    n={'Body':m,'Wheel':wheel(r,w),'Tailgate':pickup_gate(b,steel-top)}
    return n,{'smoke':[W+.08,sill,zr-ar-.04],'eye':[dx,belt+.40,cb-.27]}
BUILD={'pickup':pickup}
if __name__=='__main__':
    V_={v['id']:v for v in json.load(open(ROOT+'/data/vehicles.json'))['vehicles']}; p=ROOT+'/assets/models/look3/marks.json'; K=json.load(open(p)) if os.path.exists(p) else {}
    for k in sys.argv[sys.argv.index('--')+1:]:
        n,K[k]=BUILD[k](V_[k]); glb(f'{ROOT}/assets/models/look3/{k}.glb',n); K[k]={a:[round(float(c),3) for c in b] for a,b in K[k].items()}
    json.dump(K,open(p,'w'),indent=1)
