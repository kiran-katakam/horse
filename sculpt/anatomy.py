"""Build Rowan's welded surface in metres. X runs from nose to tail.
Profiles are longitudinal or vertical cross-sections. Distances blend only locally.
Run from the checkout root, then run the Godot resource importer in this folder.
"""
from pathlib import Path
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter
from skimage.measure import marching_cubes
import fast_simplification as fs
import trimesh

TMP = Path('sculpt/build')
TMP.mkdir(exist_ok=True)
spacing=.004
origin=np.array([-1.76,-.07,-.46])
axes=[np.arange(a,b,spacing,dtype=np.float32) for a,b in zip(origin,[1.3,2.35,.461])]
field=np.full([len(a) for a in axes],.35,dtype=np.float32)

def region(lo,hi):
    dims=tuple(slice(*np.searchsorted(a,[l,h])) for a,l,h in zip(axes,lo,hi))
    return (field[dims],*np.ix_(*[a[s] for a,s in zip(axes,dims)]))

def merge(f,d,r=.02,cut=False):
    if cut:
        f*=-1
    f[:] = np.minimum(f,d)-.25/r*np.maximum(r-np.abs(f-d),0)**2
    if cut:
        f*=-1

def solid(center,radii,smooth,angle=0,cut=False,tilt=0):
    a,b,c=radii
    si,co=np.sin(angle),np.cos(angle)
    extent=np.array([abs(a*co)+abs(b*si),abs(a*si)+abs(b*co),c+abs(tilt)*a])+smooth+.014
    f,x,y,z=region(center-extent,center+extent)
    x=x-center[0]; y=y-center[1]; z=z-center[2]
    u=x*co+y*si
    v=y*co-x*si
    w=z-tilt*u
    d=(np.sqrt((u/a)**2+(v/b)**2+(w/c)**2)-1)*min(a,b,c)
    merge(f,d,smooth,cut)

def profile(t,u,v,rows,scale):
    table=np.array(rows)
    wave=PchipInterpolator(table[:,0],table[:,1:],axis=0)
    bounded=np.clip(t,table[0,0],table[-1,0])
    # Evaluate a single interpolating spline on a dense 1D table.
    stops=np.linspace(table[0,0],table[-1,0],1024)
    samples=wave(stops)
    lo,hi,w=[np.interp(bounded,stops,s).astype('f') for s in samples.T]
    r=np.maximum(.001,(hi-lo)*.5)
    w=np.maximum(.001,w)
    side=np.sqrt(((u-(lo+hi)*.5)/r)**2+(v/w)**2)
    return np.maximum((side-1)*np.minimum(scale,(r+w)*.5), np.abs(t-bounded)-.0001-np.minimum(t-table[0,0],table[-1,0]-t).clip(0))
def loft(rows,mid,dim,blend,scale):
    bounds=np.array(rows)
    limits=[(rows[0][0],rows[-1][0]),(bounds[:,1].min(),bounds[:,2].max()),(mid-bounds[:,3].max(),mid+bounds[:,3].max())]
    if dim==1: limits[0],limits[1]=limits[1],limits[0]
    lower,upper=np.array(limits).T
    f,x,y,z=region(lower-blend-.022,upper+blend+.022)
    merge(f,profile(y if dim else x,x if dim else y,z-mid,rows,scale),blend)

# Barrel, sternum, withers, loin and croup.
loft([(-.89,1.18,1.2,.01),(-.866,1.08,1.30,.13),(-.79,.982,1.42,.222),
    (-.61,.905,1.549,.285),(-.48,.88,1.625,.288),(-.36,.855,1.625,.288),
    (-.18,.833,1.557,.303),(.04,.827,1.519,.314),(.23,.861,1.53,.306),
    (.42,.926,1.563,.272),(.53,.956,1.581,.303),(.701,.935,1.608,.349),
    (.845,.955,1.588,.34),(.986,1.02,1.523,.254),(1.051,1.12,1.437,.157),
    (1.085,1.21,1.344,.071),(1.09,1.24,1.27,.01)],0,0,.01,.32)
