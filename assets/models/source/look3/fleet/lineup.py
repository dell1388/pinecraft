# Vehicles after the owner's reference sheet (pinecraft-looks/reference/vehicle-lineup.jpg):
# square cab, slot grille, square lamps, angular flared arches, black bumpers, matte hand-painted finish.
# blender -b --factory-startup -P lineup.py -- <outdir> <name> <view,view> <width> <samples>
import os
HERE=os.path.dirname(os.path.abspath(__file__)); s_=open(HERE+'/designs.py').read().rpartition("if __name__=='__main__':")[0]; s_=s_.replace("open(HERE+'/styles.py').read()","open(HERE+'/styles.py').read()"); exec(s_)
def pm(name,h,wear=.3,rough=.58,metal=0.,dirt=.6,brush=.07):
    """Matte paint done by hand: soft brushwork, dark in the corners, pale on the edges."""
    q=graph(name); c=hexc(h); bv=q.bevel(.014); lo=tuple(x*(1-brush*1.7) for x in c); hi=tuple(min(1,x*(1+brush)+.012) for x in c); col=q.mix(q.r(q.nz(3.4,8,.7,(1,.5,1.3)),.30,.70),lo,hi); col=q.mix(q.r(q.nz(13,6,.7,(1,1,.35)),.45,.75,0,.30),col,tuple(x*.55+.02 for x in c))
    ao=q.N.new('ShaderNodeAmbientOcclusion'); ao.samples=8; ao.inputs['Distance'].default_value=.16; col=q.mix(q.r(ao.outputs['AO'],.92,.35,0,.72),col,tuple(x*.20 for x in c))
    e=q.mth('MULTIPLY',q.edge(bv,.99,.90),q.r(q.nz(6,5),.30,.60,.25,.85)); col=q.mix(e,col,tuple(min(1,x*1.35+.10) for x in c)); ru=q.r(q.nz(6.5,10,.74),.735-.13*wear,.76-.13*wear); col=q.mix(ru,col,(.16,.075,.035)); d=q.mth('MULTIPLY',q.r(q.z,1.0,.28),q.r(q.nz(5,8,.7),.30,.70,0,dirt)); col=q.mix(d,col,(.21,.15,.095))
    return q.put(col=col,rough=q.mth('MAXIMUM',rough,q.mth('MULTIPLY',d,.9)),metal=metal,n=q.bump(q.nz(20,6,.7),.10,.005,bv))
def mats(body):
    base_mats(); [MATS.pop(k) for k in('iron','steel','chrome','black','dark','white','red','rubber','wood','woodx','woodz','lamp','canvas','glass','seat')]
    pm('body',body,.22); pm('black','34363A',.12,.62,0,.5); pm('dark','17181A',0,.8,0,.2); pm('iron','4A4D52',.3,.5,.25,.6,.12); pm('steel','8B8F92',.2,.42,.45,.5); MATS['chrome']=MATS['steel']; pm('white','E9E2CF',.1); pm('rubber','2E2E2F',0,.9,0,.55,.10); pm('red','B02A1E',0,.35,0,0); pm('amb','E08A22',0,.35,0,0); pm('seat','4B4238',.1,.8); pm('canvas','8F8A66',.0,.95,0,.2); pm('grid','55595E',.1,.5,.2,.3); MATS['amber']=MATS['amb']; pm('tan','9C8158',.35)
    for n,ax in(('wood',1),('woodx',0),('woodz',2)): q=graph(n); sc=[7,7,7]; sc[ax]=.55; f=q.nz(2.4,8,.66,tuple(sc),.6); ao=q.N.new('ShaderNodeAmbientOcclusion'); ao.inputs['Distance'].default_value=.10; c=hexc('7A5236'); col=q.mix(q.r(f,.32,.66),tuple(x*1.25 for x in c),tuple(x*.42 for x in c)); col=q.mix(q.r(ao.outputs['AO'],.9,.3,0,.7),col,tuple(x*.18 for x in c)); bv=q.bevel(.01); col=q.mix(q.mth('MULTIPLY',q.edge(bv,.99,.9),.5),col,tuple(min(1,x*1.7) for x in c)); q.put(col=col,rough=.8,n=q.bump(f,.35,.008,bv))
    q=graph('lamp'); w=q.N.new('ShaderNodeMath'); w.operation='SINE'; q.L.new(q.mth('MULTIPLY',q.x,190),w.inputs[0]); q.put(col=q.mix(q.r(w.outputs[0],-.2,.6),(.62,.66,.66),(.86,.87,.83)),rough=.10,coat=1.)
    m,N,L,o=nodes('glass'); t=N.new('ShaderNodeBsdfTransparent'); t.inputs[0].default_value=(.50,.57,.60,1); g=N.new('ShaderNodeBsdfPrincipled'); g.inputs['Base Color'].default_value=(.20,.26,.29,1); g.inputs['Roughness'].default_value=.08; x=N.new('ShaderNodeMixShader'); x.inputs[0].default_value=.42; L.new(t.outputs[0],x.inputs[1]); L.new(g.outputs[0],x.inputs[2]); L.new(x.outputs[0],o.inputs[0]); MATS['glass']=m
