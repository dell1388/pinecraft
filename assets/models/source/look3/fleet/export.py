"""The fleet, from the concept models (fleet.py) to the game: assets/models/look3/<id>.glb and marks.json.
blender -b --factory-startup -P export.py -- <id> <id> ...
Same shapes as the pictures, sliced coarser, with the shade in the corners and the dust low down kept as vertex colours."""
import sys, os, json, random
HERE_=os.path.dirname(os.path.abspath(__file__)); ROOT=os.path.abspath(HERE_+'/../../../../..'); IDS=sys.argv[sys.argv.index('--')+1:]
sys.path.insert(0,os.path.dirname(HERE_)); import numpy as np, kit
from mathutils.bvhtree import BVHTree
WHO_=IDS[0]; sys.argv=['x','--','/tmp',WHO_,'front','64','1']; GAME=True
__file__=HERE_+'/fleet.py'; exec(open(HERE_+'/fleet.py').read().rpartition('exec(c6[2]')[0])
SEG=dict(crane_truck=14,dump_truck=16,log_truck=16,hauler=18).get(WHO_,20); TREAD=dict(crane_truck=12,dump_truck=14,log_truck=16,hauler=18).get(WHO_,20)
def M(k):
    if k not in MATS: MATS[k]=bpy.data.materials.new(k)
    return MATS[k]
def mats(b): MATS.clear(); NODE[0]='Body'
def pm(*a,**k): pass
def tubpaint(): pass
def logmats(): pass
_lathe,_tube,_rpoly,_fillet,_fin,_wheel=lathe,tube,rpoly,fillet,fin,wheel
def lathe(prof,c=(0,0,0),d=(1,0,0),seg=40,close=False):
    big=max(q[0] for q in prof); return _lathe(prof,c,d,min(seg,SEG if big>.2 else 12 if big>.07 else 8 if big>.03 else 5),close)
def tube(pts,r,seg=10,closed=False):
    R_=max(r) if isinstance(r,(list,tuple)) else r
    if closed and len(pts)>16: pts=pts[::2]
    return _tube(pts,r,min(seg,8 if R_>.06 else 6 if R_>.018 else 4),closed)
def rpoly(pts,r,n=5): return _rpoly(pts,r,min(n,2) if (max(r) if isinstance(r,(list,tuple)) else r)>.035 else 1)
def fillet(pts,r,n=5): return _fillet(pts,r,2)
def fin(o,m,step=.07,warp=True,paintf=None,planes=(),bev=0.,ang=32,thick=0):
    if o.name.startswith('lathe'): bev=0
    _fin(o,m,(max(.30,step*4) if step else 0) if WARP[0] is not ID or paintf else 0,warp,paintf,planes,bev if bev>=.012 else 0,ang,thick)
    for q in o.modifiers:
        if q.type=='BEVEL': q.segments=1
    return o
HAVE=set()
def once(node):
    """A wheel is made once, at the middle, and the game puts one on every hub."""
    if node in HAVE: return False
    HAVE.add(node); return True
def on(node,f):
    was=NODE[0]; NODE[0]=node; f(); NODE[0]=was
_w3,_big,_spoke=wheel3,bigtyre,spoke
_src=open(HERE_+'/trucks.py').read(); _a=_src.index("def wheel(c,s,r,w,rim"); _b=_src.index("\ndef ",_a+10); exec(_src[_a:_b].replace("def wheel(","def _wheel(").replace("'road':34,'mud':20","'road':TREAD,'mud':14").replace("for t in(.5,1.,pi/2)","for t in(.8,pi/2)").replace("for t in(pi/2,1.,.5)","for t in(pi/2,.8)"))
SUB=[0]
def wheel(c,s,r,w,rim,**k):
    if SUB[0]: return _wheel(c,s,r,w,rim,**k)
    if s>0 and once('Wheel'): on('Wheel',lambda:_wheel((0,0,0),1,r,w,rim,**k))