# Arched neck. A pair of longitudinal muscle slips defines the jugular groove.
loft([(1.155,-.69,-.64,.02),(1.24,-.868,-.48,.167),(1.396,-.893,-.379,.222),
      (1.53,-.888,-.421,.203),(1.65,-.876,-.537,.165),(1.772,-.924,-.684,.13),
      (1.9,-1.011,-.804,.103),(1.996,-1.079,-.938,.073),(2.028,-1.059,-1.006,.027),
      (2.036,-1.045,-1.033,.008)],0,1,.101,.208)
for s in (-1,1):
    solid([-.797,1.563,s*.129],[.357,.071,.048],.068,2.08,tilt=-s*.095)
    solid([-.666,1.604,s*.144],[.303,.092,.052],.071,2.29,tilt=-s*.12)
    # Long scapular plane, triceps, and pectoral muscle.
    solid([-.611,1.289,s*.201],[.344,.171,.109],.079,1.081)
    solid([-.539,1.121,s*.22],[.252,.132,.107],.076,1.345)
    solid([-.728,1.128,s*.152],[.192,.136,.107],.063,2.11)
    solid([-.681,1.281,s*.267],[.196,.079,.044],.037,1.096)
    # Gluteal, hamstring and quadriceps contours.
    solid([.778,1.251,s*.193],[.338,.25,.183],.086,1.49)
    solid([.625,1.118,s*.209],[.314,.165,.131],.057,1.067)
    solid([.885,1.093,s*.183],[.325,.126,.132],.063,1.185)
    solid([.806,1.202,s*.306],[.232,.106,.052],.044,1.21)
    # Separate fore and hind profiles account for tendon relief and coronets.
    for leg in (0,1):
        z=s*(.166 if not leg else .174)
        h=.0 if not leg else 1.536
        x=-.607+h
        foot=x-.067
        shaft=[(.088,x-.112,x-.038,.041),(.123,x-.098,x+.002,.049),(.146,x-.076,x+.012,.045),
            (.186,x-.047,x+.049,.052),(.211,x-.041,x+.042,.046),
            (.254,x-.041,x+.021,.034),(.365,x-.045,x+.018,.032),
            (.44,x-.051,x+.022,.036)]
        if leg:
            shaft[5:]=[(.259,.886,.951,.036),(.39,.889,.956,.033),(.486,.883,.966,.041),
                (.546,.856,.987,.058),(.595,.827,.993,.056),(.657,.771,.951,.058),
                (.77,.626,.883,.074),(.876,.464,.857,.108),(1.012,.427,.921,.128),
                (1.159,.51,.954,.139),(1.28,.68,.808,.042)]
        else:
            shaft.extend([(.512,-.67,-.574,.05),(.561,-.667,-.568,.048),
                (.654,-.659,-.555,.049),(.792,-.665,-.506,.078),(.91,-.672,-.456,.1),
                (1.065,-.769,-.415,.135),(1.237,-.741,-.472,.114),(1.34,-.638,-.539,.041)])
        loft(shaft,z,1,.05,.072)
        solid([x+.013,.362,z],[.137,.017,.02],.008,1.582)
        solid([x+.028,.174,z],[.031,.021,.027],.012,1.05)
        loft([(.0,foot-.087,foot+.07,.069),(.016,foot-.088,foot+.071,.07),
              (.079,foot-.049,foot+.065,.058),(.101,foot-.041,foot+.052,.052),
              (.113,foot-.048,foot+.058,.056),(.134,foot-.027,foot+.074,.047),
              (.168,foot+.026,foot+.077,.029)],z,1,.012,.054)

# Face coordinates run from the poll to the upper lip.
def face(t,u,z):
    return np.array([-1.05-.64*t-.7684*u,1.965-.7684*t+.64*u,z])