def trap(y,z,a,g=0.): # outline of a square-shouldered wheel arch, front foot to back foot
    return [(y-a*1.10-g,z-.20),(y-a*1.04-g,z+a*.26),(y-a*.64-g*.45,z+a*1.0+g),(y+a*.64+g*.45,z+a*1.0+g),(y+a*1.04+g,z+a*.26),(y+a*1.10+g,z-.20)]
def flare(m,s,W,y,z,a,out=.085,w=.075,foot=-.02):
    A_=[V((0,*q)) for q in trap(y,z,a)]; B_=[V((0,*q)) for q in trap(y,z,a,w)]; A_[0].z=A_[-1].z=B_[0].z=B_[-1].z=z+foot; P=fillet(A_,.035,2); Q=fillet(B_,.045,2); n=len(P); vs=[]
    for p,q in zip(P,Q): vs+=[(s*(W-.03),p.y,p.z),(s*(W+out),p.y,p.z),(s*(W+out),p.y+(q.y-p.y)*.55,p.z+(q.z-p.z)*.55),(s*(W-.01),q.y,q.z)]
    fin(obj('flare',vs,[(4*i+j,4*i+(j+1)%4,4*i+4+(j+1)%4,4*i+4+j) for i in range(n-1) for j in range(4)]+[(0,1,2,3),tuple(range(4*n-4,4*n))]),m,0,ang=28,bev=.008)
def front(p,m='body'):
    """The family face: ten slots, square lamps, corner markers, black bumper."""
    N=p['nose']; W=p['W']; z=p['face']; B('dark',(0,N+.004,z),(1.10,.05,.30)); B(m,(0,N-.012,z+.165),(1.86,.05,.045),bev=.012); B(m,(0,N-.012,z-.175),(1.86,.05,.05),bev=.012)
    for i in range(11): B('grid',(-.55+.11*i,N-.014,z),(.045,.05,.30),bev=.010)
    for s in(-1,1):
        B('black',(s*.725,N-.004,z+.01),(.285,.05,.285),bev=.02); B('lamp',(s*.725,N-.028,z+.022),(.215,.03,.205),bev=.022); B('steel',(s*.725,N-.034,z-.105),(.23,.02,.02),bev=.004); B(m,(s*.585,N-.012,z),(.03,.05,.30)); B('amb',(s*(W-.018),N+.03,z-.01),(.075,.10,.24),bev=.012); B('amb',(s*.70,N-.03,z-.25),(.24,.03,.05),bev=.01)
    y=N-.13; z=p['bump']; bxm((0,y,z),(1.52,.15,.19),'black',.03); [ (F(prism(rpoly([(y-.075,z-.10),(y-.075,z+.10),(y+.32,z+.09),(y+.32,z-.07)],.03,3),s*.76 if s>0 else -1.0,1.0 if s>0 else -.76),'black',.02)) for s in(-1,1)]; bxm((0,y-.078,z+.0),(1.3,.012,.05),'grid',.004); [bxm((s*.45,y-.095,z+.01),(.075,.06,.27),'black',.018) for s in(-1,1)]; [bxm((s*.45,y+.16,z),(.08,.25,.10),'dark') for s in(-1,1)]; bxm((0,N+.10,z-.10),(1.5,.30,.05),'dark')
def hood(p):
    N=p['nose']; c=p['cowl']; h0,h1=p['hood0'],p['hood1']; a=math.atan2(h1-h0,c-N); L=c-N; ym=(N+c)/2; zm=(h0+h1)/2
    return [bx((s*(p['W']-.11),ym,zm+.004),(.008,L,.03),('X',a)) for s in(-1,1)]
