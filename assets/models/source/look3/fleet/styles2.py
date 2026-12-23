def graph(name):
    """Node helpers for the richer materials."""
    m,N,L,o=nodes(name); b=N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0],o.inputs[0]); g=N.new('ShaderNodeNewGeometry')
    class Q: pass
    q=Q(); q.m,q.N,q.L,q.b,q.o=m,N,L,b,o; q.pos=g.outputs['Position']; q.nrm=g.outputs['Normal']; s=N.new('ShaderNodeSeparateXYZ'); L.new(q.pos,s.inputs[0]); q.x,q.y,q.z=s.outputs
    def mp(sc,rot=(0,0,0)): n=N.new('ShaderNodeMapping'); n.inputs['Scale'].default_value=sc; n.inputs['Rotation'].default_value=rot; L.new(q.pos,n.inputs[0]); return n.outputs[0]
    def nz(s,dt=5,ro=.6,sc=(1,1,1),dist=0): n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=s; n.inputs['Detail'].default_value=dt; n.inputs['Roughness'].default_value=ro; n.inputs['Distortion'].default_value=dist; L.new(mp(sc),n.inputs['Vector']); return n.outputs[0]
    def r(v,a,b_,c=0,d=1): n=N.new('ShaderNodeMapRange'); [setattr(n.inputs[i+1],'default_value',w) for i,w in enumerate((a,b_,c,d))]; L.new(v,n.inputs[0]); return n.outputs[0]
    def mth(op,a,b_): 
        n=N.new('ShaderNodeMath'); n.operation=op
        for i,v in enumerate((a,b_)):
            if hasattr(v,'node'): L.new(v,n.inputs[i])
            else: n.inputs[i].default_value=v
        return n.outputs[0]
    def mix(f,a,b_):
        n=N.new('ShaderNodeMix'); n.data_type='RGBA'
        for i,v in((0,f),(6,a),(7,b_)):
            if hasattr(v,'node'): L.new(v,n.inputs[i])
            else: n.inputs[i].default_value=v if i==0 else (*v,1)
        return n.outputs[2]
    def bump(h,st,di,prev=None): n=N.new('ShaderNodeBump'); n.inputs['Strength'].default_value=st; n.inputs['Distance'].default_value=di; L.new(h,n.inputs['Height']); prev and L.new(prev,n.inputs['Normal']); return n.outputs[0]
    def bevel(w): n=N.new('ShaderNodeBevel'); n.samples=6; n.inputs[0].default_value=w; return n.outputs[0]
    def edge(bv,a=.985,b_=.92): n=N.new('ShaderNodeVectorMath'); n.operation='DOT_PRODUCT'; L.new(bv,n.inputs[0]); L.new(q.nrm,n.inputs[1]); return r(n.outputs['Value'],a,b_)
    def put(**k):
        for a,v in k.items():
            i=b.inputs[{'col':'Base Color','rough':'Roughness','metal':'Metallic','n':'Normal','coat':'Coat Weight'}[a]]
            if hasattr(v,'node'): L.new(v,i)
            else: i.default_value=(*v,1) if a=='col' else v
        MATS[name]=m; return m
    q.nz,q.r,q.mth,q.mix,q.bump,q.bevel,q.edge,q.put,q.mp=nz,r,mth,mix,bump,bevel,edge,put,mp; return q
# ------------------------------------------------------------------ 4 wooden toy
def woodm(name,base,axis=1,stain=None,scale=1.):
    q=graph(name); sc=[7,7,7]; sc[axis]=.55; sc=tuple(s*scale for s in sc); g1=q.nz(2.2,4,.55,sc,1.2); w=q.N.new('ShaderNodeTexWave'); w.wave_type='BANDS'; w.bands_direction='DIAGONAL'; w.inputs['Scale'].default_value=1.; w.inputs['Distortion'].default_value=5; w.inputs['Detail'].default_value=3; w.inputs['Detail Scale'].default_value=.8; q.L.new(q.mp(sc),w.inputs['Vector']); f=q.nz(16,3,.7,tuple(s*(1 if i!=axis else .4) for i,s in enumerate(sc)))
    c=hexc(base); dk=tuple(x*y for x,y in zip(c,(.50,.38,.28))); col=q.mix(q.mth('MULTIPLY',w.outputs['Fac'],.75),c,dk); col=q.mix(q.r(g1,.35,.75,0,.45),col,dk); col=q.mix(q.r(f,.55,.75,0,.35),col,dk); bv=q.bevel(.03); rough=.42
    if stain:
        s=hexc(stain); worn=q.mth('MAXIMUM',q.mth('MULTIPLY',q.edge(bv,.99,.90),q.r(q.nz(7,4),.35,.55)),q.r(q.nz(3.5,8,.7),.665,.70)); pt=q.mix(q.mth('MULTIPLY',w.outputs['Fac'],.35),s,tuple(x*.62 for x in s)); col=q.mix(worn,pt,col)
    return q.put(col=col,rough=rough,n=q.bump(f,.12,.004,bv),coat=.25)
