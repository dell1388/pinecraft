import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
FD=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','fonts'); 
def font(k):
    for r,_,fs in os.walk(FD):
        for f in sorted(fs):
            if f.lower().startswith(k.lower()) and f.lower().endswith(('.ttf','.otf')) and 'italic' not in f.lower(): return os.path.join(r,f)
FT=font('IMFell') or font('IM')
def window(m,at,rot,w=.9,h=1.1,lit=True):
    X=m.X.copy(); o=M(5); fr='wood_dark'
    for s in(-1,1): o.box(fr,(.1,h+.2,.16),(s*(w/2+.05),0,0)); o.box('paint_shut',(w*.48,h+.1,.05),(s*(w*.76+.08),0,.07),R(0,s*.12,0),(.30,.42,.36)); [o.box('paint_shut',(w*.36,.05,.02),(s*(w*.76+.08),y,.105),R(0,s*.12,0),(.24,.35,.30)) for y in np.arange(-h*.4,h*.45,.11)]
    for s in(-1,1): o.box(fr,(w+.34,.11,.19),(0,s*(h/2+.05),0))
    o.box(fr,(.045,h,.07),(0,0,0)); o.box(fr,(w,.045,.07),(0,0,0)); o.box('glow' if lit else 'glass',(w,h,.02),(0,0,-.03),tint=(1,.8,.5) if lit else 1.,vary=0); m.use(o,at,rot)
def door(m,at,rot,w=1.05,h=2.1,col=(.40,.20,.13)):
    o=M(6)
    for i in range(5): o.box('wood_dark',(w/5-.008,h,.07),((i-2)*w/5,h/2,0),tint=1.15,vary=.2)
    for y in(.35,1.75): o.box('iron',(w*.8,.07,.03),(-.08,y,.05)); 
    for s in(-1,1): o.box('wood',(.13,h+.16,.2),(s*(w/2+.06),h/2+.05,0))
    o.box('wood',(w+.42,.16,.24),(0,h+.1,0)); o.lathe('brass',[(.0,0),(.03,.0),(.045,.03),(.0,.06)],(w*.36,1.02,.05),R(math.pi/2),10); m.use(o,at,rot)
def lantern(m,p,lit=True,s=1.):
    o=M(7); o.lathe('iron',[(0,0),(.10,0),(.10,0),(.10,.03),(.10,.03),(.07,.05)],seg=12); o.lathe('glow' if lit else 'glass',[(.06,.05),(.075,.12),(.06,.24)],seg=12)
    for a in np.arange(4)*1.571: o.beam('iron',(math.cos(a)*.088,.03,math.sin(a)*.088),(math.cos(a)*.088,.26,math.sin(a)*.088),.012)
    o.lathe('iron',[(.10,.25),(.10,.27),(.10,.27),(.045,.34),(.045,.34),(.045,.37),(0,.38)],seg=12); o.tube('iron',[(math.cos(t)*.06,.38+math.sin(t)*.07,0) for t in np.linspace(0,3.14,8)],.007,5); m.use(o,p,sc=s)
def barrel(m,p,rot=None,s=1.,top='wood'):
    o=M(int(abs(p[0]*31+p[2]*17))+1)
    for k in range(16):
        a=k/16*6.283; P=[]
        for w in(-.5,.5): P.append([(math.cos(a+w*.385)*r,y,math.sin(a+w*.385)*r) for r,y in((.27,0),(.315,.2),(.335,.42),(.315,.64),(.27,.84))])
        o.grid('wood',np.array(P).transpose(1,0,2),None,1.*(1+o.r.uniform(-.16,.12)),flip=True)
    for y,r in((.07,.29),(.24,.327),(.60,.327),(.77,.29)): o.lathe('iron',[(r+.006,y-.025),(r+.012,y+.025)],seg=24)
    o.lathe(top,[(.255,.79),(.0,.79)],seg=16); m.use(o,p,rot,s)
def crate(m,p,s=(.8,.6,.6),yaw=0.,open_=False):
    o=M(int(abs(p[0]*13+p[2]*7))+2); x,y,z=np.array(s)/2
    for f in(-1,1):
        for i in range(4): o.box('wood',(2*x,y/2-.01,.025),(0,(i+.5)*y/2,f*z),vary=.18); o.box('wood',(.025,y/2-.01,2*z),(f*x,(i+.5)*y/2,0),vary=.18)
        for q in(-1,1): o.box('wood_dark',(.07,2*y,.03),(q*(x-.03),y,f*(z+.02)),tint=1.3); o.box('wood_dark',(.03,2*y,.07),(q*(x+.02),y,f*(z-.0)),tint=1.3)
    if not open_: [o.box('wood',(2*x+.06,.03,z/2-.008),(0,2*y+.01,(i-1.5)*z/2),vary=.18) for i in range(4)]
    m.use(o,p,R(0,yaw,0))
def banner(m,p,h=4.2,col=(.62,.13,.10),yaw=0.):
    o=M(8); o.cyl('wood_dark',(0,-.3,0),(0,h,0),.05,.035,8); o.ball('brass',(0,h+.04,0),.07,10); o.cyl('wood_dark',(-.05,h-.25,0),(1.0,h-.25,0),.022,.02,6)
    P=np.array([[(.08+x*.88,h-.27-y*1.75-(0.28*(1-abs(x*2-1)) if y>.98 else 0)*-1*0,.06*math.sin(y*5+x*3)*y) for x in np.linspace(0,1,9)] for y in np.linspace(0,1,12)]); P[-1,:,1]-=.30*(1-np.abs(np.linspace(-1,1,9))); o.grid('cloth',P,None,col,both=True)
    for y in(.05,.80): Q=P[[int(y*11),int(y*11)+1]]*[1,1,1]; [o.grid('cloth',Q+[0,0,s*.006],None,(.92,.70,.30),both=True) for s in(1,-1)]
    m.use(o,p,R(0,yaw,0))
