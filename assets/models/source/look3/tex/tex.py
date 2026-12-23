# Tileable textures, all made here: colour, normal, and leaf cards with cut-outs.
import numpy as np, zlib, struct, sys, os
from concurrent.futures import ThreadPoolExecutor
O=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','tex')
def png(name,a):
    a=np.clip(a*255+.5,0,255).astype(np.uint8); h,w,c=a.shape
    raw=np.concatenate([np.zeros((h,1),np.uint8),a.reshape(h,w*c)],1).tobytes()
    ch=lambda t,d: struct.pack('>I',len(d))+t+d+struct.pack('>I',zlib.crc32(t+d))
    open(f'{O}/{name}.png','wb').write(b'\x89PNG\r\n\x1a\n'+ch(b'IHDR',struct.pack('>IIBBBBB',w,h,8,{3:2,4:6}[c],0,0,0))+ch(b'IDAT',zlib.compress(raw,3))+ch(b'IEND',b''))
def noise(n,beta,seed,ax=1.,ay=1.,lo=0,hi=1e9):
    r=np.random.default_rng(seed); f=np.fft.fft2(r.standard_normal((n,n)))
    k=np.fft.fftfreq(n)*n; kx,ky=np.meshgrid(k*ax,k*ay); q=np.sqrt(kx*kx+ky*ky); q[0,0]=1
    g=np.where((q>=lo)&(q<=hi),q**(-beta/2),0); g[0,0]=0
    v=np.real(np.fft.ifft2(f*g)); return v/v.std()
S=lambda a,b,x: (lambda t:t*t*(3-2*t))(np.clip((x-a)/(b-a),0,1))
def warp(a,dx,dy):
    n=a.shape[0]; y,x=np.mgrid[0:n,0:n]
    return a[(y+dy).astype(int)%n,(x+dx).astype(int)%n]
def cells(n,pts,seed,sx=1.,sy=1.):
    r=np.random.default_rng(seed); p=r.random((pts,2)); y,x=np.mgrid[0:n,0:n]/n
    d1=np.full((n,n),9.); d2=d1.copy(); idx=np.zeros((n,n),int)
    for i,(a,b) in enumerate(p):
        dx=np.abs(x-a); dx=np.minimum(dx,1-dx)*sx; dy=np.abs(y-b); dy=np.minimum(dy,1-dy)*sy
        d=np.sqrt(dx*dx+dy*dy); c=d<d1
        d2=np.where(c,d1,np.minimum(d2,d)); d1=np.where(c,d,d1); idx=np.where(c,i,idx)
    return d1,d2,idx,r.random(pts)
def ramp(t,cols):
    t=np.clip(t,0,1)*(len(cols)-1); i=np.minimum(t.astype(int),len(cols)-2); f=(t-i)[...,None]
    c=np.array([[int(h[j:j+2],16)/255 for j in (1,3,5)] for h in cols]); return c[i]*(1-f)+c[i+1]*f
def save(name,col,h,depth):
    n=h.shape[0]; gx=(np.roll(h,-1,1)-np.roll(h,1,1))*depth; gy=(np.roll(h,-1,0)-np.roll(h,1,0))*depth
    l=np.sqrt(gx*gx+gy*gy+1); png(name,col); png(name+'_n',np.stack([-gx/l*.5+.5,gy/l*.5+.5,1/l*.5+.5],-1))
N=1024
def wood(name,cols,seed,crack=1.):
    g=noise(N,1.5,seed,.09,1.,2); fine=noise(N,.7,seed+1,.03,1.,30); w=noise(N,3,seed+2,.4,1)*9
    g=warp(g,0*w,w); d1,d2,_,_=cells(N,5,seed+3,1.,2.6); kn=np.exp(-(d1/.045)**2); ring=np.sin(d1*330+g*.6)*np.exp(-(d1/.13)**2)
    cr=S(1.7,2.6,noise(N,1.1,seed+4,.035,1.,6))*crack
    t=.52+g*.13+fine*.07+ring*.13-kn*.42; col=ramp(t,cols)*(1-cr[...,None]*.6)*(1+noise(N,3,seed+5)[...,None]*.06)
    save(name,col,g*.16+fine*.12-cr*1.1-kn*.3+ring*.1,1.6)
def bark(name,cols,seed,sx,sy,pts,deep):
    d1,d2,i,r=cells(N,pts,seed,sx,sy); e=d2-d1; w=noise(N,2.2,seed+1)*10; e=warp(e,w,w*.6); i=warp(i,w,w*.6)
    m=S(.004,.055,e); g=noise(N,1.6,seed+2,.22,1.,3); f=noise(N,.9,seed+3,1,1,20)
    t=.2+m*.45+r[i]*.16+g*.09+f*.06; moss=S(.6,1.8,noise(N,2.6,seed+4))[...,None]*.25*m[...,None]
    col=ramp(t,cols)*(1-moss)+np.array([.34,.38,.20])*moss; save(name,col,m*1.6+g*.2+f*.12,deep)