def shell(p,cabin=True,extra=()):
    """Bonnet, doors and floor as one carved block."""
    W=p['W']; N,cw,cb=p['nose'],p['cowl'],p['cabb']; belt,sill=p['belt'],p['sill']; h0,h1=p['hood0'],p['hood1']; a=p['ar']; z=p['wz']; ex=p.get('end',cb)
    low=rpoly([(N+.02,p['chin']),(N,p['chin']+.05),(N,h0-.03),(N+.035,h0),(cw,h1),(cw+.05,belt),(ex,p.get('endz',belt)),(ex,sill+.02),(N+.3,sill)],[.012,.012,.012,.012,.02,.01,p.get('er',.012),.02,.05],3); o=prism(low,-W,W); cs=[bx((0,cw+.12+(p['cavity']-cw-.12)/2,p['floor']+1),(2*(W-.075),p['cavity']-cw-.12,2.0))]+hood(p)+list(extra)
    for y in p['arches']:
        for s in(-1,1): t=trap(y,z,a); t[0]=(t[0][0],-.5); t[-1]=(t[-1][0],-.5); cs.append(prism(rpoly(t,[0,.03,.04,.04,.03,0],3),*sorted((s*(W-.36),s*(W+.4)))))
    for s in(-1,1):
        for y in p['doors']: cs.append(bx((s*W,y,(belt+sill)/2+.06),(.030,.009,belt-sill)))
        cs.append(bx((s*W,sum(p['doors'])/2,sill+.075),(.030,p['doors'][1]-p['doors'][0],.009))); cs.append(bx((s*W,(N+ex)/2,p['crease']),(.022,ex-N+.2,.016))); cs.append(bx((s*W,N+.24,.95),(.02,.008,.5)))
    cs.append(bx((0,cw+.01,h1+.0),(2*W-.18,.012,.05))); cut(o,cs); mt=[M('body'),M('dark'),M('tan')]
    def pf(c):
        if c.z<z+a*1.05 and abs(c.x)<W-.03 and any(abs(c.y-y)<a*1.15 for y in p['arches']): return 1
        if p.get('door') and p['doors'][0]<c.y<p['doors'][1] and c.z>sill+.075 and abs(c.x)>W-.05: return 2
        return 1 if c.z<sill+.004 else 0
    q=[(-.40,N+.05),(.40,N+.05),(.56,cw-.05),(-.56,cw-.05)]; zz=lambda y:h0+(h1-h0)*(y-N-.035)/(cw-N-.035); v_=[(x*k,y,zz(y)+dz) for dz,k in((-.02,1.05),(.020,1.)) for x,y in q]; fin(obj('hd',v_,[(0,1,2,3),(4,5,6,7)]+[(i,(i+1)%4,4+(i+1)%4,4+i) for i in range(4)]),'body',.12,ang=12)
    fin(o,mt,.07,paintf=pf,planes=[((0,0,p['crease']),(0,0,1))],ang=18); [flare(p.get('flare','body'),s,W,y,z,a) for s in(-1,1) for y in p['arches']]
def curve(p,tum=.17,crown=.004):
    def f(v):
        x,y,z=v; u=x/p['W']; s=1.
        if z>p['belt']: s-=tum*(z-p['belt'])+.13*(p['belt']-p['crease'])
        else: s-=(.13*(z-p['crease']) if z>p['crease'] else .075*(p['crease']-z))
        t=max(0,1-(y-p['nose'])/1.36); s-=.045*t; nz=z+(crown*(1-min(1,u*u)) if (y<p['cowl']+.1 and z>p['hood0']-.08) or z>p['belt']+.3 else 0); ny=y+.045*max(0,abs(u)-.55)*max(0,1-(y-p['nose'])/.4)
        if z>p['belt']-.01 and p['cowl']-.1<y<p['cowl']+.7: ny+=.03*min(1,u*u)
        return V((x*s,ny,nz))
    WARP[0]=f