def lodge(snow=False,sign='TRADING POST'):
    m=M(21); m.r=np.random.default_rng(4); W,D,H=4.4,3.1,2.9
    for s,a,b in((1,(-W,0,D),(W,0,D)),(-1,(-W,0,-D),(W,0,-D))): m.logs('bark_pine',a,b,H,.16,1.22,y=.35,holes=[(3.85,5.0,.3,2.62),(1.25,2.2,1.2,2.4),(6.55,7.5,1.2,2.4)] if s>0 else ())
    for x in(-W,W): m.logs('bark_pine',(x,.14,-D),(x,.14,D),H,.16,1.22,y=.35,holes=[(2.6,3.55,1.15,2.35)])
    m.box('wood_dark',(2*W-.3,.05,2*D-.3),(0,.45,0),tint=.5); m.box('wood_dark',(2*W-.4,H,2*D-.4),(0,H/2+.3,0),tint=.16)
    for x in(-W-.05,W+.05):
        n=11
        for i in range(n):
            z=(i-5)/5.5*D; h=(1-abs(z)/(D+.05))*2.25; 
            if h>.1: m.box('wood',(.07,h,D*2/n-.01),(x,.3+H+h/2,z),vary=.16)
        window(m,(x*1.012,4.1,0),R(0,math.copysign(math.pi/2,x),0),.6,.7)
    m.roof('shingle',-W,W,D,H+.28,5.65,.7,.10,snow=.16 if snow else 0)
    for i in range(26): m.rock('rock',(-W-.1+(i%13)*.74,.12,D+.02 if i<13 else -D-.02),(.46,.30,.28),i,12,7,tint=1.15)
    window(m,(-W+1.72,1.85,D+.12),R()); window(m,(W-1.78,1.85,D+.12),R()); door(m,(.02,.42,D+.10),R())
    # chimney in rubble, wider at the hearth
    for y,w in((0,.95),(.9,.92),(1.8,.86),(2.7,.70),(3.4,.58),(4.2,.54),(5.0,.52),(5.7,.52)): m.box('stone',(w*1.1,.95,w*1.6),(-W-.62,y+.42,-.6),ch=.06,skew=.03,vary=.08)
    m.box('stone',(.85,.16,1.12),(-W-.62,6.62,-.6),ch=.03,tint=.8); m.cyl('iron',(-W-.62,6.6,-.6),(-W-.62,7.0,-.6),.15,.14,12)
    # porch
    for i in range(22): m.box('wood_grey',(8.8/22-.012,.06,1.95),(-4.2+i*.4,.42,D+1.12),vary=.16)
    m.box('wood_dark',(8.9,.18,.12),(0,.30,D+2.05)); 
    for x in(-4.25,-1.5,1.5,4.25):
        m.cyl('bark_pine',(x,.0,D+1.95),(x,2.75,D+1.95),.11,.095,10,tint=1.25)
        for s in(-1,1): m.beam('wood',(x,2.2,D+1.95),(x+s*.5,2.7,D+1.95),.08)
    m.beam('wood',(-4.75,2.8,D+1.95),(4.75,2.8,D+1.95),.16,.18)
    P=np.array([[(x,3.45-.70*t-.02*math.sin(x*2),D+.05+t*2.45) for x in np.linspace(-5.0,5.0,15)] for t in(0,.33,.66,1)]); m.grid('shingle',P+V(0,.06,0)); m.grid('wood_dark',P,None,.8,flip=True)
    if snow: m.grid('snow',P+V(0,.18,0)); m.tube('snow',P[-1]+V(0,.10,0),.10,8)
    m.beam('wood',(-5,2.74,D+2.5),(5,2.74,D+2.5),.05,.14)
    for x0,x1 in((-4.25,-1.5),(1.5,4.25)):
        for y in(.85,1.28): m.cyl('bark_pine',(x0,y,D+1.95),(x1,y,D+1.95),.05,.045,8,tint=1.3)
        for x in np.linspace(x0+.4,x1-.4,5): m.cyl('bark_pine',(x,.45,D+1.95),(x,1.28,D+1.95),.032,.03,6,tint=1.3)
    for i in range(2): m.box('wood_grey',(2.0,.16,.36),(0,.10+i*.16,D+2.62-i*.34))
    m.box('wood_dark',(3.9,.66,.07),(0,3.62,D+2.42),R(-.12),tint=1.1,ch=.02); m.box('wood',(4.05,.07,.10),(0,3.97,D+2.38),R(-.12)); m.box('wood',(4.05,.07,.10),(0,3.27,D+2.46),R(-.12))
    m.text(sign,FT,.44,(0,3.60,D+2.475),R(-.12),'paint_w',.015,(.96,.84,.52)); lantern(m,(-1.5,2.22,D+2.12)); lantern(m,(1.5,2.22,D+2.12)); return m
def props(m,items):
    for f,*a in items: f(m,*a)
    return m
def stairs(m,a,b,w=.8,n=10):
    a,b=np.array(a,float),np.array(b,float)
    sd=nz(np.cross(b-a,V(0,1,0)))*w/2
    for s in(1,-1): m.beam('wood',a+sd*s,b+sd*s,.07,.2)
    for i in range(n): p=a+(b-a)*(i+.5)/n; m.beam('wood_grey',p-sd,p+sd,.24,.045)
