import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from kit import *
pi=math.pi
def hand(m,w,d,grip,s=1.,curl=1.,side=1,mat='skin',tint=1.):
    # w wrist, d finger direction, grip: axis of a held handle (or None)
    d=nz(np.array(d,float)); g=nz(np.array(grip,float)); g=nz(g-d*(g@d)); n=np.cross(d,g)*side; c=np.array(w,float); f=[('tube',([c-d*.02*s,c+d*.03*s,c+d*.085*s],[.029*s,.036*s,.038*s],12),{'ell':.62,'caps':'x'})]
    for i in range(4):
        b=c+d*.088*s+g*(i-1.5)*.0215*s; L=[.024,.027,.026,.021][i]*s; p=[b]; a=.35*curl; q=b
        for k in range(3): q=q+(d*math.cos(a)-n*math.sin(a))*L*1.1; p.append(q); a+=1.05*curl
        f.append(('tube',(p,[.0118*s,.0112*s,.0102*s,.0085*s],9),{'caps':'x'})); f.append(('ball',(p[-1],.0085*s,8)))
    t=c+d*.03*s-g*.028*s; f.append(('tube',([t,t+(d*.80-g*.22-n*.22)*.046*s,t+(d*1.05+g*.05-n*.85*curl*.8)*.066*s],[.016*s,.014*s,.010*s],9),{'caps':'x'})); f.append(('ball',(f[-1][1][0][-1],.010*s,8)))
    m.blend(mat,f,.0045*s,3,tint=tint)