FAM=dict(W=.92,nose=-2.38,cowl=-1.02,belt=1.24,hood0=1.13,hood1=1.22,sill=.50,chin=.62,crease=.98,ar=.47,wz=.41,face=.945,bump=.62,floor=.60)
def workcab(roofz=1.88):
    p=dict(FAM,cabb=.14,cavity=.06,doors=(-.90,.02),arches=[-1.64]); curve(p); shell(p); front(p); W=.92; b=1.24
    gp=rpoly([(-.98,b-.03),(-.56,roofz-.03),(-.48,roofz),(.02,roofz),(.09,roofz-.04),(.14,b-.03)],[0,.02,.03,.03,.02,0],3); g=prism(gp,-W,W); z0,z1=b+.03,roofz-.115; yf=lambda z:-.98+.42*(z-b)/(roofz-b); yb=lambda z:.14-.05*(z-b)/(roofz-b)
    cs=[prism([(yf(1.1)+.06,1.1),(yf(z1+.04)+.06,z1+.04),(yb(z1+.04)-.05,z1+.04),(.08,1.1)],-W+.06,W-.06),prism(rpoly([(yf(z0)+.10,z0),(yf(z1)+.10,z1),(yb(z1)-.12,z1),(yb(z0)-.13,z0)],.018,3),-2,2)]
    for y,w,q in((yf,.060,.10),(yb,.11,.10)): cs.append(prism([(y(z0)-q,z0),(y(z1)-q,z1),(y(z1)+q,z1),(y(z0)+q,z0)],-W+w,W-w))
    for s in(-1,1): cs.append(bx((s*W,.0,1.5),(.02,.008,.7)))
    cut(g,cs); fin(g,'body',.07,ang=18); [B('body',(s*(W+.004),-.20,roofz-.060),(.035,.62,.018),bev=.004) for s in(-1,1)]; i=.022; fin(prism([(yf(b)+i,b),(yf(z1+.02)+i,z1+.02),(yb(z1+.02)-i,z1+.02),(yb(b)-i,b)],-W+i,W-i),'glass',.12)
    for s in(-1,1):
        t=.24; B('black',(s*(W-.012),yf(z0)+.10+.27,(z0+z1)/2),(.02,.018,z1-z0),bev=.004); B('black',(s*(W+.012),-.10,1.13),(.025,.15,.035),bev=.01); B('black',(s*(W+.03),-.78,1.29),(.10,.05,.05),bev=.015); B('black',(s*(W+.13),-.80,1.36),(.15,.09,.17),bev=.035)
        T([WARP[0](V((s*(W-.02),yf(b)+.0,b))),WARP[0](V((s*(W-.02),yf(roofz-.02),roofz-.02)))],.012,'black',6)
    for x in(-.50,.10): T([WARP[0](V((x,yf(z0)-.03,z0))),WARP[0](V((x+.44,yf(z0+.09)-.02,z0+.09)))],.009,'dark',6)
    B('black',(0,-.88,1.21),(1.6,.22,.08),bev=.02); B('seat',(0,-.18,.98),(1.55,.44,.18),bev=.05); B('seat',(0,.0,1.28),(1.55,.12,.50),bev=.05); c=V((-.38,-.60,1.27)); T([c+V((math.cos(a)*.19,math.sin(a)*.08,math.sin(a)*.17)) for a in[2*pi*k/28 for k in range(28)]],.014,'dark',8,0,True)
    WARP[0]=ID; return p
p_tyre='slick'
def undertruck(end,yr=1.55,r=.42):
    rails(-2.2,end,.70,.42,.14); axle(-1.64,.41,.85); axle(yr,.41,.95); bxm((0,-1.6,.52),(.6,.8,.2),'dark',.03)
    for s in(-1,1):
        wheel((s*.90,-1.64,r),s,r,.25,'steel',cap='steel',ri=.60,tyre=p_tyre); wheel((s*.98,yr,r),s,r,.22,'steel',cap='steel',ri=.60,tyre=p_tyre); wheel((s*.72,yr,r),s,r,.22,'dark',cap=None,ri=.58,tyre=p_tyre)
        bxm((s*.86,yr+.62,.52),(.44,.02,.46),'dark',.004); bxm((s*.62,.55,.58),(.34,.62,.24),'black',.03); T([(s*.5,yr-.2,.35),(s*.80,yr+.45,.40)],.03,'iron',8) if s>0 else 0
    bxm((0,end-.02,.62),(1.7,.10,.12),'iron',.015); [bxm((s*.68,end+.035,.62),(.18,.02,.08),'red',.008) for s in(-1,1)]; bxm((0,end+.10,.56),(.08,.22,.07),'iron')
def sack(c,s,seed):
    o=lathe([(0,-.5),(.30,-.48),(.47,-.30),(.5,0),(.46,.28),(.28,.46),(0,.5)],(0,0,0),(0,0,1),28)
    for v in o.data.vertices: a=math.atan2(v.co.y,v.co.x); k=1/max(abs(math.cos(a)),abs(math.sin(a)))**.72; v.co=V((v.co.x*k*s[0],v.co.y*k*s[1],v.co.z*s[2]))+V(c)+V((1,1,1))*.05*noise.noise(V((v.co.x*3,v.co.y*3,v.co.z*3+seed)))
    F(o,'canvas',ang=80)
