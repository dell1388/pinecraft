import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
def pine(i,H=15.,snow=False):
    m=M(100+i); r=m.r; tr=[(math.sin(y*.3+i)*.10*y/H,y,math.cos(y*.27+i)*.10*y/H) for y in np.linspace(-.4,H*.97,10)]; m.tube('bark_pine',tr,[.34,.27,.24,.21,.18,.15,.12,.09,.06,.02],11,bump=.09)
    for k in range(9): a=r.uniform(0,6.28); y=r.uniform(1.0,3.2); m.tube('bark_pine',[(0,y,0),(math.cos(a)*r.uniform(.5,1.1),y-.12,math.sin(a)*r.uniform(.5,1.1))],[.035,.01],5)
    y=2.5; k=0
    while y<H-.2:
        t=(y-2.5)/(H-2.5); L=(3.3*(1-t)**.82+.40)*(1 if y>3.3 else .72); n=9 if t<.75 else 6
        for j in range(n):
            a=j/n*6.283+k*.9+r.normal(0,.12); l=L*r.uniform(.8,1.12); dr=-.34+.62*t+r.normal(0,.07); d=V(math.cos(a)*math.cos(dr),math.sin(dr),math.sin(a)*math.cos(dr)); side=nz(np.cross(d,V(0,1,0))); up=np.cross(side,d)
            for roll in(-.42,.42):
                s_=side*math.cos(roll)+up*math.sin(roll); sh=.62+.40*t+r.uniform(-.07,.07); N=nz(V(d[0],.75,d[2])); m.card('pine',(0,y,0),d,s_,l,l*.80,N,(sh,sh,sh),bend=l*.09*(1 if roll>0 else -1)*0+.0,seg=2)
                if snow and roll>0: m.card('pine_snow',V(0,y+.05,0)+d*l*.12,d,side,l*.86,l*.64,V(0,1,0),1.,seg=2)
        y+=.40+.34*(1-t); k+=1
    return m
def broad(i,leaf,bark='bark_oak',H=9.5,W=1.):
    m=M(200+i); r=m.r; tips=[]
    def br(p,d,L,rad,lv):
        pts=[p];q=p.copy();dd=d.copy()
        for _ in range(4): dd=nz(dd+r.normal(0,.14,3)+V(0,.07,0)); q=q+dd*L/4; pts.append(q)
        m.tube(bark,pts,np.linspace(rad,rad*.60,5),max(5,12-lv*3),bump=.08 if lv<2 else 0)
        if lv>=3: tips.append(q); return
        if lv>=2: tips.append(pts[2])
        for k in range([5,4,3][lv]):
            a=k/[5,4,3][lv]*6.283+r.uniform(0,1); sp=[.85,.75,.8][lv]; x=nz(np.cross(dd,V(.3,.2,1))); y=np.cross(dd,x); br(pts[-1] if k else pts[3],nz(dd*math.cos(sp)+(x*math.cos(a)+y*math.sin(a))*math.sin(sp)*W+V(0,.12,0)),L*r.uniform(.60,.80),rad*.58,lv+1)
    for a in np.arange(6)/6*6.28: m.tube(bark,[(math.cos(a)*.95,-.25,math.sin(a)*.95),(math.cos(a)*.45,.12,math.sin(a)*.45),(math.cos(a)*.12,.9,math.sin(a)*.12)],[.07,.17,.2],7)
    br(V(0,-.3,0),V(.05,1,.03),H*.36,.40,0); T=np.array(tips); c=T.mean(0)-V(0,1.2,0)
    for p in T:
        for _ in range(3):
            q=p+r.normal(0,.42,3); n=nz(q-c); e=nz(np.cross(n+r.normal(0,.55,3),V(0,1,.1))); u=nz(np.cross(e,n)); s_=r.uniform(1.5,2.3); g=.60+.45*np.clip((q[1]-T[:,1].min())/np.ptp(T[:,1]),0,1)+r.uniform(-.08,.08); m.card(leaf,q-e*s_/2,e,u,s_,s_,nz(n+V(0,.35,0)),(g,g,g))
    return m
def palm(i,H=8.):
    m=M(300+i); r=m.r; ln=r.uniform(.8,2.0); a=r.uniform(0,6.28); f=lambda t:V(math.cos(a)*ln*t*t,H*t-.3,math.sin(a)*ln*t*t); m.tube('bark_palm',[f(t) for t in np.linspace(0,1,13)],np.r_[.33,.23,np.linspace(.2,.14,11)],11,bump=.05); top=f(1)
    for k in range(24):
        a=k*2.4; e=1.05-k/24*1.75; L=r.uniform(3.,3.8); d=V(math.cos(a),0,math.sin(a)); side=V(-d[2],0,d[0])
        for w in(-.5,.5):
            s_=nz(side*math.cos(w)+V(0,1,0)*math.sin(w)); n=8; P=[];U=[]; q=top.copy(); an=e
            for j in range(n+1):
                t=j/n; dd=d*math.cos(an)+V(0,1,0)*math.sin(an); half=(side*(1 if w>0 else -1)*.62+V(0,-.32,0))
                P.append([q,q+half*L*.40]); U.append([(t,.5),(t,0 if w<0 else 1)]); q=q+dd*L/n; an-=.23
            g=.72+.4*(1-k/24); m.grid('palm',P,np.array(U),(g*(1.25 if k>20 else 1),g,g*.9),both=False)
    for k in range(5): m.ball('leather',top+V(math.cos(k*1.3)*.22,-.25,math.sin(k*1.3)*.22),.13,10)
    return m