f,x,y,z=region([-1.67,1.32,-.24],[-.72,2.22,.24])
t=(x+1.05)*(-.64)-(y-1.965)*.7684
u=(x+1.05)*(-.7684)+(y-1.965)*.64
merge(f,profile(t,u,z,[(-.078,-.02,.002,.02),(-.051,-.098,.054,.078),
    (.046,-.172,.109,.11),(.14,-.184,.129,.131),(.207,-.168,.127,.132),
    (.265,-.129,.125,.111),(.359,-.073,.114,.09),(.443,-.065,.109,.078),
    (.501,-.072,.117,.088),(.551,-.061,.106,.079),(.579,-.021,.087,.059),
    (.591,.02,.059,.023),(.594,.038,.047,.01)],.125),.039)
for s in (-1,1):
    solid(face(.137,-.086,s*.075),[.131,.11,.075],.036,-2.25)
    solid(face(.286,.024,s*.095),[.103,.035,.016],.027,-2.42,tilt=-s*.206)
    solid(face(.181,.071,s*.105),[.065,.042,.036],.023,-2.23)
    solid(face(.205,.066,s*.135),[.042,.024,.015],.007,.227,True)
    solid(face(.505,.072,s*.062),[.054,.038,.036],.014,1.27)
    solid(face(.514,.084,s*.087),[.033,.023,.027],.005,1.077,True)
    solid(face(.53,-.014,s*.071),[.071,.006,.026],.003,-2.31,True)
    # Hollow pinnae.
    loft([(1.968,-1.072,-.972,.031),(2.012,-1.078,-.99,.031),
          (2.087,-1.095,-1.006,.038),(2.14,-1.105,-1.046,.029),
          (2.186,-1.102,-1.096,.003)],s*.07,1,.012,.035)
    solid([-1.093,2.103,s*.067],[.081,.033,.024],.007,1.91,True)
solid(face(.523,-.038,0),[.066,.049,.067],.023,-2.34)
print('Extracting surface')
v,f,n,_=marching_cubes(field,0,allow_degenerate=False,gradient_direction='ascent')
del field
v=v*spacing+origin
v,f=fs.simplify(v,f,target_count=159000,agg=5)
mesh=trimesh.Trimesh(v,f,process=True)
if mesh.volume<0: mesh.invert()
trimesh.smoothing.filter_taubin(mesh,iterations=6)
v=mesh.vertices.copy()
x,y,z=v.T
def muscle(x0,y0,a,b,angle,strength):
    u=(x-x0)*np.cos(angle)+(y-y0)*np.sin(angle)
    w=(y-y0)*np.cos(angle)-(x-x0)*np.sin(angle)
    return strength*np.exp(-((u/a)**2+(w/b)**2))
shape=sum(muscle(*curve) for curve in [
    (-.46,1.29,.19,.033,1.23,-.021),(-.598,1.29,.19,.062,1.09,.019),
    (-.71,1.19,.134,.048,1.05,.012),(-.54,1.065,.165,.045,1.34,.015),
    (-.79,1.525,.18,.026,2.04,-.012),(-.75,1.58,.204,.064,2.09,.015),
    (-.692,1.6,.23,.017,2.3,-.01),(-.843,1.744,.131,.026,2.33,.01),
    (.525,1.13,.184,.064,1.12,.018),(.65,1.092,.148,.04,1.23,-.018),
    (.768,1.13,.171,.073,1.06,.021),(.88,1.18,.185,.028,1.186,-.019),
    (.605,1.395,.228,.053,.518,.015),(.952,1.217,.167,.048,1.37,.012),
    (.467,1.218,.17,.044,1.86,-.013),(.16,1.16,.353,.052,.203,-.008),
    (-.1,1.139,.346,.096,.3,.009),(-1.168,1.774,.08,.016,.817,-.01)])
z+=np.tanh(z*14)*shape
z*=.925+.075*np.clip((1.27-y)*3,0,1)
z+=np.sign(z)*np.maximum(0,y-2.012)*.203
mesh.vertices=v
print(len(mesh.vertices),mesh.volume,mesh.bounds)
np.savez(TMP/'surface.npz',v=mesh.vertices,n=mesh.vertex_normals,f=mesh.faces)