def stake():
    """Cargo / stake truck."""
    mats('A6503C'); workcab(); undertruck(2.62); y0,y1=.30,2.72; hw=1.06; z=.94; L=y1-y0; ym=(y0+y1)/2
    [bxm((-hw+.02+(i+.5)*(2*hw-.04)/9,ym,z),((2*hw-.04)/9-.012,L-.04,.05),'wood') for i in range(9)]; [bxm((0,y0+L*(i+.5)/5,z-.07),(2*hw-.1,.09,.09),'iron') for i in range(5)]
    for s in(-1,1):
        bxm((s*(hw+.01),ym,z-.02),(.06,L+.06,.15),'woodx' if 0 else 'wood',.012); 
        for i in range(3): bxm((s*(hw-.01),ym,z+.17+.175*i),(.035,L,.160),'wood',.010)
        for i in range(3): bxm((s*(hw-.01),ym,z+.74+.185*i),(.035,L,.095),'wood',.010)
        for i in range(4): bxm((s*(hw+.035),y0+.06+(L-.12)*i/3,z+.60),(.055,.085,1.30),'woodz',.012); [F(lathe([(.016,0),(.012,.01),(0,.012)],(s*(hw+.062),y0+.06+(L-.12)*i/3,z+h),(s,0,0),8),'iron') for h in(.17,.345,.52,.74,.925,1.11)]
    for y,o in((y0,-1),(y1,1)):
        bxm((0,y+o*.01,z-.02),(2*hw+.08,.06,.15),'woodx',.012); [bxm((0,y,z+.17+.175*i),(2*hw-.05,.035,.160),'woodx',.010) for i in range(3)]; [bxm((0,y,z+.74+.185*i),(2*hw-.05,.035,.095),'woodx',.010) for i in range(3)]; [bxm((x,y+o*.035,z+.60),(.085,.05,1.30),'woodz',.012) for x in(-.99,-.34,.34,.99)]
    for i,(x,y,h,a,b) in enumerate(((-.50,.85,.26,.86,.86),(.48,.85,.26,.86,.86),(-.50,1.62,.26,.86,.70),(.48,1.62,.26,.86,.70),(-.1,.95,.66,.95,.80),(.42,1.45,.62,.84,.62),(-.52,1.62,.62,.72,.66),(-.45,2.28,.26,.80,.62),(.5,2.3,.24,.74,.6))): sack((x,y,z+h),(a,b,.46),i*3)
def flatbed():
    """Flatbed work truck: the same cab, a steel-edged plank deck and a headboard."""
    mats('55779A'); workcab(); undertruck(2.62); y0,y1=.30,2.72; hw=1.08; z=.98; L=y1-y0; ym=(y0+y1)/2; pm('deck','6A5A4A') ; q=graph('greyw'); f=q.nz(2.4,8,.66,(7,.55,7),.6); q.put(col=q.mix(q.r(f,.3,.68),(.24,.185,.135),(.085,.062,.045)),rough=.88,n=q.bump(f,.4,.008,q.bevel(.008)))
    n=13; [bxm((-hw+.06+(i+.5)*(2*hw-.12)/n,ym,z),((2*hw-.12)/n-.010,L-.08,.05),'greyw') for i in range(n)]; [bxm((0,y0+L*(i+.5)/5,z-.08),(2*hw-.1,.09,.10),'iron') for i in range(5)]
    for s in(-1,1): bxm((s*(hw-.02),ym,z-.02),(.09,L+.04,.15),'black',.014); [bxm((s*(hw+.03),y,z-.01),(.012,.10,.05),'amb' if y<2 else 'red',.004) for y in(.45,1.5,2.6)]; [bxm((s*(hw+.03),y0+.35+.52*i,z-.075),(.03,.10,.035),'iron',.004) for i in range(4)]
    for y in(y0,y1): bxm((0,y,z-.02),(2*hw+.05,.09,.15),'black',.014)
    [bxm((s*.7,y1+.05,z-.02),(.16,.012,.06),'red',.004) for s in(-1,1)]
    for s in(-1,1): T([(s*(hw-.05),y0+.02,z+.02),(s*(hw-.16),y0+.02,2.02)],.045,'black',4) ; F(prism([(y0,z+.03),(y0+.02,z+.03),(y0+.02,z+.35),(y0,z+.35)],s*.9-.10,s*.9+.10),'black')
    bxm((0,y0+.02,2.02),(2*hw-.26,.08,.09),'black',.014); bxm((0,y0+.02,1.72),(2*hw-.24,.06,.06),'black',.01); [bxm((-.80+.20*i,y0+.02,1.87),(.045,.04,.26),'black',.006) for i in range(9)]; [bxm((-.80+.32*i,y0+.02,1.36),(.045,.04,.70),'black',.006) for i in range(6)]
