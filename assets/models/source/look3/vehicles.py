# Builds the game's vehicles from data/vehicles.json, so the looks and the colliders share their numbers.
#   flatpak run --filesystem=<repo> org.blender.Blender -b --factory-startup -P <repo>/assets/models/source/look3/vehicles.py -- pickup
# Writes assets/models/look3/<id>.glb with nodes Body, Wheel and, where there is one, Tailgate.
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
from build import lantern
pi=math.pi
ROOT=os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','..','..'))
SAG=.12
def rr(w,d,r,y,n=5,p=0.): # rounded rectangle ring, seen from above
    P=[]
    for cx,cz,a0 in((w-r,d-r,0),(-w+r,d-r,pi/2),(-w+r,-d+r,pi),(w-r,-d+r,1.5*pi)):
        for t in np.linspace(0,pi/2,n): P.append((cx+math.cos(a0+t)*r,y,cz+math.sin(a0+t)*r))
    return P
def wheel(r,w,tread=20,seg=28):
    """Modelled on the X axle, then stood on Y the way the game's wheels are."""
    m=M(70); X=R(0,0,-pi/2); h=w/2; ri=r*.68; k=r/.47
    m.lathe('rubber',[(ri,-h*.8),(r*.86,-h*1.0),(r*.95,-h*.9),(r*.985,-h*.70),(r*.985,h*.70),(r*.95,h*.9),(r*.86,h*1.0),(ri,h*.8)],rot=X,seg=seg)
    for i in range(tread):
        for s in(-1,1): a=(i+(.5 if s>0 else 0))/tread*2*pi; q=V(0,math.cos(a),math.sin(a)); B=np.stack([V(1,0,0),q,np.cross(V(1,0,0),q)],1); m.box('rubber',(h*.84,.034*k,r*3.4/tread),q*(r*.985)+V(s*h*.50,0,0),B@R(0,s*.30,0),ch=0,tint=1.2)
    m.lathe('iron',[(ri*.90,-h*.7),(ri*1.03,-h*.86),(ri*1.03,-h*.86),(ri*1.03,h*.86),(ri*1.03,h*.86),(ri*.90,h*.7),(ri*.90,-h*.7)],rot=X,seg=24)
    for i in range(12): a=i/12*2*pi; q=V(0,math.cos(a),math.sin(a)); m.tube('wood',[q*.09*k,q*ri*.5,q*ri*.93],[.030*k,.022*k,.026*k],6,(1,.8,.58),ell=1.5)
    for Q in(X,X@R(pi)): m.lathe('brass',[(0,h*.95),(.05*k,h*.93),(.075*k,h*.75),(.075*k,h*.75),(.11*k,h*.6),(.11*k,h*.6),(.11*k,0)],rot=Q,seg=16)
    Z=R(0,0,-pi/2); return m.warp(lambda P:P@Z.T)
def front_end():
    """Bonnet, radiator, lamps and cab, in the concept truck's own space (see fit)."""
    m=M(71); G=lambda *a: V(*a)
    # bonnet: rounded loft from the scuttle to the radiator
    def sec(z,w_,h,b=.70):
        q=[(-w_,b)]+[(-w_*abs(math.cos(t))**.62*(1 if t<pi/2 else -1),b+(h-b)*(.60+.40*math.sin(t)**.62)) for t in np.linspace(0,pi,17)]+[(w_,b)]; return [G(x,y,z) for x,y in q]
    zz=np.linspace(-.62,-2.02,8); m.grid('paint',[sec(z,.60-.17*((z+.62)/-1.4)**1.1,1.42-.10*((z+.62)/-1.4)) for z in zz],flip=True)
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
    m.lathe('brass',[(.015,-.2),(.02,0),(.06,.12),(.085,.15)],G(-.90,1.42,-.62),R(-pi/2),14); m.ball('rubber',G(-.90,1.42,-.38),(.045,.045,.07),8); lantern(m,G(.89,1.40,-.58),s=.75); m.tube('iron',[G(.74,1.74,-.55),G(.86,1.76,-.57),G(.89,1.73,-.58)],.011,6)
    return m
def wing(m,s,cy,cz,a0,a1,rad,x0,x1,tail=None):
    wd=x1-x0; lip=lambda u: rad-.10*max(0,(u-.62)/.38)**2-.04*max(0,(.15-u)/.15)
    P=[[V(s*(x0+u*wd),cy+math.sin(t)*lip(u),cz-math.cos(t)*lip(u)) for u in np.linspace(0,1,8)] for t in np.linspace(a0,a1,16)]
    if tail is not None:
        e=np.array(P[-1])
        for q in np.linspace(.2,1,6): k=q*q*(3-2*q); P.append([V(e[i,0],e[i,1]*(1-k)+tail[0]*k,e[i,2]*(1-q)+tail[1]*q) for i in range(8)])
    P=np.array(P); m.grid('paint',P,None,.86,both=True); m.tube('paint',P[:,-1],.012,5,.7)