def clump(name,w,h,n,seed):
    m=M(seed)
    for k in range(n): a=k/n*3.1416+m.r.uniform(-.2,.2); d=V(math.cos(a),0,math.sin(a)); o=V(-d[2],0,d[0])*m.r.uniform(-.12,.12)*w; m.card(name,o+V(0,h/2-.02,0)-d*w/2,d,V(0,1,0),w,h,V(0,1,0))
    return m
def bush(leaf,seed,s=1.):
    m=M(seed)
    for k in range(26): n=nz(m.r.normal(size=3)*V(1,.7,1)+V(0,.4,0)); q=n*V(.75,.55,.75)*s+V(0,.45*s,0); e=nz(np.cross(n,V(.1,1,.2))); z=s*m.r.uniform(.8,1.2); g=.62+.4*max(0,n[1]); m.card(leaf,q-e*z/2,e,np.cross(e,n),z,z,nz(n+V(0,.4,0)),(g,g,g))
    return m
def dead(seed):
    m=M(seed)
    def br(p,d,L,rad,lv):
        pts=[p]; q=p
        for _ in range(4): d=nz(d+m.r.normal(0,.2,3)); q=q+d*L/4; pts.append(q)
        m.tube('wood_grey',pts,np.linspace(rad,rad*.45,5),max(5,10-2*lv),bump=.1)
        if lv<3:
            for k in range(3): br(pts[2+k%3],nz(d+m.r.normal(0,.75,3)+V(0,.1,0)),L*.6,rad*.45,lv+1)
    br(V(0,-.3,0),V(0,1,0),4.,.26,0); return m
def cactus(seed):
    m=M(seed); r=m.r
    def arm(p,rad):
        a=np.arange(20); prof=rad*(1+.09*np.cos(a*np.pi)); n=len(p); m.tube('cloth',p,np.r_[np.full(n-1,rad),rad*.35],20,(.36,.45,.22),caps='cloth',bump=0.)
        for j in range(10): t=j/10*6.283; m.tube('cloth',[V(*q)+V(math.cos(t),0,math.sin(t))*rad*(1. if i<n-1 else .35) for i,q in enumerate(p)],rad*.13,5,(.48,.56,.28))
    H=r.uniform(3.4,4.6); arm([(0,y,0) for y in(-.2,1,2,H-.15,H)],.27)
    for s_ in(1,-1): y=r.uniform(1.2,2.1); arm([(s_*.2,y,0),(s_*.62,y+.05,0),(s_*.8,y+.35,0),(s_*.82,y+1.2,0),(s_*.82,y+1.5,0)],.17)
    return m
def log(bark,seed,L=4.2,r=.34):
    m=M(seed); m.tube(bark,[(math.sin(z)*.015,0,z) for z in np.linspace(-L/2,L/2,7)],np.linspace(r*1.05,r*.93,7),18,caps='ends',bump=.035)
    for k in range(3): a=m.r.uniform(0,6.28); z=m.r.uniform(-1.5,1.5); m.cyl(bark,(math.cos(a)*r*.8,math.sin(a)*r*.8,z),(math.cos(a)*r*1.25,math.sin(a)*r*1.25,z+.05),.05,.045,8,caps='ends')
    return m
which=sys.argv[-1]
G={'a':lambda:[pine(i,[15,12.5,17][i]).save(f'pine{i}') for i in range(3)],
'b':lambda:[broad(i,'oak').save(f'oak{i}') for i in range(3)]+[broad(4,'autumn',H=8.5).save('autumn0')],
'c':lambda:[palm(i,[7.5,9.,6.2][i]).save(f'palm{i}') for i in range(3)]+[clump('tuft',.62,.42,3,1).save('tuft'),clump('dry',.75,.62,3,2).save('dry'),clump('flowers',.6,.5,3,3).save('flowers'),bush('bush',4).save('bush'),dead(5).save('dead'),cactus(6).save('cactus0'),cactus(7).save('cactus1'),clump('palm',2.0,1.3,4,8).save('fern')]+[pine(i,[13,10.5,15][i],True).save(f'pinesnow{i}') for i in range(3)],
'd':lambda:[broad(8,'ghost','bark_ghost',H=13,W=1.15).save('ghost0')]+[(lambda m:(m.rock(k,(0,0,0),(1.2,.95,1.),i*7+3,14+i*2,20),m.save(f'{k}{i}')))(M(i)) for k in('rock','rock_red') for i in range(4)]+[log(b,i).save('log_'+b[5:]) for i,b in enumerate(('bark_pine','bark_oak','bark_ghost'))]}
G[which]()
