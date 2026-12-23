# The pickup again, proportioned from photos of the real mid-80s truck: long cab with a vented rear pillar, low roof, painted arches.
import os
HERE=os.path.dirname(os.path.abspath(__file__)); s1=open(HERE+'/lineup.py').read().rpartition("if __name__=='__main__':"); src=s1[0]
def dome(p,x,y,z):
    """Roof shape off the real truck: crowned across, rolled at the sides, falling a little to the front."""
    if not p.get('dome') or z<p['belt']+.12: return 0.
    k=lambda a,b:max(0.,min(1.,(z-a)/(b-a))); u=min(1.,abs(x)/p['W']); top=k(ROOF-.050,ROOF-.028)
    d=max(0.,1-(p['W']-abs(x))/.17); f=max(0.,(-.02-y)/.50); b=max(0.,(y+.02)/.25)
    return .036*(1-u*u)*k(p['belt']+.12,ROOF-.09)-top*(.036*d*d+.026*f*f+.008*b*b)
for a_,b_ in(("(N,h0-.03),(N+.035,h0)","(N,p['lip']),(N+.075,h0)"),("/1.36); s-=.045*t","/1.9); s-=.11*t"),(".13*(z-p['crease'])","p['sh']*(z-p['crease'])"),(".13*(p['belt']-p['crease'])","p['sh']*(p['belt']-p['crease'])"),("(-.40,N+.05),(.40,N+.05)","(-.40,N+.11),(.40,N+.11)"),("bx((s*W,N+.24,.95),(.02,.008,.5))","bx((s*W,N+.24,9),(.02,.008,.5))"),("        return V((x*s,ny,nz))","        ny+=.11*max(0,min(z,.97)-.69)*max(0,1-(y-p['nose'])/.3)\n        nz+=dome(p,x,y,z)\n        return V((x*s,ny,nz))")): assert src.count(a_)==1,a_; src=src.replace(a_,b_)
exec(src)
MJ=dict(W=.92,nose=-2.285,lip=.968,sh=.43,cowl=-1.03,belt=1.165,hood0=1.036,hood1=1.145,sill=.46,chin=.46,crease=.965,ar=.42,wz=.43,face=.822,bump=.595,floor=.55,cabb=.23,cavity=.15,doors=(-1.0,-.02),arches=[-1.64],flare='body')
YR=1.59; ROOF=1.632; HUB=.385
def wheel3(c,s,r=.385,w=.25):
    c=V(c); d=(s,0,0); h=w/2; q=r*.60; wheel(c,s,r,w,'dark',tyre='road',ri=.60,cap=None)
    F(lathe([(0,h*.3),(q+.012,h*.3),(q+.012,h*.90),(q+.004,h*1.04),(q-.016,h*1.0),(q-.026,h*.70),(q*.80,h*.62),(q*.52,h*.80),(q*.36,h*.84),(0,h*.84)],c,d,56),'steel',ang=40)
    for i in range(10):
        a=2*pi*i/10; F(lathe([(q*.125,-.01),(q*.125,.014),(0,.014)],c+V((s*h*.70,math.cos(a)*q*.70,math.sin(a)*q*.70)),d,14),'dark')
    F(lathe([(q*.25,h*.8),(q*.25,h*1.02),(q*.19,h*1.12),(0,h*1.12)],c,d,24),'black'); [F(lathe([(.011,0),(.011,.016),(0,.016)],c+V((s*h*.82,math.cos(a)*q*.38,math.sin(a)*q*.38)),d,6),'dark') for a in[2*pi*i/5 for i in range(5)]]