def tower(snow=False):
    m=M(31); H=7.4; c=lambda t:1.9-.65*t
    for x in(-1,1):
        for z in(-1,1): m.cyl('bark_pine',(x*c(0),-.3,z*c(0)),(x*c(1),H+2.5,z*c(1)*1.),.15,.11,11,tint=1.25)
    for k in range(3):
        t0,t1=k/3+.02,(k+1)/3
        for ax in(0,1):
            for s in(-1,1):
                f=lambda u,t:(u*c(t),t*H,s*c(t)) if ax==0 else (s*c(t),t*H,u*c(t))
                m.cyl('bark_pine',f(-1,t0),f(1,t1),.065,.055,8,tint=1.15); m.cyl('bark_pine',f(1,t0),f(-1,t1),.065,.055,8,tint=1.15); m.cyl('bark_pine',f(-1.08,t1),f(1.08,t1),.08,.08,8,tint=1.2)
    for i in range(16): m.box('wood_grey',(.255,.07,4.1),(-2.0+i*.267,H+.04,0),vary=.15)
    for s in(-1,1):
        for y in(.55,1.05): m.cyl('bark_pine',(-2,H+y,s*2),(2,H+y,s*2),.05,.05,8,tint=1.3); m.cyl('bark_pine',(s*2,H+y,-2),(s*2,H+y,2),.05,.05,8,tint=1.3)
        for x in(-2,-1,0,1,2): m.cyl('bark_pine',(x,H,s*2),(x,H+1.1,s*2),.045,.045,7,tint=1.3); m.cyl('bark_pine',(s*2,H,x),(s*2,H+1.1,x),.045,.045,7,tint=1.3)
        m.plank_wall('wood',(-1.2,0,s*1.2),(1.2,0,s*1.2),.95,y=H+.05); m.plank_wall('wood',(s*1.2,0,-1.2),(s*1.2,0,1.2),.95,y=H+.05)
    m.lathe('shingle',[(2.75,H+2.45),(1.5,H+3.2),(.0,H+4.15)],seg=4,rot=R(0,math.pi/4)); m.lathe('wood_dark',[(.0,H+2.5),(2.7,H+2.42)],seg=4,rot=R(0,math.pi/4))
    if snow: m.lathe('snow',[(2.72,H+2.54),(1.5,H+3.33),(.0,H+4.30)],seg=4,rot=R(0,math.pi/4))
    lantern(m,(0,H+1.9,0),s=1.4); stairs(m,(3.6,0,1.2),(1.2,H*.36,1.9),.7,9); m.beam('wood',(.5,H*.36,1.5),(.5,H+.3,1.35),.07); m.beam('wood',(1.1,H*.36,1.5),(1.1,H+.3,1.35),.07)
    for i in range(15): m.beam('wood',(.5,H*.36+.3+i*.31,1.49-i*.01),(1.1,H*.36+.3+i*.31,1.49-i*.01),.045)
    return m
def portal():
    m=M(41); r=m.r
    for s in(-1,1): m.box('wood',(.42,3.0,.42),(s*1.6,1.5,0),R(0,0,-s*.05),ch=.03,tint=.9); m.beam('wood',(s*1.5,2.1,.05),(s*.75,2.9,.05),.22,.22,tint=.85)
    m.box('wood',(4.5,.5,.5),(0,3.15,.02),R(0,0,.015),ch=.04,tint=.85)
    for k in range(1,6):
        for s in(-1,1): m.box('wood_dark',(.3,2.9,.3),(s*1.55,1.45,-k*1.5),tint=1.1/(1+k*.4))
        m.box('wood_dark',(3.6,.3,.3),(0,3.0,-k*1.5),tint=1.1/(1+k*.4))
    for s in(-1,1): m.box('rock',(.3,3.6,9),(s*1.85,1.6,-4.6),tint=.22)
    m.box('rock',(4,.3,9),(0,3.35,-4.6),tint=.22); m.box('rock',(4,4,.2),(0,1.6,-9),tint=.03)
    for i in range(46): # the rock face round the mouth
        a=r.uniform(-.35,3.5); d=r.uniform(3.5,6.6); x,y=math.cos(a)*d*1.35,math.sin(a)*d*.92+.6; z=-1.4-abs(d-3.4)*.55+r.normal(0,.35)
        m.rock('rock',(x,y,z),r.uniform(1.0,2.0)*V(1.1,.95,1.),i+50,14,12,rot=R(0,r.uniform(0,6),0),tint=1.12)
    for i in range(22): x=r.choice([-1,1])*r.uniform(2.2,5.2); m.rock('rock',(x,.12,r.uniform(.2,2.6)),r.uniform(.16,.5),i+200,12,7,tint=1.1)
    lantern(m,(-1.12,2.28,.32)); m.box('wood_grey',(1.9,.55,.06),(0,3.18,.32),R(0,0,-.05)); m.text('OLD NO. 3',FT,.36,(0,3.17,.36),R(0,0,-.05),'paint_w',.008,(.92,.86,.70)); return m
def rails(L=12):
    m=M(43)
    for i in range(int(L/.7)): m.box('wood_grey',(1.7*m.r.uniform(.9,1.08),.12,.2),(m.r.normal(0,.03),.04,-i*.7),R(0,m.r.normal(0,.04),0),tint=.9,vary=.2)
    for s in(-.42,.42): m.box('iron',(.045,.09,L),(s,.145,-L/2+.2),tint=1.2); m.box('iron',(.09,.015,L),(s,.105,-L/2+.2))
    return m