def wood():
    """A carved and turned toy: blocks, pegs, dowels and a pull string."""
    STYLE.update(bevel=.03,flat=False,wear=0,gloss=0); WARP[0]=lambda v:v
    ma=woodm('maple','E3B57A'); wa=woodm('walnut','8A5430'); rd=woodm('redst','D9A56A',1,'B9301F'); ch=woodm('cherry','B5693A',0); bl=woodm('bluest','D9A56A',1,'2F6B86'); en=woodm('endg','EBC792',1,None,2.); bi=woodm('birch','F0D9AE',0); gr=woodm('greenst','C9A56A',2,'4C7F3A'); vz=woodm('vtrunk','8A5430',2)
    b=.035
    # one carved block for bonnet and scuttle, one for the cab, all with holes for windows
    o=prism(rpoly([(-2.15,.62),(-2.15,1.18),(-.85,1.34),(-.85,.62)],[.10,.26,.05,.02],8),-.66,.66); cut(o,[bx((0,-2.17,.80+.105*i),(.62,.10,.05)) for i in range(4)]); fin(o,rd,0,bev=.05)
    o=prism(rpoly([(-.86,.62),(-.86,1.34),(-.62,2.08),(.42,2.08),(.50,.62)],[.02,.05,.12,.12,.02],8),-.80,.80)
    w=[prism(rpoly([(-.62,1.36),(-.44,1.90),(.24,1.90),(.29,1.36)],.10,6),-1.2,1.2),prism([(-1.3,1.38),(-1.3,1.90),(1,1.90),(1,1.38)],-.60,.60)]; cut(o,w); fin(o,rd,0,bev=.05)
    fin(prism(rpoly([(-.80,2.07),(-.80,2.17),(.56,2.17),(.56,2.07)],.045,5),-.88,.88),ma,0,bev=.03); fin(bx((0,-.10,1.20),(1.18,.95,.20)),wa,0,bev=.04); fin(bx((0,.22,1.42),(1.14,.14,.42)),wa,0,bev=.05); fin(lathe([(.20,-.02),(.20,.02),(.16,.03),(.15,-.03)],(-.28,-.42,1.50),(0,-.8,.6),28,True),ma,0)
    fin(bx((0,.10,.58),(1.10,4.5,.16)),wa,0,bev=.03); fin(bx((0,1.38,.74),(1.72,1.76,.09)),ma,0,bev=.025)
    for s in(-1,1):
        for i in(0,1): fin(bx((s*.83,1.38,.93+.21*i),(.07,1.76,.17)),ma if i else bi,0,bev=.025)
        for y in(.62,1.38,2.14): fin(cyl((s*.90,y,.68),(s*.90,y,1.32),.045,16),wa,0,bev=.015)
        for y in(-1.42,1.42): # fenders: half rings of cherry
            o=cyl((s*.62,y,.52),(s*1.12,y,.52),.72,56); cut(o,[cyl((s*.4,y,.52),(s*1.3,y,.52),.60,56),bx((s*.9,y,-.04),(2,2,1.0))]); fin(o,bl,0,bev=.035)
        fin(bx((s*.90,0,.50),(.34,1.55,.09)),ma,0,bev=.03)
        for y in(-1.42,1.42): # turned wheels on dowels
            pr=[(.52,-.16),(.52,.10),(.48,.15),(.41,.15),(.40,.12),(.36,.12),(.35,.15),(.20,.17),(.18,.13),(.15,.13),(.14,.17),(0,.18)]; fin(lathe(pr,(s*.94,y,.52),(s,0,0),64),wa,0,ang=30); fin(lathe([(.35,.151),(.33,.158),(.22,.174),(.205,.172)],(s*.94,y,.52),(s,0,0),64),bi,0); fin(lathe([(.07,.14),(.07,.24),(.05,.27),(0,.28)],(s*.94,y,.52),(s,0,0),24),ma,0)
        fin(lathe([(.17,0),(.17,.10),(.14,.14),(0,.17)],(s*.44,-2.14,1.02),(0,-1,0),40),ma,0,ang=50); fin(lathe([(.10,.13),(.07,.175),(0,.19)],(s*.44,-2.14,1.02),(0,-1,0),30),bi,0); fin(lathe([(.03,0),(.03,.03),(0,.04)],(s*.80,.30,1.18),(s,0,0),16),ma,0); fin(lathe([(.07,0),(.07,.06),(0,.09)],(s*.70,2.33,.74),(0,1,0),24),rd,0)
        for y in(-1.42,1.42): pass
    for y in(.55,2.22): [fin(bx((0,y,.93+.21*i),(1.6,.07,.17)),ma if i else bi,0,bev=.025) for i in(0,1)]
    for y in(-1.42,1.42): fin(cyl((-.9,y,.52),(.9,y,.52),.06,20),ma,0)
    fin(tube([(-.98,-2.36,.66),(.98,-2.36,.66)],.10,28),ma,0); [fin(cyl((s*.45,-2.36,.66),(s*.45,-1.9,.66),.05,16),wa,0) for s in(-1,1)]; [fin(lathe([(.10,0),(.10,.02),(.07,.06),(0,.07)],(s*.98,-2.36,.66),(s,0,0),24),ma,0) for s in(-1,1)]
    fin(lathe([(.07,-.06),(.07,.06),(.05,.10),(.08,.14),(.07,.18),(0,.19)],(0,-1.95,1.24),(0,-.1,1),24),ma,0)
    pile(.66,2.34,.79,.8,.225,vz if 0 else woodm('ybark','A46A3C',1),en,(3,2),jit=.05); 
    rope=mat('rope',hexc('D8C39A'),.9,bump=.4); fin(tube(fillet([(0,-2.40,.62),(-.1,-2.85,.04),(-.9,-3.05,.03),(-1.7,-2.7,.03),(-2.3,-2.9,.03),(-2.75,-2.55,.03)],.5,10),.022,10),rope,0,False); fin(lathe([(0,-.16),(.06,-.15),(.075,0),(.06,.15),(0,.16)],(-2.80,-2.50,.08),(.8,.9,0),24),rd,0)
    text('PINE',ma,(0,2.27,1.04),.24,True,.015)
    for i,(x,y,k) in enumerate(SPOTS[:-1]):
        fin(cyl((x,y,0),(x,y,.7*k),.13*k,24),vz,0); fin(lathe([(.45*k,0),(.45*k,.05*k),(.43*k,.07*k),(0,.07*k)],(x,y,0),(0,0,1),32),ma,0)
        g=gr if i%3 else woodm('green2','C9A56A',2,'6E9A48')
        for j in range(3): fin(lathe([(.98*k*(1-j*.22),0),(1.0*k*(1-j*.22),.07*k),(.30*k*(1-j*.2),.86*k),(0,.9*k)],(x,y,k*(.55+j*.66)),(0,0,1),48),g,0,ang=40)
    for i in range(130): a=RNG.uniform(0,6.28); d=RNG.uniform(2.3,7); x,y=d*math.cos(a),d*math.sin(a); t=RNG.uniform(0,6); r=RNG.uniform(.04,.10); fin(obj('sh',[(x+r*math.cos(t+e*4)*(1-e*.4)+s*.022*math.sin(t),y+r*math.sin(t+e*4)*(1-e*.4)-s*.022*math.cos(t),.01+.05*abs(math.sin(e*3))) for e in[k/9 for k in range(10)] for s in(-1,1)],[(2*k,2*k+1,2*k+3,2*k+2) for k in range(9)]),bi,0,False)
    tb=woodm('table','C08A58',0,None,.35)
    for i in range(-14,26): fin(bx((-6,i*.92,-.06),(46,.905,.12)),tb if i%3 else woodm('table2','B57C4C',0,None,.35),0,False)
    sky([(0,'D9BE98'),(.2,'F6E6CB'),(1,'E9EFF2')],.55,(2.7,.06,(1,.86,.68),(-.7,.5,-.62)),200); cyc(exp=.15)