def buggy2():
    """Light utility buggy: the family nose on a short open tub with a cage."""
    mats('6B7350'); W=.86; p=dict(FAM,W=W,nose=-1.86,cowl=-.72,cabb=.40,cavity=1.52,end=1.62,endz=1.20,er=.07,belt=1.18,hood0=1.12,hood1=1.18,face=.93,sill=.56,chin=.64,crease=1.0,ar=.50,wz=.47,bump=.66,doors=(-.52,.34),arches=[-1.16,1.02],floor=.66,door=1); curve(p,.10)
    dip=[prism(rpoly([(-.46,1.9),(-.44,1.02),(-.10,.98),(.24,1.10),(.30,1.9)],[0,.10,.12,.08,0],5),*sorted((s*(W-.12),s*(W+.2)))) for s in(-1,1)]; shell(p,extra=dip); front(p); WARP[0]=ID
    # bull bar
    T([(-.36,-2.06,.62),(-.36,-2.12,1.08),(-.28,-2.12,1.14),(.28,-2.12,1.14),(.36,-2.12,1.08),(.36,-2.06,.62)],.030,'black',12,.08); T([(-.36,-2.12,.90),(.36,-2.12,.90)],.022,'black'); [F(cyl((s*.17,-2.16,.99),(s*.17,-2.10,.99),.075,24),'black') for s in()]; F(cyl((-.18,-2.02,.72),(.18,-2.02,.72),.05,18),'steel')
    # upright screen in a frame
    a=lambda x,t:V((x*(1-.07*t),-.66+.17*t,1.20+.62*t)); 
    for s in(-1,1): T([a(s*.80,0),a(s*.80,1)],.040,'body',4)
    T([a(-.80,1),a(.80,1)],.042,'body',4); T([a(-.80,.04),a(.80,.04)],.042,'body',4); q=[a(-.80,.05),a(.80,.05),a(.80,1),a(-.80,1)]; o=obj('gl',q,[(0,1,2,3)]); F(o,'glass'); [T([a(x,.09)+V((0,-.03,0)),a(x+.36,.24)+V((0,-.03,0))],.009,'dark',6) for x in(-.44,.10)]
    # cage in body colour
    k=.036; zt=1.86; P=lambda x,y,z:(x,y,z)
    for s in(-1,1): T([P(s*.74,-.47,1.84),P(s*.72,-.38,zt+.03),P(s*.72,.40,zt+.05),P(s*.74,.62,zt-.02),P(s*.78,1.46,1.22)],k,'body',12,.10); T([P(s*.80,.42,1.10),P(s*.72,.42,zt+.04)],k,'body',12); T([P(s*.76,.44,1.30),P(s*.77,1.0,1.55)],.024,'body',10)
    for y,z in((-.36,zt+.03),(.42,zt+.05)): T([P(-.72,y,z),P(.72,y,z)],k,'body',12)
    T([P(-.72,-.34,zt+.03),P(.0,.40,zt+.05),P(.72,-.34,zt+.03)],.028,'body',10); T([P(-.75,.62,zt-.02),P(.77,1.42,1.26)],.026,'body',10)
    for x in(-.38,.38): F(bx((x,.02,.92),(.50,.50,.16)),'seat',.06); F(bx((x,.28,1.24),(.48,.13,.62),('X',-.14)),'seat',.06); F(bx((x,.33,1.62),(.27,.10,.16),('X',-.14)),'seat',.04)
    F(bx((0,1.16,.96),(1.2,.40,.16)),'seat',.05); F(bx((0,1.38,1.20),(1.2,.11,.42),('X',-.12)),'seat',.05); bxm((0,-.52,1.13),(1.52,.20,.15),'black',.03); c=V((-.38,-.30,1.24)); T([c+V((math.cos(a_)*.18,math.sin(a_)*.08,math.sin(a_)*.16)) for a_ in[2*pi*i/28 for i in range(28)]],.015,'dark',8,0,True); T([c,(-.38,-.52,1.12)],.016,'dark')
    for s in(-1,1): bxm((s*.90,-.60,1.25),(.10,.03,.03),'black'); F(bx((s*1.0,-.62,1.33),(.14,.08,.18)),'black',.03); bxm((s*(W+.02),.22,1.02),(.025,.13,.03),'black',.01); bxm((s*(W-.10),1.632,1.02),(.12,.03,.18),'red',.012); bxm((s*(W+.02),-.51,.95),(.03,.06,.08),'black',.01); bxm((s*(W+.02),-.51,.76),(.03,.06,.08),'black',.01)
    bxm((0,1.76,.70),(1.70,.14,.17),'black',.03); pass
    for s in(-1,1): bxm((s*.42,-.1,.55),(.08,3.3,.12),'iron')
    for y in(-1.16,1.02): axle(y,.47,.8); [wheel((s*.86,y,.47),s,.47,.29,'body',tyre='mud',ri=.52,cap='hub') for s in(-1,1)]
