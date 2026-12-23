# Concept pictures of the pickup in six styles. X = side, -Y = front, Z = up, metres, ground at 0.
# blender -b --factory-startup -P concepts.py -- <outdir> <A..F> <view,view> <width> <samples>
import bpy, bmesh, math, sys, random
from mathutils import Vector as V, Matrix, noise
pi=math.pi
OUT,WHO,VIEWS,RES,SPP=(sys.argv[sys.argv.index('--')+1:]+[None]*5)[:5]
RES=int(RES or 960); SPP=int(SPP or 48)
bpy.ops.wm.read_factory_settings(use_empty=True)
SC=bpy.context.scene; COL=SC.collection
# ------------------------------------------------------------------ materials
MATS={}
STYLE={'bevel':.010,'flat':False,'wear':.3,'gloss':1.}
def lin(c): return tuple((x/12.92 if x<.04045 else ((x+.055)/1.055)**2.4) for x in c)
def hexc(h): return lin(tuple(int(h[i:i+2],16)/255 for i in(0,2,4)))
def mat(name,col,rough=.5,metal=0.,coat=0.,wear=0.,dirt=0.,emit=0.,alpha=1.,bump=0.,grain=None):
    if name in MATS: return MATS[name]
    m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; N=nt.nodes; L=nt.links; N.clear()
    o=N.new('ShaderNodeOutputMaterial'); b=N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0],o.inputs[0])
    b.inputs['Base Color'].default_value=(*col,1); b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal; b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.06
    if emit: b.inputs['Emission Color'].default_value=(*col,1); b.inputs['Emission Strength'].default_value=emit
    MATS[name]=m
    if alpha<1:
        t=N.new('ShaderNodeBsdfTransparent'); t.inputs[0].default_value=(*[.55+.45*c for c in col],1); g=N.new('ShaderNodeBsdfGlossy'); g.inputs['Roughness'].default_value=.02; f=N.new('ShaderNodeFresnel'); f.inputs[0].default_value=1.5; x=N.new('ShaderNodeMixShader')
        L.new(f.outputs[0],x.inputs[0]); L.new(t.outputs[0],x.inputs[1]); L.new(g.outputs[0],x.inputs[2]); L.new(x.outputs[0],o.inputs[0]); return m
    geo=N.new('ShaderNodeNewGeometry'); nrm=None
    if STYLE['bevel'] and not STYLE['flat']:
        bv=N.new('ShaderNodeBevel'); bv.samples=6; bv.inputs[0].default_value=STYLE['bevel']; nrm=bv.outputs[0]
    def nz(scale,detail=6,rough=.6,stretch=None):
        n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=scale; n.inputs['Detail'].default_value=detail; n.inputs['Roughness'].default_value=rough
        mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=stretch or (1,1,1); L.new(geo.outputs['Position'],mp.inputs[0]); L.new(mp.outputs[0],n.inputs['Vector']); return n.outputs[0]
    def ramp(src,a,b_,va=0.,vb=1.):
        r=N.new('ShaderNodeMapRange'); r.inputs[1].default_value=a; r.inputs[2].default_value=b_; r.inputs[3].default_value=va; r.inputs[4].default_value=vb; L.new(src,r.inputs[0]); return r.outputs[0]
    def mth(op,a,b_):
        q=N.new('ShaderNodeMath'); q.operation=op
        for i,v in enumerate((a,b_)):
            if hasattr(v,'node'): L.new(v,q.inputs[i])
            else: q.inputs[i].default_value=v
        return q.outputs[0]
    cur=None
    def mix(fac,c):
        nonlocal cur
        x=N.new('ShaderNodeMix'); x.data_type='RGBA'
        if cur is None: x.inputs[6].default_value=(*col,1)
        else: L.new(cur,x.inputs[6])
        L.new(fac,x.inputs[0])
        x.inputs[7].default_value=(*c,1); cur=x.outputs[2]
    ro=None
    if grain:
        mix(ramp(nz(9,8,.7,grain),.35,.7),tuple(c*.42 for c in col)); mix(ramp(nz(1.7,3,.5),.45,.75,0,.5),(.30,.27,.23)); bump=max(bump,.25)
    if wear:
        mix(ramp(nz(1.6,5,.6),.35,.75,0,.55*wear),tuple(min(1,c*.7+.22) for c in col))
        rust=ramp(nz(5.5,9,.72),.69-.13*wear,.74-.13*wear); mix(rust,(.10,.035,.014)); ro=rust
        if nrm and wear>.35:
            vm=N.new('ShaderNodeVectorMath'); vm.operation='DOT_PRODUCT'; L.new(bv.outputs[0],vm.inputs[0]); L.new(geo.outputs['Normal'],vm.inputs[1])
            e=mth('MULTIPLY',ramp(vm.outputs['Value'],.985,.93),ramp(nz(14,5,.7),.50-.1*wear,.56)); mix(e,(.16,.09,.06)); ro=mth('MAXIMUM',ro,e)
    if dirt:
        s=N.new('ShaderNodeSeparateXYZ'); L.new(geo.outputs['Position'],s.inputs[0])
        d=mth('MULTIPLY',ramp(s.outputs[2],.95,.30),ramp(nz(4,8,.68),.28,.72,0,dirt)); mix(d,(.23,.15,.085)); ro=d if ro is None else mth('MAXIMUM',ro,d)
    if cur is not None: L.new(cur,b.inputs['Base Color'])
    if ro is not None:
        L.new(ramp(ro,0,1,rough,.85),b.inputs['Roughness'])
        if coat: L.new(ramp(ro,0,.6,coat,0),b.inputs['Coat Weight'])
    if bump:
        bp=N.new('ShaderNodeBump'); bp.inputs['Strength'].default_value=bump; bp.inputs['Distance'].default_value=.01; L.new(nz(45,4,.6,grain),bp.inputs['Height'])
        if nrm: L.new(nrm,bp.inputs['Normal'])
        nrm=bp.outputs[0]
    if nrm: L.new(nrm,b.inputs['Normal']); 
    return m
def M(k):
    w=STYLE['wear']; f=STYLE['flat']
    if k in MATS: return MATS[k]
    if f:
        P={'chrome':('d9dde0',.35),'rubber':('2b2b30',.9),'dark':('26262b',.9),'steel':('8b9096',.7),'wood':('b07a45',.95),'seat':('6b4026',.95),'red':('c8261c',.6),'amber':('f08a1c',.6),'white':('f2ecdc',.8),'plate':('e8e2c8',.8)}
        if k in P: return mat(k,hexc(P[k][0]),P[k][1])
    return {'chrome':lambda:mat(k,(.80,.80,.78),.12+.15*w,1.,wear=w*.45),'rubber':lambda:mat(k,(.022,.021,.020),.85,dirt=.75*min(1,w*2),bump=.1),'dark':lambda:mat(k,(.012,.012,.012),.7),'steel':lambda:mat(k,(.16,.16,.16),.5,.8,dirt=.5),
     'wood':lambda:mat(k,(.40,.22,.10),.75,grain=(14,1.2,14)),'seat':lambda:mat(k,(.27,.10,.04),.5,bump=.15),'red':lambda:mat(k,(.55,.015,.01),.15,coat=1.),'amber':lambda:mat(k,(.95,.30,.01),.15,coat=1.),'white':lambda:mat(k,hexc('efe6cf'),.35,coat=.6*(1-w*.6),wear=w*.7,dirt=.4*w),
     'plate':lambda:mat(k,hexc('e6dfb8'),.5),'lamp':lambda:mat(k,(1,.93,.78),.08,coat=1.,emit=.10),'glass':lambda:mat(k,(.62,.72,.70),.02,alpha=.3),'canvas':lambda:mat(k,hexc('7d7350'),.95,bump=.3),'black':lambda:mat(k,(.018,.018,.018),.4,wear=w*.3)}[k]()
