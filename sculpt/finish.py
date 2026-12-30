"""Skin, colour and groom a bay horse. Builds intermediate arrays for Skeleton3D."""
from pathlib import Path
import numpy as np
from scipy.interpolate import CubicSpline
from scipy.spatial import cKDTree
from scipy.ndimage import gaussian_filter
from scipy.signal import fftconvolve

path=Path("sculpt/build")
rng=np.random.default_rng(9731)
mesh=np.load(path/"surface.npz")
v,n,f=mesh["v"],mesh["n"],mesh["f"]
def ramp(x,a,b):
    t=np.clip((x-a)/(b-a),0,1)
    return t*t*(3-2*t)
def dist(x,y,c,d,a,b):
    return np.hypot((x-c)/a,(y-d)/b)
def blend(base,to,factor):
    return base+(np.array(to)-base)*np.asarray(factor)[...,None]
def axis(v):
    x,y,z=v.T
    return -.64*(x+1.05)-.7684*(y-1.965),-.7684*(x+1.05)+.64*(y-1.965)
def skin(points):
    x,y,z=points.T
    w=np.zeros((len(x),29),dtype=np.float32)
    w[:,0]=1
    # Carry the weight up the cervical spine and into the head.
    def attach(parent,child,t):
        w[:,child]=w[:,parent]*t
        w[:,parent]-=w[:,child]
    attach(0,1,ramp(y-.42*(x+.66),1.31,1.69))
    attach(1,2,ramp(y-.57*(x+.75),1.596,1.933))
    attach(2,3,ramp(-x+.23*(y-1.8),.858,1.067))
    for i,s in enumerate((1,-1)):
        attach(3,4+i,ramp(y,1.995,2.055)*(z*s>0))
    for leg in range(4):
        rear=leg>=2
        side=(z>0) if leg%2==0 else (z<=0)
        joint=11+leg*4
        if rear:
            weight=ramp(y,1.42,.801)*ramp(x,.295,.61)
        else:
            weight=ramp(y,1.34,.786)*ramp(-x,.229,.49)
        weight=np.maximum(weight,(y<.817)*((x>0)==rear))
        attach(0,joint,weight*side)
        attach(joint,joint+1,ramp(y,1.1 if rear else 1.06,.734))
        attach(joint+1,joint+2,ramp(y,.647 if rear else .604,.47 if rear else .455))
        attach(joint+2,joint+3,ramp(y,.239,.141))
    return w

def save(name,p,norm,col,weights,idx,part):
    k=len(p)
    joints=np.argsort(-weights,axis=1)[:,:4].copy()
    w=np.take_along_axis(weights,joints,axis=1)
    w/=w.sum(axis=1,keepdims=True)
    assert np.all(np.isfinite(w)) and np.all(np.isfinite(norm))
    with (path/name).open('wb') as fp:
        np.int32([k,idx.size]).tofile(fp)
        for block in [p,norm,np.clip(col,0,1),np.c_[p[:,2],np.broadcast_to(part,k)],p[:,:2],joints,w]:
            block.astype('<f').tofile(fp)
        idx[:,::-1].astype('<i').tofile(fp)
    print(name,k,len(idx))

