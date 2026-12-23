# Modelling kit. Game axes: Y up, -Z forward, metres. Parts carry material, tint, uv and clean normals.
import numpy as np, json, os, math
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','models')
V=lambda *a: np.array(a,float)
nz=lambda a: a/np.maximum(np.linalg.norm(a,axis=-1,keepdims=True),1e-9)
def R(x=0,y=0,z=0):
    cx,sx,cy,sy,cz,sz=math.cos(x),math.sin(x),math.cos(y),math.sin(y),math.cos(z),math.sin(z)
    return np.array([[cy,0,sy],[0,1,0],[-sy,0,cy]])@np.array([[1,0,0],[0,cx,-sx],[0,sx,cx]])@np.array([[cz,-sz,0],[sz,cz,0],[0,0,1]])
def aim(d,up=(0,1,0)):
    z=nz(np.array(d,float)); u=np.array(up,float)
    if abs(z@u)>.98: u=V(0,0,1)
    x=nz(np.cross(u,z)); return np.stack([x,np.cross(z,x),z],1)
SC={'wood':1.3,'wood_grey':1.3,'wood_dark':1.3,'wood_new':1.3,'stone':2.6,'rock':3.5,'rock_red':3.5,'canvas':1.6,'cloth':.7,'leather':.6,'iron':1.1,'brass':.8,'paint':1.7,'shingle':2.0,'thatch':1.6,'bark_pine':1.5,'bark_oak':1.7,'bark_palm':1.1,'bark_ghost':1.6,'snow':3.}
class M:
    def __init__(s,seed=1): s.s={}; s.r=np.random.default_rng(seed); s.X=np.eye(4)
    def at(s,p=(0,0,0),rot=None):
        s.X=np.eye(4); s.X[:3,3]=p; s.X[:3,:3]=np.eye(3) if rot is None else rot; return s
    def add(s,mat,P,N,UV,I,tint=(1,1,1),vary=.0):
        P=np.asarray(P,float)@s.X[:3,:3].T+s.X[:3,3]; N=np.asarray(N,float)@s.X[:3,:3].T
        t=np.array(tint if np.ndim(tint) else (tint,)*3,float)
        if t.ndim==1: t=np.tile(t*(1+s.r.uniform(-vary,vary)),(len(P),1))
        s.s.setdefault(mat,[]).append((P,N,np.asarray(UV,float),t,np.asarray(I,int).reshape(-1,3)))
    def box(s,mat,size,at,rot=None,tint=1.,ch=.012,vary=.10,skew=0.,taper=None):
        h=np.array(size,float)/2; plain=ch<=0; ch=min(max(ch,0),h.min()*.45); rot=np.eye(3) if rot is None else rot; L=int(np.argmax(h)); k=SC.get(mat,1.); off=s.r.random(2)
        P=[];N=[];U=[];I=[]; cid={}
        for a in range(3):
            b,c=(a+1)%3,(a+2)%3
            for sg in(1,-1):
                n=np.zeros(3); n[a]=sg; base=len(P)
                for q,(i,j) in enumerate(((-1,-1),(1,-1),(1,1),(-1,1))):
                    p=np.zeros(3); p[a]=sg*h[a]; p[b]=i*(h[b]-ch); p[c]=j*(h[c]-ch); cid[(a,sg,(sg if a==0 else i if b==0 else j),(sg if a==1 else i if b==1 else j),(sg if a==2 else i if b==2 else j))]=len(P)
                    P.append(p);N.append(n); va=b if (b==L or (a==L and h[b]>h[c])) else c; ua=c if va==b else b; U.append((p[ua]/k+off[0]+a*.31,p[va]/k+off[1]))
                I+= [(base,base+2,base+1),(base,base+3,base+2)] if sg>0 else [(base,base+1,base+2),(base,base+2,base+3)]
        def quad(q,out):
            a,b,c=[P[i] for i in q[:3]]; f=np.cross(b-a,c-a)@out
            t=[(q[0],q[1],q[2])]+([(q[0],q[2],q[3])] if len(q)>3 else []); I.extend(t if f<0 else [(x,z,y) for x,y,z in t])
        for a in range(0 if plain else 3):
            b=(a+1)%3; c=(a+2)%3
            for i in(1,-1):
                for j in(1,-1):
                    def g(f,sf,e):
                        v=[0,0,0]; v[a]=e; v[b]=i; v[c]=j; return cid[(f,sf,*v)]
                    o=np.zeros(3); o[b]=i;o[c]=j; quad((g(b,i,-1),g(b,i,1),g(c,j,1),g(c,j,-1)),o)
        for i in(() if plain else (1,-1)):
            for j in(1,-1):
                for l in(1,-1): quad((cid[(0,i,i,j,l)],cid[(1,j,i,j,l)],cid[(2,l,i,j,l)]),V(i,j,l))
        P=np.array(P); 
        if taper is not None: f=1+(taper-1)*(P[:,L]/(2*h[L])+.5); P[:,(L+1)%3]*=f; P[:,(L+2)%3]*=f
        if skew: P+=s.r.normal(0,skew,(8,3))[((P[:,0]>0)*4+(P[:,1]>0)*2+(P[:,2]>0)).astype(int)]
        s.add(mat,P@rot.T+np.array(at,float),np.array(N)@rot.T,U,I,tint,vary)
    def beam(s,mat,a,b,w,h=None,tint=1.,roll=0.,**k):
        a,b=np.array(a,float),np.array(b,float); d=b-a; s.box(mat,(w,h or w,np.linalg.norm(d)),(a+b)/2,aim(d)@R(0,0,roll),tint,**k)
    def grid(s,mat,P,UV=None,tint=1.,closed=False,flip=False,vary=.0,both=False,crease=None,k=None):
        P=np.array(P,float); n,m=P.shape[:2]; k=k or SC.get(mat,1.)
        if closed: P=np.concatenate([P,P[:,:1]],1); m+=1
        if UV is None:
            du=np.linalg.norm(np.diff(P,axis=1),axis=2).mean(0); dv=np.linalg.norm(np.diff(P,axis=0),axis=2).mean(1)
            UV=np.stack(np.meshgrid(np.r_[0,du.cumsum()]/k,np.r_[0,dv.cumsum()]/k),-1)
        a=np.gradient(P,axis=0) if n>1 else None; b=np.gradient(P,axis=1)
        if closed: b[:,0]=b[:,-1]=(P[:,1]-P[:,-2])/2
        N=nz(np.cross(a,b)); I=[]
        i,j=np.meshgrid(np.arange(n-1),np.arange(m-1),indexing='ij'); q=(i*m+j).ravel(); I=np.concatenate([np.stack([q,q+1,q+m],1),np.stack([q+1,q+m+1,q+m],1)])
        if flip: N=-N; I=I[:,::-1]
        # winding: clockwise from outside is front in Godot
        T=P.reshape(-1,3)[I]; f=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); g=N.reshape(-1,3)[I].sum(1)
        if (f*g).sum()>0: I=I[:,::-1]
        s.add(mat,P.reshape(-1,3),N.reshape(-1,3),UV.reshape(-1,2),I,tint,vary)
        if both: s.add(mat,P.reshape(-1,3),-N.reshape(-1,3),UV.reshape(-1,2),I[:,::-1],tint,vary)
    def tube(s,mat,pts,r,seg=12,tint=1.,caps=None,bump=0.,vary=.06,ell=1.,k=None):
        pts=np.array(pts,float); n=len(pts); r=np.broadcast_to(np.array(r,float),(n,)); d=nz(np.gradient(pts,axis=0)); F=aim(d[0]); x=F[:,0]; ring=[]; a=np.arange(seg)/seg*2*np.pi; ph=s.r.uniform(0,6,3); al=np.r_[0,np.linalg.norm(np.diff(pts,axis=0),axis=1).cumsum()]
        for i in range(n):
            x=nz(x-d[i]*(x@d[i])); y=np.cross(d[i],x); b=1+bump*(np.sin(a*2+ph[0]+al[i]*.7)*.5+np.sin(a*3+ph[1]-al[i]*1.3)*.35+np.sin(a*5+ph[2]+al[i]*2.1)*.25)
            ring.append(pts[i]+(np.cos(a)*b*r[i])[:,None]*x+(np.sin(a)*b*r[i]*ell)[:,None]*y)
        ring=np.array(ring); kk=k or SC.get(mat,1.); U=max(1,round(2*np.pi*r.max()/kk)); off=s.r.random(2)
        uv=np.stack(np.meshgrid(np.arange(seg+1)/seg*U+off[0],al/kk+off[1]),-1); s.grid(mat,ring[:,::-1],uv,tint,True,vary=vary)
        if caps:
            for i,sg in((0,-1),(-1,1)):
                P=np.r_[[pts[i]],ring[i]]; uv=np.r_[[[.5,.5]],np.stack([.5+.485*np.cos(a),.5+.485*np.sin(a)],1)]; I=[(0,1+j,1+(j+1)%seg) for j in range(seg)]
                f=np.cross(P[1]-P[0],P[2]-P[0])@(d[i]*sg); I=I if f<0 else [(a_,c_,b_) for a_,b_,c_ in I]
                s.add(caps,P,np.tile(d[i]*sg,(len(P),1)),uv*(1 if caps=='ends' else r.max()*2/SC.get(caps,1)),I,tint,vary)
        return ring
    def cyl(s,mat,a,b,r,r2=None,seg=14,caps='same',**k): return s.tube(mat,[a,b],[r,r if r2 is None else r2],seg,caps=mat if caps=='same' else caps,**k)
    def lathe(s,mat,prof,at=(0,0,0),rot=None,seg=24,tint=1.,vary=.0,ell=1.,sharp=True):
        # prof: (r,y) from bottom to top, outside. Repeated points make a hard edge.
        a=np.arange(seg)/seg*2*np.pi; rot=np.eye(3) if rot is None else rot; part=[[]]
        for p in prof:
            if part[-1] and p==part[-1][-1]: part.append([p])
            else: part[-1].append(p)
        for q in part:
            if len(q)<2: continue
            P=np.array([[(max(r_,1e-4)*np.cos(t),y,max(r_,1e-4)*np.sin(t)*ell) for t in a] for r_,y in q])@rot.T+np.array(at,float)
            s.grid(mat,P[:,::-1],None,tint,True,vary=vary,flip=True)
    def ball(s,mat,c,r,seg=16,tint=1.,rot=None,**k):
        r=np.broadcast_to(np.array(r,float),(3,)); t=np.linspace(0,np.pi,seg//2+1); a=np.arange(seg)/seg*2*np.pi; rot=np.eye(3) if rot is None else rot
        P=np.array([[(np.sin(u)*np.cos(w)*r[0],-np.cos(u)*r[1],np.sin(u)*np.sin(w)*r[2]) for w in a] for u in t]); N=nz(P/r**2); I=[];m=seg
        for i in range(len(t)-1):
            for j in range(m): p,q=i*m+j,i*m+(j+1)%m; I+=[(p,q,p+m),(q,q+m,p+m)]
        U=np.array([[(w/6.283*2,u) for w in a] for u in t]).reshape(-1,2); s.add(mat,P.reshape(-1,3)@rot.T+np.array(c,float),N.reshape(-1,3)@rot.T,U,np.array(I),tint,k.get('vary',0))
    def rock(s,mat,c,r,seed=0,planes=11,res=18,rough=.03,tint=1.,rot=None,flat=.7):
        # A chiselled block: a sphere cut back by random planes.
        g=np.random.default_rng(seed); r=np.broadcast_to(np.array(r,float),(3,)); n=nz(g.normal(size=(planes,3))); h=g.uniform(.50,.80,planes)*1.12; rot=np.eye(3) if rot is None else rot; k=SC.get(mat,1.)
        w=np.linspace(-1,1,res); a,b=np.meshgrid(w,w); a=np.tan(a*np.pi/4); b=np.tan(b*np.pi/4); q=g.normal(size=(5,3))*3; ph=g.uniform(0,6,5)
        def f(D):
            m=D@n.T; t=np.where(m>.05,h/np.maximum(m,.05),9.).min(-1); return D*np.minimum(t,1.)[...,None]*(1+rough*np.sin(D@q.T+ph).sum(-1))[...,None]
        for ax in range(3):
            for sg in(1,-1):
                D=np.zeros((res,res,3)); D[...,ax]=sg; D[...,(ax+1)%3]=a; D[...,(ax+2)%3]=b; D=nz(D); P=f(D)*r; e=.02
                u=np.zeros((res,res,3)); u[...,(ax+1)%3]=1; v=np.zeros((res,res,3)); v[...,(ax+2)%3]=1
                N=nz(np.cross((f(nz(D+u*e))-f(nz(D-u*e)))*r,(f(nz(D+v*e))-f(nz(D-v*e)))*r))*sg; N=np.where(((N*D).sum(-1)<0)[...,None],-N,N)
                i,j=np.meshgrid(np.arange(res-1),np.arange(res-1),indexing='ij'); i=(i*res+j).ravel(); I=np.concatenate([np.stack([i,i+1,i+res],1),np.stack([i+1,i+res+1,i+res],1)]); T=P.reshape(-1,3)[I]
                fl=(np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0])*N.reshape(-1,3)[I].sum(1)).sum(1)>0; I[fl]=I[fl][:,::-1]
                s.add(mat,P.reshape(-1,3)@rot.T+np.array(c,float),N.reshape(-1,3)@rot.T,(P.reshape(-1,3)[:,[(ax+1)%3,(ax+2)%3]] if ax!=0 else P.reshape(-1,3)[:,[2,1]])/k+g.random(2),I,tint)
    def card(s,mat,c,right,up,w,h,N=None,tint=1.,bend=0.,seg=1,both=True):
        right,up=np.array(right,float),np.array(up,float); fn=nz(np.cross(right,up)); t=np.linspace(0,1,seg+1); P=[];U=[]
        for q in t:
            for v in(0,1): P.append(np.array(c)+right*w*q+up*h*(v-.5)-fn*bend*q*q); U.append((q,1-v))
        I=[]
        for i in range(seg): b=i*2; I+=[(b,b+1,b+2),(b+1,b+3,b+2)]
        N=np.tile(fn if N is None else nz(np.array(N,float)),(len(P),1)) if np.ndim(N)<2 else N
        s.add(mat,P,N,U,I,tint,.12)
    def plank_wall(s,mat,a,b,h,th=.05,w=.22,tint=1.,gap=.006,y=0.,vary=.13,top=None,horiz=False):
        a,b=np.array(a,float),np.array(b,float); d=b-a; L=np.linalg.norm(d); f=aim(d)
        if horiz:
            n=max(1,round(h/w)); 
            for i in range(n): s.box(mat,(th,h/n-gap,L),(a+b)/2+V(0,y+(i+.5)*h/n,0),f@R(0,0,s.r.normal(0,.012)),tint,vary=vary,skew=.003)
        else:
            n=max(1,round(L/w))
            for i in range(n):
                p=a+d*(i+.5)/n; H=h if top is None else top((i+.5)/n); s.box(mat,(th,H*s.r.uniform(.985,1.005),L/n-gap),p+V(0,y+H/2,0),f,tint,vary=vary,skew=.003)
    def logs(s,mat,a,b,h,r=.15,tint=1.,over=.28,y=0.,holes=()):
        a,b=np.array(a,float),np.array(b,float); d=b-a; L=np.linalg.norm(d); d/=L; n=round(h/(r*1.82))
        for i in range(n):
            yy=y+r+i*h/n; cut=[(-over,L+over)]
            for(x0,x1,y0,y1) in holes:
                if y0<yy<y1: cut=[c for u,v in cut for c in((u,min(v,x0)),(max(u,x1),v)) if c[1]-c[0]>.05]
            for u,v in cut:
                q=np.linspace(u,v,max(2,int((v-u)/1.2)+1)); s.tube(mat,[a+d*t+V(0,yy+s.r.normal(0,.006),0) for t in q],r*s.r.uniform(.94,1.05),11,tint,caps='ends',bump=.05,vary=.1)
    def roof(s,mat,x0,x1,z,eave,ridge,over=.45,th=.09,tint=1.,sag=.05,snow=0.):
        # Pitched roof along X; shingled skin over boards, gently sagging ridge.
        for sg in(1,-1):
            nx,ns=17,9; X=np.linspace(x0-over,x1+over,nx); t=np.linspace(0,1,ns); sl=(ridge-eave)/z; ze=z+over; P=np.array([[(x,ridge-t_*ze*sl-sag*np.sin(np.pi*(x-x0+over)/(x1-x0+2*over))*(1-t_*.5)+.03*np.sin(x*2.1+sg),sg*t_*ze) for x in X] for t_ in t])
            run=math.hypot(ze,ze*sl); uv=np.stack(np.meshgrid((X-X[0])/SC.get(mat,2),t*run/SC.get(mat,2)),-1); n=nz(V(0,z,sg*(ridge-eave))); s.grid(mat,P+n*th/2,uv,tint,flip=sg<0); s.grid('wood_dark',P-n*th/2,None,.8,flip=sg>0)
            if snow: Q=P.copy(); s.grid('snow',Q[:-1]+n*(th/2+snow)*np.sin(np.linspace(.35,1.75,ns-1))[:,None,None],None,1.,flip=sg<0); s.tube('snow',Q[-2]+n*.10,snow*.8,8)
            for x in(x0-over,x1+over): s.beam('wood',(x,ridge-.02,0),(x,ridge-ze*sl-.02,sg*ze),.06,.2,vary=.1)
            s.beam('wood',(x0-over,ridge-ze*sl-.03,sg*ze),(x1+over,ridge-ze*sl-.03,sg*ze),.05,.15)
        s.tube(mat if snow==0 else 'snow',[(x,ridge+.07+(snow*.6)-sag*np.sin(np.pi*(x-x0+over)/(x1-x0+2*over)),0) for x in np.linspace(x0-over,x1+over,9)],.09+snow*.5,8,.8 if not snow else 1.)
    def sheet(s,mat,c,tint=1.,sag=.25,n=9,stripes=None,both=True,thick=0):
        c=np.array(c,float); u=np.linspace(0,1,n); P=np.array([[(c[0]*(1-a)+c[1]*a)*(1-b)+(c[3]*(1-a)+c[2]*a)*b-V(0,sag*4*a*(1-a)*(.35+2.6*b*(1-b)),0) for a in u] for b in u])
        if stripes:
            m=(n-1)
            for i in range(m): s.grid(mat,P[:,i:i+2],None,stripes[i%len(stripes)],both=both)
        else: s.grid(mat,P,None,tint,both=both)
        return P
    def text(s,txt,font,size,at,rot=None,mat='brass',depth=.02,tint=1.):
        import bpy
        c=bpy.data.curves.new('t','FONT'); c.body=txt; c.font=bpy.data.fonts.load(font); c.size=size; c.extrude=depth; c.align_x='CENTER'; c.align_y='CENTER'; c.resolution_u=2; o=bpy.data.objects.new('t',c); bpy.context.collection.objects.link(o)
        s.obj(mat,o,at,rot,tint)
    def obj(s,mat,o,at=(0,0,0),rot=None,tint=1.,smooth=None,yup=False):
        import bpy
        dg=bpy.context.evaluated_depsgraph_get(); e=o.evaluated_get(dg); me=e.to_mesh(); me.calc_loop_triangles(); T=me.loop_triangles; n=len(T)
        co=np.empty(len(me.vertices)*3); me.vertices.foreach_get('co',co); co=co.reshape(-1,3); vi=np.empty(n*3,int); T.foreach_get('vertices',vi)
        if smooth: vn=np.empty(len(co)*3); me.vertices.foreach_get('normal',vn); N=vn.reshape(-1,3)[vi]
        else: fn=np.empty(n*3); T.foreach_get('normal',fn); N=np.repeat(fn.reshape(-1,3),3,0)
        P=co[vi]; rot=np.eye(3) if rot is None else rot; k=SC.get(mat,1.); w=np.abs(N); ax=w.argmax(1); UV=np.where((ax==0)[:,None],P[:,[2,1]],np.where((ax==1)[:,None],P[:,[0,2]],P[:,[0,1]]))/k
        s.add(mat,P@rot.T+np.array(at,float),N@rot.T,UV,np.arange(n*3).reshape(-1,3)[:,::-1],tint); e.to_mesh_clear(); bpy.data.objects.remove(o)
    def blend(s,mat,parts,vox=.02,smooth=6,at=(0,0,0),rot=None,tint=1.,cut=None):
        # Fuse tubes/balls into one soft body with Blender's voxel remesh.
        import bpy
        t=M(3); [getattr(t,p[0])('x',*p[1],**(p[2] if len(p)>2 else {})) for p in parts]; vs=[];fs=[];b=0
        for P,_,_,_,I in t.s['x']: vs+=P.tolist(); fs+=(I[:,::-1]+b).tolist(); b+=len(P)
        me=bpy.data.meshes.new('b'); me.from_pydata(vs,[],fs); o=bpy.data.objects.new('b',me); bpy.context.collection.objects.link(o)
        w=o.modifiers.new('w','WELD'); w.merge_threshold=.0005; q=o.modifiers.new('r','REMESH'); q.mode='VOXEL'; q.voxel_size=vox; z=o.modifiers.new('s','SMOOTH'); z.iterations=smooth; z.factor=.5; s.obj(mat,o,at,rot,tint,smooth=True)
    def use(s,o,p=(0,0,0),rot=None,sc=1.):
        rot=np.eye(3) if rot is None else rot
        for m,l in o.s.items():
            for P,N,U,C,I in l: s.s.setdefault(m,[]).append(((P*sc@rot.T+np.array(p,float))@s.X[:3,:3].T+s.X[:3,3],N@rot.T@s.X[:3,:3].T,U,C,I))
    def save(s,name):
        H=[];B=b'';tr=0
        for m,l in s.s.items():
            b=0;I=[]
            for P,_,_,_,i in l: I.append(i+b); b+=len(P)
            P,N,U,C=[np.concatenate([x[j] for x in l]).astype('<f4') for j in range(4)]; I=np.concatenate(I).astype('<i4'); H.append([m,len(P),I.size]); B+=P.tobytes()+N.tobytes()+U.tobytes()+C.tobytes()+I.tobytes(); tr+=len(I)
        h=json.dumps(H).encode(); open(f'{OUT}/{name}.msh','wb').write(len(h).to_bytes(4,'little')+h+B); print(name,tr,'tris')

    def warp(s,f):
        """Moves every point by f(P)->P and turns the normals to suit."""
        e=1e-4
        for m,l in s.s.items():
            for q,(P,N,U,C,I) in enumerate(l):
                J=np.stack([(f(P+e*d)-f(P-e*d))/(2*e) for d in np.eye(3)],2)
                l[q]=(f(P),nz(np.einsum('nij,nj->ni',np.linalg.inv(J).transpose(0,2,1),N)),U,C,I)
        return s
