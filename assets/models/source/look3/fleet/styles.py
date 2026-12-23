# Six art styles for the truck, each in a scrap of its own world.
# blender -b --factory-startup -P styles.py -- <outdir> <style> <view,view> <width> <samples>
import os
src=open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'trucks.py')).read().replace("if __name__=='__main__':","if False:"); exec(src)
from mathutils.bvhtree import BVHTree
RNG=random.Random(5)
def meshes(): return [o for o in COL.objects if o.type=='MESH']
def bake():
    """Text and modifiers become plain mesh, so whole trucks can be reshaped."""
    dg=bpy.context.evaluated_depsgraph_get()
    for o in list(COL.objects):
        if o.type in('MESH','FONT'):
            me=bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); n=bpy.data.objects.new(o.name,me); COL.objects.link(n); bpy.data.objects.remove(o)
def shape(f):
    for o in meshes():
        for v in o.data.vertices: v.co=f(v.co.copy())
def colour(m):
    b=[n for n in m.node_tree.nodes if n.type=='BSDF_PRINCIPLED']; return tuple(b[0].inputs['Base Color'].default_value)[:3] if b else (.45,.62,.66)
def remat(f):
    done={}
    for o in meshes():
        for s in o.material_slots:
            if s.material:
                k=s.material.name; 
                if k not in done: done[k]=f(k,colour(s.material))
                s.material=done[k]
def nodes(name):
    m=bpy.data.materials.new(name); m.use_nodes=True; m.node_tree.nodes.clear(); N=m.node_tree.nodes; L=m.node_tree.links; o=N.new('ShaderNodeOutputMaterial'); return m,N,L,o
def pile(y0,y1,z,hw,r,bark,end,rows=(4,3,2),seg=24,jit=.06,step=0):
    for j,n in enumerate(rows):
        for i in range(n):
            x=(i-(n-1)/2)*2*r*1.01; e=RNG.uniform(-jit,jit); q=r*RNG.uniform(.92,1.0); a=V((x,y0+e,z+r+j*r*1.74)); b=V((x,y1+e,z+r+j*r*1.74)); fin(cyl(a,b,q,seg),bark,step,False); 
            for p,s in((a,-1),(b,1)): fin(cyl(p,p+V((0,s*.012,0)),q*.86,seg),end,0,False)