def paint(k,h,gloss=1.,wear=None):
    w=STYLE['wear'] if wear is None else wear; return mat(k,hexc(h),.32+.3*(1-gloss),coat=gloss,wear=w,dirt=0 if STYLE['flat'] else min(1,w*1.1))
# ------------------------------------------------------------------ geometry
WARP=[lambda p:p]
def obj(name,verts,faces):
    me=bpy.data.meshes.new(name); me.from_pydata([tuple(v) for v in verts],[],faces); o=bpy.data.objects.new(name,me); COL.objects.link(o); bm=bmesh.new(); bm.from_mesh(me); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(me); bm.free(); return o
def prism(poly,x0,x1):
    n=len(poly); v=[(x0,*p) for p in poly]+[(x1,*p) for p in poly]; return obj('prism',v,[tuple(range(n)),tuple(range(n,2*n))]+[(i,(i+1)%n,n+(i+1)%n,n+i) for i in range(n)])
def bx(c,s,rot=None):
    P=[V((a*s[0]/2,b*s[1]/2,d*s[2]/2)) for a in(-1,1) for b in(-1,1) for d in(-1,1)]
    if rot: q=Matrix.Rotation(rot[1],3,rot[0]); P=[q@p for p in P]
    return obj('box',[p+V(c) for p in P],[(0,1,3,2),(4,6,7,5),(0,4,5,1),(2,3,7,6),(0,2,6,4),(1,5,7,3)])
def lathe(prof,c=(0,0,0),d=(1,0,0),seg=40,close=False):
    d=V(d).normalized(); u=d.orthogonal().normalized(); w=d.cross(u); vs=[];fs=[]; n=len(prof)
    for i in range(seg):
        a=2*pi*(i+.5)/seg
        for r,h in prof: vs.append(V(c)+d*h+(u*math.cos(a)+w*math.sin(a))*r)
    m=n if close else n-1
    for i in range(seg):
        for j in range(m): k=(j+1)%n; i2=(i+1)%seg; fs.append((i*n+j,i*n+k,i2*n+k,i2*n+j))
    if not close:
        if prof[0][0]>1e-4: fs.append(tuple(i*n for i in range(seg)))
        if prof[-1][0]>1e-4: fs.append(tuple(i*n+n-1 for i in range(seg)))
    o=obj('lathe',vs,fs); bm=bmesh.new(); bm.from_mesh(o.data); bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5); bmesh.ops.recalc_face_normals(bm,faces=bm.faces); bm.to_mesh(o.data); bm.free(); return o
def cyl(a,b,r,seg=48): d=V(b)-V(a); return lathe([(r,0),(r,d.length)],a,d,seg)
def tube(pts,r,seg=10,closed=False):
    pts=[V(p) for p in pts]; n=len(pts); vs=[];fs=[]; x=None
    for i,p in enumerate(pts):
        d=(pts[(i+1)%n]-pts[i-1]) if closed else (pts[min(i+1,n-1)]-pts[max(i-1,0)]); d.normalize(); x=d.orthogonal() if x is None else x-d*x.dot(d); x.normalize(); y=d.cross(x); R=r[i] if isinstance(r,(list,tuple)) else r
        vs+=[p+(x*math.cos(2*pi*k/seg)+y*math.sin(2*pi*k/seg))*R for k in range(seg)]
    for i in range(n if closed else n-1):
        j=(i+1)%n; fs+=[(i*seg+k,i*seg+(k+1)%seg,j*seg+(k+1)%seg,j*seg+k) for k in range(seg)]
    if not closed: fs+=[tuple(range(seg)),tuple(range((n-1)*seg,n*seg))]
    return obj('tube',vs,fs)
def fillet(pts,r,n=5):
    """Round the corners of a line of points."""
    pts=[V(p) for p in pts]; o=[pts[0]]
    for a,b,c in zip(pts,pts[1:],pts[2:]):
        p=b+(a-b).normalized()*min(r,(a-b).length*.45); q=b+(c-b).normalized()*min(r,(c-b).length*.45)
        o+=[p.lerp(b,t).lerp(b.lerp(q,t),t) for t in[i/n for i in range(n+1)]]
    return o+[pts[-1]]
def rpoly(pts,r,n=5):
    """Closed (y,z) polygon with rounded corners; r is one number or one per corner."""
    k=len(pts); o=[]
    for i in range(k):
        a,b,c=[V((*pts[(i+e)%k],0)) for e in(-1,0,1)]; q=r[i] if isinstance(r,(list,tuple)) else r
        if q<=0: o.append((b.x,b.y)); continue
        p1=b+(a-b).normalized()*min(q,(a-b).length*.48); p2=b+(c-b).normalized()*min(q,(c-b).length*.48)
        for j in range(n+1): t=j/n; e=p1.lerp(b,t).lerp(b.lerp(p2,t),t); o.append((e.x,e.y))
    return o
def cut(o,cs,op='DIFFERENCE'):
    for c in cs:
        m=o.modifiers.new('b','BOOLEAN'); m.object=c; m.operation=op; m.solver='EXACT'
    bpy.context.view_layer.update(); me=bpy.data.meshes.new_from_object(o.evaluated_get(bpy.context.evaluated_depsgraph_get())); o.modifiers.clear(); o.data=me
    for c in cs: bpy.data.objects.remove(c)
    return o
def fin(o,m,step=.07,warp=True,paintf=None,planes=(),bev=0.,ang=32,thick=0):
    """Slice finely, colour by region, bend with the truck's own curve, shade."""
    ms=m if isinstance(m,(list,tuple)) else [m]; o.data.materials.clear()
    for x in ms: o.data.materials.append(M(x) if isinstance(x,str) else x)
    bm=bmesh.new(); bm.from_mesh(o.data)
    if warp or planes:
        bmesh.ops.triangulate(bm,faces=[f for f in bm.faces if len(f.verts)>4]); lo=[min(v.co[i] for v in bm.verts) for i in range(3)]; hi=[max(v.co[i] for v in bm.verts) for i in range(3)]
        P=list(planes)
        if step and not STYLE['flat']:
            for a in range(3):
                n=int((hi[a]-lo[a])/step); e=[0,0,0]; e[a]=1; P+=[((V(e)*(lo[a]+(hi[a]-lo[a])*i/(n+1))),V(e)) for i in range(1,n+1)]
        for co,no in P: bmesh.ops.bisect_plane(bm,geom=bm.verts[:]+bm.edges[:]+bm.faces[:],plane_co=co,plane_no=no,dist=1e-5)
    if paintf:
        for f in bm.faces: f.material_index=paintf(f.calc_center_median())
    if warp:
        for v in bm.verts: v.co=WARP[0](v.co.copy())
    bmesh.ops.remove_doubles(bm,verts=bm.verts,dist=1e-5)
    bm.to_mesh(o.data); bm.free()
    if thick: q=o.modifiers.new('s','SOLIDIFY'); q.thickness=thick; q.offset=0
    if bev and not STYLE['flat']: q=o.modifiers.new('v','BEVEL'); q.width=bev; q.segments=3; q.limit_method='ANGLE'; q.angle_limit=.6
    if not STYLE['flat']:
        o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons)); o.data.set_sharp_from_angle(angle=math.radians(ang))
    return o
def B(m,c,s,rot=None,bev=.008,warp=True): return fin(bx(c,s,rot),m,.12 if max(s)>.3 else 0,warp,bev=min(bev,min(s)*.45))
def mir(f):
    for s in(-1,1): f(s)
def text(t,m,c,size,back=False,depth=.008):
    k=bpy.data.curves.new('t','FONT'); k.body=t; k.size=size; k.extrude=depth; k.align_x='CENTER'; k.align_y='CENTER'; k.offset=size*.02; o=bpy.data.objects.new('t',k); COL.objects.link(o); o.location=c; o.rotation_euler=(pi/2,0,pi if back else 0); o.data.materials.append(M(m) if isinstance(m,str) else m)