def person(hat='felt',shirt=(.62,.17,.12),vest=(.8,.7,.6),pants=(.36,.34,.30),beard=(1.0,.75,.5),pose='stand',coat=None,skin=1.,seed=1):
    m=M(80+seed); hip=V(0,.98,0); ch=V(0,1.36,-.0); nk=V(0,1.53,-.015); hd=V(0,1.68,-.035)
    P={'stand':dict(lh=(-.30,.98,-.14),rh=(.31,.96,-.12),le=(-.36,1.20,.05),re=(.36,1.19,.05),lk=(-.12,.53,-.05),rk=(.13,.53,-.02),lf=(-.14,.10,.0),rf=(.17,.10,.02)),
     'carry':dict(lh=(-.20,1.22,-.36),rh=(.20,1.22,-.36),le=(-.36,1.18,-.05),re=(.36,1.18,-.05),lk=(-.12,.53,-.16),rk=(.12,.54,.06),lf=(-.13,.10,-.14),rf=(.13,.14,.26)),
     'point':dict(lh=(-.10,1.12,-.24),rh=(.58,1.52,-.42),le=(-.34,1.16,-.02),re=(.42,1.38,-.16),lk=(-.12,.53,-.05),rk=(.13,.53,-.02),lf=(-.14,.10,.0),rf=(.18,.10,.03)),
     'wave':dict(lh=(-.30,.98,-.14),rh=(.42,1.92,-.12),le=(-.36,1.20,.05),re=(.50,1.55,-.05),lk=(-.12,.53,-.05),rk=(.13,.53,-.02),lf=(-.14,.10,.0),rf=(.17,.10,.02)),
     'sit':dict(lh=(-.14,.62,-.36),rh=(.14,.62,-.36),le=(-.33,.70,-.05),re=(.33,.70,-.05),lk=(-.16,.52,-.42),rk=(.17,.52,-.42),lf=(-.17,.10,-.46),rf=(.19,.10,-.52)),
     'drive':dict(lh=(-.17,1.30,-.42),rh=(.17,1.30,-.42),le=(-.34,1.10,-.14),re=(.34,1.10,-.14),lk=(-.16,1.02,-.42),rk=(.17,1.02,-.42),lf=(-.17,.62,-.60),rf=(.19,.62,-.60))}[pose]
    P={k:V(*v) for k,v in P.items()}
    if pose=='sit':
        o=V(0,-.52,.0); hip,ch,nk,hd=[q+o+V(0,0,z) for q,z in((hip,0),(ch,-.05),(nk,-.09),(hd,-.12))]
    T='tube'; B='ball'; cap={'caps':'x'}
    m.blend('cloth',[(T,([hip+V(0,.09,0),hip+V(0,-.02,0),hip+V(0,-.10,0)],[.172,.182,.15],16),{'ell':.78,'caps':'x'})]+[(T,([hip+V(s*.09,-.04,0),(hip+V(s*.10,-.06,0)+P[k])/2+V(0,.02,0),P[k],(P[k]+P[f])/2+V(0,.02,.02),P[f]+V(0,.12,0)],[.105,.098,.075,.078,.074],12),cap) for s,k,f in((-1,'lk','lf'),(1,'rk','rf'))],.014,5,tint=pants)
    for f in('lf','rf'): q=P[f]; m.blend('leather',[(T,([q+V(0,.24,0),q+V(0,.10,0),q+V(0,-.02,-.0)],[.088,.076,.066],12),cap),(T,([q+V(0,-.045,.05),q+V(0,-.045,-.06),q+V(0,-.055,-.17)],[.052,.056,.045],12),cap),(B,(q+V(0,-.055,-.175),(.046,.040,.05),10))],.010,4,tint=.72); m.box('leather',(.10,.03,.29),q+V(0,-.092,-.06),tint=.35,ch=.012)
    up=(ch-hip); sh=[ch+V(s*.185,.085,0) for s in(-1,1)]
    m.blend('cloth',[(T,([hip+V(0,.02,0),hip+up*.35,hip+up*.8,ch+V(0,.09,0),nk+V(0,-.015,0)],[.172,.172,.205,.180,.080],18),{'ell':.72,'caps':'x'})]+[(T,([s_,P[e],P[h]+(P[e]-P[h])*.16],[.064,.056,.047],12),cap) for s_,e,h in((sh[0],'le','lh'),(sh[1],'re','rh'))]+[(B,(s_,(.060,.060,.062),12)) for s_ in sh],.013,4,tint=shirt)
    if coat: m.blend('cloth' if coat[0]<.8 else 'leather',[(T,([hip+V(0,-.24,.0),hip+V(0,.02,0),hip+up*.4,hip+up*.85,ch+V(0,.10,0)],[.235,.195,.185,.205,.13],18),{'ell':.78,'caps':'x'})]+[(T,([s_,P[e],P[h]+(P[e]-P[h])*.24],[.10,.080,.072],12),cap) for s_,e,h in((sh[0],'le','lh'),(sh[1],'re','rh'))]+[(B,(s_,(.085,.08,.085),12)) for s_ in sh],.014,4,tint=coat); m.tube('cloth',[nk+V(math.cos(a)*.12,-.025+.03*math.sin(a),math.sin(a)*.10) for a in np.linspace(0,2*pi,21)],.05,9,(.92,.86,.74))
    else:
        for s in(-1,1): m.tube('leather',[hip+V(s*.10,.05,-.128),hip+up*.55+V(s*.095,0,-.148),ch+V(s*.10,.095,-.105),ch+V(s*.10,.135,-.01),ch+V(s*.09,.06,.115),hip+V(s*.07,.05,.13)],.014,6,1.1,ell=.5)
    m.lathe('leather',[(.184,.0),(.188,.025),(.184,.05)],hip+V(0,.035,0),None,24,.7,ell=.78); m.box('brass',(.05,.045,.012),hip+V(0,.06,-.143))
    for h,e,s in(('lh','le',-1),('rh','re',1)): d=P[h]-P[e]; hand(m,P[h]-nz(d)*.02,d,(0,1,.2) if pose!='carry' else (1,0,0),1.05,.7 if pose!='wave' else .12,s,tint=skin)
    # head
    m.blend('skin',[(B,(hd+V(0,.045,.012),(.083,.098,.100),18)),(B,(hd+V(0,-.03,-.028),(.066,.075,.074),14)),(B,(hd+V(0,-.075,-.058),(.036,.03,.034),10)),(T,([nk+V(0,-.05,.01),hd+V(0,-.05,.02)],[.060,.055],12),cap),(T,([hd+V(0,.045,-.094),hd+V(0,.012,-.112),hd+V(0,-.004,-.118)],[.011,.015,.019],9),cap),(B,(hd+V(0,-.004,-.114),(.021,.015,.018),9)),(T,([hd+V(-.052,.056,-.078),hd+V(0,.050,-.098),hd+V(.052,.056,-.078)],[.012,.013,.012],8),cap)]+[(B,(hd+V(s*.046,.0,-.066),(.024,.02,.02),9)) for s in(-1,1)]+[(B,(hd+V(s*.084,.012,.006),(.011,.030,.019),9)) for s in(-1,1)],.0055,4,tint=skin)
    for s in(-1,1): m.ball('paint_w',hd+V(s*.032,.028,-.083),.0135,10,(.92,.90,.86)); m.ball('rubber',hd+V(s*.032,.028,-.0915),.0065,8,1.2); m.tube('hair',[hd+V(s*.014,.050,-.104),hd+V(s*.034,.057,-.101),hd+V(s*.056,.049,-.085)],[.005,.008,.004],6,beard)
    if beard: m.blend('hair',[(B,(hd+V(0,-.085,-.062),(.058,.055,.048),12)),(B,(hd+V(0,-.135,-.066),(.042,.055,.034),12))]+[(T,([hd+V(s*.078,.02,-.012),hd+V(s*.068,-.045,-.04),hd+V(s*.03,-.085,-.075)],[.016,.026,.03],9),cap) for s in(-1,1)]+[(T,([hd+V(s*.002,-.022,-.110),hd+V(s*.028,-.032,-.102),hd+V(s*.046,-.052,-.082)],[.011,.012,.006],8),cap) for s in(-1,1)],.006,2,tint=beard)
    m.blend('hair',[(B,(hd+V(0,.045,.03),(.089,.085,.092),14)),(B,(hd+V(0,-.02,.055),(.074,.055,.05),12))],.008,2,tint=beard)
    if hat=='felt': m.lathe('leather',[(.0,.0),(.10,-.004),(.165,.004),(.185,.020),(.180,.024),(.105,.018),(.098,.03),(.094,.10),(.080,.128),(.04,.120),(.0,.112)],hd+V(0,.082,.005),R(-.06),28,(1.05,.82,.62),ell=1.12); m.lathe('leather',[(.100,.028),(.100,.052)],hd+V(0,.082,.005),R(-.06),28,.35,ell=1.12)
    if hat=='straw': m.lathe('thatch',[(.0,.0),(.12,-.01),(.22,-.016),(.245,-.004),(.12,.012),(.10,.03),(.093,.09),(.06,.105),(.0,.108)],hd+V(0,.086,.005),R(-.05),28,1.15,ell=1.08); m.lathe('cloth',[(.103,.022),(.101,.05)],hd+V(0,.086,.005),R(-.05),28,(.62,.14,.10),ell=1.08)
    if hat=='fur': m.ball('leather',hd+V(0,.085,.008),(.100,.082,.112),18,.8); m.tube('hair',[hd+V(math.cos(a)*.100,.075+.012*math.sin(a),.005+math.sin(a)*.112) for a in np.linspace(0,2*pi,25)],.033,10,(1.6,1.35,1.05)); [m.ball('hair',hd+V(s*.098,.0,.012),(.022,.062,.042),12,(1.6,1.35,1.05)) for s in(-1,1)]
    if hat=='knit': m.ball('cloth',hd+V(0,.075,.010),(.098,.092,.108),18,(.72,.50,.16)); m.tube('cloth',[hd+V(math.cos(a)*.097,.070,.008+math.sin(a)*.108) for a in np.linspace(0,2*pi,25)],.020,8,(.62,.42,.13))
    return m