def sky(stops,strength=1.,sun=None,fill=0):
    w=bpy.data.worlds.new('w'); SC.world=w; w.use_nodes=True; nt=w.node_tree; N=nt.nodes; L=nt.links; bg=[n for n in N if n.type=='BACKGROUND'][0]; t=N.new('ShaderNodeTexCoord'); s=N.new('ShaderNodeSeparateXYZ'); r=N.new('ShaderNodeValToRGB'); L.new(t.outputs['Generated'],s.inputs[0]); L.new(s.outputs[2],r.inputs[0]); L.new(r.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=strength
    e=r.color_ramp.elements; e[0].position,e[1].position=stops[0][0],stops[-1][0]; e[0].color=(*hexc(stops[0][1]),1); e[1].color=(*hexc(stops[-1][1]),1)
    for p,h in stops[1:-1]: e.new(p).color=(*hexc(h),1)
    if sun:
        l=bpy.data.lights.new('sun','SUN'); l.energy,l.angle=sun[0],sun[1]; l.color=lin(sun[2]); o=bpy.data.objects.new('sun',l); COL.objects.link(o); o.rotation_euler=V(sun[3]).to_track_quat('-Z','Y').to_euler()
    if fill: a=bpy.data.lights.new('fill','AREA'); a.energy=fill; a.size=6; o=bpy.data.objects.new('fill',a); COL.objects.link(o); o.location=(6,-6,4); o.rotation_euler=V((-6,6,-3.4)).to_track_quat('-Z','Y').to_euler()
def cyc(look='AgX - Medium High Contrast',exp=.2,view='AgX',bounce=6):
    SC.render.engine='CYCLES'; pr=bpy.context.preferences.addons['cycles'].preferences; pr.compute_device_type='OPTIX'; pr.get_devices(); [setattr(d,'use',d.type=='OPTIX') for d in pr.devices]; SC.cycles.device='GPU'; SC.cycles.samples=SPP; SC.cycles.use_denoising=True; SC.cycles.denoiser='OPENIMAGEDENOISE'; SC.cycles.max_bounces=bounce; SC.cycles.transparent_max_bounces=12
    SC.view_settings.view_transform=view; SC.view_settings.look=look if view=='AgX' else 'None'; SC.view_settings.exposure=exp
def land(f,m,size=44,n=150,far=0):
    """Ground; f(x,y) gives its height. Cells are finer near the truck."""
    q=[math.copysign(abs(t)**1.8,t)*size for t in[-1+2*i/n for i in range(n+1)]]; vs=[(x,y,f(x,y)) for x in q for y in q]; o=obj('land',vs,[(i*(n+1)+j,(i+1)*(n+1)+j,(i+1)*(n+1)+j+1,i*(n+1)+j+1) for i in range(n) for j in range(n)]); o.data.materials.append(m); o.data.polygons.foreach_set('use_smooth',[True]*len(o.data.polygons))
    if o.data.polygons[0].normal.z<0: o.data.flip_normals()
    return o
# places behind the truck in the front view (camera at +x,-y looking to -x,+y)
SPOTS=[(-4.6,3.2,1.0),(-6.4,.2,1.25),(-2.4,6.6,1.15),(-8.6,4.6,1.5),(-5.4,8.8,1.4),(-9.5,-1.8,1.3),(.6,9.8,1.35),(-12,9,1.7),(-7.5,13,1.7),(-13.5,2.5,1.6),(-2,14,1.6),(4.2,11,1.3),(-16,7,1.8),(-11,16,1.9),(-5,-3.9,.8)]
# ------------------------------------------------------------------ 1 comic
def comic():
    """Ink lines, flat colour, halftone shade."""
    A(); logm=mat('bark',hexc('A5582A')); end=mat('end',hexc('FFD98A')); pile(.62,2.30,.62,.8,.205,logm,end); bake()
    shape(lambda v:V((v.x*(1+.05*(-v.y)/2.4),v.y,v.z*(1+.10*(-v.y)/2.4) if v.z>.1 else v.z)))
    for x,y,k in SPOTS[:-1]:
        fin(cyl((x,y,0),(x,y,.9*k),.16*k,10),mat('trunk',hexc('7A3B22')),0,False)
        for i in range(4): fin(lathe([(1.25*k*(1-i*.2),0),(1.05*k*(1-i*.2),.05*k),(.1*k,1.25*k)],(x,y,k*(.7+i*.72)),(0,0,1),9),mat('leaf',hexc('2E9E5B')),0,False)
    for x,y,r in((2.6,-3.3,.32),(-2.9,-3.1,.45),(3.3,1.6,.25),(-3.1,1.2,.3)): o=fin(lathe([(r,0),(r*.9,r*.5),(r*.45,r*.85),(0,r*.9)],(x,y,-.02),(0,0,1),7),mat('rock',hexc('9C8FB0')),0,False)
    land(lambda x,y:0,mat('gr',hexc('8FD14F')),n=20); fin(prism([(-40,.004),(40,.004),(40,.012),(-40,.012)],-1.9,1.9),mat('dirt',hexc('F2B84B')),0,False)
    pal={'p_tan':'FF8A00','p_brown':'C2182B','p_or':'FFE23D','p_cr':'FFF6DC','rubber':'2B2540','dark':'1B1730','seat':'8C2F39','wood':'D98B3A','white':'FFF6DC','red':'FF1F3D','amber':'FFB000','plate':'FFF1A8','black':'1B1730','steel':'7C86A8','lamp':'FFF7C2'}
    def f(k,c):
        m,N,L,o=nodes('t_'+k); c=hexc(pal[k]) if k in pal else c; e=N.new('ShaderNodeEmission'); L.new(e.outputs[0],o.inputs[0])
        if k in('chrome','glass'):
            g=N.new('ShaderNodeTexCoord'); s=N.new('ShaderNodeSeparateXYZ'); L.new(g.outputs['Reflection'],s.inputs[0]); r=N.new('ShaderNodeValToRGB'); r.color_ramp.interpolation='CONSTANT'; q=r.color_ramp.elements; ch=[(0,'3D4A7A'),(.44,'8FA6D9'),(.52,'FFFFFF'),(.70,'BFE3FF'),(.86,'FFFFFF')] if k=='chrome' else [(0,'25356B'),(.56,'3F6FB5'),(.68,'9FE0FF'),(.73,'3F6FB5')]
            q[0].position=ch[0][0]; q[0].color=(*hexc(ch[0][1]),1); q[1].position=ch[1][0]; q[1].color=(*hexc(ch[1][1]),1)
            for p,h in ch[2:]: q.new(p).color=(*hexc(h),1)
            mr=N.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-1; L.new(s.outputs[2],mr.inputs[0]); L.new(mr.outputs[0],r.inputs[0]); L.new(r.outputs[0],e.inputs[0]); return m
        d=N.new('ShaderNodeBsdfDiffuse'); d.inputs[0].default_value=(1,1,1,1); s2=N.new('ShaderNodeShaderToRGB'); L.new(d.outputs[0],s2.inputs[0]); bw=N.new('ShaderNodeRGBToBW'); L.new(s2.outputs[0],bw.inputs[0])
        t=N.new('ShaderNodeTexCoord'); mp=N.new('ShaderNodeMapping'); mp.inputs['Scale'].default_value=(16,9,1); mp.inputs['Rotation'].default_value=(0,0,.6); L.new(t.outputs['Window'],mp.inputs[0]); v=N.new('ShaderNodeSeparateXYZ'); L.new(mp.outputs[0],v.inputs[0]); a=[]
        for i in(0,1): w=N.new('ShaderNodeMath'); w.operation='SINE'; u=N.new('ShaderNodeMath'); u.operation='MULTIPLY'; u.inputs[1].default_value=46; L.new(v.outputs[i],u.inputs[0]); L.new(u.outputs[0],w.inputs[0]); a.append(w)
        p=N.new('ShaderNodeMath'); p.operation='MULTIPLY_ADD'; L.new(a[0].outputs[0],p.inputs[0]); L.new(a[1].outputs[0],p.inputs[1]); p.inputs[2].default_value=0; r=N.new('ShaderNodeMath'); r.operation='MULTIPLY_ADD'; L.new(p.outputs[0],r.inputs[0]); r.inputs[1].default_value=.20; r.inputs[2].default_value=.42
        g=N.new('ShaderNodeMath'); g.operation='GREATER_THAN'; L.new(bw.outputs[0],g.inputs[0]); L.new(r.outputs[0],g.inputs[1]); x=N.new('ShaderNodeMix'); x.data_type='RGBA'; L.new(g.outputs[0],x.inputs[0]); sh=V((.36,.26,.52)); x.inputs[6].default_value=(c[0]*sh.x+.012,c[1]*sh.y+.006,c[2]*sh.z+.035,1); x.inputs[7].default_value=(*c,1); L.new(x.outputs[2],e.inputs[0]); return m
    remat(f); sky([(0,'FFE9A8'),(.10,'FFE9A8'),(.11,'8EE3F5'),(.32,'8EE3F5'),(.33,'46B8E8'),(1,'46B8E8')],1.); SC.world.node_tree.nodes['Color Ramp'].color_ramp.interpolation='CONSTANT'
    l=bpy.data.lights.new('sun','SUN'); l.energy=3.6; l.angle=0; o=bpy.data.objects.new('sun',l); COL.objects.link(o); o.rotation_euler=V((-.55,.55,-.8)).to_track_quat('-Z','Y').to_euler()
    SC.render.engine='BLENDER_EEVEE'; SC.eevee.taa_render_samples=32; SC.view_settings.view_transform='Standard'
    SC.render.use_freestyle=True; SC.render.line_thickness_mode='RELATIVE'; vl=SC.view_layers[0]; fs=vl.freestyle_settings; fs.crease_angle=math.radians(128); [fs.linesets.remove(q) for q in list(fs.linesets)]
    for nm,th,kw in(('out',4.6,dict(select_silhouette=False,select_border=False,select_crease=False,select_external_contour=True)),('in',2.1,dict(select_silhouette=True,select_border=False,select_crease=True,select_external_contour=False))):
        ls=fs.linesets.new(nm); [setattr(ls,k,v) for k,v in kw.items()]; ls.linestyle=ls.linestyle or bpy.data.linestyles.new(nm); ls.linestyle.thickness=th; ls.linestyle.color=(.02,.012,.05)
# ------------------------------------------------------------------ 2 clay
def clay():
    """Plasticine on a tabletop: thumbed, lumpy, a bit wonky."""
    C(); bk=mat('bark',hexc('8A5A34')); en=mat('end',hexc('F0CF94')); pile(.55,2.12,.92,.8,.26,bk,en,(3,2),jit=.1,step=.1); bake()
    shape(lambda v:V((v.x*(1+.10*max(0,1-abs(v.z-.9)/.7))*(1-.08*max(0,v.z-1.3))+.05*math.sin(v.z*2.1+v.y*.7),v.y*.94+.04*math.sin(v.x*2+v.z),v.z*(1.04+.03*math.sin(v.y*1.7))+.05*max(0,v.z-1.2)*math.sin(v.y*2+1))))
    pal={'p_or':'3E8FB0','p_w':'F4E6C2','p_y':'E8A62C','glass':'BFDDE0','chrome':'B9B4A6','rubber':'3A3532','dark':'3A3532','wood':'B87B45','seat':'8A4A30','amber':'E8862C','red':'C93A2E','lamp':'FBEFB0','steel':'8E8A80','black':'3A3532','white':'F4E6C2'}
    for x,y,k in SPOTS[:-1]:
        fin(tube([(x,y,-.1),(x+.05,y,.5*k),(x-.03,y,1.2*k)],[.24*k,.19*k,.17*k],14),bk,0,False)
        for i in range(4): j=RNG.uniform(-.07,.07); fin(lathe([(0,-.10*k),(.75*k*(1-i*.2),-.08*k),(1.08*k*(1-i*.21),.08*k),(.95*k*(1-i*.21),.30*k),(.35*k*(1-i*.2),.82*k),(0,.92*k)],(x+j,y-j,k*(.95+i*.62)),(j,j,1),22),mat('leaf',hexc('5E9A3C')) if i%2 else mat('leaf2',hexc('74AD45')),0,False)
    for x,y,r in((2.5,-3.2,.34),(-2.8,-3.0,.42),(3.1,1.9,.3)): fin(lathe([(0,0),(r,.02),(r*1.05,r*.35),(r*.7,r*.75),(0,r*.85)],(x,y,-.03),(.15,.1,1),18),mat('rock',hexc('A89B8C')),0,False)
    for x,y in((2.2,-2.7),(3.2,-2.3),(-2.2,-3.6),(2.9,-1.0),(-3.3,-1.0)):
        fin(tube([(x,y,0),(x+.03,y,.22)],.025,8),mat('leaf',(.1,.3,.05)),0,False); [fin(lathe([(0,-.03),(.06,-.02),(.07,.02),(0,.05)],(x+.03+.085*math.cos(a),y-.02,.27+.085*math.sin(a)),(.2,-1,.3),12),mat('fl',hexc('F0E3EE')),0,False) for a in[i*1.257 for i in range(5)]]; fin(lathe([(0,-.05),(.05,-.02),(.05,.03),(0,.06)],(x+.03,y-.04,.27),(.2,-1,.3),12),mat('fy',hexc('E8A62C')),0,False)
    for o in meshes():
        d=o.dimensions; s=min(d)
        if o.name.startswith('text') or o.name.startswith('t'): vox=.012
        vox=.02 if max(d)<5 else .03
        if s<.03 or max(d)<.3: vox=.010
        w=o.modifiers.new('w','WELD'); w.merge_threshold=.0008; r=o.modifiers.new('r','REMESH'); r.mode='VOXEL'; r.voxel_size=vox; r.use_smooth_shade=True; q=o.modifiers.new('s','SMOOTH'); q.factor=.5; q.iterations=5
        t=bpy.data.textures.get('lump') or bpy.data.textures.new('lump','CLOUDS'); t.noise_scale=.28; x=o.modifiers.new('d','DISPLACE'); x.texture=t; x.texture_coords='GLOBAL'; x.strength=.045 if s>.1 else .012; x.mid_level=.5
    def f(k,c):
        m,N,L,o=nodes('c_'+k); c=hexc(pal[k]) if k in pal else c; b=N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0],o.inputs[0]); b.inputs['Roughness'].default_value=.55; b.inputs['Subsurface Weight'].default_value=.18; b.inputs['Subsurface Radius'].default_value=(.05,.03,.02); b.inputs['Specular IOR Level'].default_value=.35
        g=N.new('ShaderNodeNewGeometry')
        def nz(s,dt=3,dist=0): n=N.new('ShaderNodeTexNoise'); n.inputs['Scale'].default_value=s; n.inputs['Detail'].default_value=dt; n.inputs['Distortion'].default_value=dist; L.new(g.outputs['Position'],n.inputs['Vector']); return n.outputs[0]
        # thumb prints: fine rings, only where a thumb pressed
        w=N.new('ShaderNodeTexWave'); w.wave_type='RINGS'; w.inputs['Scale'].default_value=9; w.inputs['Distortion'].default_value=9; w.inputs['Detail'].default_value=1; w.inputs['Detail Scale'].default_value=.6; L.new(g.outputs['Position'],w.inputs['Vector']); mr=N.new('ShaderNodeMapRange'); mr.inputs[1].default_value=.52; mr.inputs[2].default_value=.62; L.new(nz(3.2,1),mr.inputs[0]); mu=N.new('ShaderNodeMath'); mu.operation='MULTIPLY'; L.new(w.outputs['Fac'],mu.inputs[0]); L.new(mr.outputs[0],mu.inputs[1])
        b1=N.new('ShaderNodeBump'); b1.inputs['Strength'].default_value=.55; b1.inputs['Distance'].default_value=.05; L.new(nz(5.5,3,.6),b1.inputs['Height']); b2=N.new('ShaderNodeBump'); b2.inputs['Strength'].default_value=.35; b2.inputs['Distance'].default_value=.008; L.new(mu.outputs[0],b2.inputs['Height']); L.new(b1.outputs[0],b2.inputs['Normal']); L.new(b2.outputs[0],b.inputs['Normal'])
        x=N.new('ShaderNodeMix'); x.data_type='RGBA'; x.inputs[6].default_value=(*[q*.80 for q in c],1); x.inputs[7].default_value=(*[min(1,q*1.12+.01) for q in c],1); L.new(nz(2.6,2),x.inputs[0]); L.new(x.outputs[2],b.inputs['Base Color']); return m
    land(lambda x,y:.05*math.sin(x*1.3+y*.6)*math.sin(y*1.1)*min(1,max(0,(abs(x)-1.6)))+(.5*max(0,(math.hypot(x,y)-9)/8)),mat('gr',hexc('8DB255')),30,170); o=obj('road',[(-1.7+.12*math.sin(y*.9),y,.03) if s<0 else (1.7+.12*math.sin(y*.7+1),y,.03) for y in[-14+i*.5 for i in range(57)] for s in(-1,1)],[(2*i,2*i+1,2*i+3,2*i+2) for i in range(56)]); o.data.materials.append(mat('dirt',hexc('C08A56')))
    remat(f); sky([(0,'E9D9C0'),(.12,'F7E9CF'),(.5,'9CC9DB'),(1,'7FB4D0')],.65,(2.6,.12,(1,.90,.76),(-.6,.55,-.75)),240); cyc(exp=.1)
