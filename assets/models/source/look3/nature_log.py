from kit import *
def log(bark,seed,L=4.2,r=.34):
    m=M(seed); m.tube(bark,[(math.sin(z)*.015,0,z) for z in np.linspace(-L/2,L/2,7)],np.linspace(r*1.05,r*.93,7),18,caps='ends',bump=.035)
    for k in range(3): a=m.r.uniform(0,6.28); z=m.r.uniform(-1.5,1.5); m.cyl(bark,(math.cos(a)*r*.8,math.sin(a)*r*.8,z),(math.cos(a)*r*1.25,math.sin(a)*r*1.25,z+.05),.05,.045,8,caps='ends')
    return m