def face3(p):
    N=p['nose']; W=p['W']; z=p['face']; hh=.265
    B('dark',(0,N+.004,z),(1.80,.05,hh+.02)); B('steel',(0,N-.012,z+hh/2+.006),(1.84,.05,.014),bev=.004); B('body',(0,N-.006,z-hh/2-.028),(1.86,.05,.045),bev=.008)
    B('grid',(0,N-.018,z+hh/2-.004),(1.20,.05,.014),bev=.003); B('grid',(0,N-.018,z-hh/2+.004),(1.20,.05,.014),bev=.003)
    for i in range(11): B('grid',(-.59+.118*i,N-.020,z),(.034,.05,hh),bev=.008)
    for s in(-1,1):
        B('black',(s*.755,N-.004,z),(.300,.05,hh),bev=.008); B('steel',(s*.752,N-.022,z+.045),(.268,.03,.168),bev=.010); B('lamp',(s*.752,N-.030,z+.045),(.242,.03,.146),bev=.014)
        B('lampgrey',(s*.752,N-.022,z-.088),(.270,.03,.066),bev=.006); [B('black',(s*.752+(-.10+.05*i),N-.038,z-.088),(.004,.004,.060)) for i in range(5)]
        B('amb',(s*(W-.008),N+.050,z),(.036,.130,hh-.030),bev=.010); B('black',(s*(W+.0),N+.119,z),(.04,.012,hh))
    y=N-.045; z=p['bump']; bxm((0,y,z),(1.56,.15,.165),'black',.022)
    for s in(-1,1): F(prism(rpoly([(y-.075,z-.082),(y-.075,z+.082),(y+.25,z+.075),(y+.25,z-.070)],.025,3),*sorted((s*.775,s*.885))),'black',.018); bxm((s*.50,y-.092,z+.004),(.080,.060,.235),'black',.016); bxm((s*.50,y+.16,z),(.08,.25,.10),'dark')
    bxm((0,y-.078,z+.004),(.78,.012,.036),'grid',.004); bxm((0,N+.04,.465),(1.58,.10,.14),'body',.012); bxm((0,N+.20,.47),(1.5,.35,.03),'dark')