# ------------------------------------------------------------------ 3 voxel
def voxel(u=.075):
    """Everything built out of little cubes."""
    E(); bk=mat('bark',hexc('7A4B2A')); en=mat('end',hexc('E9BE7C')); pile(-.30,2.0,.82,.8,.225,bk,en,(4,3,2),jit=0); bake()
    pal={'p_y':'D8432F','p_w':'F5F1E4','chrome':'D8DEE6','rubber':'2A2C33','dark':'2A2C33','black':'3A3D46','glass':'8FD3EE','seat':'8A4A2C','lamp':'FFF3A6','amber':'FF9A1F','red':'E32B2B','steel':'7D838F','wood':'C08447','plate':'F2E9B8','white':'F5F1E4'}
    cells={}; prio={'chrome':2,'lamp':5,'amber':5,'red':5,'glass':0,'dark':0,'seat':1,'p_w':3,'p_y':3,'end':4,'black':2,'steel':1}
    for o in meshes():
        me=o.data; bv=BVHTree.FromPolygons([v.co for v in me.vertices],[tuple(p.vertices) for p in me.polygons]); lo=[min(v.co[i] for v in me.vertices) for i in range(3)]; hi=[max(v.co[i] for v in me.vertices) for i in range(3)]; R_=[range(int(math.floor(lo[i]/u)),int(math.floor(hi[i]/u))+1) for i in range(3)]
        for i in R_[0]:
            for j in R_[1]:
                for k in R_[2]:
                    p=V(((i+.5)*u,(j+.5)*u,(k+.5)*u)); h=bv.find_nearest(p,u*.62)
                    if h[0] is None: continue
                    n=me.materials[me.polygons[h[2]].material_index].name; q=(prio.get(n,2),-h[3])
                    if (i,j,k) not in cells or q>cells[(i,j,k)][0]: cells[(i,j,k)]=(q,n)
    for o in list(meshes()): bpy.data.objects.remove(o)
    for k,(q,n) in list(cells.items()): # one plain band round the cab, and clean round lamps
        if n in('p_w','p_y') and k[1]*u<-.5: cells[k]=(q,'p_w' if (k[2]+.5)*u>1.0 else 'p_y')
        if n in('lamp','chrome','amber') and k[1]*u<-1.75 and k[2]*u<1.1: cells[k]=(q,'p_y')
    fr={}
    for i,j,k in cells: fr[(i,k)]=min(fr.get((i,k),99),j)
    for s in(-1,1):
        for (i,k),j in fr.items():
            r=math.hypot((i+.5)*u-s*.64,(k+.5)*u-.79)
            if r<.135: cells[(i,j,k)]=((9,0),'lamp')
            elif r<.20: cells[(i,j,k)]=((9,0),'chrome')
            elif abs((i+.5)*u-s*.64)<.12 and k==int(1.03/u): cells[(i,j,k)]=((9,0),'amber')
    for (i,k),j in fr.items():
        if abs((i+.5)*u)<.34 and .72<(k+.5)*u<.90 and k%2==0: cells[(i,j,k)]=((9,0),'dark')
    C_={k:hexc(pal[n]) if n in pal else colour(MATS[n]) for k,(q,n) in cells.items()}; GL={k for k,(q,n) in cells.items() if n=='glass'}
    def cubes(cs,u,name,origin=(0,0,0),bev=.10,jit=.07):
        vs=[];fs=[];col=[]; D=[((1,0,0),(0,1,0),(0,0,1)),((-1,0,0),(0,0,1),(0,1,0)),((0,1,0),(0,0,1),(1,0,0)),((0,-1,0),(1,0,0),(0,0,1)),((0,0,1),(1,0,0),(0,1,0)),((0,0,-1),(0,1,0),(1,0,0))]; o_=V(origin); h=u/2*(1-bev)
        for key,c in cs.items():
            ce=o_+V([(key[i]+.5)*u for i in range(3)]); t=1+RNG.uniform(-jit,jit); c=tuple(min(1,x*t) for x in c)
            for n,a,b in D:
                if (key[0]+n[0],key[1]+n[1],key[2]+n[2]) in cs: 
                    pass
                n,a,b=V(n),V(a),V(b); s=len(vs); vs+=[ce+n*u/2-a*h-b*h,ce+n*u/2+a*h-b*h,ce+n*u/2+a*h+b*h,ce+n*u/2-a*h+b*h]; fs.append((s,s+1,s+2,s+3)); col.append(c)
        me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); at=me.color_attributes.new('Col','FLOAT_COLOR','CORNER'); at.data.foreach_set('color',[x for c in col for _ in range(4) for x in(*c,1)]); 
        # corner strips close the bevels
        o=bpy.data.objects.new(name,me); COL.objects.link(o); return o
    def cube_obj(cs,u,name,origin=(0,0,0),m=None):
        """One bevelled cube, copied; colour on the faces."""
        keep={k:c for k,c in cs.items() if not all((k[0]+a,k[1]+b,k[2]+d) in cs for a,b,d in((1,0,0),(-1,0,0),(0,1,0),(0,-1,0),(0,0,1),(0,0,-1)))}
        t=bmesh.new(); bmesh.ops.create_cube(t,size=u); bmesh.ops.bevel(t,geom=t.edges[:],offset=u*.09,segments=1,affect='EDGES'); t.verts.index_update(); tv=[v.co.copy() for v in t.verts]; tf=[tuple(v.index for v in f.verts) for f in t.faces]; t.free(); vs=[];fs=[];col=[]; o_=V(origin)
        for k,c in keep.items():
            ce=o_+V([(k[i]+.5)*u for i in range(3)]); s=len(vs); q=1+RNG.uniform(-.09,.07); vs+=[(ce+v)[:] for v in tv]; fs+=[tuple(s+i for i in f) for f in tf]; col+=[x for f in tf for _ in f for x in(min(1,c[0]*q),min(1,c[1]*q),min(1,c[2]*q),1)]
        me=bpy.data.meshes.new(name); me.from_pydata(vs,[],fs); at=me.color_attributes.new('Col','FLOAT_COLOR','CORNER'); at.data.foreach_set('color',col); o=bpy.data.objects.new(name,me); COL.objects.link(o); me.materials.append(m); return o
    m,N,L,out=nodes('vox'); b=N.new('ShaderNodeBsdfPrincipled'); L.new(b.outputs[0],out.inputs[0]); a=N.new('ShaderNodeVertexColor'); a.layer_name='Col'; L.new(a.outputs[0],b.inputs['Base Color']); b.inputs['Roughness'].default_value=.55
    g=mat('gl',hexc('7CC4E4'),.12,coat=1.)
    cube_obj({k:c for k,c in C_.items() if k not in GL},u,'truck',m=m); cube_obj({k:C_[k] for k in GL},u,'glass',m=g)
    U=.30; G={}
    for x in range(-62,40):
        for y in range(-34,64):
            X,Y=x*U,y*U; r=abs(X)<2.0; h=0 if math.hypot(X+3,Y-3)<9 else int((math.hypot(X+3,Y-3)-9)/2.6); h+= 1 if (not r and noise.noise(V((X*.35,Y*.35,3)))>.28) else 0
            c=hexc(RNG.choice(['C79A5B','BF9152','CFA365'])) if r else hexc(RNG.choice(['6DB845','62AD3E','78C14D'])); h=0 if r else h
            for z in range(-2,h): G[(x,y,z)]=c if z==h-1 else hexc('8A6238')
    cube_obj(G,U,'land',m=m); T={}
    for x,y,k in SPOTS[:-1]:
        i,j=int(x/U),int(y/U); h=max([q[2] for q in G if q[0]==i and q[1]==j]+[-1])+1; H=int(4+3*k)
        for z in range(h,h+H): T[(i,j,z)]=hexc('7A4B2A')
        for l in range(H+2):
            R=max(0,int((4.4*k)*(1-l/(H+2.))*(1. if l%2==0 else .62)+.5)); z=h+3+l
            for a in range(-R,R+1):
                for b_ in range(-R,R+1):
                    if abs(a)+abs(b_)<=R*1.35: T[(i+a,j+b_,z)]=hexc(RNG.choice(['2F7D3B','2A7036','368A43']))
    cube_obj(T,U,'trees',m=m)
    for x,y,c in((2.6,-2.7,'FFFFFF'),(3.1,-1.6,'F2C230'),(-2.6,-3.3,'E8506A'),(2.7,.7,'E8506A'),(-3.2,-2.2,'F2C230')): v=.10; i,j=int(x/v),int(y/v); F={(i,j,z):hexc('3F8F3A') for z in range(3)}; F[(i,j,3)]=hexc('F7D94A'); [F.__setitem__((i+a,j,3+b_),hexc(c)) for a,b_ in((1,0),(-1,0),(0,1))]; cube_obj(F,v,'fl',m=m)
    sky([(0,'BFE0EE'),(.08,'E8F4F4'),(.4,'7CC3EE'),(1,'4FA5E2')],.75,(3.6,.02,(1,.94,.82),(-.6,.5,-.8)),0); cyc(look='AgX - Punchy',exp=.35)