def axe(m,a,b): # handle from a (knob) to b (head), bit facing -z in handle space
    a,b=V(*a),V(*b); d=nz(b-a); L=np.linalg.norm(b-a); f=nz(np.cross(np.cross(d,V(0,0,-1)),d)); s=np.cross(d,f)
    q=[a+d*L*t+f*(.018*math.sin(t*5.2)-.012) for t in np.linspace(0,1,14)]; m.tube('wood_new',q,[.022,.019]+[.0165]*9+[.017,.017,.016],12,(1.0,.82,.62),ell=1.35)
    c=a+d*L*.965; P=[]
    for u,h,w in((-.055,.034,.020),(-.03,.036,.023),(.02,.034,.022),(.05,.036,.015),(.09,.050,.0085),(.125,.074,.0035),(.137,.082,.0006)): P.append([c+f*u+d*y*h+s*x*w for x,y in((-1,-1),(-1,-.3),(-1,.3),(-1,1),(1,1),(1,.3),(1,-.3),(1,-1))])
    for i in range(4): j=[(0,1,2,3),(3,4),(4,5,6,7),(7,0)][i]; m.grid('steel',[[r[k] for k in j] for r in P],None,.8,both=True)
    m.grid('steel',[P[0][:4],P[0][:3:-1]],None,1.3,both=True); m.grid('iron',[[p+s*k*.0009 for p in r[:4]] if k<0 else [p+s*k*.0009 for p in r[:3:-1]] for r in P[5:]],None,3.2,both=True) if 0 else None; [m.grid('steel',[[p+o for p in r[a_:b_]] for r in P[5:]],None,2.8,both=True) for a_,b_,o in((0,4,-s*.001),(4,8,s*.001))]
    return d,f,s