# ------------------------------------------------------------------ 5 gritty
def grit():
    """As close to a photo as it goes: rust, mud and fog."""
    STYLE.update(bevel=.014,flat=False,wear=.6,gloss=.2)
    def body_paint(name,c,door=None):
        q=graph(name); bv=q.bevel(.014); c=hexc(c); base=q.mix(q.r(q.nz(1.3,6,.6),.3,.7),c,tuple(x*.55+.16 for x in c))
        if door: d=q.mth('MULTIPLY',q.mth('MULTIPLY',q.mth('GREATER_THAN',q.y,-.602),q.mth('LESS_THAN',q.y,.418)),q.mth('LESS_THAN',q.z,1.13)); base=q.mix(d,base,q.mix(q.r(q.nz(2.1,6),.35,.65),hexc(door),tuple(x*.6 for x in hexc(door))))
        base=q.mix(q.r(q.nz(60,2,.6,(1,1,.05)),.5,.8,0,.35),base,(.10,.07,.05)) # grime runs
        low=q.r(q.z,1.25,.45,0,.16); rn=q.mth('ADD',q.nz(2.6,12,.72),low); e=q.mth('MULTIPLY',q.edge(bv,.992,.94),q.r(q.nz(9,6),.36,.52)); primer=q.r(rn,.575,.59); base=q.mix(primer,base,(.17,.065,.035)); rust=q.mth('MAXIMUM',q.r(rn,.605,.64),e); rc=q.mix(q.r(q.nz(22,8,.75),.35,.68),(.045,.014,.007),(.24,.075,.018)); col=q.mix(rust,base,rc)
        mud=q.mth('MULTIPLY',q.r(q.mth('ADD',q.z,q.r(q.nz(5,8,.7),.3,.7,-.38,.38)),.95,.55),q.r(q.nz(28,5,.75),.30,.50)); col=q.mix(mud,col,q.mix(q.nz(7,3),(.10,.062,.035),(.19,.125,.072)))
        ro=q.mth('MAXIMUM',q.mth('MAXIMUM',q.r(rust,0,1,.38,.9),q.r(primer,0,1,.3,.75)),q.r(mud,0,1,0,.95)); h=q.mth('ADD',q.mth('MULTIPLY',rust,q.nz(48,6,.7)),q.mth('MULTIPLY',mud,q.mth('ADD',q.nz(40,5,.7),.4))); return q.put(col=col,rough=ro,n=q.bump(h,.55,.012,q.bump(q.nz(2.2,2),.10,.05,bv)))
    body_paint('p_teal','5F7F86','A9A48F'); body_paint('p_cr','B9B09A')
    q=graph('rubber'); mud=q.r(q.nz(9,8,.7),.36,.55); q.put(col=q.mix(mud,(.018,.017,.016),q.mix(q.nz(6,4),(.085,.052,.03),(.17,.11,.062))),rough=.93,n=q.bump(q.nz(35,6,.7),.6,.015))
    q=graph('chrome'); ru=q.r(q.nz(7,10,.75),.53,.60); q.put(col=q.mix(ru,(.42,.41,.39),(.12,.045,.018)),rough=q.r(ru,0,1,.28,.9),metal=q.r(ru,0,1,1,0),n=q.bump(q.nz(40,5),.15,.004))
    q=graph('wood'); f=q.nz(6,8,.7,(6,.5,6)); q.put(col=q.mix(q.r(f,.3,.7),(.22,.19,.155),(.055,.042,.032)),rough=.9,n=q.bump(f,.7,.02))
    mat('lamp',(.62,.60,.52),.12,coat=1.,emit=0); mat('seat',(.055,.032,.022),.75,bump=.3); mat('steel',(.07,.05,.04),.75,.4,dirt=.5)
    Bb(); bake()
    dn=lambda v:.012*(noise.noise(v*1.7))+.007*noise.noise(v*4.1)
    shape(lambda v:V((v.x+math.copysign(1,v.x)*dn(v) if abs(v.x)>.3 else v.x,v.y,v.z+dn(v+V((9,3,1)))*(1 if v.z>.7 else 0)-(.035*max(0,(v.y-.5)/1.6) if v.z>.44 and abs(v.x)<1.02 and not(.0<v.z<.80 and abs(v.x)>.74 and math.hypot(v.y-1.38,v.z-.39)<.41) else 0)+(.05*v.x if v.y<-2.24 and v.z<.65 else 0))))
    # bark with real relief, saw-cut ends
    def barkm(name,fog=False,sc=1.):
        q=graph(name); f=q.nz(5*sc,10,.68,(3,.45,3) if not fog else (3,3,.40),.4); v=q.nz(26*sc,6,.7); col=q.mix(q.r(f,.32,.68),(.028,.018,.012),(.17,.115,.078)); col=q.mix(q.r(q.nz(2.2,6),.56,.72,0,.75),col,(.075,.105,.035)); m=q.put(col=col,rough=.95,n=q.bump(v,.5,.02,q.bump(f,1.,.09))); fog and haze(q); return m
    def haze(q,k=.052,st=7.):
        lp=q.N.new('ShaderNodeLightPath'); a=q.mth('SUBTRACT',lp.outputs['Ray Length'],st); a=q.mth('MULTIPLY',q.mth('MAXIMUM',a,0),-k); e=q.N.new('ShaderNodeMath'); e.operation='EXPONENT'; q.L.new(a,e.inputs[0]); f=q.mth('MULTIPLY',q.mth('SUBTRACT',1,e.outputs[0]),lp.outputs['Is Camera Ray']); em=q.N.new('ShaderNodeEmission'); em.inputs[0].default_value=(*hexc('B9C0BE'),1); em.inputs[1].default_value=.78; x=q.N.new('ShaderNodeMixShader'); q.L.new(f,x.inputs[0]); q.L.new(q.b.outputs[0],x.inputs[1]); q.L.new(em.outputs[0],x.inputs[2]); q.L.new(x.outputs[0],q.o.inputs[0])
    bk=barkm('bark'); q=graph('end'); r=q.N.new('ShaderNodeTexNoise'); q.put(col=q.mix(q.r(q.nz(14,8,.7),.3,.7),(.42,.26,.13),(.24,.13,.06)),rough=.85,n=q.bump(q.nz(60,4),.4,.004))
    n0=len(meshes()); pile(.66,2.75,.70,.8,.215,bk,q.m,(3,2),seg=40,jit=.12,step=.05)
    def rough_up(o,a,s):
        for v in o.data.vertices: n=v.normal; v.co+=n*a*(noise.noise(V((v.co.x*s,v.co.y*s*.35,v.co.z*s)))+.5*noise.noise(V((v.co.x*s*2.7,v.co.y*s,v.co.z*s*2.7))))
    ch=mat('chain',(.10,.075,.06),.6,.7)
    for y in(1.1,1.9): 
        pts=fillet([(-.74,y,1.05),(-.60,y,1.24),(-.30,y,1.53),(.30,y,1.53),(.60,y,1.24),(.74,y,1.05)],.2,6); L_=0
        for a,b_ in zip(pts,pts[1:]):
            n=max(1,int((b_-a).length/.055))
            for i in range(n): p=a.lerp(b_,i/n); L_+=1; d=(b_-a).normalized(); u=V((0,1,0)) if L_%2 else d.cross(V((0,1,0))); fin(tube([p+d*(.035*math.cos(t))+u*(.019*math.sin(t)) for t in[k*pi/5 for k in range(10)]],.0075,6,True),ch,0,False)
    q=graph('mudg'); wet=q.r(q.z,-.015,-.055); f=q.nz(9,10,.7); col=q.mix(q.r(q.nz(1.2,6),.35,.65),(.058,.038,.024),(.115,.078,.048)); col=q.mix(q.r(q.nz(.9,6,.65),.52,.62,0,.85),col,(.045,.058,.020)); col=q.mix(wet,col,(.028,.019,.013)); q.put(col=col,rough=q.r(wet,0,1,.9,.03),n=q.bump(q.mth('MULTIPLY',q.r(wet,0,1,1,0),f),.9,.05)); haze(q); gm=q.m
    def H(x,y):
        rut=math.exp(-((abs(x)-.88)/.17)**2); z=.09*noise.noise(V((x*.7,y*.45,0)))+.035*noise.noise(V((x*2.6,y*2.2,4)))+.016*noise.noise(V((x*7,y*7,9)))-.085*rut*(1+.5*noise.noise(V((x,y*.6,7))))+.05*math.exp(-((abs(x)-1.22)/.16)**2); nr=min(1,max(0,(abs(x)-1.4)/2.5)); z+=nr*(.22+.35*noise.noise(V((x*.25,y*.25,2)))); 
        d=min(math.hypot(abs(x)-.86,y+1.42),math.hypot(abs(x)-.86,y-1.38)); return z*min(1,max(.0,(d-.10)/.45))-.012 if d<.55 else z-.012
    land(H,gm,40,330)
    bt=barkm('btree',True,.55)
    for i,(x,y,k) in enumerate(SPOTS[:-1]+[(-3.6,11,1),(-15,12,1.2),(-8,19,1.4),(2,17,1.2),(-19,3,1.4),(-14,-3,1.2),(6.5,14,1.1),(-10.5,6.3,1),(-6.8,6.0,.8)]):
        r=.24*k; o=tube([(x+.10*math.sin(z*.4+i),y+.08*math.cos(z*.3+i),z) for z in[-.3+.22*j for j in range(48)]],[r*(1+.9*math.exp(-j*.45))*(1-.007*j) for j in range(48)],40); fin(o,bt,0,False); o.data.update()
        for v in o.data.vertices: a=math.atan2(v.co.y-y,v.co.x-x); v.co+=V((math.cos(a),math.sin(a),0))*r*(.16*noise.noise(V((a*4.5,v.co.z*1.3,i)))+.10*noise.noise(V((a*11,v.co.z*3.2,i+5)))+.22*math.exp(-max(0,v.co.z)*2.5)*math.sin(a*5+i))
        for j in range(5): z=RNG.uniform(1.6,6); a=RNG.uniform(0,6.28); l=RNG.uniform(.4,1.3); fin(tube([(x+r*.6*math.cos(a),y+r*.6*math.sin(a),z),(x+(r+l*.5)*math.cos(a),y+(r+l*.5)*math.sin(a),z-.02),(x+(r+l)*math.cos(a+.15),y+(r+l)*math.sin(a+.15),z-.22*l)],[.03,.02,.006],7),bt,0,False)
    q=graph('fern'); q.b.inputs['Subsurface Weight'].default_value=.0; q.put(col=q.mix(q.nz(1.5,4),(.035,.075,.015),(.10,.13,.025)),rough=.6); haze(q); fe=q.m; q=graph('dead'); q.put(col=q.mix(q.nz(9,4),(.20,.10,.035),(.10,.05,.02)),rough=.8); haze(q); de=q.m
    vs=[];fs=[]
    def frond(c,a,l,h):
        n=13; P=[]
        for i in range(n+1): t=i/n; P.append(V(c)+V((math.cos(a)*l*t,math.sin(a)*l*t,h*math.sin(t*2.3)*.95)))
        s=V((-math.sin(a),math.cos(a),0))
        for i in range(1,n):
            w=l*.30*math.sin(pi*(i/n)**.7)+.01; d=(P[i+1]-P[i])
            for e in(-1,1): k=len(vs); vs.extend([P[i]-d*.10,P[i]+d*.75,P[i]+s*e*w+d*.9-V((0,0,w*.35))]); fs.append((k,k+1,k+2))
    for _ in range(330):
        a=RNG.uniform(0,6.28); d=RNG.uniform(2.3,17)**1.; x,y=d*math.cos(a)-2,d*math.sin(a)+2
        if abs(x)<1.75: continue
        if x>1.7 and y<-1.5 and x<6.5 and y>-7.5 and RNG.random()<.85: continue
        if .8<x<5 and -3<y<4.5: continue
        z=H(x,y); l=RNG.uniform(.35,.75); [frond((x,y,z),j*.75+RNG.uniform(-.3,.3),l*RNG.uniform(.7,1.1),l*RNG.uniform(.45,.8)) for j in range(8)]
    o=obj('ferns',vs,fs); o.data.materials.append(fe); vs=[];fs=[]
    for _ in range(9000):
        a=RNG.uniform(0,6.28); d=RNG.uniform(.6,13); x,y=d*math.cos(a),d*math.sin(a)
        if abs(x)<1.15 and RNG.random()<.7: continue
        z=H(x,y)-.01; h=RNG.uniform(.06,.24); t=RNG.uniform(0,6.28); b_=RNG.uniform(.02,.10); k=len(vs); vs+=[(x-.006*math.sin(t),y+.006*math.cos(t),z),(x+.006*math.sin(t),y-.006*math.cos(t),z),(x+b_*math.cos(t),y+b_*math.sin(t),z+h)]; fs.append((k,k+1,k+2))
    o=obj('grass',vs,fs); o.data.materials.append(fe); vs=[];fs=[]
    for _ in range(2600): x,y=RNG.gauss(0,4.5),RNG.gauss(0,4.5); z=H(x,y)+.012; t=RNG.uniform(0,6.28); r=RNG.uniform(.02,.045); k=len(vs); vs+=[(x+r*math.cos(t),y+r*math.sin(t),z+.01),(x+.5*r*math.cos(t+1.6),y+.5*r*math.sin(t+1.6),z),(x-r*math.cos(t),y-r*math.sin(t),z+.015),(x-.5*r*math.cos(t+1.6),y-.5*r*math.sin(t+1.6),z)]; fs.append((k,k+1,k+2,k+3))
    o=obj('leaves',vs,fs); o.data.materials.append(de)
    sky([(0,'8E9694'),(.08,'C9CFCD'),(.4,'DDE2E2'),(1,'C3CCD2')],.95,(1.1,.35,(1,.96,.88),(-.55,.6,-.7)),0); cyc(exp=.35)