def side_bed(m,b,floor,rail):
    """Boards and stake sides; inner faces lie exactly on the colliders' inner faces."""
    W,z0,z1,H,head=b['half_width'],b['front'],b['back'],b['wall'],b.get('head',b['wall']); L=z1-z0; zc=(z0+z1)/2; n=max(8,round(2*W/.16)); rows=max(3,round(H/.18)); st=max(3,round(L/.62)+1)
    for i in range(n): m.box('wood',(2*W/n-.006,.045,L),(-W+(i+.5)*2*W/n,floor-.0225,zc),vary=.18,ch=.006)
    for x in(-.6*W,0,.6*W): m.beam('wood_dark',(x,floor-.10,z0-.1),(x,floor-.10,z1+.1),.09,.11)
    for s in(-1,1):
        for z in np.linspace(z0+.08,z1-.08,st): m.box('wood_dark',(.07,H+.20,.09),(s*(W+.073),floor+(H-.10)/2+.02,z),tint=1.2); [m.box('iron',(.012,.028,.028),(s*(W+.113),floor+(k+.5)*H/rows,z),ch=0) for k in range(rows)]
        for k in range(rows): m.box('wood',(.036,H/rows-.022,L+.02),(s*(W+.018),floor+(k+.5)*H/rows,zc),vary=.16,ch=.008)
        m.box('iron',(.05,.018,L+.06),(s*(W+.024),floor+H+.004,zc),ch=.004); m.box('iron',(.022,.06,L+.06),(s*(W+.012),floor-.045,zc),ch=.004)
    z=z0-.03; hr=max(rows,round(head/.18))
    for k in range(hr): m.box('wood',(2*W+.07,head/hr-.022,.036),(0,floor+(k+.5)*head/hr,z),vary=.16,ch=.008)
    for x in(-W*.98,-W*.36,W*.36,W*.98): m.box('wood_dark',(.09,head+.16,.06),(x,floor+head/2-.03,z-.05),tint=1.2)
    m.box('iron',(2*W+.12,.02,.07),(0,floor+head+.006,z-.01),ch=.004)
def side_gate(b):
    m=M(72); W,H=b['half_width'],b['wall']; rows=max(3,round(H/.18)); z=-.12+.03 # the node stands .12 behind the bed's end
    for k in range(rows): m.box('wood',(2*W+.06,H/rows-.022,.036),(0,(k+.5)*H/rows,z),vary=.16,ch=.008)
    for x in(-W*.7,W*.7): m.box('wood_dark',(.09,H-.02,.05),(x,H/2,z+.045),tint=1.2); m.box('iron',(.13,.09,.03),(x,.05,z+.075),ch=.005); m.cyl('iron',(x-.09,.0,z+.05),(x+.09,.0,z+.05),.018,seg=8)
    m.box('iron',(2*W+.08,.018,.055),(0,H+.004,z),ch=.004)
    for s in(-1,1): m.tube('iron',[(s*(W-.02),H-.06,z+.03),(s*(W-.10),H-.20,z+.10),(s*(W-.25),H-.08,z+.06)],.009,5)
    return m