def stone(name,cols,seed,pts=46,mortar='#6b6252'):
    d1,d2,i,r=cells(N,pts,seed,1.,1.5); w=noise(N,2.4,seed+1)*5; e=warp(d2-d1,w,w); i=warp(i,w,w)
    m=S(.008,.032,e); g=noise(N,2,seed+2); f=noise(N,1,seed+3,1,1,16)
    c=ramp(.5+(r[i]-.5)*.7+g*.09+f*.06,cols); mo=ramp(.5+f*.1,[mortar,mortar]); col=mo*.75*(1-m[...,None])+c*m[...,None]
    save(name,col,m*2.2+g*.22*m+f*.16,1.7)
def rock(name,cols,seed):
    a=noise(N,2.3,seed,1,2.0); r1=-np.abs(noise(N,2.4,seed+1,1,1.8)); r2=-np.abs(noise(N,2.,seed+2,1.3,1)); f=noise(N,1.1,seed+3,1,1,14)
    cr=S(-.10,0,r1)*.8+S(-.06,0,r2)*.35; t=.52+a*.13+f*.07-cr*.34; save(name,ramp(t,cols),a*.8-cr*1.4+f*.22,2.2)
def ground(name,cols,seed,kind):
    a=noise(N,2.4,seed); f=noise(N,.9,seed+1,1,1,10); g=noise(N,1.7,seed+2)
    if kind=='grass':
        y=np.zeros((N,N)); 
        for k in range(4): y=np.maximum(y,noise(N,.9,seed+9+k,[.25,1,.6,1][k],[1,.25,1,.6][k],14))
        t=.30+y*.13+a*.09; h=y*.5+a*.2
    elif kind=='dirt':
        d1,d2,i,r=cells(N,240,seed+5); st=S(.017,.008,d1)*(r[i]>.5); t=.5+a*.13+f*.09+st*(r[i]-.55)*1.1; h=a*.4+f*.25+st*1.6
    elif kind=='sand':
        w=noise(N,3,seed+3)*30; y,x=np.mgrid[0:N,0:N]/N; rip=np.sin((y*22+w/70+x*2)*2*np.pi); t=.55+rip*.09+a*.08+f*.05; h=rip*.9+f*.12+a*.3
    else: t=.7+a*.11+f*.05; h=a*.8+g*.3+f*.10
    save(name,ramp(t,cols),h,1.3)
def shingle(name,cols,seed):
    y,x=np.mgrid[0:N,0:N]/N; R=8; r=np.random.default_rng(seed); row=(y*R).astype(int); fy=y*R-row; col=np.zeros((N,N)); idv=col.copy(); gap=col.copy()
    for k in range(R):
        ed=np.sort((np.arange(9)+r.uniform(-.25,.25,9))/9); m=row==k; xx=(x[m]+k*.37)%1; i=np.searchsorted(ed,xx)%9; idv[m]=r.random(9)[i]
        gap[m]=np.min([np.abs(xx-e) for e in ed],0)
    g=noise(N,1.2,seed+1,1.,.06,8); drop=np.where(fy>.94-idv*.12,1,0); t=.38+idv*.42+g*.09-(fy<.16)*.16; c=ramp(t,cols)*(1-.6*(gap<.004))[...,None]*(1-.55*S(.84,1.,fy)*drop)[...,None]
    save(name,c,fy*2.6*(1-drop)+idv*.6+g*.18-(gap<.004)*2,1.3)
def weave(name,cols,seed,k=128,am=.05,fold=.08):
    y,x=np.mgrid[0:N,0:N]/N; w=np.sin(x*k*2*np.pi)*np.sin(y*k*2*np.pi); a=noise(N,2.8,seed); f=noise(N,1.1,seed+1,1,1,8); save(name,ramp(.55+w*am+a*fold+f*.04,cols),w*.3+a*.7,.9)
def metal(name,cols,seed,rust,scr=.05):
    a=noise(N,2.6,seed); f=noise(N,1.2,seed+1,1,1,10); s=S(1.9,2.6,noise(N,.8,seed+2,.05,1.,20)); m=S(.9,1.7,a*.8+f*.45)*rust
    c=ramp(.5+a*.08+f*.05,cols)+s[...,None]*scr; ru=ramp(.5+f*.16,['#3c2013','#7c4322','#a8652f']); save(name,c*(1-m[...,None])+ru*m[...,None],f*.12-s*.2+m*(.3+f*.2),.9)