def minecart():
    m=M(44)
    B=[(-.45,.45,-.65),(.45,.45,-.65),(.45,.45,.65),(-.45,.45,.65)]; T=[(-.62,1.15,-.85),(.62,1.15,-.85),(.62,1.15,.85),(-.62,1.15,.85)]
    for i in range(4):
        j=(i+1)%4; m.grid('iron',[[B[i],B[j]],[T[i],T[j]]],None,1.1,both=True); m.beam('iron',B[i],T[i],.05); m.beam('iron',T[i],T[j],.07,.07,tint=1.3)
        for u in(.2,.4,.6,.8): p=(np.array(T[i])*(1-u)+np.array(T[j])*u)*[1.01,.96,1.01]; m.ball('iron',p,.02,6)
    m.box('wood_dark',(.6,.14,1.7),(0,.40,0))
    for x in(-.42,.42):
        for z in(-.45,.45): m.lathe('iron',[(0,-.03),(.23,-.03),(.23,-.03),(.23,0),(.23,0),(.19,.005),(.19,.005),(.19,.05),(.19,.05),(.08,.05),(.05,.08),(0,.08)],(x,.32,z),R(0,0,math.pi/2 if x>0 else -math.pi/2),18)
    for i in range(26): m.rock('rock',(m.r.uniform(-.45,.45),1.1+m.r.uniform(-.05,.22),m.r.uniform(-.65,.65)),m.r.uniform(.12,.23),i,10,6,tint=(1.25,.85,.55) if i%3 else (1.5,1.15,.45))
    return m
def headframe():
    m=M(45); H=8.6
    for x in(-1.3,1.3): m.cyl('wood',(x*1.35,-.3,-1.2),(x*.55,H,0),.17,.15,8); m.cyl('wood',(x*1.35,-.3,3.8),(x*.55,H-.4,.2),.16,.14,8)
    for t in(.18,.42,.66,.86):
        w=1.3*(1.35-.8*t); z0=-1.2*(1-t); z1=3.8-3.6*t
        for z in(z0,z1): m.beam('wood',(-w-.15,H*t,z),(w+.15,H*t,z),.16)
        for s in(-1,1): m.beam('wood',(s*w,H*t,z0-.1),(s*w,H*t,z1+.1),.15)
        if t<.8: w2=1.3*(1.35-.8*(t+.22)); m.beam('wood_dark',(-w,H*t,z0),(w2,H*(t+.22),-1.2*(1-t-.22)),.10); m.beam('wood_dark',(w,H*t,z0),(-w2,H*(t+.22),-1.2*(1-t-.22)),.10); [m.beam('wood_dark',(s*w,H*t,z1),(s*w2,H*(t+.22),-1.2*(1-t-.22)),.10) for s in(-1,1)]
    m.box('wood_grey',(2.0,.12,1.6),(0,H-.1,.1)); a=np.linspace(0,6.283,33)
    m.tube('iron',[(0,H+1.05+math.sin(t)*.95,.1+math.cos(t)*.95) for t in a],.06,8,1.2); [m.beam('iron',(0,H+1.05,.1),(0,H+1.05+math.sin(t)*.92,.1+math.cos(t)*.92),.04) for t in np.arange(8)/8*6.283]; m.cyl('iron',(-.45,H+1.05,.1),(.45,H+1.05,.1),.06)
    for x in(-.42,.42): m.beam('wood',(x,H-.1,-.5),(x,H+1.1,.1),.12); m.beam('wood',(x,H-.1,.7),(x,H+1.1,.1),.12)
    m.tube('leather',[(0,H+1.0,-.88),(0,3.0,-.9),(0,.6,-.9)],.025,6,1.3); return m
def shack():
    m=M(46); r=m.r; W,D=2.4,1.8
    m.plank_wall('wood_grey',(-W,0,-D),(W,0,-D),2.7,w=.25); m.plank_wall('wood_grey',(-W,0,-D),(-W,0,D),2.6,w=.25,top=lambda t:2.7-.7*t); m.plank_wall('wood_grey',(W,0,-D),(W,0,D),2.6,w=.25,top=lambda t:2.7-.7*t)
    m.plank_wall('wood_grey',(-W,0,D),(-.4,0,D),2.0,w=.25); m.plank_wall('wood_grey',(.8,0,D),(W,0,D),1.95,w=.25)
    for x in(-W,-.4,.8,W): m.box('wood_dark',(.14,2.1,.14),(x,1.05,D))
    for i in range(20):
        if i in(5,6,12): continue
        x=-W-.2+i*.27; m.beam('wood_grey',(x,2.85,-D-.3),(x+r.normal(0,.03),2.0+r.normal(0,.03),D+.5),.25,.035,tint=.95,vary=.2)
    m.beam('wood_dark',(-W-.3,2.05,D),(W+.3,2.05,D),.12); m.box('wood_dark',(2*W-.2,.05,2*D-.2),(0,.05,0),tint=.5); return m