exec(open(os.path.join(os.path.dirname(os.path.abspath(__file__)),'styles2.py')).read())
if __name__=='__main__':
    ALL={'comic':comic,'clay':clay,'voxel':voxel,'wood':wood,'grit':grit,'scrap':scrap}; ALL[WHO]()
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); COL.objects.link(co); SC.camera=co; SC.render.resolution_x=RES; SC.render.resolution_y=int(RES*.5625); print('faces',sum(len(o.data.polygons) for o in COL.objects if o.type=='MESH'))
    CV={'front':((4.9,-6.3,2.1),(-.25,-.1,.95),44),'rear':((4.9,6.0,2.9),(0,.1,.9),44)}
    if WHO=='scrap': CV={'front':((5.4,-7.0,1.9),(-.25,-.1,1.25),44),'rear':((5.3,6.8,3.0),(0,.1,1.1),44)}
    if WHO=='grit': CV['front']=((4.9,-6.3,1.55),(-.25,-.1,.98),44)
    for v in VIEWS.split(','):
        p,t,f=CV[v]; co.location=p; cam.lens=f; co.rotation_euler=(V(t)-V(p)).to_track_quat('-Z','Y').to_euler(); SC.render.filepath=f'{OUT}/{WHO}_{v}.png'; bpy.ops.render.render(write_still=True)