x,y,z=v.T
t,u=axis(v)
# Short hair grain and mineral variation follow the ribs and legs.
mottle=.04*np.sin(19*x+4*y+z)*np.cos(25*y+5*z)+.012*np.cos(105*y+33*x+14*z)
bay=np.array([.407,.194,.113])*(1+1.74*mottle[:,None])
bay=blend(bay,[.537,.274,.154],ramp(y,1.52,.85)*.466)
bay=blend(bay,[.26,.098,.05],ramp(y,1.38,1.7)*ramp(x,-1.07,-.5)*.65)
bay=blend(bay,[.152,.086,.069],ramp(-x,.925,1.144)*.35)
points=ramp(y+.04*np.sin(8*x+21*z),.827,.487)
bay=blend(bay,[.116,.099,.092],points)
sock=ramp(.235+.034*np.sin(37*x+52*z)+.019*np.sin(94*z+36*x)-y,-.014,.01)*((x>0)&(z>0))
bay=blend(bay,[.87,.835,.76],sock)
hoof=ramp(y,.109,.097)
horn=blend(np.array([.247,.227,.2]),[.528,.431,.314],sock)
bay=blend(bay,horn,hoof)
# Face, soft skin, eyes, nostril rim, star and snip.
head=ramp(-x,.98,1.145)
snip=ramp(t+.015*np.sin(24*z+5*t),.372,.52)*head
bay=blend(bay,[.66,.349,.19],snip*.74)
bay=blend(bay,[.184,.156,.145],ramp(t+.02*np.sin(27*z),.418,.504)*head)
eye=dist(t,u,.205,.066,.073,.051)
bay=blend(bay,[.123,.082,.061],ramp(eye,1.07,.46)*head)
bay=blend(bay,[.125,.08,.059],ramp(y,2.054,2.174))
bay=blend(bay,[.283,.165,.106],(y>2.033)*ramp(-x,1.036,1.066)*ramp(abs(abs(z)-.077),.033,.016))
nostril=dist(t,u,.514,.084,.034,.026)
bay=blend(bay,[.052,.038,.035],ramp(nostril,1.06,.66)*ramp(abs(z),.094,.068)*head)
bay=blend(bay,[.04,.026,.021],ramp(abs(u+.014),.009,.003)*ramp(t,.447,.486)*head)
star=dist(t,z,.171,-.002,.059,.031)+.084*np.sin(z*315+t*131)+.05*np.sin(z*290-t*182)
stripe=ramp(abs(z-.005*np.sin(t*45)),.014,.006)*ramp(t,.135,.194)*ramp(t,.419,.288)
bay=blend(bay,[.955,.924,.831],np.maximum(ramp(star,1.07,.91),stripe)*ramp(u,.091,.111)*head)
# Occlusion at muscle intersections and under the limbs, estimated on the neutral mesh.
from scipy.sparse import coo_matrix
a,b=f.ravel(),np.roll(f,1,axis=1).ravel()
A=coo_matrix((np.ones(len(a)),(a,b)),shape=(len(v),len(v))).tocsr()
A=A.multiply(1/np.maximum(1,np.array(A.sum(axis=1)))).tocsr()
avg=v.copy()
for j in range(26): avg=A@avg
cavity=np.sum((avg-v)*n,axis=1)
ao=np.clip(1-21*cavity,.48,1.06)*(1-.25*ramp(abs(z),.173,.05)*ramp(y,1.2,.83))
save('bay',v,n,np.c_[bay,ao],skin(v),f,0)

# Work in batches of tubes with smooth frames, tapered tips and explicit normals.
chunks=[]
def unit(a):
    return a/np.maximum(1e-8,np.linalg.norm(a,axis=-1,keepdims=True))
def tubes(lines,radii,shades,sides,kind,joint=None,flatten=1,reference=(0,0,1)):
    L=np.array(lines)
    count,steps,_=L.shape
    d=unit(np.gradient(L,axis=1))
    side=unit(np.cross(d,reference))
    up=unit(np.cross(side,d))
    ang=np.arange(sides)*2*np.pi/sides
    def cross_section(flat):
        return side[:,:,None,:]*np.cos(ang)[None,None,:,None]+flat*up[:,:,None,:]*np.sin(ang)[None,None,:,None]
    normal=unit(cross_section(1/flatten))
    q=L[:,:,None,:]+cross_section(flatten)*np.broadcast_to(radii,(count,steps))[:,:,None,None]
    idx=np.arange(count*steps*sides).reshape(count,steps,sides)
    b=np.roll(idx,-1,axis=2)
    faces=np.stack([idx[:,:-1],idx[:,1:],b[:,:-1],b[:,:-1],idx[:,1:],b[:,1:]],axis=-1).reshape(-1,3)
    normal=normal.reshape(-1,3)
    q=q.reshape(-1,3)
    if np.dot(normal[0],np.cross(q[faces[0,1]]-q[0],q[faces[0,2]]-q[0]))<0: faces=faces[:,::-1]
    colors=np.broadcast_to(np.asarray(shades),(count,steps,3)).reshape(-1,3).repeat(sides,0)
    if joint=='tail':
        t=np.clip((1.476-q[:,1])*2.62,0,3.999)
        ids=np.arange(5)
        w=np.zeros((len(q),29)); w[:,[0,7,8,9,10]]=np.maximum(0,1-np.abs(t[:,None]-ids))
    elif joint is not None:
        w=np.zeros((len(q),29)); w[:,joint]=1
    else: w=skin(q)
    chunks.append((q,normal,np.c_[colors,np.ones(len(q))],w,faces,np.full(len(q),kind)))

def tube(points,radius,color,sides=8,kind=2,joint=3,flatten=1,ref=(0,0,1)):
    pts=np.asarray(points)
    steps=max(20,len(points))
    curve=CubicSpline(np.linspace(0,1,len(pts)),pts)(np.linspace(0,1,steps))
    tubes(curve[None],radius,color,sides,kind,joint,flatten,ref)