# ------------------------------------------------------------------ parts
def wheel(c,s,r,w,rim,tyre='road',ri=.60,cap='chrome',white=False,seg=56):
    c=V(c); d=(s,0,0); h=w/2; q=r*ri
    if STYLE['flat']: seg=12
    rd=min(.05,h*.45)
    pr=[(q,-h*.8),(q+.02,-h),(r-rd,-h)]+[(r-rd+rd*math.sin(t),-h+rd-rd*math.cos(t)) for t in(.5,1.,pi/2)]+[(r-rd+rd*math.sin(t),h-rd+rd*math.cos(t)) for t in(pi/2,1.,.5)]+[(r-rd,h),(q+.02,h),(q,h*.8)]
    fin(lathe(pr,c,d,seg,True),'rubber',warp=False,ang=50)
    if white: fin(lathe([(q+.030,h+.001),(q+.030,h+.004),(q+.052,h+.004),(q+.052,h+.001)],c,d,seg,True),'white',warp=False)
    n={'road':34,'mud':20,'toy':0,'slick':0}[tyre]
    if STYLE['flat']: n=0
    for i in range(n):
        for e in(-1,1):
            a=2*pi*(i+(.25 if e>0 else 0)*2)/n; k=.012 if tyre=='road' else .028; b=bx((0,0,0),(h*.92,2*pi*r/n*.62,k*2)); R=Matrix.Rotation(a,4,'X'); b.data.transform(Matrix.Translation(c)@R@Matrix.Translation((e*h*.52,0,r+k*.2))@Matrix.Rotation(e*.25,4,'Z')); fin(b,'rubber',0,False,bev=.003)
    # wheel disc
    fin(lathe([(0,h*.2),(q+.012,h*.2),(q+.012,h*.86),(q+.004,h*1.0),(q-.014,h*.98),(q-.022,h*.55),(q-.05,h*.35),(q*.70,h*.42),(q*.55,h*.62),(q*.40,h*.66),(0,h*.66)],c,d,seg),rim,warp=False,ang=40)
    fin(lathe([(q,-h*.8),(q-.02,-h*.6),(q-.02,h*.4)],c,d,seg),'dark',warp=False)
    if tyre!='toy' and not STYLE['flat']:
        for i in range(8): a=2*pi*i/8; p=c+V((s*(h*.385),math.cos(a)*q*.78,math.sin(a)*q*.78)); fin(lathe([(q*.115,0),(q*.115,.022)],p,d,12),'dark',warp=False)
    if cap=='hub': fin(lathe([(q*.30,h*.6),(q*.30,h*1.05),(q*.22,h*1.22),(0,h*1.22)],c,d,20),'steel',warp=False); [fin(lathe([(.012,0),(.012,.02)],c+V((s*h*.66,math.cos(a)*q*.44,math.sin(a)*q*.44)),d,6),'steel',warp=False) for a in[2*pi*i/6 for i in range(6)]]
    elif cap: fin(lathe([(q*.56,h*.60),(q*.55,h*.78),(q*.44,h*.98),(q*.20,h*1.10),(0,h*1.12)],c,d,seg//2),cap,warp=False,ang=50)
def headlight(c,r,ring='chrome',seg=36,deep=.05):
    c=V(c); d=(0,-1,0)
    if STYLE['flat']: seg=8
    fin(lathe([(r*1.22,-.03),(r*1.22,deep*.6),(r*1.12,deep),(r*1.0,deep),(r*.98,deep*.4)],c,d,seg),ring,0,ang=40); fin(lathe([(r*1.0,deep*.45),(r*.75,deep*.8),(r*.4,deep*.98),(0,deep*1.05)],c,d,seg),'lamp',0,ang=60)
def body(p):
    """Bonnet, cab and doors as one solid, cut and then bent."""
    W=p['W']; g=p.get('gap',.007); flat=STYLE['flat']; zf=p['yf']; zr=p['yr']; ar=p['ar']; ay=p['wz']; sill=p['sill']; belt=p['belt']; cb=p['cabb']; cw=p['cowl']; N=p['nose']; seg=16 if flat else 72; rr=p.get('round',.03)
    low=[(N+.03,p.get('chin',sill+.10)),(N,p.get('chin',sill+.10)+.06),(N,p['hood0']-rr*.6),(N+rr*1.2,p['hood0'])]+([] if cw-N<.3 else [(cw,p['hood1'])])+[(cw+.05,belt),(cb,belt),(cb,sill),(N+.25,sill)]
    low=rpoly(low,[.03,.03,rr,rr]+([] if cw-N<.3 else [.05])+[.02,.02,.05,.1],3 if flat else 6)
    b=prism(low,-W,W); cs=[]
    arch=lambda y,s,a=ar:cyl((s*(W-.36),y,ay),(s*(W+.4),y,ay),a,seg)
    fl=p.get('floor',sill+.10); cs+=[bx((0,(cw+cb)/2+.09,(fl+belt+.2)/2),(2*(W-.09),cb-cw-.26,belt+.2-fl))]
    for s in(-1,1):
        if not p.get('fenders'): cs+=[arch(zf,s)]
        else: cs+=[arch(zf,s,ar-.02)]
        X=s*W
        if g and not flat:
            for y in p['doors']: cs.append(bx((X,y,(belt+sill)/2+.05),(.036,g,belt-sill-.0)))
            cs.append(bx((X,sum(p['doors'])/2,sill+.055),(.036,p['doors'][1]-p['doors'][0],g)))
            if cw-N>.5: cs.append(bx((X,(N+cw)/2,p['hood0']-p.get('hoodcut',.085)),(.03,cw-N+.1,g),('X',math.atan2(p['hood1']-p['hood0'],cw-N))))
            for q in p.get('creases',()): cs.append(bx((X,0,q),(.016,9,.014)))
    if g and not flat and cw-N>.5: cs.append(bx((0,cw-.01,p['hood1']),(2*W+.1,g*1.4,.05)))
    cut(b,cs); fin(b,p['mats'],p.get('step',.06),paintf=p.get('paintf'),planes=p.get('planes',()))
    # cab top
    wb,wt,rt,rb=p['ws']; rf=p['roof']; q=.055
    gp=[(wb,belt-.03),(wt,rf-.02),(wt+.06,rf),(rt-.06,rf),(rt,rf-.02),(rb,belt-.03)]; G=rpoly(gp,[0,.05,.1,.1,.05,0],2 if flat else 6); c=prism(G,-W,W)
    lerp=lambda a,b_,t:a+(b_-a)*t; z0=belt+.015; z1=rf-p.get('head',.095); yf=lambda z:lerp(wb,wt,(z-belt)/(rf-belt)); yb=lambda z:lerp(rb,rt,(z-belt)/(rf-belt)); A=p.get('post',.075); K=p.get('postb',.16)
    cs=[prism([(yf(belt-.1)+q,belt-.1),(yf(z1+.03)+q,z1+.03),(yb(z1+.03)-q,z1+.03),(yb(belt-.1)-q,belt-.1)],-W+.06,W-.06)]
    win=[(yf(z0)+A,z0),(yf(z1)+A,z1),(yb(z1)-K,z1),(yb(z0)-K,z0)]; cs.append(prism(rpoly(win,p.get('wr',.03),1 if flat else 5),-W-.2,W+.2))
    for sg,y,m_ in((-1,yf,.075),(1,yb,p.get('rearpost',.16))): cs.append(bx((0,y((z0+z1)/2)+sg*.02,(z0+z1)/2),(2*(W-m_),.42 if p['ws'][1]-p['ws'][0]>.25 else .2,z1-z0-.01)) if 0 else prism([(y(z0)-.12,z0),(y(z1)-.12,z1),(y(z1)+.12,z1),(y(z0)+.12,z0)],-W+m_,W-m_))
    cut(c,cs); fin(c,p['mats'],p.get('step',.06),paintf=p.get('paintc'),planes=p.get('planesc',()))
    i=.028; fin(prism([(yf(belt)+i,belt),(yf(z1+.02)+i,z1+.02),(yb(z1+.02)-i,z1+.02),(yb(belt)-i,belt)],-W+i,W-i),'glass',.12)
    # weather strip, vent window bar, wipers
    if not flat:
        for s in(-1,1): t=.24; B(p.get('trim','chrome'),(s*(W-.012),lerp(yf(z0)+A,yb(z0)-K,t)-.03,(z0+z1)/2),(.02,.016,z1-z0),bev=.004)
        for x in(-.42,.12): fin(tube([(x,yf(z0)-.035,z0+.005),(x+.40,yf(z0+.10)-.022,z0+.10)],.006),'black')
    # inside
    sm=p.get('seat','seat'); B(sm,(0,rb-.36,belt-.20),(2*W-.26,.46,.16),bev=.05); B(sm,(0,rb-.15,belt+.05),(2*W-.26,.13,.50),('X',-.12),bev=.05); B('dark',(0,(cw+cb)/2+.05,fl+.01),(2*W-.2,cb-cw-.3,.02)); B(p.get('dash','dark'),(0,wb+.17,belt-.05),(2*W-.18,.26,.14),bev=.03)
    c=V((-.38,wb+.42,belt+.03)); fin(tube([c+V((math.cos(a)*.19,math.sin(a)*.19*.40,math.sin(a)*.19*.92)) for a in[2*pi*k/32 for k in range(32)]],.013,8,True),'black'); fin(tube([c,c+V((0,-.25,-.14))],.02),'black'); fin(tube([c+V((-.19,0,0)),c+V((.19,0,0))],.01),'black')
    wells(p,zf)
def wells(p,y,tint='dark'):
    W=p['W']
    for s in(-1,1): fin(cut(cyl((s*(W-.37),y,p['wz']),(s*(W-.03),y,p['wz']),p['ar']+.012,20 if STYLE['flat'] else 48),[cyl((s*(W-.35),y,p['wz']),(s*(W+.1),y,p['wz']),p['ar']-.004,20 if STYLE['flat'] else 48),bx((s*W,y,p['sill']+.03-1),(2,3,2))]),tint,.12)
def under(p):
    B('dark',(0,(p['nose']+p['tail'])/2,p['wz']+.10),(1.05,p['tail']-p['nose']-.35,.14))
    for y in(p['yf'],p['yr']): fin(cyl((-.8,y,p['wz']),(.8,y,p['wz']),.045,16),'dark',0,False); fin(lathe([(0,-.16),(.10,-.12),(.15,0),(.10,.12),(0,.16)],(0,y,p['wz']),(1,0,0),16),'dark',0,False)
    fin(tube(fillet([(.4,p['yf']+.4,p['wz']+.0),(.4,p['yr']-.7,p['wz']),(p['W']-.08,p['yr']-.55,p['wz']-.02),(p['W']+.02,p['yr']-.50,p['wz']-.02)],.1),.028),'steel',0,False)
def bedbox(p,paintf=None,planes=(),lid=True):
    """Steel load box with a timber floor, open at the top."""
    W=p['W']; y0,y1=p['bed0'],p['tail']; top=p['bedtop']; fl=p['bedfloor']; sill=p['sill']; t=p.get('wall',.09); flat=STYLE['flat']; g=.007
    b=prism(rpoly([(y0,sill),(y1-.05,sill+.05),(y1,sill+.12),(y1,top),(y0,top)],[.04,.05,.05,.012,.012],2 if flat else 4),-W,W); cs=[bx((0,(y0+y1)/2,fl+.5),(2*(W-t),y1-y0-.13,1.))]
    for s in(-1,1):
        cs.append(cyl((s*(W-.36),p['yr'],p['wz']),(s*(W+.4),p['yr'],p['wz']),p['ar'],16 if flat else 72))
        if not flat: cs.append(bx((s*(W-.13),y1,(top+sill)/2+.12),(g,.03,top-sill)))
        if not flat:
            for q in p.get('creases',()): cs.append(bx((s*W,0,q),(.016,9,.014)))
    if not flat: cs.append(bx((0,y1,sill+.20),(2*(W-.13),.03,g)))
    cut(b,cs); fin(b,p['mats'],p.get('step',.06),paintf=paintf or p.get('paintf'),planes=planes or p.get('planes',())); wells(p,p['yr'],p['mats'][0]); floorb(W-t,y0+.065,y1-.065,fl)
def floorb(hw,y0,y1,z,n=9,gap=.02):
    for i in range(n): B('wood',(-hw+(i+.5)*2*hw/n,(y0+y1)/2,z+.012),(2*hw/n-gap,y1-y0,.03),bev=.004)
    if not STYLE['flat']: B('steel',(0,(y0+y1)/2,z),(2*hw,y1-y0,.02))
def bumper(m,y,z,h,hw,sg,wrap=.18,d=.055):
    pts=fillet([(-hw,y-sg*wrap,z),(-hw,y,z),(hw,y,z),(hw,y-sg*wrap,z)],.09,2 if STYLE['flat'] else 6); vs=[];fs=[]; prof=[(-.5,0),(-.40,.6),(-.12,1),(0,.8),(.12,1),(.40,.6),(.5,0)] if not STYLE['flat'] else [(-.5,.8),(.5,.8)]
    pts=[q for a_,b_ in zip(pts,pts[1:]) for q in ([a_.lerp(b_,t/12) for t in range(12)] if (b_-a_).length>.5 else [a_])]+[pts[-1]]
    n=len(prof)
    for i,q in enumerate(pts):
        t=(pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]).normalized(); o=V((t.y,-t.x,0)); o=o if (o.y*sg>0 or abs(o.y)<1e-3 and o.x*q.x>0) else -o
        for a,e in prof: vs.append(q+V((0,0,a*h))+o*e*d)
        for a,e in reversed(prof): vs.append(q+V((0,0,a*h*.9))+o*(e*d-.018-d*.2))
    k=2*n
    for i in range(len(pts)-1): fs+=[(i*k+j,i*k+(j+1)%k,(i+1)*k+(j+1)%k,(i+1)*k+j) for j in range(k)]
    fs+=[tuple(range(k)),tuple(range(len(vs)-k,len(vs)))]; fin(obj('bump',vs,fs),m,0,ang=40)
def pontoon(m,s,xi,wd,y,z,r,th,a0=-.10,a1=pi+.10,tail=0.):
    """Rounded fender standing out over a wheel."""
    vs=[];nt,ns=28,10
    if STYLE['flat']: nt,ns=7,3
    for i in range(nt+1):
        a=a0+(a1-a0)*i/nt; k=1+tail*max(0,-math.cos(a))**3
        for j in range(ns+1): u=j/ns*pi/2; R=r+th*math.cos(u)**.8*k; vs.append((s*(xi+wd*math.sin(u)**.9),y-math.cos(a)*R,z+math.sin(a)*R))
    n=ns+1; fin(obj('f',vs,[(i*n+j,i*n+j+1,(i+1)*n+j+1,(i+1)*n+j) for i in range(nt) for j in range(ns)]),m,0,thick=.016,ang=60)
    fin(tube([(s*(xi+wd),y-math.cos(a)*r,z+math.sin(a)*r) for a in[a0+(a1-a0)*i/nt for i in range(nt+1)]],.012,8),m,0)
def mirror(p,s,m='chrome',big=True,out=.16):
    x=p['W']-.03; y=p['ws'][0]+.17; z=p['belt']+.03
    if big:
        for q in(.02,.30): fin(tube([(s*x,y+.02,z+q),(s*(x+out),y-.03,z+q)],.009),m,0,False)
        fin(bx((s*(x+out+.03),y-.03,z+.16),(.15,.04,.30)),m,0,False,bev=.018); fin(bx((s*(x+out+.03),y-.006,z+.16),(.12,.004,.26)),'glass',0,False)
    else:
        fin(tube(fillet([(s*x,y,z-.02),(s*(x+out*.8),y-.02,z+.05),(s*(x+out),y-.02,z+.16)],.05),.009),m,0,False); fin(lathe([(0,.03),(.05,.025),(.082,.0),(.085,-.012),(0,-.012)],(s*(x+out),y-.02,z+.20),(0,-1,0),12 if STYLE['flat'] else 28),m,0,False)
def handle(p,s,m='chrome',dz=.11): B(m,(s*(p['W']+.022),p['doors'][1]-.16,p['belt']-dz),(.02,.16,.026),bev=.009); B(m,(s*(p['W']+.01),p['doors'][1]-.10,p['belt']-dz),(.03,.03,.03),bev=.009)
def plate(y,z,back,t='PINE 74'):
    fin(bx((0,y,z),(.34,.012,.16)),'plate',0,False,bev=.004); text(t,'dark',(0,y+(.007 if back else -.007),z),.085,back,.002)
def wheels(p,rim,**k):
    for y in(p['yf'],p['yr']):
        for s in(-1,1): wheel((s*(p['track']),y,p['wz']),s,p['r'],p['tw'],rim,**k)
def bend(p,crown=.03,tum=.16,nose=.06,front=.05,roofc=.03,lowin=.05,flare=.0,barrel=.0):
    """The curve every part of one truck shares, so trim follows panels."""
    W=p['W']; belt=p['belt']; N=p['nose']; T=p['tail']; sill=p['sill']; ar=p['ar']
    def f(v):
        x,y,z=v; u=x/W; a=min(1.2,abs(u)); s=1.
        if z>belt: s-=tum*(z-belt)
        else: s-=lowin*max(0,(belt-.32-z)/(belt-sill))**2
        if STYLE['flat']: s=1-(tum*(z-belt) if z>belt else 0)-.25*max(0,min(z,belt)-.96)-.24*max(0,.68-z)
        s+=barrel*math.sin(max(0,min(1,(z-sill)/(belt-sill)))*pi)
        t=max(0,1-(y-N)/.9); s-=nose*t*t
        nx=x*s
        if flare and a>.93:
            for q in(p['yf'],p['yr']):
                d=max(0,math.hypot(y-q,z-p['wz'])-ar); nx+=math.copysign(flare*math.exp(-(d/.05)**1.5),x)
        nz=z
        if y<p['cowl']+.12 and cown(p,z): nz+=crown*(1-a*a)*min(1,max(0,(z-(belt-.35))/.3))
        if z>belt+.05: nz+=roofc*(1-a*a)*(z-belt)/(p['roof']-belt)
        k=max(0,1-(y-N)/.5); ny=y+front*a*a*a*k
        if z>belt-.02 and p['cowl']-.2<y<p['ws'][1]+.3: ny+=p.get('wscurve',.07)*a*a*max(0,1-(y-p['ws'][0])/.6)
        return V((nx,ny,nz))
    WARP[0]=f
def cown(p,z): return z>p['belt']-.35
# ------------------------------------------------------------------ the six
def A():
    """Long, low square-body: straight lines, stripe kit, lots of chrome."""
    STYLE.update(bevel=.012,wear=.10,gloss=1); p=dict(W=.98,nose=-2.48,tail=2.42,yf=-1.56,yr=1.44,wz=.37,ar=.445,sill=.36,chin=.40,belt=1.08,hood0=1.00,hood1=1.07,cowl=-.72,cabb=.50,ws=(-.66,-.17,.40,.48),roof=1.62,doors=(-.60,.44),bed0=.525,bedtop=1.08,bedfloor=.62,creases=(.93,),track=.84,r=.365,tw=.25,round=.035)
    tan=paint('p_tan','C08A3E'); br=paint('p_brown','4A2512'); o=paint('p_or','D9541E'); cr=paint('p_cr','F1E2BE'); p['mats']=[tan,br,o,cr]
    z=[.60,.80,.845,.89]; p['planes']=[((0,0,q),(0,0,1)) for q in z]; p['paintf']=lambda c:0 if c.z<z[0] or c.z>z[3] or abs(c.x)<.92 else 1 if c.z<z[1] else 2 if c.z<z[2] else 3
    p['paintc']=lambda c:3 if c.z>1.545 else 0; p['planesc']=[((0,0,1.545),(0,0,1))]
    bend(p,crown=.035,tum=.20,nose=.03,front=.05,flare=.022,barrel=.012); body(p); bedbox(p); under(p); wheels(p,'white',cap='chrome',white=True)
    N=p['nose']; B('dark',(0,N-.002,.80),(1.74,.02,.27)); 
    for q in(.665,.935): B('chrome',(0,N-.022,q),(1.80,.045,.024))
    for q in(-1,1): B('chrome',(q*.888,N-.022,.80),(.024,.045,.29)); B('chrome',(q*.60,N-.018,.80),(.016,.04,.26))
    for i in range(1,6): B('chrome',(0,N-.018,.665+.27*i/6),(1.18,.03,.010),bev=.002)
    for i in range(-7,8): B('chrome',(i*.078,N-.012,.80),(.007,.02,.26),bev=.001)
    B('chrome',(0,N-.036,.80),(.30,.02,.07)); text('PINE','p_or',(0,N-.048,.80),.062)
    mir(lambda s:(headlight((s*.745,N-.012,.815),.092),B('amber',(s*.745,N-.02,.69),(.24,.02,.045)),mirror(p,s,big=False),handle(p,s),B('amber',(s*.985,N+.20,.97),(.02,.14,.04)),B('red',(s*.985,2.22,.97),(.02,.14,.04)),B('red',(s*.915,2.425,.86),(.10,.03,.30)),B('white',(s*.915,2.428,.73),(.10,.03,.07)),B('chrome',(s*.94,1.47,1.095),(.05,1.86,.025))))
    bumper('chrome',N-.09,.51,.17,.95,-1); bumper('chrome',2.50,.50,.17,.95,1); B('p_cr',(0,2.425,.86),(1.55,.012,.20)); text('PINECRAFT','p_brown',(0,2.435,.86),.15,True); plate(2.565,.50,True); mir(lambda s:B('rubber',(s*.42,N-.155,.51),(.06,.03,.17)))
def Bb():
    """Round-shouldered step-side: separate fenders, running boards, one faded colour."""
    STYLE.update(bevel=.02,wear=.42,gloss=.55); p=dict(W=.80,nose=-2.18,tail=2.15,yf=-1.42,yr=1.38,wz=.39,ar=.42,sill=.42,chin=.50,belt=1.13,hood0=1.06,hood1=1.13,cowl=-.70,cabb=.50,ws=(-.64,-.26,.36,.47),roof=1.80,doors=(-.60,.42),bed0=.56,bedtop=1.08,bedfloor=.70,track=.86,r=.385,tw=.24,round=.12,fenders=1,wr=.09,post=.085,postb=.13,head=.12,hoodcut=.17,wscurve=.10,wall=.05)
    t=paint('p_teal','5E9E94'); cr=paint('p_cr','EFE3C6'); p['mats']=[t,cr]; p['paintc']=lambda c:1 if c.z>1.70 else 0; p['planesc']=[((0,0,1.70),(0,0,1))]
    bend(p,crown=.10,tum=.22,nose=.20,front=.14,roofc=.06,barrel=.05); body(p); under(p)
    # narrow box between the fenders
    b=bx((0,1.355,.86),(1.44,1.59,.46)); cut(b,[bx((0,1.355,1.21),(1.34,1.49,.98))]); fin(b,t); floorb(.67,.62,2.10,.71,7)
    for s in(-1,1): fin(tube([(s*.72,.56,1.10),(s*.72,2.15,1.10)],.028),t); [B(t,(s*.735,q,.88),(.03,.05,.40)) for q in(.62,2.10)]
    old=WARP[0]; WARP[0]=lambda v:v
    for s in(-1,1): pontoon(t,s,.58,.42,p['yf'],.39,.43,.27,a0=.10,a1=pi+.32,tail=.25); pontoon(t,s,.66,.35,p['yr'],.39,.43,.17,a0=-.28,a1=pi+.25,tail=.35); B(t,(s*.86,-.03,.40),(.27,1.95,.045),bev=.02); [B('rubber',(s*(.78+.045*i),-.03,.425),(.022,1.35,.012),bev=.004) for i in range(5)]
    wheels(p,'p_cr',cap='chrome',white=False); N=p['nose']
    B('p_cr',(0,N-.03,.80),(1.14,.05,.36),bev=.04)
    for i in range(5): B('dark',(0,N-.055,.68+.06*i),(1.0-.03*abs(i-2),.012,.034),bev=.005)
    mir(lambda s:(headlight((s*.745,N+.03,.87),.115,'p_cr',deep=.08),fin(lathe([(0,.0),(.09,.03),(.14,.12),(.13,.36),(0,.62)],(s*.745,N+.03,.87),(0,1,0),32),t,0,ang=60),fin(lathe([(.045,0),(.04,.02),(0,.025)],(s*.745,N-.0,.69),(0,-1,0),20),'amber',0),handle(p,s,'chrome',.14),mirror(p,s,big=False,out=.26),fin(lathe([(.065,0),(.055,.03),(0,.04)],(s*.86,2.0,.93),(0,1,0),20),'red',0,False),fin(tube([(s*.86,1.80,.93),(s*.86,2.0,.93)],.05,16),t,0,False)))
    bumper('p_cr',N-.12,.50,.14,.92,-1,.22,.05); bumper('p_cr',2.24,.50,.12,.84,1,.10,.04); B('p_cr',(0,2.155,.87),(1.02,.012,.17)); text('PINECRAFT','p_teal',(0,2.166,.87),.13,True); plate(2.30,.60,True); B('chrome',(0,-1.6,1.215),(.025,.9,.014),bev=.005)
def C():
    """Die-cast toy: short, tall, fat tyres, big simple shapes, shiny."""
    STYLE.update(bevel=.055,wear=0,gloss=1); p=dict(W=1.0,nose=-1.92,tail=1.90,yf=-1.16,yr=1.16,wz=.50,ar=.58,sill=.50,chin=.52,belt=1.28,hood0=1.18,hood1=1.27,cowl=-.62,cabb=.42,ws=(-.56,-.22,.30,.40),roof=2.02,doors=(-.46,.36),bed0=.44,bedtop=1.28,bedfloor=.92,track=.92,r=.52,tw=.42,round=.15,gap=.012,wr=.10,post=.12,postb=.18,head=.16,hoodcut=.14,wall=.14,trim='p_or')
    o=paint('p_or','F0621A'); w=paint('p_w','FFF3DA'); y=paint('p_y','F7B61C'); p['mats']=[o,w,y]
    ln=[((0,0,.92),(0,0,1)),((0,0,1.01),(0,0,1))]; p['planes']=ln; p['paintf']=lambda c:2 if .92<c.z<1.01 and abs(c.x)>.9 else 0; p['paintc']=lambda c:1 if c.z>1.88 else 0; p['planesc']=[((0,0,1.88),(0,0,1))]
    bend(p,crown=.07,tum=.20,nose=.07,front=.12,roofc=.06,flare=.07,barrel=.03); body(p); bedbox(p); under(p); wheels(p,'p_w',tyre='toy',ri=.56,cap='p_y'); N=p['nose']
    B('p_w',(0,N-.02,.92),(1.70,.08,.34),bev=.05); [B('dark',(0,N-.062,.83+.09*i),(.86,.02,.045),bev=.012) for i in range(3)]
    mir(lambda s:(headlight((s*.63,N-.055,.92),.135,'chrome',deep=.07),B('p_w',(s*1.0,.2,1.13),(.05,.20,.05),bev=.02),fin(bx((s*1.17,-.40,1.43),(.18,.10,.24)),'p_or',0,False,bev=.045),fin(tube([(s*.92,-.40,1.36),(s*1.12,-.40,1.40)],.03),'p_or',0,False),B('red',(s*.86,1.90,1.02),(.15,.05,.22),bev=.03)))
    bumper('chrome',N-.12,.62,.22,.96,-1,.24,.06); bumper('chrome',2.0,.62,.22,.96,1,.20,.06); text('PINE','p_w',(0,1.925,1.04),.26,True,.014)
    for x in(-.4,-.2,0,.2,.4): B('amber',(x,-.06,2.015),(.11,.09,.05),bev=.02)
def D():
    """Low-poly: flat facets, plain matte colours, sharp silhouette."""
    STYLE.update(bevel=0,flat=True,wear=0,gloss=0); p=dict(W=1.0,nose=-2.15,tail=2.15,yf=-1.38,yr=1.32,wz=.42,ar=.52,sill=.44,chin=.50,belt=1.14,hood0=1.02,hood1=1.12,cowl=-.70,cabb=.46,ws=(-.66,-.18,.34,.46),roof=1.78,doors=(-.6,.4),bed0=.50,bedtop=1.14,bedfloor=.74,track=.88,r=.43,tw=.30,round=.12,wr=0,post=.12,postb=.17,wall=.10,trim='p_red')
    r=mat('p_red',hexc('C4382B'),.75); r2=mat('p_red2',hexc('8E2420'),.8); w=mat('p_w',hexc('F0E4C8'),.8); mat('glass',hexc('9CC4CC'),.1,alpha=.3); p['mats']=[r,r2,w]; p['planes']=[((0,0,.68),(0,0,1)),((0,0,.96),(0,0,1))]+[((0,q,0),(0,1,0)) for q in(-1.95,-.70,-.1)]+[((q,0,0),(1,0,0)) for q in(-.55,.55)]; p['paintf']=lambda c:1 if c.z<.68 else 0
    p['paintc']=lambda c:2 if c.z>1.69 else 0; p['planesc']=[((0,0,1.69),(0,0,1))]
    bend(p,crown=.05,tum=.26,nose=0,front=.16,roofc=.05); body(p); bedbox(p); under(p); wheels(p,'white',cap='chrome'); N=p['nose']
    for s in(-1,1): # eight-sided arch trims
        for y in(p['yf'],p['yr']):
            vs=[]
            for i in range(8):
                a=.06+(pi-.12)*i/7
                for x,q in((.95,.50),(.95,.60),(1.05,.58),(1.05,.50)): vs.append((s*x,y-math.cos(a)*q,.42+math.sin(a)*q))
            fin(obj('ar',vs,[(i*4+j,i*4+(j+1)%4,i*4+4+(j+1)%4,i*4+4+j) for i in range(7) for j in range(4)]+[(0,1,2,3),(28,29,30,31)]),r2,0,False)
    B('p_w',(0,N-.02,.82),(1.62,.05,.28)); [B('dark',(0,N-.05,.74+.08*i),(.90,.02,.04)) for i in range(3)]
    mir(lambda s:(headlight((s*.62,N-.045,.82),.105,deep=.04),B('amber',(s*.62,N-.05,.655),(.2,.03,.05)),mirror(p,s,'dark'),handle(p,s,'dark'),B('red',(s*.90,2.155,.95),(.12,.04,.24))))
    bumper('steel',N-.10,.54,.17,.95,-1,.20,.07); bumper('steel',2.24,.54,.17,.95,1,.12,.07)
    for s in(-1,1):
        for z in(1.24,1.42): B('wood',(s*.95,1.33,z),(.05,1.62,.13),warp=False)
        for q in(.58,1.33,2.06): B('dark',(s*.915,q,1.30),(.05,.09,.42),warp=False)
def E():
    """Flat-nosed forward-control: driver over the front wheels, long drop-side bed."""
    STYLE.update(bevel=.03,wear=.22,gloss=.8); p=dict(W=.92,nose=-2.05,tail=2.15,yf=-1.28,yr=1.22,wz=.355,ar=.41,sill=.40,chin=.42,belt=1.16,hood0=1.14,hood1=1.16,cowl=-2.0,cabb=-.52,ws=(-2.0,-1.72,-.62,-.55),roof=1.93,doors=(-1.80,-.72),track=.79,r=.35,tw=.22,round=.05,wr=.09,post=.10,postb=.16,head=.13,bed0=-.44,bedtop=1.10,bedfloor=.80,floor=.80,wscurve=.10,seat='seat')
    y=paint('p_y','D9A021'); w=paint('p_w','F3EAD2'); p['mats']=[y,w]
    vee=lambda c:.98-.34*max(0,1-abs(c.x)/.86) if c.y<-1.98 else .98
    p['planes']=[((0,0,.98),(0,0,1)),((0,-2.05,.64),V((-.34/.86,0,1))),((0,-2.05,.64),V((.34/.86,0,1)))]; p['paintf']=lambda c:1 if c.z>vee(c) else 0; p['paintc']=lambda c:1
    bend(p,crown=0,tum=.13,nose=.10,front=.17,roofc=.06,lowin=.06,flare=.02,barrel=.02); body(p); under(p); wheels(p,'white',cap='chrome'); N=p['nose']
    B('chrome',(0,N-.024,.785),(.03,.02,.07),bev=.004)
    for k,q in enumerate((.10,.075,.05)): fin(obj('t',[(-q,N-.02,.81+.05*k),(q,N-.02,.81+.05*k),(0,N-.02,.89+.05*k),(-q,N-.034,.81+.05*k),(q,N-.034,.81+.05*k),(0,N-.034,.89+.05*k)],[(0,1,2),(3,5,4),(0,3,4,1),(1,4,5,2),(2,5,3,0)]),'chrome',0)
    mir(lambda s:(headlight((s*.63,N+.015,.76),.115,deep=.06),B('amber',(s*.63,N+.01,.93),(.17,.03,.055),bev=.015),handle(p,s,'chrome',.13),mirror(p,s,'chrome',False,.22),[B('dark',(s*.915,-.66+.0*i,.90+.035*i),(.03,.14,.014),bev=.003) for i in range(5)]))
    bumper('p_w',N-.10,.50,.16,.95,-1,.34,.05); plate(N-.165,.50,False)
    WARP[0]=lambda v:v; hw=.96; y0,y1=-.44,2.15; B('dark',(0,(y0+y1)/2,.70),(1.5,y1-y0-.1,.10)); fin(bx((0,(y0+y1)/2,.785),(2*hw,y1-y0,.05)),y,0,bev=.01); floorb(hw-.05,y0+.03,y1-.03,.80,11,.012)
    def side(c,s,ax):
        o=bx(c,s); L=s[ax]; n=6 if ax==1 else 4; cs=[]
        for i in range(n):
            for z in(.895,1.03): q=[c[0],c[1],z]; q[ax]=c[ax]-L/2+L*(i+.5)/n; out=[0,0,0]; 
            for sg in(-1,1): q=[c[0],c[1],c[2]]; q[ax]=c[ax]-L/2+L*(i+.5)/n; k=1-ax; q[k]=c[k]+sg*s[k]/2; z=[0,0,.17]; z[ax]=L/n-.07; z[k]=.022; cs.append(bx(q,z))
        fin(cut(o,cs),y,0,bev=.006)
    for s in(-1,1): side((s*(hw-.02),(y0+y1)/2,.965),(.045,y1-y0-.02,.31),1); [B('steel',(s*(hw+.012),q,.83),(.02,.06,.12)) for q in(-.1,.85,1.8)]; [B('steel',(s*(hw-.02),q,.97),(.065,.05,.36),bev=.01) for q in(y0+.02,y1-.02)]
    side((0,y1-.02,.965),(2*hw-.1,.045,.31),0); side((0,y0+.02,.965),(2*hw-.1,.045,.31),0)
    fin(tube(fillet([(-.86,y0+.05,.82),(-.86,y0+.05,1.78),(.86,y0+.05,1.78),(.86,y0+.05,.82)],.14),.026),'black',0); [fin(tube([(x,y0+.05,1.12),(x,y0+.05,1.78)],.014),'black',0) for x in(-.43,0,.43)]; fin(tube([(-.86,y0+.05,1.40),(.86,y0+.05,1.40)],.014),'black',0)
    for s in(-1,1): fin(prism([(p['yr']+.40,.30),(p['yr']+.415,.30),(p['yr']+.415,.70),(p['yr']+.40,.70)],s*.79-.14,s*.79+.14),'rubber',0); B('dark',(s*.80,2.10,.62),(.26,.05,.10)); B('red',(s*.84,2.13,.62),(.13,.03,.08)); B('amber',(s*.73,2.13,.62),(.07,.03,.08)); B('steel',(s*.74,.25,.52),(.28,.62,.24),bev=.03)
    B('p_w',(0,2.158,.965),(.86,.012,.13)); text('PINECRAFT','p_y',(0,2.167,.965),.12,True); plate(2.13,.60,True)
def F():
    """Lifted woods truck: mud tyres, bull bar, racks and scars."""
    STYLE.update(bevel=.012,wear=.95,gloss=.35); p=dict(W=.96,nose=-2.15,tail=2.12,yf=-1.40,yr=1.36,wz=.50,ar=.60,sill=.72,chin=.74,belt=1.40,hood0=1.31,hood1=1.39,cowl=-.68,cabb=.48,ws=(-.62,-.32,.38,.46),roof=2.04,doors=(-.58,.42),bed0=.51,bedtop=1.36,bedfloor=1.02,creases=(1.20,),track=.92,r=.49,tw=.34,round=.035,wscurve=.02)
    g=paint('p_green','47573A'); w=paint('p_w','D9D0B4'); p['mats']=[g,w]; p['paintc']=lambda c:1 if c.z>1.95 else 0; p['planesc']=[((0,0,1.95),(0,0,1))]
    bend(p,crown=.02,tum=.10,nose=.0,front=.03,roofc=.02,flare=.0,lowin=.03); body(p); bedbox(p); under(p); wheels(p,'p_w',tyre='mud',ri=.52,cap='hub'); N=p['nose']
    old=WARP[0]
    for s in(-1,1):
        for y in(p['yf'],p['yr']):
            vs=[];nt=26
            for i in range(nt+1):
                a=-.02+(pi+.04)*i/nt
                for x,r in((.93,.60),(.93,.665),(1.06,.655),(1.085,.63),(1.085,.60),(1.06,.60)): vs.append((s*x,y-math.cos(a)*r,.50+math.sin(a)*r))
            fin(obj('fl',vs,[(i*6+j,i*6+(j+1)%6,(i+1)*6+(j+1)%6,(i+1)*6+j) for i in range(nt) for j in range(6)]+[tuple(range(6)),tuple(range(nt*6,nt*6+6))]),'black',0,ang=50)
    B('dark',(0,N-.003,1.08),(1.62,.02,.27)); fin(cut(bx((0,N-.02,1.08),(1.78,.05,.36)),[bx((0,N-.02,1.08),(.98,.2,.24))]+[cyl((s*.68,N-.2,1.09),(s*.68,N+.2,1.09),.125) for s in(-1,1)]),w,.1)
    for i in range(-4,5): B('p_w',(i*.108,N-.02,1.08),(.035,.03,.25),bev=.008)
    mir(lambda s:(headlight((s*.68,N-.0,1.09),.10,deep=.045),B('amber',(s*.68,N-.03,.86),(.17,.03,.06)),mirror(p,s,'black'),handle(p,s,'black'),B('red',(s*.90,2.125,1.18),(.09,.03,.18)),B('white',(s*.90,2.125,1.05),(.09,.03,.06)),fin(tube(fillet([(s*1.0,-.62,.80),(s*1.06,-.62,.60),(s*1.06,.52,.60),(s*1.0,.52,.80)],.08),.032),'black',0)))
    WARP[0]=lambda v:v; k=N-.24
    B('black',(0,k,.80),(1.86,.14,.20),bev=.02); [fin(tube(fillet([(s*.46,k-.04,.86),(s*.46,k-.05,1.30),(s*.40,k-.03,1.40),(0,k-.03,1.40)],.12),.032),'black',0) for s in(-1,1)]; fin(tube(fillet([(-.46,k-.05,1.15),(-.88,k-.02,1.15),(-.90,k,.88)],.1),.026),'black',0); fin(tube(fillet([(.46,k-.05,1.15),(.88,k-.02,1.15),(.90,k,.88)],.1),.026),'black',0); fin(tube([(-.46,k-.05,1.15),(.46,k-.05,1.15)],.022),'black',0)
    fin(cyl((-.17,k-.10,.86),(.17,k-.10,.86),.055,24),'steel',0); [fin(cyl((s*.17,k-.10,.86),(s*.20,k-.10,.86),.09,24),'black',0) for s in(-1,1)]; B('red',(.29,k-.10,.86),(.17,.14,.14),bev=.03); B('black',(-.27,k-.10,.86),(.12,.14,.14),bev=.02); [fin(tube([(-.15+i*.03+.008*math.cos(a),k-.10+math.cos(a)*.062,.86+math.sin(a)*.062) for a in[2*pi*j/16 for j in range(17)]],.011,6),'steel',0) for i in range(11)]
    for x in(-.27,.27): fin(lathe([(0,.10),(.06,.09),(.095,.02),(.10,0),(.09,-.005)],(x,k-.02,1.53),(0,1,0),28),'black',0); fin(lathe([(.09,0),(.06,.02),(0,.028)],(x,k-.02,1.53),(0,-1,0),28),'lamp',0)
    [fin(tube([(x,k-.03,1.38),(x,k+.0,1.46)],.02),'black',0) for x in(-.27,.27)]
    # roof rack and load
    z=2.17
    for zz in(z,z+.13): fin(tube(fillet([(-.70,-.28,zz),(.70,-.28,zz),(.70,.42,zz),(-.70,.42,zz),(-.70,-.28,zz)],.08),.017),'black',0)
    for x in(-.70,-.35,0,.35,.70): [fin(tube([(x,q,z),(x,q,z+.13)],.011),'black',0) for q in(-.28,.42)]; fin(tube([(x,-.28,z),(x,.42,z)],.012),'black',0)
    for x in(-.70,.70): [fin(tube([(x,q,z),(x,q,z-.16)],.016),'black',0) for q in(-.18,.32)]
    fin(tube([(-.55,.02,z+.10),(.30,.02,z+.10)],.105,24),'canvas',0); [fin(tube([(x+.0,.02+math.cos(a)*.11,z+.10+math.sin(a)*.11) for a in[2*pi*j/24 for j in range(25)]],.012,8),'seat',0) for x in(-.35,.12)]
    for i in range(4): B('amber',(-.45+.3*i,-.30,z+.07),(.0001+.12,.05,.09),bev=.02)
    # stake sides
    for s in(-1,1):
        for zz in(1.47,1.64): B('wood',(s*.91,1.31,zz),(.045,1.66,.13),bev=.01)
        for q in(.58,1.31,2.04): B('black',(s*.873,q,1.53),(.03,.07,.40))
    for zz in(1.47,1.64): B('wood',(0,.53,zz),(1.8,.045,.13),bev=.01)
    fin(tube(fillet([(1.02,-.80,1.20),(1.02,-.72,1.50),(1.0,-.38,2.0),(1.0,-.38,2.26)],.12),.038,14),'black',0); fin(lathe([(.05,0),(.085,.03),(.085,.12),(0,.14)],(1.0,-.38,2.24),(0,0,1),24),'black',0)
    B('black',(0,2.24,.80),(1.8,.13,.16),bev=.02); B('black',(-.50,2.24,.80),(.36,.16,.18)); fin(bx((-.50,2.325,.80),(.34,.012,.16)),'plate',0,False); text('PINE 74','dark',(-.50,2.333,.80),.085,True,.002); text('PINECRAFT','p_w',(0,2.128,1.12),.17,True,.003); B('steel',(0,2.36,.74),(.07,.22,.06)); fin(lathe([(0,.05),(.035,.035),(.05,0),(.035,-.035),(0,-.05)],(0,2.44,.83),(0,0,1),24),'chrome',0)
CON={'A':A,'B':Bb,'C':C,'D':D,'E':E,'F':F}
def scene():
    c=STYLE['flat']; g=obj('ground',[(-60,-60,0),(60,-60,0),(60,60,0),(-60,60,0)],[(0,1,2,3)]); STYLE['flat']=True; g.data.materials.append(mat('ground',hexc('B7A07C'),.95)); STYLE['flat']=c
    w=bpy.data.worlds.new('w'); SC.world=w; w.use_nodes=True; nt=w.node_tree; N=nt.nodes; L=nt.links; bg=[n for n in N if n.type=='BACKGROUND'][0]
    t=N.new('ShaderNodeTexCoord'); s=N.new('ShaderNodeSeparateXYZ'); r=N.new('ShaderNodeValToRGB'); L.new(t.outputs['Generated'],s.inputs[0]); L.new(s.outputs[2],r.inputs[0]); L.new(r.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.85
    e=r.color_ramp.elements; e[0].position=0; e[0].color=(*hexc('C9B08C'),1); e[1].position=1; e[1].color=(*hexc('6FA0CC'),1); q=e.new(.06); q.color=(*hexc('F3E6CC'),1); q=e.new(.30); q.color=(*hexc('B9D0DC'),1)
    l=bpy.data.lights.new('sun','SUN'); l.energy=3.6; l.angle=.03; l.color=(1,.90,.76); o=bpy.data.objects.new('sun',l); COL.objects.link(o); o.rotation_euler=V((-.55,.62,-.72)).to_track_quat('-Z','Y').to_euler()
    a=bpy.data.lights.new('fill','AREA'); a.energy=170; a.size=6; o=bpy.data.objects.new('fill',a); COL.objects.link(o); o.location=(6,-6,4); o.rotation_euler=V((-6,6,-3.4)).to_track_quat('-Z','Y').to_euler()
    SC.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='OPTIX'; pr.get_devices(); [setattr(d,'use',d.type=='OPTIX') for d in pr.devices]; SC.cycles.device='GPU'; SC.cycles.samples=SPP; SC.cycles.use_denoising=True; SC.cycles.denoiser='OPENIMAGEDENOISE'; SC.cycles.max_bounces=6; SC.cycles.transparent_max_bounces=12
    SC.view_settings.view_transform='AgX'
    try: SC.view_settings.look='AgX - Medium High Contrast'
    except Exception as x: print(x)
    SC.view_settings.exposure=.25
CAM={'front':((4.9,-6.3,2.35),(0,-.05,.80),52),'rear':((4.6,6.2,3.1),(0,.05,.80),52),'side':((10.5,-.02,1.15),(0,0,.86),60),'nose':((0.0,-9,1.3),(0,0,.95),75)}
if __name__=='__main__':
    CON[WHO](); scene(); cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); COL.objects.link(co); SC.camera=co; cam.sensor_width=36
    print('faces',sum(len(o.data.polygons) for o in COL.objects if o.type=='MESH'))
    SC.render.resolution_x=RES; SC.render.resolution_y=int(RES*.5625)
    for v in VIEWS.split(','):
        p,t,f=CAM[v]; k={'F':1.16,'A':1.06}.get(WHO,1.) ; t=(t[0],t[1],t[2]+{'F':.26,'C':.14,'E':.12,'B':.05}.get(WHO,0)); p=tuple(t[i]+(p[i]-t[i])*k*.94 for i in range(3)); co.location=p; cam.lens=f; co.rotation_euler=(V(t)-V(p)).to_track_quat('-Z','Y').to_euler(); SC.render.filepath=f'{OUT}/{WHO}_{v}.png'; bpy.ops.render.render(write_still=True)