def thatch():
    g=np.maximum(noise(N,.9,70,1.,.05,20),noise(N,.9,71,1.,.07,12)); y=np.mgrid[0:N,0:N][0]/N; fy=(y*4)%1; save('thatch',ramp(.4+g*.16+fy*.12,['#4d3a1c','#94733a','#c9a35a','#e6c983']),g*.7+fy*2,1.4)
def ends():
    y,x=np.mgrid[0:512,0:512]/511*2-1; a=np.arctan2(y,x); w=noise(512,2.6,80)*.018; r=np.sqrt(x*x+y*y)+w; ring=np.sin(r*r*44+r*30); ck=np.zeros((512,512))
    for b,l in [(.4,.9),(2.3,.7),(-1.6,.8),(-2.7,.5)]: ck=np.maximum(ck,S(.035,0.,np.abs(np.angle(np.exp(1j*(a-b+w*3)))))*(r<l)*(r>.1))
    t=.62+ring*.13+noise(512,1.5,81)*.04-ck*.5-S(.86,.93,r)*.75; save('ends',ramp(t,['#2b1a0f','#8a5c31','#c8934f','#e9c07c']),ring*.3-ck*2,1.2)
def leafcard(name,n,seed,paint):
    col=np.zeros((n,n,3)); al=np.zeros((n,n)); r=np.random.default_rng(seed); paint(col,al,r,n)
    # spread the colour under the cut-out so edges do not fringe
    for _ in range(24):
        m=al>0 if _==0 else m; acc=np.zeros_like(col); w=np.zeros((n,n))
        for dx,dy in((1,0),(-1,0),(0,1),(0,-1)): acc+=np.roll(col*m[...,None],(dy,dx),(0,1)); w+=np.roll(m,(dy,dx),(0,1))
        new=(~m)&(w>0); col[new]=acc[new]/w[new][:,None]; m=m|new
    col[~m]=col[al>0].mean(0); png(name,np.dstack([col,al]))
def leaf(col,al,n,x,y,ang,L,W,c,tip=1.):
    R=int(L*1.1)+2; x0,x1=int(x-R),int(x+R); y0,y1=int(y-R),int(y+R); x0,y0=max(x0,0),max(y0,0); x1,y1=min(x1,n),min(y1,n)
    if x1<=x0 or y1<=y0: return
    yy,xx=np.mgrid[y0:y1,x0:x1]; dx,dy=xx-x,yy-y; u=(dx*np.cos(ang)+dy*np.sin(ang))/L; v=(-dx*np.sin(ang)+dy*np.cos(ang))/W
    prof=np.where((u>0)&(u<1),np.sin(np.pi*np.clip(u,0,1)**tip),0); m=np.abs(v)<prof
    sh=(1.0+.22*np.sign(v)*(np.abs(v)>.12)-.25*(np.abs(v)<=.10)+.18*u)[...,None]; s=col[y0:y1,x0:x1]; s[m]=(np.array(c)*sh)[m]; al[y0:y1,x0:x1][m]=1
def pine(col,al,r,n):
    # one bough, stem at left middle, twigs of needles both sides
    leaf(col,al,n,0,n/2,0,n*.97,n*.012,(.30,.20,.12),.5)
    for i in range(46):
        t=i/46; x=n*(.02+.90*t)
        for s in(-1,1):
            a=s*(1.05-.5*t)+r.normal(0,.07); L=n*(.44*(1-t)**.75+.06)*r.uniform(.8,1.05)
            for k in range(int(L/3.4)):
                u=k*3.4; px,py=x+np.cos(a)*u,n/2+np.sin(a)*u; g=r.uniform(.72,1.25)*(.72+.5*u/L)
                for q in(-1,1): leaf(col,al,n,px,py,a+q*r.uniform(.45,.75),n*.043,n*.0034,(.155*g,.27*g,.125*g))
def broad(c0,L,W,cnt):
    def f(col,al,r,n):
        for i in range(9):
            a=r.uniform(0,6.28); leaf(col,al,n,n/2,n/2,a,n*.42,n*.007,(.28,.19,.11),.4)
        for i in range(cnt):
            q=i/cnt; rad=n*.42*np.sqrt(r.random()); a=r.uniform(0,6.28); g=r.uniform(.62,1.0)+.42*q; h=r.normal(0,.05)
            leaf(col,al,n,n/2+np.cos(a)*rad,n/2+np.sin(a)*rad,a+r.normal(0,.9),n*L*r.uniform(.7,1.2),n*W,(c0[0]*g*(1+h),c0[1]*g,c0[2]*g*(1-h)),.8)
    return f
def palm(col,al,r,n):
    leaf(col,al,n,0,n/2,0,n*.99,n*.014,(.52,.50,.24),.5)
    for i in range(74):
        t=i/74; x=n*(.05+.92*t)
        for s in(-1,1):
            g=r.uniform(.75,1.2); leaf(col,al,n,x,n/2,s*(1.0-.55*t)+r.normal(0,.05),n*.47*np.sin(np.pi*(.12+.80*t))**.7,n*.0085,(.33*g,.45*g,.17*g),.6)