def flush(name):
    offset=0
    for q,_,_,_,faces,_ in chunks:
        faces+=offset; offset+=len(q)
    save(name,*[np.concatenate(x) for x in zip(*chunks)])
    chunks.clear()

# The eyes have a glossy corneal dome, horizontal pupil, lid margin and lashes.
def face(t,u,z):
    return np.array([-1.05-.64*t-.7684*u,1.965-.7684*t+.64*u,z])
for i,s in enumerate([1,-1]):
    center=face(.205,.066,s*.119)
    phi=np.linspace(-np.pi/2,np.pi/2,23)
    h=np.cos(phi)
    a=np.arange(36)*(2*np.pi/36)
    globe=np.stack([h[:,None]*np.cos(a),np.sin(phi)[:,None]+np.zeros_like(a),h[:,None]*np.sin(a)],axis=-1)
    pupil=np.hypot((globe[:,:,0]+.175*s*np.sign(globe[:,:,2]))*.996,globe[:,:,1]*2.49)
    iris=blend(np.array([.066,.035,.023]),[.253,.142,.067],ramp(pupil,1.26,.749))
    iris=blend(iris,[.02,.014,.009],ramp(pupil,.692,.555))
    tubes(np.array([center+np.c_[np.zeros_like(phi),np.sin(phi)*.017,np.zeros_like(phi)]]),
          np.maximum(.00001,h*.031),[.079,.046,.018],36,1,27+i,.667)
    q,norm,col,w,ids,kind=chunks[-1]
    col[:,:3]=iris.reshape(-1,3)
    q[:,0]-=.012*s*(q[:,2]-center[2])/.021
    theta=np.linspace(0,2*np.pi,40)
    edge=center+np.array([np.cos(theta)*.034,np.sin(theta)*.017+.004*np.cos(theta),
        s*(.008-.004*np.cos(theta))]).T
    tube(edge,.0035,[.078,.048,.03],7,2,27+i)
    for off in np.arange(-.025,.025,.003):
        root=center+[off,.016*np.sqrt(1-(off/.034)**2),s*.009]
        line=np.linspace(root,root+[.007,.004,s*rng.uniform(.008,.018)],3)
        tubes(line[None],np.array([.00065,.00053,.000035]),[.068,.043,.032],3,2,27+i)
# Fine leather headstall, bit rings, reins and brass hardware.
leather=[.155,.079,.047]; trim=[.341,.187,.088]; brass=[.797,.589,.295]
for s in [-1,1]:
    def step(t,u,z): return face(t,u,s*z)
    line=[step(-.029,-.044,.086),step(.039,.025,.112),step(.156,.0,.132),step(.297,.003,.111),step(.406,-.005,.086),step(.479,-.014,.084)]
    tube(line,.011,leather,10,2,3,.39)
    tube(np.array(line)+[0,0,s*.004],.0022,trim,6)
    tube([step(.073,.008,.121),step(.079,.073,.107),step(.085,.109,.047),step(.085,.117,0)],.011,leather,9,2,3,.37,(1,0,0))
    tube([step(.404,-.068,0),step(.407,-.038,.078),step(.406,.011,.09),step(.406,.085,.066),step(.406,.118,0)],.012,leather,9,2,3,.45,(1,0,0))
    for t0,u0,z0,r0 in [(.476,-.012,.094,.033),(.298,.008,.115,.012),(.079,.008,.125,.014)]:
        tube([step(t0+r0*np.cos(a),u0+r0*np.sin(a),z0) for a in np.linspace(0,2*np.pi,28)],.0035,brass,8,3)
    tube([step(.473,-.044,.097),[-1.245,1.479,s*.206],[-.896,1.535,s*.253],[-.594,1.645,s*.214],[-.288,1.701,s*.129],[-.217,1.574,s*.104]],.009,leather,8,2,None,.5)