def cab3(p):
    W=.92; b=p['belt']; R=ROOF; yb0,yb1=p['cabb'],p['cabb']; f0,f1=-1.02,-.60
    yf=lambda z:f0+(f1-f0)*(z-b)/(R-b); yb=lambda z:yb0+(yb1-yb0)*(z-b)/(R-b); dz=.075
    gp=rpoly([(yf(b-.03),b-.03),(f1,R-.03),(f1+.09,R),(yb1-.045,R),(yb1-.013,R-.013),(yb1,R-.045),(yb0,b-.03)],[0,.02,.03,.02,.01,.02,0],3); g=prism(gp,-W,W); z0,z1=b+.025,R-.090; w0=.27
    side=[(yf(z0)+.095,z0),(yf(z1)+.095,z1),(p['doors'][1]-.055,z1),(p['doors'][1]-.055,z0)]
    cs=[prism([(yf(1.0)+.06,1.0),(yf(z1+.04)+.06,z1+.04),(yb(z1+.04)-.05,z1+.04),(yb(1.0)-.05,1.0)],-W+.06,W-.06),prism(rpoly(side,.016,3),-2,2)]
    for y,w,q,lo in((yf,.060,.10,0),(yb,.105,.05,.04)): cs.append(prism([(y(z0+lo)-q,z0+lo),(y(z1)-q,z1),(y(z1)+q,z1),(y(z0+lo)+q,z0+lo)],-W+w,W-w))
    for s in(-1,1): cs.append(bx((s*W,p['doors'][1],(b+R-.05)/2),(.024,.009,R-b-.05))); cs.append(prism([(q[0]+.012,q[1]) for q in((.030,z0+.02),(.025,z1-.01),(yb(z1-.01)-.055,z1-.01),(yb(z0+.02)-.055,z0+.02))],*sorted((s*(W-.022),s*(W+.1)))))
    cut(g,cs); fin(g,'body',.05,ang=30,planes=[((e*(.92-q),0,0),(1,0,0)) for e in(-1,1) for q in(.02,.05,.09,.13)]); i=.022; fin(prism([(yf(b)+i,b),(yf(z1+.02)+i,z1+.02),(yb(z1+.02)-i,z1+.02),(yb(b)-i,b)],-W+i,W-i),'glass',.12)
    for s in(-1,1):
        B('body',(s*(W+.006),(f1+yb1)/2+.02,R-.050),(.034,yb1-f1-.04,.016),bev=.004)
        n=11
        fin(prism([(q[0]+.012,q[1]) for q in((.035,z0+.025),(.030,z1-.015),(yb(z1-.015)-.06,z1-.015),(yb(z0+.025)-.06,z0+.025))],*sorted((s*(W-.026),s*(W-.018)))),'dark')
        for k in range(n): zz=z0+.035+(z1-z0-.06)*k/(n-1); ya,yz=.038,yb(zz)-.056; B('black',(s*(W-.010),(ya+yz)/2,zz),(.016,yz-ya,.015),bev=.003)
        B('black',(s*(W-.014),-.555,(z0+z1)/2-.0),(.02,.016,z1-z0-.0),bev=.003)
        B('black',(s*(W+.008),-.135,1.055),(.022,.155,.040),bev=.008); B('dark',(s*(W+.003),-.135,.995),(.014,.024,.024),bev=.004)
        B('black',(s*(W+.02),-.82,b+.055),(.10,.09,.05),bev=.012); B('black',(s*(W+.135),-.83,b+.115),(.19,.085,.125),bev=.022); fin(bx((s*(W+.135),-.784,b+.115),(.155,.006,.095)),'steel',.12)
    for x in(-.56,.06): T([(x,yf(z0)-.022,z0),(x+.46,yf(z0+.07)-.016,z0+.07)],.008,'dark',6)
    B('black',(0,-.86,b-.03),(1.62,.26,.08),bev=.02); B('seat',(0,-.24,.86),(1.55,.46,.18),bev=.05); B('seat',(0,.0,1.13),(1.55,.13,.50),bev=.05); [B('seat',(x,.03,1.42),(.27,.09,.14),bev=.03) for x in(-.38,.38)]; c=V((-.38,-.66,1.19)); T([c+V((math.cos(a)*.18,math.sin(a)*.08,math.sin(a)*.165)) for a in[2*pi*k/28 for k in range(28)]],.013,'dark',8,0,True)