def blades(c0,c1,cnt,seeds=False):
    def f(col,al,r,n):
        for i in range(cnt):
            q=i/cnt; x=n*r.uniform(.12,.88); a=-np.pi/2+(x/n-.5)*.9+r.normal(0,.16); L=n*r.uniform(.45,.96)*(1.05-.35*q); c=np.array(c0)*(1-q)+np.array(c1)*q
            leaf(col,al,n,x,n-1,a,L,n*r.uniform(.008,.015),c*r.uniform(.8,1.2),.45)
            if seeds and r.random()<.4: leaf(col,al,n,x+np.cos(a)*L*.82,n-1+np.sin(a)*L*.82,a,n*.13,n*.013,(.72,.58,.32))
    return f
def flowers(col,al,r,n):
    blades((.17,.26,.09),(.31,.42,.15),46)(col,al,r,n)
    for i in range(16):
        x,y=n*r.uniform(.15,.85),n*r.uniform(.12,.5); c=[(.93,.80,.30),(.92,.90,.84),(.60,.42,.75)][i%3]
        for k in range(7): leaf(col,al,n,x,y,k*.9,n*.042,n*.013,c)
        leaf(col,al,n,x-n*.012,y,0,n*.026,n*.012,(.45,.28,.08))
jobs=[] if 0 else [lambda:wood('wood',['#38220f','#75502c','#a87c49','#cda76c'],1),lambda:wood('wood_grey',['#2f2a25','#6d6255','#978a78','#b9ad98'],2,1.3),
 lambda:wood('wood_dark',['#1e120a','#452b18','#6a4528','#8a6139'],3),lambda:wood('wood_new',['#7d5426','#bd8a4b','#dcb06c','#efd096'],4,.4),
 lambda:bark('bark_pine',['#1c1512','#4b382b','#77604c','#9a836b'],10,2.6,1.,70,1.9),lambda:bark('bark_oak',['#1d1712','#4a3d30','#75654f','#97876c'],20,4.4,1.,110,1.9),
 lambda:bark('bark_palm',['#2f2115','#6d5236','#9a7c54','#bfa278'],30,1.,5.,60,1.7),
 lambda:bark('bark_ghost',['#4a4152','#a79cb0','#d9d0dc','#f3eef2'],35,3.,1.,60,1.3),
 lambda:stone('stone',['#6a5f50','#94866f','#b6a789','#cfc2a5'],40),lambda:rock('rock',['#3b342e','#75695b','#a0927d','#c8baa0'],45),lambda:rock('rock_red',['#5a2c1c','#a05a37','#c98253','#e5ad79'],46),
 lambda:ground('grass',['#2c3a14','#4d6324','#748a35','#9fa94f'],50,'grass'),lambda:ground('dirt',['#4d3722','#80603c','#a68256','#c7a577'],53,'dirt'),
 lambda:ground('sand',['#b07c44','#d3a265','#e6bd80','#f3d6a0'],56,'sand'),lambda:ground('snow',['#a9b8d0','#d3dcea','#eef1f6','#ffffff'],58,'snow'),
 lambda:shingle('shingle',['#33231a','#6b4c33','#93704b','#b49468'],60),thatch,ends,
 lambda:weave('canvas',['#a08a62','#d2bd92','#efe0bb'],62),lambda:weave('cloth',['#8f8f8f','#d0d0d0','#ffffff'],63,96,.09,.12),lambda:weave('leather',['#2f1a0e','#6b4125','#99653b'],64,20,.02,.13),
 lambda:metal('iron',['#25262a','#4b4c50','#717174'],65,.7),lambda:metal('brass',['#6f4d1b','#b98a3a','#ecc673'],66,.0,.1),lambda:metal('paint',['#c4c4c4','#e4e4e4','#ffffff'],67,.55),
 lambda:leafcard('pine',1024,90,pine),lambda:leafcard('oak',1024,91,broad((.33,.40,.13),.062,.017,900)),lambda:leafcard('autumn',1024,92,broad((.72,.36,.10),.062,.017,820)),
 lambda:leafcard('bush',1024,97,broad((.27,.35,.14),.05,.013,1000)),lambda:leafcard('ghost',1024,98,broad((.55,.75,.78),.055,.012,900)),
 lambda:leafcard('palm',1024,93,palm),lambda:leafcard('tuft',1024,94,blades((.16,.24,.08),(.46,.54,.20),120)),lambda:leafcard('dry',1024,95,blades((.38,.27,.12),(.78,.62,.32),90,True)),lambda:leafcard('flowers',1024,96,flowers)]
with ThreadPoolExecutor(10) as e:
    for f in [e.submit(j) for j in jobs]: f.result()