def truck(v):
    bx,by,bz=v['body']; top=by/2; wo=v['wheels']; r,w=v['wheel_radius'],v['wheel_width']; wx=abs(wo[0][0])+.12; wy=wo[0][1]-SAG; ground=wy-r; zf=min(o[2] for o in wo); m=M(73)
    cab=v['cab']; back=cab['z']+cab['size'][2]/2; roof=top+cab['size'][1]; nose=-bz/2
    # fit the front end: its roof on the cab collider's top, its back on the cab's back, its radiator on the nose
    sy=(roof+.04-ground)/2.29; sx=(bx/2-.02)/.845; dash=-.62; q=.92; zs=back-.08; zd=zs-(.60-dash)*q; f=(zd-nose)/(2.14+dash)
    def fit(P):
        z=np.where(P[:,2]>dash,zd+(P[:,2]-dash)*q,zd+(P[:,2]-dash)*f); return np.stack([P[:,0]*sx,P[:,1]*sy+ground,z],1)
    m.use(front_end().warp(fit)); fy=lambda y:y*sy+ground
    # chassis, springs and axles
    lo=-top+.04; xs=.40
    for s in(-1,1): m.beam('iron',(s*xs,lo,nose+.02),(s*xs,lo,bz/2),.09,.15)
    for z in(zd+.1,0,bz/2-.12): m.beam('iron',(-xs,lo,z),(xs,lo,z),.08,.10)
    for z in sorted({o[2] for o in wo}):
        m.cyl('iron',(-wx+w/2,wy,z),(wx-w/2,wy,z),.045,seg=10); z>0 and m.ball('iron',(0,wy,z),(.14,.14,.16),12)
        for s in(-1,1): [m.tube('iron',[(s*.56,lo-.02,z-.45),(s*.56,wy+.04+k*.026,z),(s*.56,lo-.02,z+.45)],.013,5) for k in range(3)]
    # wings and running boards
    x0,x1=wx-w/2-.07,wx+w/2+.05; rb=fy(.555); rear=min(o[2] for o in wo if o[2]>0)
    for s in(-1,1):
        wing(m,s,wy+.05,zf,-.1,2.3,r+.17,x0,x1,(rb+.01,zf+r+.42))
        for z in sorted({o[2] for o in wo if o[2]>0}): wing(m,s,wy+.05,z,.25,pi-.25,min(r+.17,top-wy-.09),x0,x1)
        a,b=zf+r+.36,rear-r-.12; c=(a+b)/2; m.box('wood',(x1-x0-.02,.045,b-a),(s*(x0+x1)/2,rb,c)); [m.box('brass',(.018,.010,b-a-.03),(s*(x0+(x1-x0)*(.2+.2*i)),rb+.026,c),ch=0) for i in range(4)]; m.box('iron',(x1-x0,.03,.05),(s*(x0+x1)/2,rb-.03,c)); [m.beam('iron',(s*xs,lo-.03,z),(s*(x1-.06),rb-.04,z),.045) for z in(a+.15,b-.15)]
    x=-(x0+x1)/2; m.box('wood_dark',(x1-x0-.06,.21,.46),(x,rb+.13,c+.1),tint=1.2); [m.box('iron',(x1-x0-.05,.215,.028),(x,rb+.13,c+.1+z),ch=.004) for z in(-.15,.15)]
    # bumper with the winch drum on it
    g=v.get('rig'); h=g['head'] if g else [0,fy(.72),nose-.10]; yb=fy(.72)
    m.tube('iron',[(-wx,yb,nose-.02),(-wx+.2,yb,nose-.20),(wx-.2,yb,nose-.20),(wx,yb,nose-.02)],.040,8); m.box('wood',(1.45,.12,.045),(0,yb,nose-.245),vary=0); [m.beam('iron',(s*xs,lo,nose+.05),(s*.5,yb,nose-.19),.05) for s in(-1,1)]
    if g and g.get('winch'):
        y=yb+.15; z=nose-.13; m.cyl('iron',(-.27,y,z),(.27,y,z),.045,seg=12); [m.tube('canvas',[(-.20+i*.0405,y+math.cos(t)*.078,z+math.sin(t)*.078) for t in np.linspace(0,2*pi,11)],.020,5) for i in range(11)]
        for s in(-1,1): m.lathe('iron',[(0,-.012),(.115,-.012),(.115,-.012),(.115,.012),(.115,.012),(0,.012)],(s*.25,y,z),R(0,0,pi/2),18); m.box('iron',(.035,.20,.13),(s*.30,y-.03,z))
    # tail: lamps, hitch, exhaust
    for s in(-1,1): m.lathe('brass',[(0,-.05),(.05,-.04),(.055,0)],(s*(bx/2-.18),top-.17,bz/2+.02),R(pi/2),12); m.lathe('paint_w',[(.05,0),(0,.02)],(s*(bx/2-.18),top-.17,bz/2+.02),R(pi/2),12,(.75,.06,.03))
    m.box('wood',(bx-.12,.12,.05),(0,top-.19,bz/2-.01))
    if v.get('hitch'): hx,hy,hz=v['hitch']; m.beam('iron',(hx,hy,bz/2-.3),(hx,hy,hz+.05),.10,.09); m.cyl('iron',(hx,hy+.03,hz),(hx,hy+.09,hz),.025,seg=8); m.ball('steel',(hx,hy+.12,hz),.05,12)
    ex,ez=bx/2-.10,back-.03; m.tube('iron',[(.45,lo,zd),(ex-.12,lo-.04,zd+.5),(ex,rb+.08,ez-.05),(ex,rb+.16,ez),(ex,roof+.28,ez),(ex,roof+.38,ez+.07)],.034,8); m.lathe('iron',[(.052,0),(.052,.62)],(ex,top+.18,ez),None,12,.8)
    n={'Body':m,'Wheel':wheel(r,w)}; b=v['bed']
    if b['kind']=='sides': side_bed(m,b,top,None); n['Tailgate']=side_gate(b)
    marks={'smoke':[ex,roof+.42,ez+.09],'eye':[-.38*sx,fy(1.80),zd+(.18-dash)*q]}
    return n,marks
if __name__=='__main__':
    V_={v['id']:v for v in json.load(open(ROOT+'/data/vehicles.json'))['vehicles']}; p=ROOT+'/assets/models/look3/marks.json'; K=json.load(open(p)) if os.path.exists(p) else {}
    for k in sys.argv[sys.argv.index('--')+1:]:
        n,K[k]=truck(V_[k]); glb(f'{ROOT}/assets/models/look3/{k}.glb',n); K[k]={a:[round(float(c),3) for c in b] for a,b in K[k].items()}
    json.dump(K,open(p,'w'),indent=1)