def pickup2():
    """The pickup itself: long straight steel box, black arches and rub strip."""
    mats('8A332B'); p=dict(FAM,flare='black'); FAM['flare']='black'; workcab(); W=.92; curve(p); y0,y1=.17,2.52; a=.47; z=.41; yr=1.42; t=[(q[0],q[1]) for q in trap(yr,z,a)]; t[0]=(t[0][0],-.5); t[-1]=(t[-1][0],-.5)
    o=prism(rpoly([(y0,.52),(y1-.02,.52),(y1,.60),(y1,1.24),(y0,1.24)],[.012,.03,.012,.012,.012],3),-W,W); cs=[bx((0,(y0+y1)/2,.80+1),(2*(W-.075),y1-y0-.12,2))]+[prism(rpoly(t,[0,.03,.04,.04,.03,0],3),*sorted((s*(W-.36),s*(W+.4)))) for s in(-1,1)]
    for s in(-1,1): cs+=[bx((s*W,1.3,.98),(.022,3,.016)),bx((s*(W-.13),y1,.95),(.009,.03,.62))]
    cs+=[bx((0,y1,.645),(2*(W-.13),.03,.009)),bx((0,y1+.0,.93),(1.30,.024,.30))]; cut(o,cs); fin(o,[M('body'),M('dark')],.07,paintf=lambda c:1 if c.z<z+a*1.05 and abs(c.x)<W-.03 and abs(c.y-yr)<a*1.15 else 0,planes=[((0,0,.98),(0,0,1))],ang=18)
    for s in(-1,1):
        flare('black',s,W,yr,z,a); B('black',(s*(W-.045),(y0+y1)/2,1.25),(.10,y1-y0,.022),bev=.006)
        for q0,q1 in((-1.06,.12),(.20,.86),(1.98,2.42)): B('black',(s*(W+.004),(q0+q1)/2,.80),(.026,q1-q0,.075),bev=.008)
        B('red',(s*(W-.062),y1+.004,1.0),(.105,.03,.30),bev=.008); B('white',(s*(W-.062),y1+.006,.80),(.105,.03,.08),bev=.008); bxm((s*(W-.24),yr,.86),(.26,.84,.10),'body',.02)
    B('steel',(0,y1+.002,1.17),(.18,.02,.04)); WARP[0]=ID; text('PINECRAFT','white',(0,y1-.008,.93),.17,True,.006); [bxm((0,y0+.1+(y1-y0-.2)*(i+.5)/9,.806),(1.66,.13,.018),'body',.006) for i in range(9)]; [bxm((x,(y0+y1)/2,.82),(.05,2.1,.02),'body',.005) for x in()]
    bxm((0,(y0+y1)/2,.79),(1.70,y1-y0-.1,.02),'body'); rails(-2.2,2.45,.62,.42,.13); axle(-1.64,.41,.85); axle(yr,.41,.85); bxm((0,-1.6,.52),(.6,.8,.2),'dark',.03); T([(.45,.2,.34),(.72,1.9,.40),(.74,2.3,.40)],.03,'iron',8,.1)
    for y in(-1.64,yr): [wheel((s*.86,y,.40),s,.40,.25,'steel',cap='steel',ri=.60,tyre=p_tyre) for s in(-1,1)]
    bxm((0,2.62,.60),(1.66,.13,.17),'black',.02); bxm((0,2.69,.60),(1.3,.012,.05),'grid',.004); bxm((.0,2.63,.51),(.08,.24,.07),'iron'); F(lathe([(0,.05),(.04,.03),(.05,0),(0,-.05)],(0,2.74,.60),(0,0,1),20),'steel')