def fp(kind):
    m=M(95); cuff=(.60,.17,.12)
    if kind=='axe':
        a,b=(.24,-.46,-.42),(.33,.13,-.80); d,f,s=axe(m,a,b); a,b=V(*a),V(*b)
        for t,w,side in((.30,V(.40,-.42,-.33),1),(.05,V(.02,-.60,-.28),-1)):
            c=a+(b-a)*t; v=nz(c-w); n=nz(np.cross(v,d)); wr=c-v*.085+n*.012*side; hand(m,wr,v,d*(-1),1.0,1.25,-side if side>0 else 1); e=w-v*.12; m.blend('cloth',[('tube',([wr-v*.02,wr-v*.10,(wr+e)/2,e-v*.2],[.043,.050,.058,.070],14),{'caps':'x'})],.006,3,tint=cuff); m.tube('cloth',[wr-v*.028+(np.cross(v,n)*math.cos(q)+n*math.sin(q))*.043 for q in np.linspace(0,2*pi,21)],.0095,8,(.52,.14,.10))
    if kind=='wheel': # local to the steering wheel: rim in XZ, radius .205
        for s,t in((-1,2.75),(1,.35)):
            c=V(math.cos(t)*.205,0,math.sin(t)*-.205*0+.0); c=V(s*.196,0,-.06); w=V(s*.27,-.29,-.20); v=nz(c-w); g=nz(V(-s*.06*0+.28*s,0,.95)); wr=c-v*.085+V(0,.018,0); hand(m,wr,v,g*(-1),1.,1.2,-s); e=w-v*.14; m.blend('cloth',[('tube',([wr-v*.02,wr-v*.10,w,e],[.038,.044,.052,.058],14),{'caps':'x'})],.006,3,tint=cuff); n=nz(np.cross(v,g)); m.tube('cloth',[wr-v*.028+(np.cross(v,n)*math.cos(q)+n*math.sin(q))*.043 for q in np.linspace(0,2*pi,21)],.0095,8,(.52,.14,.10))
    if kind=='log': # both arms round a carried log, low in view
        m.tube('bark_pine',[(x,-.42+.0*x,-.74) for x in np.linspace(-1.35,1.35,7)],.155,18,1.15,caps='ends',bump=.04)
        for s in(-1,1): c=V(s*.30,-.36,-.86); w=V(s*.36,-.50,-.42); v=nz(c-w); wr=w+v*.20+V(0,.055,0); hand(m,wr,nz(v+V(0,.05,0)),(s,0,0),1.05,.75,-1 if s<0 else 1); m.blend('cloth',[('tube',([wr-v*.02,wr-v*.12,w-v*.08,w-v*.35+V(0,-.1,0)],[.044,.052,.062,.075],14),{'caps':'x'})],.006,3,tint=cuff)
    return m
W=sys.argv[-1]
G={'a':lambda:[person().save('man0'),person('straw',(.80,.72,.55),pose='point',beard=None or (.45,.3,.2),pants=(.45,.33,.22),seed=2).save('man1')],
'b':lambda:[person('fur',(.55,.5,.4),coat=(.95,.85,.75),pose='wave',beard=(2.0,1.9,1.8),seed=3).save('ranger'),person('knit',(.24,.34,.42),pose='carry',beard=(.8,.4,.18),seed=4).save('carrier')],
'c':lambda:[person('felt',(.36,.42,.26),pose='sit',beard=(.5,.35,.25),seed=5).save('sitter'),person('felt',(.62,.17,.12),pose='drive',beard=(1.,.55,.28),seed=6).save('driver'),person('knit',(.70,.52,.20),pose='wave',beard=(.6,.35,.2),pants=(.24,.28,.36),seed=7).save('man2')],
'd':lambda:[fp(k).save('fp_'+k) for k in('axe','wheel')]}
G[W]()