def glb(path,nodes):
    """nodes: {name: M}. One mesh per node, one surface per material, named after it."""
    J={'asset':{'version':'2.0','generator':'pinecraft look3 kit'},'scene':0,'scenes':[{'nodes':list(range(len(nodes)))}],'nodes':[],'meshes':[],'materials':[],'accessors':[],'bufferViews':[]}; B=bytearray(); mats={}; out=[]
    def acc(a,ct,ty,target,mm=False):
        while len(B)%4: B.append(0)
        J['bufferViews'].append({'buffer':0,'byteOffset':len(B),'byteLength':a.nbytes,'target':target}); B.extend(a.tobytes())
        d={'bufferView':len(J['bufferViews'])-1,'componentType':ct,'count':len(a),'type':ty}
        if ct==5121: d['normalized']=True
        if mm: d['min']=a.min(0).tolist(); d['max']=a.max(0).tolist()
        J['accessors'].append(d); return len(J['accessors'])-1
    for name,m in nodes.items():
        prim=[]; tr=0
        for mat,l in m.s.items():
            b=0;I=[]
            for P,_,_,_,i in l: I.append(i+b); b+=len(P)
            P,N,U,C=[np.concatenate([x[j] for x in l]) for j in range(4)]; I=np.concatenate(I)[:,::-1]
            C=np.concatenate([np.clip(C,0,1),np.ones((len(C),1))],1)
            if mat not in mats: mats[mat]=len(mats); J['materials'].append({'name':mat})
            prim.append({'attributes':{'POSITION':acc(P.astype('<f4'),5126,'VEC3',34962,True),'NORMAL':acc(nz(N).astype('<f4'),5126,'VEC3',34962),'TEXCOORD_0':acc(U.astype('<f4'),5126,'VEC2',34962),'COLOR_0':acc((C*255+.5).astype('u1'),5121,'VEC4',34962)},'indices':acc(I.reshape(-1).astype('<u4'),5125,'SCALAR',34963),'material':mats[mat]}); tr+=len(I)
        J['meshes'].append({'name':name,'primitives':prim}); J['nodes'].append({'name':name,'mesh':len(J['meshes'])-1}); out.append(f'{name} {tr}')
    while len(B)%4: B.append(0)
    J['buffers']=[{'byteLength':len(B)}]; h=json.dumps(J,separators=(',',':')).encode(); h+=b' '*(-len(h)%4)
    open(path,'wb').write(b'glTF'+(2).to_bytes(4,'little')+(28+len(h)+len(B)).to_bytes(4,'little')+len(h).to_bytes(4,'little')+b'JSON'+h+len(B).to_bytes(4,'little')+b'BIN\0'+bytes(B)); print(os.path.basename(path),'tris:',', '.join(out))