def comanche():
    mats('94282A'); pm('lampgrey','B9BDB8',0,.3,0,.2); p=dict(MJ,dome=1); W=p['W']; curve(p,.31); shell(p); face3(p); cab3(p); p['dome']=0; p['sh']=.28; curve(p,.31)
    y0,y1=.275,2.835; a=p['ar']; z=p['wz']; yr=YR; top=1.155; bot=.47; t=[tuple(q) for q in trap(yr,z,a)]; t[0]=(t[0][0],-.5); t[-1]=(t[-1][0],-.5)
    o=prism(rpoly([(y0,bot),(y1-.03,bot+.03),(y1,bot+.12),(y1,top),(y0,top)],[.012,.03,.012,.012,.012],3),-W,W); cs=[bx((0,(y0+y1)/2,.70+1),(2*(W-.085),y1-y0-.12,2))]+[prism(rpoly(t,[0,.03,.04,.04,.03,0],3),*sorted((s*(W-.34),s*(W+.4)))) for s in(-1,1)]
    for s in(-1,1): cs+=[bx((s*W,1.7,p['crease']),(.022,3.4,.016)),bx((s*(W-.115),y1,.86),(.009,.03,.62))]
    cs+=[bx((0,y1,.585),(2*(W-.115),.03,.009)),bx((0,y1,.985),(1.52,.020,.010)),bx((0,y1,.80),(1.44,.022,.27))]; cut(o,cs); fin(o,[M('body'),M('dark')],.07,paintf=lambda c:1 if c.z<z+a*1.05 and abs(c.x)<W-.03 and abs(c.y-yr)<a*1.15 and not(c.z>.70 and abs(c.x)<W-.07) else 0,planes=[((0,0,p['crease']),(0,0,1))],ang=18)
    for s in(-1,1):
        flare('body',s,W,yr,z,a)
        for q0,q1 in((-1.09,-1.015),(-.985,-.035),(-.005,.215),(.290,1.05),(2.135,2.755)): B('black',(s*(W+.006),(q0+q1)/2,.665),(.022,q1-q0,.055),bev=.006); B('grid',(s*(W+.018),(q0+q1)/2,.665),(.006,q1-q0-.02,.012),bev=.002)
        B('red',(s*(W-.052),y1-.012,.86),(.118,.06,.315),bev=.010); [B('dark',(s*(W-.052),y1+.012,zz),(.122,.016,.007)) for zz in(.78,.86,.94)]; B('white',(s*(W-.052),y1+.013,.745),(.10,.016,.050),bev=.004)
        F(prism(rpoly([(yr-.47,.68),(yr-.34,.90),(yr+.34,.90),(yr+.47,.68)],[0,.05,.05,0],4),*sorted((s*(W-.33),s*(W-.08)))),'body',.02)
    for w,yy,l in((2*W-.17,y1-.03,.06),): B('body',(0,yy,top),(w,l,.012),bev=.004)
    B('black',(0,y1+.006,1.06),(.20,.024,.050),bev=.008); WARP[0]=ID; text('PINECRAFT','white',(0,y1-.004,.805),.165,True,.006)
    n=15; bxm((0,(y0+y1)/2,.695),(1.68,y1-y0-.1,.02),'body'); [bxm((-.77+1.54*i/(n-1),(y0+y1)/2,.709),(.052,y1-y0-.14,.014),'body',.005) for i in range(n)]
    rails(-2.1,2.72,.58,.42,.13); axle(-1.64,HUB,.80); axle(yr,HUB,.80); bxm((0,-1.6,.50),(.6,.8,.2),'dark',.03); bxm((-.42,.50,.50),(.40,.60,.20),'dark',.03); T([(.45,.2,.46),(.50,1.9,.50),(.66,2.75,.45),(.72,2.91,.43)],.026,'iron',10,.1)
    for y in(-1.64,yr): [wheel3((s*.815,y,HUB),s) for s in(-1,1)]
    bxm((0,2.955,.565),(1.50,.15,.155),'black',.02); bxm((0,2.955,.646),(.9,.13,.010),'grid',.003); [F(prism(rpoly([(2.595,.51),(2.595,.635),(3.03,.645),(3.03,.49)],.02,3),*sorted((s*.745,s*.985))),'black',.018) for s in(-1,1)]; bxm((0,2.955,.46),(.08,.24,.05),'iron'); bxm((0,3.033,.57),(.34,.008,.11),'white',.003)

def headon(v,co,cam):
    """Same lens and place as the head-on photo (960x720) the front is checked against."""
    if v!='headon': return
    co.location=(0,-2.27-3.9,1.52); co.rotation_euler=(math.pi/2,0,0); cam.type='PERSP'; cam.sensor_width=36; cam.lens=1521/960*36; cam.shift_x=-38/960; cam.shift_y=-275/960; SC.render.resolution_x=1440; SC.render.resolution_y=1080
LIN={'mj':(comanche,3.0,.28,.70)}
exec('if 1:'+s1[2].replace('plinth(R_,yc);','plinth(R_,yc) if VIEWS[:4] not in ("flat","head") else 0;').replace("'side':V((1,-.02,.10))","'side':V((1,-.0,.04)),'flat':V((1,0,0)),'photo':V((.80,-.90,.24)),'rphoto':V((.75,.95,.34)),'headon':V((0,-1,0))").replace('SC.render.filepath=','headon(v,co,cam); SC.render.filepath='))