def disc(r,w):
    """The steel wheel of the family, light: a dished rim with dark holes and a black cap."""
    h=w/2; q=r*.60; F(lathe([(0,h*.3),(q+.012,h*.3),(q+.008,h*1.0),(q-.022,h*.92),(q*.80,h*.62),(q*.52,h*.80),(0,h*.84)],(0,0,0),(1,0,0),56),'steel',ang=40)
    n=8
    for i in range(n): a=2*pi*i/n; b=V((h*.735,math.cos(a)*q*.68,math.sin(a)*q*.68)); u=V((0,-math.sin(a),math.cos(a))); v=V((-.18*0,math.cos(a),math.sin(a))); k=q*.11; F(obj('h',[b+u*k+v*k,b-u*k+v*k,b-u*k-v*k+V((.012,0,0)),b+u*k-v*k+V((.012,0,0))],[(0,1,2,3)]),'dark')
    F(lathe([(q*.25,h*.8),(q*.24,h*1.06),(0,h*1.12)],(0,0,0),(1,0,0),24),'black')
def tyred(x,r,w): SUB[0]=1; _wheel((x,0,0),1,r,w,'dark',tyre='road',ri=.60,cap=None); SUB[0]=0
def wheel3(c,s,r=.385,w=.25):
    if s>0 and once('Wheel'): on('Wheel',lambda:(tyred(0,r,w),disc(r,w)))
def dual(x,y,r,w=.24):
    if once('WheelRear'): on('WheelRear',lambda:(tyred(0,r,w),disc(r,w),tyred(-w*1.12,r,w)))
def bigtyre(c,s,r,w,rim='body'):
    if s>0 and once('Wheel'): on('Wheel',lambda:_big((0,0,0),1,r,w,rim))
def spoke(c,r,w,m='steel'):
    if once('Wheel'): on('Wheel',lambda:_spoke((0,0,0),r,w,m))
# ------------------------------------------------------------------ to the game's axes and materials
PAINT=lambda h:tuple(int(h[i:i+2],16)/255 for i in(0,2,4)); LIN_=lambda h:hexc(h)
LOOK={'body':('paint',(1,1,1)),'black':('paint_w',PAINT('3A3C40')),'dark':('paint_w',PAINT('1C1D1F')),'grid':('paint_w',PAINT('2A2B2E')),'knob':('paint_w',PAINT('2C2C2D')),'iron':('paint_w',PAINT('4E5156')),'steel':('paint_w',PAINT('9A9EA1')),'white':('paint_w',PAINT('E9E2CF')),'red':('paint_w',PAINT('B02A1E')),'amb':('paint_w',PAINT('EC9226')),'lamp':('paint_w',PAINT('E4E8E0')),'lampgrey':('paint_w',PAINT('B9BDB8')),'tan':('paint_w',PAINT('9C8158')),'tubin':('paint_w',PAINT('7A5630')),
 'rubber':('rubber',(1,1,1)),'wood':('wood',(1,1,1)),'woodx':('wood',(1,1,1)),'woodz':('wood',(1,1,1)),'greyb':('wood_dark',(.42,.62,.95)),'seat':('leather',(.5,.42,.36)),'glass':('glass',(1,1,1)),'canvas':('canvas',(.95,1,.85))}
V_={v['id']:v for v in json.load(open(ROOT+'/data/vehicles.json'))['vehicles']}
def frames(v):
    """Concept metres (x side, -y front, z up from the ground) to each part's own frame in the game."""
    H=v['wheel_radius']-min(w[1] for w in v['wheels'])+.12; dy=v.get('model_z',0.); b=v['bed']; top=v['body'][1]/2; back=b.get('back',0)
    body=lambda p:np.stack([-p[:,0],p[:,2]-H,p[:,1]+dy],1); at=lambda o:(lambda p:body(p)-np.array(o,float)); f={'Body':body,'Stand':body,'Tub':body,'Tailgate':at((0,top,back+.12)),'Wheel':lambda p:p[:,[2,0,1]],'WheelRear':lambda p:p[:,[2,0,1]]}
    def fold(x): return lambda p:(lambda q:np.stack([q[:,0]-x,back-q[:,2],q[:,1]-(top-.07)],1))(body(p))
    f['Gate']=fold(0.); f['Ramp']=fold(-1.)
    if v.get('rig') and v['rig'].get('house'):
        h=v['rig']['head']; f['House']=lambda p:(body(p)-np.array(h,float))*np.array((-1.,1.,-1.))
    if v.get('loader'):
        q=v['loader']; a=-math.asin(1.72/2.7); R=np.array([[1,0,0],[0,math.cos(a),-math.sin(a)],[0,math.sin(a),math.cos(a)]]); f['Arms']=lambda p:(body(p)-np.array(q['pivot'],float))@R
        hy=-1.2-math.sqrt(2.7**2-1.72**2); f['Bucket']=lambda p:p[:,[0,2,1]]*np.array((-1.,1.,1.))-np.array((0,.50-.38+.05,hy))
    return f,body