def stall(col=(.62,.14,.10)):
    m=M(47); W,D=2.0,1.5
    for x in(-W,W):
        for z in(-D,D): m.cyl('bark_palm',(x,-.3,z),(x*1.02,2.5+(.35 if z<0 else 0),z),.075,.06,9)
    P=m.sheet('cloth',[(-W-.3,2.95,-D-.3),(W+.3,2.95,-D-.3),(W+.3,2.5,D+.5),(-W-.3,2.5,D+.5)],stripes=[col,(.93,.84,.66)],n=11,sag=.16)
    for i in range(10): a=P[-1][i]; b=P[-1][i+1]; c=(a+b)/2-V(0,.38,0); m.grid('cloth',[[a,b],[a*.5+b*.5*0+a*.5-V(0,.26,0),b-V(0,.26,0)]],None,col if i%2==0 else (.93,.84,.66),both=True); m.add('cloth',[a-V(0,.26,0),b-V(0,.26,0),c],[(0,0,1)]*3,[(0,0),(1,0),(.5,.5)],[(0,1,2),(2,1,0)],col if i%2==0 else (.93,.84,.66))
    m.beam('bark_palm',(-W,2.8,-D),(W,2.8,-D),.08); m.beam('bark_palm',(-W,2.45,D),(W,2.45,D),.07)
    for i in range(9): m.box('wood',(.42,.05,.75),(-1.7+i*.43,.95,.9),vary=.15)
    for x in(-1.7,0,1.7): m.box('wood_dark',(.09,.93,.6),(x,.47,.9))
    m.sheet('cloth',[(-1.2,.985,.5),(1.2,.985,.5),(1.2,.985,1.28),(-1.2,.985,1.28)],(.24,.42,.46),0); 
    for x,z,s in((-1.5,.8,1),(-1.1,1.0,.8),(1.4,.9,1.1)): m.lathe('leather',[(.0,0),(.10,0),(.17,.12),(.18,.22),(.10,.33),(.07,.38),(.10,.42),(.07,.42)],(x,.98,z),None,18,(1.7,1.25,.95),ell=1)
    for i in range(9): m.ball('cloth',(-.5+(i%5)*.17,1.05+.10*(i//5),.8+(i//5)*.08),.085,10,(.92,.50,.14) if i%2 else (.80,.22,.12))
    m.box('leather',(1.5,.02,1.0),(-.9,.02,-.4),tint=1.1); return m
def jar(m,p,s=1.,c=(1.7,1.15,.85)): m.lathe('leather',[(.0,0),(.16,0),(.30,.22),(.33,.42),(.22,.66),(.13,.74),(.12,.80),(.17,.86),(.13,.86)],p,R()*s,22,c)
def well():
    m=M(48)
    for k in range(3):
        for i in range(14): a=(i+k*.5)/14*6.283; m.box('stone',(.44,.27,.34),(math.cos(a)*.95,.13+k*.27,math.sin(a)*.95),R(0,-a+math.pi/2,0),ch=.05,skew=.015,vary=.15)
    for s in(-1,1): m.cyl('bark_palm',(s*1.0,.5,0),(s*1.0,2.4,0),.09,.08,9)
    m.cyl('wood',(-1.1,1.95,0),(1.1,1.95,0),.08,.08,10); m.tube('canvas',[(0,1.9,0),(0,1.2,0)],.018,6); m.roof('thatch',-1.0,1.0,.85,2.35,3.0,.25,.14); m.cyl('wood',(0,.95,0),(0,1.2,0),.13,.16,12); return m
def tent():
    m=M(49); c=(.95,.88,.70); L=2.2
    for s in(-1,1): m.sheet('canvas',[(-L,2.3,0),(L,2.3,0),(L+.05,.08,s*1.9),(-L-.05,.08,s*1.9)],c,.14,9)
    for x in(-L,L): m.cyl('bark_palm',(x,-.2,0),(x,2.5,0),.05,.04,8)
    m.cyl('bark_palm',(-L-.2,2.32,0),(L+.2,2.32,0),.04,.04,8); [m.tube('canvas',[(x,2.3,0),(x*1.75,0,z)],.012,5) for x in(-L,L) for z in(-1.4,1.4)]; m.sheet('canvas',[(-L,2.3,0),(-L,1.2,.95),(-L,.08,1.85),(-L-.1,.08,.15)],c,.05,7); return m
def fire():
    m=M(50)
    for i in range(12): a=i/12*6.283; m.rock('rock',(math.cos(a)*.72,.06,math.sin(a)*.72),(.24,.17,.2),i+9,12,7,tint=.8)
    for i in range(6): a=i/6*6.283; m.cyl('bark_oak',(math.cos(a)*.6,.06,math.sin(a)*.6),(math.cos(a)*-.05,.55,math.sin(a)*-.05),.075,.055,8,tint=.5,caps='ends')
    for i in range(13): # tongues of flame
        a=i*2.4; r=.26*math.sqrt(i/13); h=(1.25-1.6*r)*m.r.uniform(.7,1.1); q=[(math.cos(a)*r*(1-t*.6)+.09*math.sin(t*5+i),.12+t*h,math.sin(a)*r*(1-t*.6)+.09*math.cos(t*4+i)) for t in np.linspace(0,1,8)]; m.tube('fire',q,[.05,.11,.13,.12,.09,.06,.03,.004],7,(1,.55+.4*(i%3)/2,.35+.5*(i%3==2)),vary=0)
    for s in(-1,1): m.cyl('iron',(s*.95,-.1,0),(s*.95,1.45,0),.025); 
    m.cyl('iron',(-1.0,1.45,0),(1.0,1.45,0),.022); m.lathe('iron',[(0,0),(.16,.02),(.24,.14),(.24,.27),(.27,.30)],(0,.98,0),None,18); return m
def jackets():
    m=M(51)
    for s in(-1,1): m.cyl('bark_pine',(s*1.5,-.2,.3),(s*1.5,1.95,0),.05,.045,8,tint=1.3); m.cyl('bark_pine',(s*1.5,-.2,-.3),(s*1.5,1.95,0),.05,.045,8,tint=1.3)
    m.cyl('bark_pine',(-1.7,1.92,0),(1.7,1.92,0),.045,.045,8,tint=1.3)
    for i,(c,l) in enumerate(((.62,.16,.11),'cloth'),) if 0 else enumerate((((.60,.15,.11),'cloth'),((1.1,.9,.8),'leather'),((.22,.34,.46),'cloth'))):
        x=-1.0+i*1.0; ps=[('tube',([(x,1.72,0),(x,1.5,0),(x,1.2,0),(x,.82,0)],[.10,.23,.24,.29],14),{'ell':.5,'caps':'x'}),('tube',([(x-.18,1.62,0),(x-.36,1.3,.03),(x-.40,1.0,.06)],[.10,.095,.085],10),{'caps':'x'}),('tube',([(x+.18,1.62,0),(x+.36,1.3,.03),(x+.40,1.0,.06)],[.10,.095,.085],10),{'caps':'x'})]
        m.blend(l,ps,.025,5,tint=c)
        m.tube('cloth',[(x+math.cos(a)*.13,1.72,math.sin(a)*.10) for a in np.linspace(0,6.283,13)],.06,8,(.95,.88,.76)); m.tube('cloth',[(x+math.cos(a)*.295,.83,math.sin(a)*.165) for a in np.linspace(0,6.283,17)],.05,8,(.95,.88,.76)); [m.ball('cloth',(x+s*.40,.98,.06),(.10,.05,.10),10,(.95,.88,.76)) for s in(-1,1)]
        [m.ball('brass',(x,1.5-k*.17,.135+.012*k),.02,8) for k in range(4)]
    return m
def arch(txt,W=6.6):
    m=M(52)
    for s in(-1,1):
        for x in(-.45,.45):
            for z in(-.45,.45): m.cyl('wood',(s*W+x,-.4,z),(s*W+x*.75,6.4,z*.75),.13,.11,9)
        for k in range(4):
            for z in(-1,1): m.beam('wood_dark',(s*W-.45,.3+k*1.5,z*.42),(s*W+.42,1.7+k*1.5,z*.40),.09); m.beam('wood_dark',(s*W+z*.43,.3+k*1.5,-.42),(s*W+z*.40,1.7+k*1.5,.42),.09)
            m.box('wood',(1.1,.1,1.1),(s*W,1.75+k*1.5,0))
        m.lathe('shingle',[(1.05,6.4),(.55,7.2),(0,8.1)],(s*W,0,0),R(0,math.pi/4),4); m.lathe('wood_dark',[(0,6.42),(1.02,6.38)],(s*W,0,0),R(0,math.pi/4),4); m.ball('brass',(s*W,8.15,0),.12,12); lantern(m,(s*(W-.62),3.6,.5),s=1.7)
    for y in(4.75,6.05): m.beam('wood',(-W,y,0),(W,y,0),.24,.24)
    m.box('wood_dark',(2*W-1.3,1.12,.12),(0,5.4,.06),tint=.95); m.text(txt,FT,.98,(0,5.38,.15),None,'paint_w',.03,(.97,.86,.55)); m.text(txt,FT,.98,(0,5.38,-.03),R(0,math.pi),'brass',.03)
    n=int((2*W-1.4)/.38)
    for i in range(n):
        for j in range(2): m.box('cloth',(.38,.26,.03),(-W+.7+(i+.5)*.38,4.50-j*.26,.08),tint=(.95,.90,.78) if (i+j)%2 else (.10,.09,.08),ch=.002,vary=.03)
    return m
def fence(kind='log'):
    m=M(53)
    if kind=='log':
        for x in(-2,0,2): m.cyl('bark_pine',(x,-.4,0),(x,1.15,0),.09,.08,9,tint=1.25,caps='ends')
        for y in(.45,.9): m.cyl('bark_pine',(-2.1,y+.03,.08),(2.1,y-.03,.08),.06,.05,9,tint=1.3,caps='ends')
    else:
        for i in range(4): 
            z=-1.5+i*1.0; m.tube('cloth',[(0,.24,z-.46),(0,.24,z+.46)],[.25,.25],14,(.72,.17,.11) if i%2 else (.93,.87,.72),caps='cloth',ell=.95,vary=.05)
            [m.tube('leather',[(math.cos(a)*.257,.24+math.sin(a)*.245,z+q) for a in np.linspace(0,6.283,15)],.014,5) for q in(-.25,.25)]
    return m
def stand(): # little grandstand with an awning, and a timing board
    m=M(54)
    for k in range(4): 
        for j in range(3): m.box('wood',(8.,.05,.26),(0,.5+k*.45,-k*.8+j*.27),vary=.12)
        m.box('wood_dark',(8.,.35,.05),(0,.28+k*.45,-k*.8-.12+.55))
        for x in(-3.9,-1.3,1.3,3.9): m.box('wood_dark',(.12,.5+k*.45,.12),(x,.25+k*.22,-k*.8))
    for x in(-4,0,4): m.cyl('wood',(x,-.3,-3.0),(x,4.6,-3.0),.09,.08,9); m.cyl('wood',(x,-.3,.7),(x,3.7,.7),.09,.08,9)
    m.sheet('cloth',[(-4.4,4.65,-3.3),(4.4,4.65,-3.3),(4.4,3.7,1.1),(-4.4,3.7,1.1)],stripes=[(.62,.14,.10),(.93,.84,.66)],n=15,sag=.12); return m
def board():
    m=M(55)
    for x in(-1.5,1.5): m.cyl('wood',(x,-.4,0),(x,3.3,0),.1,.09,9)
    m.box('wood_dark',(3.3,2.2,.1),(0,2.1,.06),tint=.8); [m.box('wood',(3.5,.12,.16),(0,y,.06)) for y in(1.0,3.2)]
    m.text('BEST LAPS',FT,.36,(0,2.9,.12),None,'brass',.01)
    for i,(a,b) in enumerate((('1  Red pickup','1:12.4'),('2  Blue pickup','1:14.9'),('3  Green pickup','1:15.2'),('Your best','1:18.0'))): m.text(a+'   '+b,FT,.25,(0,2.46-i*.36,.12),None,'paint_w',.006,(.93,.88,.74))
    m.lathe('shingle',[(1.2,0),(0,.0)],seg=4) if 0 else None; return m
def sawmill():
    m=M(56); W,D,H=4.6,3.2,3.3
    for x in(-W,-W/3,W/3,W):
        for z in(-D,D): m.box('wood',(.24,H+.3,.24),(x,H/2,z)); [m.beam('wood',(x,H-.7,z),(x+s*.7,H,z),.12) for s in(-1,1) if abs(x+s*.7)<W+.1]
    for z in(-D,D): m.beam('wood',(-W-.2,H+.1,z),(W+.2,H+.1,z),.24,.26)
    m.plank_wall('wood',(-W,0,-D),(W,0,-D),H,w=.26); m.plank_wall('wood',(-W,0,-D),(-W,0,D),H,w=.26); [m.box('wood',(.06,(1-abs(z)/D)*1.9+.05,.27),(x,H+(1-abs(z)/D)*.95,z),vary=.15) for x in(-W,W) for z in np.arange(-D+.15,D,.28)]
    m.roof('shingle',-W,W,D,H+.2,5.6,.7); m.box('wood_dark',(9,.1,6.2),(0,.02,0),tint=.7)
    for x in(-1,1): m.box('wood',(.2,.8,.9),(x*2.4,.4,.6)); 
    m.box('wood',(6,.12,1.0),(0,.86,.6)); a=np.arange(120)/120*6.283; rr=.62+.04*((np.arange(120)%4)/3); P=np.stack([np.cos(a)*rr,np.sin(a)*rr+.98,np.full(120,.6)],1); [m.add('iron',np.r_[[[0,.98,.6+s*.004]],P+[0,0,s*.004]],[(0,0,s)]*121,np.r_[[[0,0]],P[:,:2]],[(0,1+i,1+(i+1)%120) if s<0 else (0,1+(i+1)%120,1+i) for i in range(120)],1.9) for s in(-1,1)]
    m.text('SAWMILL',FT,.62,(0,H+.13,D+.60),None,'paint_w',.02,(.96,.84,.52)) ; m.box('wood_dark',(3.6,.74,.08),(0,H+.13,D+.54)); return m
def boards(n=5,k=4):
    m=M(57)
    for j in range(k): [m.box('wood_new',(.26,.055,3.6),((i-(n-1)/2)*.28,.08+j*.075,m.r.normal(0,.04)),R(0,m.r.normal(0,.01),0),vary=.12) for i in range(n)]
    for z in(-1.2,1.2): m.box('wood_dark',(n*.28,.06,.1),(0,.02,z))
    return m
def bridge(kind):
    # timber trestle along Z, 0 at the near bank, deck at y=0
    m=M(58); L=16.
    def bent(z,h=5.): [m.cyl('bark_pine',(s*1.7,-h,z),(s*1.35,-.3,z),.16,.14,10,tint=1.2) for s in(-1,1)]; m.cyl('bark_pine',(-1.9,-.32,z),(1.9,-.32,z),.15,.15,10,tint=1.2,caps='ends'); m.cyl('bark_pine',(-1.65,-2.6,z),(1.45,-.6,z+.1),.07); m.cyl('bark_pine',(1.65,-2.6,z),(-1.45,-.6,z-.1),.07)
    def deck(z0,z1,mat='wood_grey',full=True):
        [m.cyl('bark_pine',(x,-.14,-z0),(x,-.14,-z1),.13,.12,10,tint=1.2,caps='ends') for x in(-1.2,-.4,.4,1.2)]; n=int((z1-z0)/.3)
        for i in range(n): m.box(mat,(3.5*m.r.uniform(.96,1.03),.09,.285),(m.r.normal(0,.03),.03,-(z0+(i+.5)*.3)),R(0,m.r.normal(0,.012),0),vary=.16)
        for s in(-1,1):
            for z in np.arange(z0+.3,z1,1.9): m.cyl('bark_pine',(s*1.72,-.2,-z),(s*1.76,1.1,-z),.07,.06,8,tint=1.25)
            m.cyl('bark_pine',(s*1.76,1.02,-z0),(s*1.76,1.0,-z1+.2),.06,.05,8,tint=1.3,caps='ends')
    if kind=='whole': deck(-.5,L+.5); [bent(-z) for z in(3.5,8,12.5)]
    if kind=='half': deck(-.5,8.1,'wood_new'); [bent(-z) for z in(3.5,8,12.5)]; [m.cyl('bark_pine',(x,-.14,-7.6),(x,-.14,-12.6),.13,.12,10,tint=1.2,caps='ends') for x in(-1.2,1.2)]; [m.box('wood_new',(3.5,.09,.285),(0,.03,-8.3-i*.3)) for i in(0,1,3)]
    if kind=='broken':
        deck(-.5,4.4); deck(L-3.3,L+.5); bent(-3.5); bent(-12.5)
        for i in range(7): m.box('wood_grey',(3.2,.09,.28),(m.r.uniform(-1.6,1.6),-4.3+m.r.uniform(0,.5),-5.5-i*.8),R(m.r.normal(0,.3),m.r.uniform(0,3),m.r.normal(0,.3)))
        m.cyl('bark_pine',(-1.1,-.2,-4.2),(-1.8,-4.5,-9.5),.13); m.cyl('bark_pine',(.9,-.2,-4.2),(1.4,-4.7,-7.5),.13); m.beam('wood_grey',(-.3,.02,-4.5),(-.4,-1.3,-5.6),3.0,.08) if 0 else None
    return m
def dam():
    # a stream stopped with logs, stones and packed earth; runs along X
    m=M(59); r=m.r
    for j,(z,y) in enumerate(((-.95,.0),(-.35,.0),(.25,.0),(.85,.0),(-.65,.46),(-.05,.48),(.55,.46),(-.3,.90),(.25,.90))): m.tube(['bark_pine','bark_oak'][j%2],[(-4.6+r.uniform(-.6,.4),y+.02,z),(0,y,z+.03),(4.4+r.uniform(-.4,.6),y+.04,z)],[.31,.30,.27],14,1.2,caps='ends',bump=.04)
    for i in range(44): m.rock('rock',(r.uniform(-4.2,4.2),r.uniform(-.1,.55),1.35+r.uniform(-.2,.5)),r.uniform(.18,.48),i+300,12,7,tint=1.05)
    for i in range(12): x=-4+i*.72; m.cyl('bark_oak',(x,-.6,1.22),(x+r.normal(0,.05),1.35+r.uniform(-.1,.2),1.12),.065,.05,8,tint=1.3,caps='ends')
    return m
def yardprops():
    m=M(60); barrel(m,(0,0,0)); barrel(m,(.75,0,.15)); barrel(m,(.35,0,.75)); crate(m,(-1.1,0,.1),yaw=.2); crate(m,(-1.15,.6,.05),(.6,.45,.5),-.3); crate(m,(-2.0,0,.5),(.7,.5,.7),.6,True); return m
def cans():
    m=M(61); barrel(m,(0,0,0),top='brass'); [jar(m,(.8+i*.62,0,.1*(i%2)),1-.12*i) for i in range(3)]; crate(m,(-1.0,0,0),(.9,.5,.6),.15); return m
def ruins():
    m=M(62)
    for i in range(4): x=-4.5+i*3.0; h=[4.2,4.2,4.2,2.3][i]; m.lathe('stone',[(.62,-.4),(.62,.3),(.62,.3),(.46,.45),(.43,h-.4),(.43,h-.4),(.62,h-.15),(.62,h-.15),(.62,h),(.62,h),(0,h)],(x,0,0),None,16,(1.2,1.05,.86))
    m.box('stone',(6.9,.7,1.1),(-1.5,4.55,0),ch=.06,tint=(1.2,1.05,.86)); m.rock('rock_red',(5.6,.3,1.),(1.,.6,.7),4); return m
def snowshoe_sled():
    m=M(63); 
    for s in(-1,1): m.tube('wood',[(s*.4,.45,-1.5),(s*.4,.12,-1.2),(s*.4,.03,-.8),(s*.4,.03,1.1)],.035,8); [m.cyl('wood',(s*.4,.03,z),(s*.36,.3,z),.025) for z in(-.7,.1,.9)]
    [m.box('wood',(.9,.03,.17),(0,.32,-.8+i*.2)) for i in range(10)]; [m.cyl('bark_oak',(-.45,.48+.2*(i//3),-.4+(i%3)*.24+.1*(i//3)),(.45,.48+.2*(i//3),-.4+(i%3)*.24+.1*(i//3)),.11,.11,10,caps='ends') for i in range(5)]; return m
def rootpath(L=34.):
    m=M(64); r=m.r; m.r=np.random.default_rng(12); cx=lambda z:1.5*math.sin(z*.13)+.35*math.sin(z*.41); Z=np.linspace(6,-L-6,34); up=lambda z:.55*math.sin((z+L/2)*.09)*0+.9*math.sin(np.clip(-z/L,0,1)*pi_)
    for s in(-1,1): m.tube('bark_oak',[(cx(z)+s*(.84+.10*math.sin(z*.5+s)),up(z)-.80+.05*math.sin(z*.9+s*2),z) for z in Z],[.78+.10*math.sin(i*.7+s)+(.5 if i<2 or i>31 else 0) for i in range(34)],22,1.05,bump=.07)
    for k in range(9):
        ph=k*.7; m.tube('bark_oak',[(cx(z)+math.cos(z*.22+ph)*1.45,up(z)-1.25+math.sin(z*.22+ph)*.62,z) for z in np.linspace(5,-L-5,46)],.17+.05*(k%3),10,.95,bump=.1)
    for k in range(26):
        z=-2-k*L/27; s=1 if k%2 else -1; p=V(cx(z)+s*1.4,up(z)-1.0,z); q=[p]; d=V(s*r.uniform(.3,1.),-.5,r.uniform(-.7,.7))
        for _ in range(6): d=nz(d+V(0,-.28,0)+r.normal(0,.18,3)); q.append(q[-1]+d*r.uniform(.5,1.1))
        m.tube('bark_oak',q,np.linspace(.20,.03,7),8,.95,bump=.1)
    return m
pi_=math.pi
def logspan(L=13.,n=6):
    m=M(65)
    for i in range(n): x=(i-(n-1)/2)*.62; m.tube('bark_oak',[(x+.02*math.sin(z),-.30+.03*math.sin(z*.4+i),z) for z in np.linspace(1.4+m.r.uniform(0,.5),-L-1.2-m.r.uniform(0,.6),9)],np.linspace(.34,.27,9),16,1.15,caps='ends',bump=.04)
    for z in(.4,-L*.35,-L*.68,-L-.4): m.tube('canvas',[(x,.045+.012*math.cos(x*10.),z) for x in np.linspace(-1.95,1.95,30)],.028,6,.9)
    return m
which=sys.argv[-1]
G={'a':lambda:[lodge().save('lodge'),lodge(True,'RANGER STATION').save('lodge_snow')],'b':lambda:[tower().save('tower'),tower(True).save('tower_snow'),portal().save('portal'),rails().save('rails'),minecart().save('minecart')],
'c':lambda:[headframe().save('headframe'),shack().save('shack'),stall().save('stall0'),stall((.18,.36,.46)).save('stall1'),well().save('well'),tent().save('tent'),fire().save('fire'),jackets().save('jackets')],
'd':lambda:[arch('REDSAND RACEWAY').save('arch'),fence().save('fence'),fence('straw').save('straw'),stand().save('stand'),board().save('board'),sawmill().save('sawmill'),boards().save('boards'),ruins().save('ruins')],
'e':lambda:[bridge(k).save('bridge_'+k) for k in('whole','half','broken')]+[dam().save('dam'),yardprops().save('yardprops'),cans().save('cans'),snowshoe_sled().save('sled'),rootpath().save('rootpath'),logspan().save('logspan'),logspan(13.,2).save('logspan2')]+[(lambda m:(banner(m,(0,0,0),4.2,c),m.save(n)))(M(1)) for n,c in(('banner_red',(.62,.13,.10)),('banner_blue',(.16,.28,.42)))]+[(lambda m:(m.cyl('wood_dark',(0,-.4,0),(0,2.9,0),.07,.055,8),m.beam('wood_dark',(0,2.7,0),(.55,2.8,0),.06),lantern(m,(.5,2.3,0),s=1.2),m.save('lamppost')))(M(2))]}
if __name__=='__main__': G[which]()