# ------------------------------------------------------------------ 6 scrap iron
def scrap():
    """Welded together out of a boiler, girders and whatever was lying about."""
    STYLE.update(bevel=.012,flat=False,wear=.6,gloss=0); WARP[0]=lambda v:v
    def metal(name,c,ru=.0,rough=.5,met=1.,paint_=None):
        q=graph(name); bv=q.bevel(.012); c=hexc(c); n=q.mth('ADD',q.nz(3.2,11,.72),ru); rust=q.r(n,.55,.62); rc=q.mix(q.r(q.nz(18,8,.75),.35,.68),(.06,.02,.01),(.27,.085,.022)); base=q.mix(q.r(q.nz(2,5),.35,.7),c,tuple(x*.45 for x in c)); M_=met
        if paint_: p=hexc(paint_); chip=q.mth('MAXIMUM',q.r(q.nz(4.2,10,.72),.55,.565),q.mth('MULTIPLY',q.edge(bv,.99,.93),q.r(q.nz(12,5),.34,.5))); base=q.mix(chip,q.mix(q.r(q.nz(1.7,5),.3,.7),p,tuple(x*.6+.05 for x in p)),base); M_=q.r(chip,0,1,0,met)
        ed=q.mth('MULTIPLY',q.edge(bv,.99,.92),.6); col=q.mix(rust,base,rc); col=q.mix(ed,col,(.55,.50,.45)) if not paint_ else col
        return q.put(col=col,rough=q.r(rust,0,1,rough,.92),metal=q.mth('MULTIPLY',q.r(rust,0,1,1,.1),M_),n=q.bump(q.nz(14,7,.7),.30,.012,bv))
    ir=metal('iron','4A4744',.02,.45); dk=metal('dkiron','2B2A2B',-.01,.5); ru=metal('rusty','5A4A3E',.13,.6); cu=metal('copper','C9713F',-.08,.25); br=metal('brass','C99A3E',-.10,.22); rd=metal('redp','55504C',.0,.5,1.,'8E2B1C'); ye=metal('yelp','55504C',.02,.5,1.,'D19A22'); glow=mat('fire',(1.,.27,.04),emit=9.); lamp=mat('lampy',(1.,.72,.34),emit=7.); wd=mat('wood',(.26,.15,.08),.85,grain=(14,1.2,14)); ln=metal('steel2','8C8C8A',-.08,.3)
    def rivs(a,b_,n,d,m=None,r=.020):
        a,b_=V(a),V(b_)
        for i in range(n): fin(lathe([(r,-.004),(r*.86,r*.45),(r*.45,r*.75),(0,r*.82)],a.lerp(b_,i/max(1,n-1)),d,8),m or ir,0,False,ang=60)
    def girder(a,b_,h=.20,w=.11,t=.022,m=None):
        a,b_=V(a),V(b_); d=(b_-a); q=d.to_track_quat('Y','Z').to_matrix(); L_=d.length
        for c,s in(((0,0,h/2),(w,L_,t)),((0,0,-h/2),(w,L_,t)),((0,0,0),(t,L_,h))): o=bx(c,s); o.data.transform(Matrix.Translation((a+b_)/2)@q.to_4x4()); fin(o,m or ir,0,False)
    def plate_(c,s,m,rot=None,rv=None): # a sheet with rivets round its edge; rv is its outward axis
        fin(bx(c,s,rot),m,0,False)
        if rv:
            ax,sg=rv; u,v_=[i for i in range(3) if i!=ax]; R_=Matrix.Rotation(rot[1],3,rot[0]) if rot else Matrix.Identity(3); d=[0,0,0]; d[ax]=sg
            for A_,B_ in((u,v_),(v_,u)):
                n=max(2,int(s[A_]/.13))
                for e in(-1,1): p=[0,0,0]; p[ax]=sg*s[ax]/2; p[B_]=e*(s[B_]/2-.035); p1=list(p); p2=list(p); p1[A_]=-s[A_]/2+.035; p2[A_]=s[A_]/2-.035; rivs(R_@V(p1)+V(c),R_@V(p2)+V(c),n,R_@V(d))
    zf,zr=-1.75,1.55
    def iwheel(x,y,s,r,w,n=10,c=22):
        z=r+.03; fin(lathe([(r-.05,-w/2),(r,-w/2),(r,w/2),(r-.05,w/2)],(x,y,z),(s,0,0),64,True),dk,0,False); fin(lathe([(r-.11,-w*.12),(r-.045,-w*.12),(r-.045,w*.12),(r-.11,w*.12)],(x,y,z),(s,0,0),64,True),rd,0,False)
        for i in range(n): a=2*pi*i/n+.1; u=V((0,math.cos(a),math.sin(a))); [fin(tube([V((x+e*w*.28,y,z))+u*.10,V((x+e*.02,y,z))+u*(r-.08)],.026,8),rd,0,False) for e in(-1,1)]
        fin(lathe([(.17,-w*.55),(.17,w*.45),(.13,w*.62),(.13,w*.80),(.09,w*.86),(0,w*.86)],(x,y,z),(s,0,0),28),ir,0,False); [fin(lathe([(.02,0),(.02,.03),(0,.03)],(x+s*w*.62,y+math.cos(a)*.105,z+math.sin(a)*.105),(s,0,0),6),br,0,False) for a in[i*pi/3 for i in range(6)]] 
        for i in range(c):
            for e in(-1,1): a=2*pi*(i+(.5 if e>0 else 0))/c; o=bx((0,0,0),(w*.60,.035,.06)); o.data.transform(Matrix.Translation((x,y,z))@Matrix.Rotation(a,4,'X')@Matrix.Translation((e*w*.22,0,r+.02))@Matrix.Rotation(e*.45,4,'Z')); fin(o,ir,0,False)
    for s in(-1,1): iwheel(s*.98,zf,s,.56,.26); iwheel(s*1.02,zr,s,.68,.36,12,26); girder((s*.46,-2.75,1.0),(s*.46,2.75,1.0),.22); 
    for y in(-2.6,zf,-.3,.75,zr,2.7): girder((-.46,y,1.0),(.46,y,1.0),.16)
    for y,z,r in((zf,.59,.06),(zr,.71,.08)): fin(cyl((-1.05,y,z),(1.05,y,z),r,20),dk,0,False); [fin(bx((s*.55,y,.86-.045*i),(.10,1.05-.22*i,.028)),dk,0,False) for s in(-1,1) for i in range(4)]
    # boiler
    bz=1.62; fin(lathe([(.47,0),(.47,1.72)],(0,-2.62,bz),(0,1,0),64),ru,.12,False)
    for y in(-2.60,-2.05,-1.48,-.93): fin(lathe([(.472,-.045),(.495,-.045),(.495,.045),(.472,.045)],(0,y,bz),(0,1,0),64,True),br if y in(-2.05,-1.48) else ir,0,False); [rivs(V((math.cos(a)*.495,y,bz+math.sin(a)*.495)),V((0,0,0)),1,(math.cos(a),0,math.sin(a))) for a in[2*pi*i/26 for i in range(26)]]
    fin(lathe([(.47,0),(.47,.05),(.40,.10),(0,.13)],(0,-2.62,bz),(0,-1,0),64),dk,0,False); fin(lathe([(.30,.10),(.30,.17),(.26,.17),(.26,.10)],(0,-2.62,bz),(0,-1,0),48,True),br,0,False); fin(cyl((0,-2.70,bz),(0,-2.752,bz),.262,40),glow,0,False)
    for i in range(-3,4): h=math.sqrt(max(.0,.262**2-(i*.07)**2)); fin(bx((i*.07,-2.77,bz),(.024,.03,2*h)),dk,0,False)
    for i in range(2): fin(bx((0,-2.775,bz+(-.09+.18*i)),(.48,.02,.022)),dk,0,False)
    [rivs((math.cos(a)*.385,-2.72,bz+math.sin(a)*.385),(0,0,0),1,(0,-1,0),br,.026) for a in[2*pi*i/14 for i in range(14)]]
    fin(tube([(0,-2.15,2.05),(0,-2.15,2.30)],[.13,.11],24),ir,0,False); fin(lathe([(.10,0),(.115,.75),(.115,.80),(.22,1.02),(.24,1.02),(.24,1.10),(.18,1.10),(.10,.85)],(0,-2.15,2.22),(0,0,1),36),dk,0,False); fin(lathe([(.125,0),(.14,0),(.14,.06),(.125,.06)],(0,-2.15,2.62),(0,0,1),36,True),br,0,False)
    fin(lathe([(.17,-.05),(.17,.12),(.13,.22),(.05,.27),(.05,.33),(0,.34)],(0,-1.70,2.09),(0,0,1),36),cu,0,False); fin(lathe([(.035,0),(.035,.18),(.05,.20),(.05,.26),(0,.28)],(0,-1.22,2.10),(0,0,1),16),br,0,False)
    for s in(-1,1):
        for i in range(4): y=-2.36+.30*i; fin(tube(fillet([(s*.42,y,bz+.10),(s*.66,y,bz+.10),(s*.72,y+.05,bz-.25),(s*.72,y+.28,1.22)],.12,6),.042,14),cu if i%2==0 else br,0,False); fin(lathe([(.065,0),(.065,.035)],(s*.46,y,bz+.10),(s,0,0),8),br,0,False)
        fin(tube(fillet([(s*.74,-2.2,1.18),(s*.74,-1.1,1.18),(s*.90,-.95,1.18),(s*1.00,.45,1.05),(s*1.00,.50,2.62)],.14,6),.058,16),ln,0,False) 
        fin(lathe([(.058,0),(.075,0),(.075,.42),(.058,.42)],(s*1.0,.50,1.85),(0,0,1),20,True),dk,0,False)
    def gear(c,r,n,w,m,d=(1,0,0)):
        c=V(c); fin(lathe([(r*.72,-w/2),(r,-w/2),(r,w/2),(r*.72,w/2)],c,d,48,True),m,0,False); fin(lathe([(0,-w/2),(r*.24,-w/2),(r*.24,w*.8),(0,w*.8)],c,d,20),m,0,False)
        for i in range(n): a=2*pi*i/n; o=bx((0,0,0),(w,r*.17,r*.20)); o.data.transform(Matrix.Translation(c)@Matrix.Rotation(a,4,'X')@Matrix.Translation((0,0,r*1.06))); fin(o,m,0,False)
        for i in range(5): a=2*pi*i/5; o=bx((0,0,0),(w*.6,r*.14,r*.56)); o.data.transform(Matrix.Translation(c)@Matrix.Rotation(a,4,'X')@Matrix.Translation((0,0,r*.48))); fin(o,m,0,False)
    gear((.60,-1.02,1.42),.26,16,.07,br); gear((.60,-.62,1.18),.17,11,.07,ir); gear((-.60,-1.02,1.42),.26,16,.07,br)
    # cab of mismatched sheets
    y0,y1,W=-.86,.42,.82; fin(bx((0,(y0+y1)/2,1.13),(2*W,y1-y0,.05)),dk,0,False)
    for s in(-1,1):
        plate_((s*W,-.23,1.42),(.035,1.27,.60),rd if s>0 else ye,None,(0,s)); plate_((s*(W+.02),.27,2.05),(.03,.30,.74),ru,None,(0,s)); plate_((s*(W+.012),-.76,2.05),(.03,.18,.74),ir,None,(0,s)); plate_((s*(W+.025),-.45,1.36),(.03,.46,.26),ye if s>0 else ru,('X',.09),(0,s)); fin(bx((s*(W+.02),-.25,2.36),(.04,1.2,.13)),dk,0,False); fin(tube(fillet([(s*(W+.04),.10,1.42),(s*(W+.10),.10,1.42),(s*(W+.10),.10,1.62),(s*(W+.04),.10,1.62)],.03,4),.014,8),br,0,False)
        for x in(-.66,): pass
    plate_((0,y0,1.42),(2*W,.035,.60),ir,None,(1,-1)); [plate_((s*.70,y0,2.05),(.24,.035,.74),ru if s>0 else rd,None,(1,-1)) for s in(-1,1)]; fin(bx((0,y0,2.0),(.05,.05,.70)),ir,0,False); fin(bx((0,y0-.03,2.30),(1.64,.05,.20)),dk,0,False); rivs((-.78,y0-.055,2.30),(.78,y0-.055,2.30),13,(0,-1,0),br)
    for i in(0,1): fin(bx((0,y0-.02,1.86+.17*i),(1.2,.012,.03)),dk,0,False)
    plate_((0,y1,1.55),(2*W,.035,.86),ru,None,(1,1)); fin(bx((0,y1,2.36),(1.64,.05,.13)),dk,0,False); [fin(bx((x,y1,2.13),(.022,.022,.36)),dk,0,False) for x in[-.6+.15*i for i in range(9)]]
    o=bx((0,-.25,2.46),(1.92,1.55,.045),('X',-.05)); fin(o,ye,0,False); rivs((-.92,-1.0,2.525),(-.92,.48,2.45),12,(0,0,1)); rivs((.92,-1.0,2.525),(.92,.48,2.45),12,(0,0,1)); 
    fin(bx((0,-.02,1.50),(1.2,.45,.12)),mat('seat',(.12,.05,.03),.7),0,False,bev=.04); fin(tube([V((-.32,-.42,1.78))+V((math.cos(a)*.21,math.sin(a)*.09,math.sin(a)*.19)) for a in[2*pi*i/32 for i in range(32)]],.016,8,True),br,0,False); fin(tube([(-.32,-.42,1.78),(-.32,-.70,1.45)],.02,8),ir,0,False)
    # lamps, one bigger than the other, and a bumper made of rail
    for x,r,z in((-.62,.17,1.98),(.64,.23,2.02)): fin(lathe([(0,.26),(r*.5,.24),(r*.95,.08),(r*1.05,0),(r*1.05,-.04),(r*.92,-.04)],(x,-2.50,z),(0,1,0),36),br if x>0 else cu,0,False); fin(lathe([(r*.92,.0),(r*.5,.03),(0,.04)],(x,-2.545,z),(0,-1,0),36),lamp,0,False); fin(tube([(x,-2.40,z-r),(x*.9,-2.40,1.12)],.028,10),ir,0,False)
    girder((-1.15,-2.98,.86),(1.15,-2.98,.86),.26,.14,.03,ye); [girder((s*.46,-2.75,.98),(s*.46,-2.98,.90),.14) for s in(-1,1)]
    for i in range(-3,4): fin(prism([(-3.06,.98),(-3.06,.74),(-3.36,.56),(-3.30,.68)],i*.33-.025,i*.33+.025),ir,0,False)
    # bed: girders, chains and logs
    for i in range(8): fin(bx((-.77+.22*i,1.66,1.16),(.20,2.35,.05)),wd,0,False,bev=.008)
    for s in(-1,1):
        for y in(.62,1.30,2.0,2.70): girder((s*.92,y,1.10),(s*.92,y,2.02),.10,.09,.018,ru if y in(1.30,) else ir)
        fin(bx((s*.95,1.66,1.42),(.03,2.2,.16)),ru,0,False); rivs((s*.968,.62,1.42),(s*.968,2.7,1.42),4,(s,0,0),br,.03); fin(tube([(s*.92,.62,1.96),(s*.92,2.70,1.96)],.03,10),dk,0,False)
        fin(lathe([(.16,0),(.16,.62),(.14,.66),(0,.66)],(s*.80,.10,.80),(0,1,0),28),rd if s<0 else cu,0,False); [fin(lathe([(.162,-.02),(.172,-.02),(.172,.02),(.162,.02)],(s*.80,y,.80),(0,1,0),28,True),br,0,False) for y in(.22,.62)]
    bk=mat('bark',(.13,.075,.045),.95,bump=.9,grain=(9,1.,9)); en=mat('end',(.52,.33,.17),.8,bump=.2); pile(.62,2.95,1.18,.8,.265,bk,en,(3,2),28,.12)
    # a logged clearing at dusk
    q=graph('earth'); q.put(col=q.mix(q.r(q.nz(1.1,8,.65),.35,.65),(.085,.05,.03),(.19,.115,.062)),rough=.95,n=q.bump(q.nz(7,10,.7),.8,.05)); land(lambda x,y:.10*noise.noise(V((x*.6,y*.6,0)))*min(1,max(0,(abs(x)-1.4)))+.02*noise.noise(V((x*3,y*3,1)))-.01,q.m,60,170)
    tr=mat('tr',(.10,.058,.038),.95,bump=.8); lf=mat('lf',(.035,.060,.026),.95)
    for i,(x,y,k) in enumerate(SPOTS+[(-20,14,2),(-18,20,2),(-3,20,1.8),(3,22,1.9),(-24,8,2),(-22,-1,2)]):
        if math.hypot(x,y)<9.0: fin(cyl((x,y,-.1),(x,y,.42),.30*k,20),tr,0,False); fin(cyl((x,y,.42),(x,y,.432),.27*k,20),en,0,False); continue
        k*=1.5; fin(cyl((x,y,0),(x,y,1.6*k),.13*k,10),tr,0,False); [fin(lathe([(.95*k*(1-j*.145),0),(.62*k*(1-j*.145),.18*k),(.05,.95*k)],(x,y,k*(.8+j*.55)),(RNG.uniform(-.05,.05),0,1),13),lf,0,False) for j in range(6)]
    for x,y,a in((2.9,1.6,.5),(-3.4,-2.6,1.2)): fin(tube([(x-math.cos(a),y-math.sin(a),.2),(x+math.cos(a),y+math.sin(a),.2)],.19,20),bk,0,False)
    sky([(0,'E88A3C'),(.05,'F7B25E'),(.16,'E8A98C'),(.45,'7F86A6'),(1,'3E4F78')],.95,(7.5,.03,(1,.74,.48),(-.74,.42,-.42)),420); cyc(exp=.55)