def export(v):
    if v is None: body=lambda p:np.stack([-p[:,0],p[:,2],p[:,1]],1); f={o.get('node','Body'):body for o in COL.objects}; v={'id':WHO_}; ARMS=True # crane arms: parts, not a vehicle
    else: f,body=frames(v); ARMS=False
    bpy.context.view_layer.update(); dg=bpy.context.evaluated_depsgraph_get(); T_=[]
    for o in list(COL.objects):
        node=o.get('node','Body')
        if node in('Skip','Load') or o.type not in('MESH','FONT'): continue
        if o.type=='FONT': o.data.resolution_u=1; dg.update()
        e=o.evaluated_get(dg); me=e.to_mesh(); me.transform(o.matrix_basis if o.type=='MESH' else o.matrix_world); me.calc_loop_triangles()
        if not len(me.loop_triangles): continue
        n=len(me.loops); P=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',P); P=P.reshape(-1,3); vi=np.empty(n,int); me.loops.foreach_get('vertex_index',vi); N=np.array([tuple(q.vector) for q in me.corner_normals]); tl=np.array([tuple(t.loops) for t in me.loop_triangles]); fn=np.array([tuple(t.normal) for t in me.loop_triangles]); mi=np.array([t.material_index for t in me.loop_triangles]); names=[m.name.split('.')[0] if m else 'body' for m in me.materials] or ['body']
        T_.append((node,P[vi],N,tl,fn,mi,names)); e.to_mesh_clear()
    # Shade: how shut in each point is, by everything that rests near it.
    scene={}
    for t in T_: scene.setdefault(t[0] if ARMS else 'w' if t[0].startswith('Wheel') else 'b',[]).append(t)
    tree={}
    for k,l in scene.items():
        A=[];I=[];b=0
        for node,P,N,tl,*_ in l: A.append(P); I.append(tl+b); b+=len(P)
        tree[k]=BVHTree.FromPolygons([tuple(p) for p in np.concatenate(A)],[tuple(map(int,i)) for i in np.concatenate(I)],all_triangles=True)
    rnd=random.Random(4); D=[]
    while len(D)<20:
        d=V((rnd.uniform(-1,1),rnd.uniform(-1,1),rnd.uniform(-1,1)))
        if .1<d.length<1: D.append(d.normalized())
    memo={}
    def shade(k,p,n):
        key=(k,*[round(q,3) for q in p],*[round(q,1) for q in n])
        if key in memo: return memo[key]
        p=V(p);n=V(n); hit=tot=0.
        for d in D:
            c=d.dot(n)
            if c<.08: continue
            tot+=c; h=tree[k].ray_cast(p+n*.006+d*.004,d,.40)
            if h[0] is not None and h[1].dot(d)<0: hit+=c*(1-h[3]/.40*.6)
        memo[key]=1-.62*(hit/max(tot,1e-6)); return memo[key]
    out={}; g=random.Random(7)
    for node,P,N,tl,fn,mi,names in T_:
        m=out.setdefault(node if node in f else 'Body',kit.M()); k=node if ARMS else 'w' if node.startswith('Wheel') else 'b'; fr=f.get(node,body); X=fr(P); NX=fr(np.eye(3))-fr(np.zeros((3,3))); Ng=N@NX
        off=(g.random(),g.random())
        for q in set(mi.tolist()):
            nm=names[min(q,len(names)-1)]; mat,tint=LOOK[nm]; sel=(mi==q)&((np.abs(fn[:,2])<.8)|(nm!='glass')); L=tl[sel]; FN=fn[sel]; sc=kit.SC.get(mat,1.); key={}; vp=[];vn=[];vu=[];vc=[];idx=[]
            along={'wood':1,'woodx':0,'woodz':2,'greyb':1}.get(nm)
            for tri,nr in zip(L,FN):
                a=int(np.argmax(np.abs(nr))); b,c=[(1,2),(0,2),(0,1)][a]
                if along is not None:
                    if a==along: b,c=(along+1)%3,(along+2)%3
                    else: c=along; b=3-a-along
                row=[]
                for l_ in tri:
                    y=(int(l_),a)
                    if y not in key:
                        key[y]=len(vp); p=P[l_]; s_=1. if nm=='glass' else shade(k,p,N[l_]); col=np.array(tint)*s_
                        if mat.startswith('paint') and k=='b': d=max(0.,min(1.,(.95-p[2])/.7))*.34; col=col*(1-d)+np.array((.42,.33,.24))*d*(.5+.5*s_)
                        vp.append(X[l_]); vn.append(Ng[l_]); vu.append((p[b]/sc+off[0],-p[c]/sc+off[1])); vc.append(col)
                    row.append(key[y])
                idx.append(row[::-1])
            m.add(mat,vp,vn,vu,idx,np.array(vc))
    os.makedirs(ROOT+'/assets/models/look3',exist_ok=True); kit.glb(f"{ROOT}/assets/models/look3/{v['id']}.glb",out); at=lambda *p:[round(float(c),3) for c in body(np.array([p],float))[0]]
    F0=dict(pickup=(1,-1.64,.385),hauler=(1.2,-2.34,.46),log_truck=(1.25,-2.2,.5),dump_truck=(1.3,-2.95,.55),crane_truck=(1.4,-3.7,.64)).get(v['id']); mk={}
    if F0: s,a,r=F0; mk['eye']=at(.38*s,a+1.54*s,(1.47-.385)*s+r)
    if v['id']=='loader': mk['eye']=at(0,.42,2.82)
    # The driver: the pivot of his hips, then what he holds - a wheel (its middle, its right edge and its top) or
    # the right-hand grip of a pair of bars - and the right-hand peg under his ankle. PlayerAvatar bends him to reach.
    if F0: # low cabs: down in the bench as far as his hat needs
        q=lambda x,y,z:(x*s,a+(y+1.64)*s,(z-.385)*s+r); w_=q(.38,-.66,1.19); mk.update(hips=at(w_[0],w_[1]+.47,min(q(0,0,.95)[2]+.09,q(0,0,1.611)[2]-.97)),wheel=at(*w_),rim=at(*q(.21,-.66,1.19)),rim_top=at(*q(.38,-.58,1.355)))
    if v['id']=='loader': mk.update(hips=at(0,.33,2.16),wheel=at(0,-.12,2.39),rim=at(-.18,-.12,2.39),rim_top=at(0,-.06,2.56))
    if v['id']=='buggy': g=lambda x,y,z:at(1.02*x,1.02*y+.55,1.02*z+.04); mk.update(hips=g(.38,-.20,.90),wheel=g(.38,-.62,1.20),rim=g(.21,-.62,1.20),rim_top=g(.38,-.54,1.36))
    if v['id']=='quad': mk.update(hips=at(0,.18,1.00),bar=at(-.34,-.16,1.205),peg=at(-.36,-.10,.50))
    if v['id']=='dirtbike': mk.update(hips=at(0,.10,1.11),bar=at(-.35,-.23,1.17),peg=at(-.18,.10,.46))
    sm=dict(pickup=(.72,2.91,.43),hauler=(-.5,-.02,2.17),log_truck=(.7,3.2,.75),dump_truck=(.8,4.0,.95),crane_truck=(.9,5.0,1.0),loader=(.45,1.52,2.95),buggy=(.5,1.95,.6),quad=(.2,1.05,.5),dirtbike=(.135,.90,.83)).get(v['id'])
    if sm: mk['smoke']=at(*sm)
    if ARMS: return
    import fcntl
    with open(ROOT+'/assets/models/look3/marks.json','a+') as h: # several exports may finish together
        fcntl.flock(h,fcntl.LOCK_EX); h.seek(0); K=json.loads(h.read() or '{}'); K[v['id']]=mk; h.seek(0); h.truncate(); json.dump(K,h,indent=1,sort_keys=True)
LIN[WHO_][0](); export(V_.get(WHO_))