# Quilted pad and contoured saddle with raised cantle.
for s in [-1,1]:
    ids=np.where((v[:,2]*s>0)&(v[:,1]>1.07))[0]
    tree=cKDTree(v[ids,:2])
    for pad in [True,False]:
        yy=np.linspace(0,1,28)
        xx=np.linspace(0,1,32)
        a,b=np.meshgrid(xx,yy)
        X=(-.376+.76*a if pad else -.337+.681*a)-.066*b
        Y=1.512+.073*(2*a-1)**2 - b*(.416 if pad else .32-.09*a)
        Y+=.056*b**5*(2*a-1)**8
        z=np.mean(abs(v[ids[tree.query(np.c_[X.ravel(),Y.ravel()],k=20)[1]],2]),axis=1).reshape(a.shape)
        z=gaussian_filter(z,1.8)+(.017 if pad else .05)
        if not pad: z+=.028*np.exp(-((a-.16)/.132)**2)
        p=np.stack([X,Y,s*z],-1)
        norm=unit(np.cross(np.gradient(p,axis=0),np.gradient(p,axis=1)))*s
        index=np.arange(a.size).reshape(a.shape)
        i=index[:-1,:-1]
        faces=np.stack([i,i+32,i+1,i+1,i+32,i+33],-1).reshape(-1,3)
        if s<0: faces=faces[:,::-1]
        tone=np.array([.115,.193,.18]) if pad else np.array([.269,.135,.073])
        color=tone*(.837+.163*np.cos(46*a)[:,:,None]*np.cos(46*b)[:,:,None]) if pad else np.broadcast_to(tone,p.shape)
        chunks.append((p.reshape(-1,3),norm.reshape(-1,3),np.c_[color.reshape(-1,3),np.ones(a.size)],skin(p.reshape(-1,3)),faces,np.full(a.size,2)))
        for edge in [p[:,-1],p[:,0],p[-1]]:
            tube(edge,.009,trim if not pad else [.704,.517,.289],7,2,0)
    tube([[-.267,1.43,s*.221],[-.242,1.257,s*.307],[-.217,1.029,s*.287],[-.181,.872,s*.143],[-.171,.818,0]],.044,leather,12,2,0,.22)
    tube([[-.11,1.53,s*.196],[-.073,1.37,s*.341],[-.043,1.19,s*.37],[-.014,1.01,s*.347]],.014,leather,8,2,0,.35)
    tube([[.0,1.017,s*.345],[-.052,.958,s*.343],[-.055,.90,s*.325],[.056,.90,s*.329],[.04,.962,s*.346],[.0,1.017,s*.345]],.007,brass,7,3,0)
u=np.linspace(0,1,48)
line=np.c_[.746*u-.398,1.412+.084*(2*u-1)**2+.012*np.cos(u*7),np.zeros_like(u)]
radius=.179*(1-(2*u-1)**12)**.465+.00032
tubes(line[None],radius,[.224,.112,.067],36,2,0,1.253)
for i in [0,1]:
    t=np.linspace(-1.,1.,31)
    arc=np.c_[(.248-.087*t*t) if i else (-.328+.042*t*t),1.638-.162*t*t,.217*t]
    tube(arc,.026,leather,10,2,0,.789,(1,0,0))
flush('bridle')

# Cluster fibres in locks along the crest and tail dock.
for style,count,steps in [('mane',1780,13),('tail',1610,18),('forelock',340,11)]:
    t=np.linspace(0,1,steps)[None]
    rand=lambda lo,hi:rng.uniform(lo,hi,(count,1))
    phase=rand(0,6.28)
    if style=='mane':
        a=rand(0,1); s=np.where(rand(0,1)<.78,1,-1)
        root=-1.042+.666*a
        height=CubicSpline([0,.16,.36,.58,.83,1],[2.019,1.993,1.90,1.768,1.63,1.565])(a)
        length=rand(.207,.425)*(.84+.13*np.sin(26*a)+.15*np.sin(4*a))
        px=root+.154*t+.019*np.sin(t*9+phase)*t
        py=height+.053*np.sin(np.pi*t*1.37)-t*t*length+.014*np.sin(7*t+phase)
        pz=s*(rand(-.018,.029)+(.121+.098*a)*np.sin(t*1.95)+t*rand(-.015,.048))+.009*np.sin(10*t+phase)
    elif style=='tail':
        width=rand(.01,.082)*np.cos(phase)
        px=1.012+.182*(1-np.exp(-6*t))+.058*t*t+width*(t+.54)+.014*np.sin(14*t+phase)
        py=1.438+.068*np.sin(phase)*np.sin(t*2)-rand(1.074,1.371)*t**1.29
        pz=np.sin(phase)*rand(.005,.095)*(.52+t)+.016*np.sin(12*t+phase)
    else:
        px=-1.042-.256*t+.01*np.cos(phase+11*t)
        py=2.0+rand(.046,.099)*np.sin(3.98*t)-.127*t**2
        pz=rand(-.043,.045)+t*rand(-.05,.045)+.009*np.sin(t*8+phase)
    radius=(1-t**2)*rand(.00079,.00239)+.000026
    shade=np.array([.108,.077,.061])[None,None,:]*rand(.604,1.5)[:,:,None]*(.872+.452*t[:,:,None])
    tubes(np.stack([px,py,pz],axis=-1),radius,shade,3,4,'tail' if style=='tail' else (3 if style=='forelock' else None))
flush('groom')