LIN={'pickup':(pickup2,2.70,.10,.75),'stake':(stake,2.70,.25,1.0),'buggy':(buggy2,2.45,-.10,.95),'flatbed':(flatbed,2.70,.25,.85)}
def plinth(R,yc):
    """Round stone kerb with worn earth, flags and tufts in it."""
    pm('kerb','8E887C',.0,.9,0,.25,.22); q=graph('soil'); n=q.nz(2.2,9,.7); col=q.mix(q.r(n,.3,.7),(.125,.082,.05),(.25,.175,.105)); col=q.mix(q.r(q.nz(1.1,7,.7),.56,.66,0,.8),col,(.15,.18,.055)); q.put(col=col,rough=.95,n=q.bump(q.nz(9,9,.72),.8,.04)); n=26; g=random.Random(3)
    F(lathe([(0,.0),(R-.05,.0)],(0,yc,0),(0,0,1),72),'soil')
    for i in range(n):
        a0,a1=2*pi*(i+.012)/n,2*pi*(i+.988)/n; vs=[]; dz=g.uniform(-.012,.012)
        for j in range(5): a=a0+(a1-a0)*j/4; vs+=[(r*math.cos(a),yc+r*math.sin(a),z) for r,z in((R-.14,-.25),(R-.14,.07+dz),(R+.12,.07+dz),(R+.12,-.25))]
        F(obj('k',vs,[(4*j+e,4*j+(e+1)%4,4*j+4+(e+1)%4,4*j+4+e) for j in range(4) for e in range(4)]+[(0,1,2,3),(16,17,18,19)]),'kerb',.022)
    pm('flag','A08F74',0,.9,0,0,.25)
    for _ in range(26):
        a=g.uniform(0,6.28); d=R*.88*math.sqrt(g.random()); r=g.uniform(.10,.24); m=g.randint(5,7); vs=[(d*math.cos(a)+r*g.uniform(.7,1.1)*math.cos(2*pi*i/m),yc+d*math.sin(a)+r*g.uniform(.6,1)*math.sin(2*pi*i/m),z) for z in(-.05,.014) for i in range(m)]; F(obj('fl',vs,[tuple(range(m)),tuple(range(m,2*m))]+[(i,(i+1)%m,m+(i+1)%m,m+i) for i in range(m)]),'flag',.012)
    vs=[];fs=[]
    for _ in range(26):
        a=g.uniform(0,6.28); d=R*.90*math.sqrt(g.random()); cx,cy=d*math.cos(a),yc+d*math.sin(a)
        for _ in range(60): x,y=cx+g.gauss(0,.10),cy+g.gauss(0,.10); h=g.uniform(.03,.10); t=g.uniform(0,6.28); k=len(vs); vs+=[(x-.007*math.sin(t),y+.007*math.cos(t),0),(x+.007*math.sin(t),y-.007*math.cos(t),0),(x+h*.5*math.cos(t),y+h*.5*math.sin(t),h)]; fs.append((k,k+1,k+2))
    o=obj('tuft',vs,fs); o.data.materials.append(mat('tuft',(.17,.23,.06),.9))
if __name__=='__main__':
    fn,R_,yc,tz=LIN[WHO]; fn(); nf=sum(len(o.data.polygons) for o in meshes()); plinth(R_,yc); print('truck faces',nf)
    sky([(0,'8F8A80'),(.1,'E8E4DA'),(.5,'FFFFFF'),(1,'E6EEF5')],.80,(3.3,.10,(1,.95,.86),(-.35,.75,-.80)),0); cyc(view='Khronos PBR Neutral',exp=.05); SC.render.film_transparent=True; SC.render.image_settings.color_mode='RGBA'
    SC.render.use_freestyle=True; SC.render.line_thickness_mode='RELATIVE'; vl=SC.view_layers[0]; fs=vl.freestyle_settings; fs.crease_angle=math.radians(120); [fs.linesets.remove(q) for q in list(fs.linesets)]
    for nm,th,al,kw in(('out',1.9,.85,dict(select_silhouette=False,select_border=False,select_crease=False,select_external_contour=True)),('in',.95,.55,dict(select_silhouette=True,select_border=False,select_crease=True,select_external_contour=False))):
        ls=fs.linesets.new(nm); [setattr(ls,k,v) for k,v in kw.items()]; ls.linestyle=ls.linestyle or bpy.data.linestyles.new(nm); ls.linestyle.thickness=th; ls.linestyle.alpha=al; ls.linestyle.color=(.035,.022,.015)
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); COL.objects.link(co); SC.camera=co; cam.type='ORTHO'; cam.ortho_scale=R_*2.32; SC.render.resolution_x=RES; SC.render.resolution_y=RES
    for v in VIEWS.split(','):
        t=V((0,yc,tz)); d={'front':V((.68,-.92,.66)),'rear':V((.68,.92,.66)),'side':V((1,-.02,.10))}[v].normalized(); co.location=t+d*20; co.rotation_euler=(-d).to_track_quat('-Z','Y').to_euler(); SC.render.filepath=f'{OUT}/{WHO}_{v}.png'; bpy.ops.render.render(write_still=True)
