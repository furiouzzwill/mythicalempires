"""Build creator coverage maps from the shipped warrior meshes. Requires NumPy, Pillow, SciPy."""
import json,struct,io
from pathlib import Path
import numpy as np
from PIL import Image
ROOT = Path(__file__).resolve().parent.parent

def read(s):
 p=ROOT / Path(f'assets/characters/good/valorian/valorian_{s}_warrior_v01.glb')
 with p.open('rb') as f:
  f.seek(12); n,_=struct.unpack('<II',f.read(8));g=json.loads(f.read(n));f.read(8);blob=f.read()
 def arr(i):
  a=g['accessors'][i];v=g['bufferViews'][a['bufferView']];c={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
  dt={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']]
  return np.frombuffer(blob,dt,a['count']*c,v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,c)
 m=g['meshes'][0]['primitives'][0];attrs=m['attributes']
 pos,uv=arr(attrs['POSITION']),arr(attrs['TEXCOORD_0'])
 tri=arr(m['indices']).reshape(-1,3)
 i=g['materials'][m['material']]['pbrMetallicRoughness']['baseColorTexture']['index']; i=g['textures'][i]['source']; v=g['bufferViews'][g['images'][i]['bufferView']];start=v.get('byteOffset',0)
 tex=np.array(Image.open(io.BytesIO(blob[start:start+v['byteLength']])).convert('RGB'))
 return pos,uv,tri,tex

N = 1024
def smooth(a,b,x):
 t=np.clip((x-a)/(b-a),0,1)
 return t*t*(3-2*t)

def segment(x, y, aa, bb, width):
 a=np.array(aa); b=np.array(bb); u=b-a
 w=np.clip(((x-a[0])*u[0] + (y-a[1])*u[1])/(u@u),0,1)
 dst=np.hypot(x-a[0]-w*u[0],y-a[1]-w*u[1])
 return (1-smooth(width*.32,width,dst)) * smooth(0,.14,w) * (1-smooth(.82,1,w))

out=ROOT / 'assets/characters/playtest/looks';out.mkdir(parents=True,exist_ok=True)
for sex in ('male','female'):
 p,uv,tr,tex=read(sex)
 # Pull geometry into UV space. Hands and head/neck only; leather and cloth
 # are not candidates for the cosmetic mask.
 surface=np.zeros((N,N,3),np.float32)
 nr=np.array(Image.fromarray(tex).resize((N,N),Image.Resampling.BILINEAR),dtype=float)
 for face in tr:
  wp=p[face]
  is_head=wp[:,1].max()>1.36 and np.abs(wp[:,0]).max()<.172
  is_hand=np.abs(wp[:,0]).min()>.29 and wp[:,1].min()>.98
  if not (is_head or is_hand):continue
  tri=uv[face]*N-.5
  lo=np.maximum(np.floor(tri.min(0)).astype(int),0)
  hi=np.minimum(np.ceil(tri.max(0)).astype(int),N-1)
  c=tri[1]-tri[0]; d=tri[2]-tri[0]; den=c[0]*d[1]-c[1]*d[0]
  if abs(den)<.001:continue
  yy,xx=np.mgrid[lo[1]:hi[1]+1,lo[0]:hi[0]+1]
  ax,ay=xx-tri[0,0],yy-tri[0,1]
  u=(ax*d[1]-ay*d[0])/den; v=(c[0]*ay-c[1]*ax)/den
  ok=(u>=-.030)&(v>=-.030)&(u+v<=1.030)
  if not ok.any():continue
  xyz=wp[0]+u[ok,None]*(wp[1]-wp[0])+v[ok,None]*(wp[2]-wp[0])
  x,y,z=xyz.T
  r,g,b=nr[yy[ok],xx[ok]].T
  warm=smooth(4,16,r-b)
  colored=smooth(6,16,r-g)*smooth(4,14,g-b)
  skin=colored*smooth(69,124,r)
  if is_head:
   front=smooth(.023,.077,z)
   # Hair color is isolated from the forehead using the original atlas tones.
   scalp=smooth(1.48,1.57,y)
   dark=1-smooth(93,138,r)
   hair=scalp*dark*warm
   # Real hair strands next to the ears remain eligible; eyes and eyebrows do not.
   midface=(1-smooth(.049,.087,abs(x)))*front
   eyebrow_limit=smooth(1.604 if sex=='male' else 1.600,1.639,y)
   hair*=1-midface*(1-eyebrow_limit)
   skin*=1-hair*.92
   skin*=smooth(1.365,1.408,y)
   cheek=segment(x,y,(.048,1.571),(.034,1.531),.0034)*smooth(.035,.064,z)*smooth(0.06,.33,skin)
  else:
   skin*=smooth(16,31,r-g)
   hair=cheek=np.zeros_like(x)
  color=np.stack([skin,hair,cheek],1)
  surface[yy[ok],xx[ok]]=np.maximum(surface[yy[ok],xx[ok]],color)
 # Pad UV islands by one texel so filtering does not show a dark fringe.
 from scipy.ndimage import maximum_filter
 surface=maximum_filter(surface,size=(3,3,1))
 Image.fromarray(np.uint8(np.clip(surface,0,1)*255),'RGB').save(out/f'{sex}_uv.png',optimize=True)
 print(sex,(surface>.18).sum((0,1)),(out/f'{sex}_uv.png').stat().st_size)
