"""Kevin | Blender 5.3 | blender -b --factory-startup -P make_kevin.py
No input files. Writes courses/models/kevin.glb. Set KEVIN_STILLS=1 for pictures as well,
and KEVIN_DRAFT=1 for quick lighting checks.
Concept art made with built-in imagegen. Prompt:
Stylized concept art. A single beautiful polished gouache character design painting for a funny 3D mini golf game. Ground-level widescreen hero shot of Kevin, a huge exhausted chubby middle-aged office worker snoring ON a meeting table. His spherical head is resting directly on one cheek on the golden tan tabletop, turned towards us, rolled dramatically 62 degrees sideways with crown towards picture right, lips towards picture left. BOTH eyes completely CLOSED. Round wide open funny snoring O with a plump coral lip rim, very dark interior, two little buck teeth and a pink tongue. Comically large warm rosy bulbous nose, round pink apple cheeks, a few freckles, under eye bags, big expressive dark eyebrows, little ears, double chin, messy chestnut brown hair swept in chunky sculpted tufts with a wayward cowlick. He looks very lovable, ridiculously dead asleep, a little glossy droplet of drool. Huge pale powder-blue shirted torso behind, white collar, loosened red striped tie, two long sleeved arms sprawled on either side across desk, white button cuffs, chunky wristwatch, floppy relaxed chubby hands, one arm reaches far ahead towards camera. A tiny white golf ball near his mouth for scale. Clean chunky smooth collectible vinyl toy shapes, simple flat solid colors and soft luminous shadows, a touch of painterly edge work, beautifully art directed cartoon comedy, expressive silhouette. Warm sunlight, muted teal office background, uncluttered. Close-in on the sideways face framed by arms. No text, no letters, no watermark.
"""
import bpy, os, json, struct, math
from math import pi, sin, cos, exp, sqrt, radians, atan2
from mathutils import Vector as V
from pathlib import Path

ROOT = Path(__file__).resolve().parent
MODELS = ROOT.parents[1]/'courses'/'models'
draft = bool(os.getenv('KEVIN_DRAFT'))
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
TAU = pi*2
X,Y,Z = V((1,0,0)),V((0,1,0)),V((0,0,1))
# Design space is a portrait seen from the ball. Right, up, towards camera.
# glTF looks down -Z, so the viewer standing there sees +X on their left.
def blender(p):
    return V((-p[0],p[2],p[1]))

def linear(h):
    return tuple(((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in (0,2,4))

palette = {}
def paint(name,h,r=.49):
    m=bpy.data.materials.new(name)
    m.use_nodes=True
    m.diffuse_color=(*linear(h),1)
    m.roughness=r
    bsdf=m.node_tree.nodes.get('Principled BSDF')
    bsdf.inputs['Base Color'].default_value=m.diffuse_color
    bsdf.inputs['Roughness'].default_value=r
    palette[name]=m
for line in """
peach FFAE76
lid FFA062
bag DF7853
flush FF906D
blush FF9F70
freckle CB5C37
nose F87250 .34
nostril 953B2B
ear E56B47
lip F05D48 .32
vermillion BC3D32
plum 360F23
throat 200D1A
tongue FF5963 .34
cream FFF0CF
shine FFB596 .28
brow 502214
lash 421B1C
brown 662D18
toffee 813C1D
light 9E5027
blue 93C3FA
azure 719EE1
seam 5684C6
white FAF6E9
ice C9DBF5
tie CD2636
stripe FFB958
leather 633028
navy 19304A
gold EDA338 .27
nail FFC093
water 7DDEEC .20
foam F5FFFF
""".strip().splitlines():
    k,h,*r=line.split()
    paint(k,h,float(r[0]) if r else .49)

def sp(x,p):
    return math.copysign(abs(x)**p,x)
def unit(x):
    return V(x).normalized()
def gaussian(x):
    return exp(-x*x)
def softmax(a,b,r):
    return max(a,b)+max(0,r-abs(a-b))**2/(4*r)

class Part:
    def __init__(self,name,origin=(0,0,0)):
        self.name=name
        self.origin=V(origin)
        self.v=[]; self.f=[]; self.m=[]
    def loft(self,rows,col,caps=True):
        # Each oriented cross section runs CCW viewed from the next one.
        def face(ids,mat):
            self.f.append(ids); self.m.append(mat)
        N=len(rows[0]); start=len(self.v)
        for j,row in enumerate(rows):
            self.v.extend(row)
            if not j: continue
            b=start+N*j
            for i in range(N):
                a=b+i; c=b+(i+1)%N
                face((a-N,c-N,c,a),col if isinstance(col,str) else col[j-1])
        if caps:
            face(tuple(reversed(range(start,start+N))),col if isinstance(col,str) else col[0])
            face(tuple(range(b,b+N)),col if isinstance(col,str) else col[-1])
    def finish(self):
        verts=[]
        for v in self.v:
            p=V(v)
            if self.name=='Mouth':
                # Project the upper lip beyond the tip of the nose at 2x.
                p.z+=softmax(0,p.y+1.55,.26)*.595
                n=V((sin(radians(62)),-cos(radians(62)),0))
                p-=n*softmax((p-self.origin).dot(n)-1.006,0,.048)
            if self.name=='Head':
                # A soft, squashed contact patch at the sleeping temple.
                n=V((sin(radians(62)),-cos(radians(62)),0))
                p-=n*softmax(p.dot(n)-2.745,0,.23)
                if p.length>3.88:
                    p.length-=softmax(p.length-3.995,0,.115)
            elif self.name.startswith('Arm'):
                p.y=softmax(.005,p.y,.21)
            elif self.name=='Back':
                # Keep the lower chest behind the edge even on inhalation.
                t=max(0,min(1,(7.65+p.z)/.65))
                p.y+=(softmax(.17,p.y,.16)-p.y)*t
            verts.append(blender(p-self.origin))
        mesh=bpy.data.meshes.new(self.name)
        mesh.from_pydata(verts,[],self.f)
        slots=list(dict.fromkeys(self.m))
        for k in slots: mesh.materials.append(palette[k])
        for f,m in zip(mesh.polygons,self.m):
            f.material_index=slots.index(m)
            f.use_smooth=True
        mesh.update()
        obj=bpy.data.objects.new(self.name,mesh)
        scene.collection.objects.link(obj)
        obj.location=blender(self.origin)
        if self.name!='Golf ball': print(self.name,sum(len(f)-2 for f in self.f),'triangles')
        return obj

def angles(n):
    return [TAU*i/n for i in range(n)]
def oval(c,r,col,n=16,m=10,axes=(X,Y,Z),power=1):
    a,b,d=[u*w for u,w in zip(axes,r)]
    rows=[]
    for j in range(m):
        t=pi*((j+.25)/(m-.5)-.5)
        rows.append([V(c)+d*sp(sin(t),power)+(a*sp(cos(s),power)+b*sp(sin(s),power))*sp(cos(t),power) for s in angles(n)])
    P.loft(rows,col)

def spline(keys,sub):
    pts=[list(k) for k in keys]
    result=[]
    for i in range(len(pts)-1):
        for j in range(sub):
            t=j/sub
            result.append([b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(-a+3*b-3*c+d)))
                           for a,b,c,d in zip(pts[max(0,i-1)],pts[i],pts[i+1],pts[min(i+2,len(pts)-1)])])
    return result+[pts[-1]]

def stroke(keys,col,n=9,sub=2,ref=Z,power=1):
    # Swept elliptical sections with independent width and relief.
    pts=spline(keys,sub)
    rows=[]
    for i,p in enumerate(pts):
        tangent=unit(V(pts[min(len(pts)-1,i+1)][:3])-V(pts[max(0,i-1)][:3]))
        u=unit(ref.cross(tangent)); w=tangent.cross(u)
        rows.append([V(p[:3])+u*max(.003,p[3])*sp(cos(s),power)+w*max(.003,p[-1])*sp(sin(s),power) for s in angles(n)])
    P.loft(rows,col)

head=P=Part('Head')
def skin(x,y):
    # Cheekbones, jowls, central muzzle, recessed sockets and chin.
    a=abs(x)
    return ( .36*gaussian((a-1.55)/.72)*gaussian((y+.64)/.71)
            +.31*gaussian(x/1.7)*gaussian((y+1.38)/.82)
            +.88*gaussian(x/.99)*gaussian((y+2.31)/.46)
            -.09*gaussian((a-1)/.65)*gaussian((y-.53)/.47))
def face(x,y):
    return sqrt(max(.001,2.8**2-x*x-y*y))+skin(x,y)
rows=[]
for j in range(35):
    t=pi*((j+.23)/34.46-.5)
    row=[]
    for s in angles(56):
        x,y,z=2.8*cos(t)*sin(s),2.8*sin(t),2.8*cos(t)*cos(s)
        y-=.18*gaussian(x/1.11)*gaussian((y+2.6)/.44)*max(0,min(1,z))
        row.append((x,y,z+skin(x,y)*min(1,max(0,z/1.25)**2)))
    rows.append(row)
P.loft(rows,'peach')
for side in [-1,1]:
    # Blushing cheeks with a constellation of freckles.
    def blush(x,y):
        r=((abs(x)-1.62)/.60)**2+((y+.67)/.50)**2
        return face(x,y)+.085-.056*r
    rows=[]
    for r,drop in [(1.09,.15),(1.02,.002),(.87,0),(.69,0),(.4,0),(.11,0),(.001,0)]:
        ring=[]
        for s in angles(32):
            x=side*1.62+.60*r*cos(s); y=-.67+.50*r*sin(s)+.09*side*r*cos(s)
            ring.append((x,y,blush(x,y)-drop))
        rows.append(ring)
    P.loft(rows,['peach','blush','flush','flush','flush','flush'],False)
    for dx,dy,r in [(-.23,.07,.056),(-.03,.19,.046),(.18,.12,.066),(.06,-.065,.045),(.30,-.095,.036)]:
        rows=[]
        for f,dep in [(1.12,-.038),(1,.017),(.73,.021),(.02,.022)]:
            row=[]
            for s in angles(10):
                x=side*(1.62+dx)+r*f*cos(s); y=dy-.67+r*f*sin(s)
                row.append((x,y,blush(x,y)+dep))
            rows.append(row)
        P.loft(rows,'freckle',False)
    # Ear with rolled helix and recessed concha.
    u=unit((.79,0,-side*.61)); w=u.cross(Y)
    c=V((side*2.77,-.045 if side==1 else -.22,.50))
    P.loft([[c+u*(.57*r*cos(s)*(1+.16*sin(s)))+Y*(.73*r*sin(s))+w*d
             for s in angles(20)] for r,d in [(.18,-.31),(.66,-.25),(.95,-.10),(1,.10),(.88,.27),(.67,.34),(.53,.29),(.4,.16),(.12,.115)]],
           ['peach']*4+['flush']*2+['ear']*2)
    oval(c+w*.25-u*.19*side-Y*.15,(.17,.22,.11),'flush',12,7,(u,Y,w))
    # Upper and lower lids share a curved seam. A second roll sits underneath.
    def eye(u,v,depth):
        x=side*(1.025+u); y=.48+v-.11*u
        return (x,y,face(x,y)+depth)
    for upper in [True,False]:
        rows=[]
        for j in range(17):
            a=(j-8)/8*.998
            f=sqrt(1-a*a)
            ring=[]
            for s in angles(14):
                v=(-.11+.16*a*a)+f*((.24 if upper else -.16)+(.313 if upper else .205)*cos(s))
                d=-.012+f*(.075+(.27 if upper else .22)*sin(s))
                ring.append(eye(side*a*.737,v,d))
            rows.append(ring)
        P.loft(rows,'lid' if upper else 'bag')
    stroke([(*eye(a*.74,-.11+.16*a*a,.018+.283*sqrt(1-a*a)),r)
            for a,r in [(-1,.014),(-.8,.05),(-.42,.069),(0,.076),(.44,.07),(.81,.056),(1,.017)]],'lash',10)
    stroke([(*eye(a,v,d),r,r*.67) for a,v,d,r in [
        (-.49,-.32,.012,.01),(-.26,-.48,.042,.067),(.12,-.515,.036,.072),(.43,-.40,.025,.04),(.56,-.26,.01,.009)]],'bag',8)
    brow=[]
    for a,v,r in [(-.72,1.32,.032),(-.63,1.38,.18),(-.4,1.43,.224),(-.04,1.46,.197),(.31,1.37,.151),(.63,1.17,.08),(.76,1.015,.009)]:
        x=side*(1+a); y=v+(-.048 if side==-1 else -.065)+side*a*.105
        brow.append((x,y,face(x,y)+.144,r,r*.74))
    stroke(brow,'brow',12,3)
# The nose widens below the bridge and curls under.
P.loft([[(rx*cos(s),y,z-rz*sin(s)) for s in angles(28)] for y,z,rx,rz in [
    (-.797,3.13,.085,.11),(-.74,3.16,.35,.37),(-.60,3.17,.605,.58),(-.39,3.18,.764,.71),
    (-.12,3.16,.80,.777),(.12,3.10,.735,.765),(.33,3.03,.59,.65),(.52,2.91,.393,.48),
    (.83,2.67,.265,.31),(1.14,2.49,.23,.18),(1.32,2.31,.09,.1)]],
    ['nose']*7+['lid']*3)
for s in [-1,1]:
    oval((s*.41,-.605,3.576),(.122,.067,.037),'nostril',12,6,(X,unit((0,1,1)),unit((0,-1,1))))
oval((-.27,.13,3.835),(.138,.066,.032),'shine',12,6,(unit((1,.28,.29)),unit((-.18,1,-.36)),unit((-.38,.22,1))))

# Hairline wraps around to the nape. Locks are solid curved wedges.
rows=[]
for j in range(13):
    row=[]
    for s in angles(40):
        t0=-.49+1.29*((1+cos(s))/2)**2.6+.03*sin(s*4)
        t=t0+(pi*.5-t0)*j/12.1
        r=[2.74,2.935,2.99][min(j,2)]
        row.append((r*cos(t)*sin(s),r*sin(t),r*cos(t)*cos(s)))
    rows.append(row)
P.loft(rows,'brown')
def lock(keys,col='toffee',accent=False):
    stroke(keys,col,12,3)
    if accent:
        path=[]
        samples=spline(keys,3)
        for j,p in enumerate(samples[1:-1],1):
            axis=unit(V(samples[j+1][:3])-V(samples[j-1][:3]))
            u=unit(Z.cross(axis)); w=axis.cross(u)
            path.append((*(V(p[:3])+w*p[4]*.96+u*p[3]*.22),.086*p[3],.055*p[3]))
        stroke(path,'light',6,1)
for side in [-1,1]:
    lock([(side*x,y,z,w,d) for x,y,z,w,d in [(1.04,2.14,1.01,.32,.41),(1.87,1.78,1.33,.59,.55),(2.31,1.14,1.27,.45,.43),(2.52,.47,1,.27,.29),(2.58,-.18,.95,.028,.03)]],'brown')
    lock([(side*x,y,z,w,d) for x,y,z,w,d in [(1.31,2.17,.94,.25,.43),(2.14,1.98,1,.47,.59),(2.51,1.42,.98,.38,.48),(2.82,.97,.82,.24,.26),(3.14,1.03,.78,.012,.01)]],'toffee',True)
    lock([(side*x,y,z,w,d) for x,y,z,w,d in [(1.35,2.24,.37,.28,.36),(2.21,1.84,.04,.46,.58),(2.81,1.57,-.11,.27,.44),(3.05,1.27,-.16,.01,.03)]],'brown')
lock([(-1.95,1.32,1.12,.16,.24),(-1.63,2.24,1.30,.56,.53),(-.79,2.71,1.02,.65,.68),(.21,2.6,.98,.50,.69),(.91,2.4,.75,.21,.41)],'brown')
lock([(.55,2.21,1.41,.32,.3),(1.24,2.41,1.36,.56,.53),(1.97,2.09,1.34,.43,.47),(2.42,1.64,1.06,.185,.29),(2.79,1.66,1,.012,.01)],'toffee',True)
lock([(-1.87,1.35,1.80,.012,.01),(-1.77,2.09,1.75,.29,.39),(-1.22,2.52,1.65,.51,.58),(-.43,2.63,1.61,.45,.56),(.22,2.36,1.59,.26,.39)],'toffee',True)
lock([(1.17,2.25,1.11,.33,.35),(.53,2.57,1.68,.63,.56),(-.22,2.45,1.99,.685,.61),(-.43,2.13,2.29,.42,.46),(-.24,1.79,2.55,.204,.23),(.19,1.476,2.64,.008,.02)],'toffee',True)
lock([(.27,2.58,1.61,.16,.38),(.91,2.47,1.77,.47,.48),(1.32,2.12,1.92,.37,.41),(1.32,1.69,2.16,.21,.24),(1.14,1.46,2.25,.015,.013)],'brown',True)
lock([(.35,2.62,1.50,.25,.27),(.58,3.01,1.45,.214,.23),(.27,3.49,1.53,.144,.14),(-.30,3.64,1.54,.08,.084),(-.85,3.50,1.62,.009,.012)],'toffee')
lock([(.47,2.61,1.32,.21,.23),(.89,3.19,1.39,.13,.16),(1.28,3.31,1.41,.08,.09),(1.69,3.11,1.52,.008,.01)],'brown')

mouth=P=Part('Mouth',(0,-1.55,2.65))
M=mouth.origin
# Annular section returns inward to a recessed throat. The forward tilt
# keeps an uninterrupted dark aperture through the entire scale interval.
rings=[(.635,-.465,.06),(.88,-.26,.14),(1,-.051,.257),(.99,.17,.158),(.944,.323,.11),
       (.85,.408,.086),(.767,.40,.086),(.70,.338,.10),(.67,.255,.127),(.61,.215,.145),(.4,.205,.15),(.08,.196,.155)]
P.loft([[M+V((.936*r*cos(a),.985*r*sin(a),d+tilt*r*sin(a))) for a in angles(36)] for r,d,tilt in rings],
       ['peach','flush','lip','lip','lip','lip','lip','vermillion','plum','throat','throat'])
for side in (-1,1):
    a=-side*.08
    oval(M+V((side*.16,.554,.433)),(.152,.16,.072),'cream',14,9,(X*cos(a)+Y*sin(a),Y*cos(a)-X*sin(a),Z),.41)
    oval(M+V((side*.129,-.478,.221)),(.30,.189,.091),'tongue',16,9)
stroke([(*(M+V((.807*cos(t),.852*sin(t),.414+.074*sin(t)))),r) for t,r in [(4.1,.007),(4.25,.038),(4.49,.033),(4.62,.004)]],'shine',7)
# A small bead of spit travels with the vibrating lip.
stroke([(*(M+V((x,y,z))),w,d) for x,y,z,w,d in [
    (.587,-.467,.31,.097,.073),(.667,-.53,.36,.085,.068),(.736,-.56,.38,.046,.05),
    (.812,-.568,.392,.084,.079),(.844,-.58,.407,.056,.05),(.869,-.59,.415,.009,.01)]],'water',10)
oval(M+V((.802,-.544,.464)),(.03,.026,.018),'foam',8,5)

back=P=Part('Back',(0,2,-12.5))
body=[(-4.6,1.2,1.7),(-3.8,5.6,4.5),(-2.0,8.4,4.84),(-.35,9.53,4.87),(.205,9.74,4.9),(.23,9.76,5.53),(.64,9.86,6.46),(1.2,9.97,7.46),(2.1,10,7.96),(3.2,9.82,7.97),(4.5,9.35,7.7),(5.85,8.36,6.83),(6.95,6.93,5.62),(7.89,5.14,4.27),(8.54,3.27,2.73),(8.78,1.34,1.1)]
P.loft([[(rx*sin(a),y,-12.5+rz*cos(a)) for a in angles(40)] for y,rx,rz in body],'blue')
# Rolled collar around the open neckline, with a pair of starched points.
oval((0,7.06,-8.05),(2.46,1.12,2.16),'blue',26,13)
for side in [-1,1]:
    def mirror(data):
        return [(side*x,y,z,w,d) for x,y,z,w,d in data]
    stroke(mirror([(2,8,-10.52,.58,.38),(2.63,7.83,-8.6,.89,.54),(2.62,7.39,-7.12,1.02,.49),(2.20,6.94,-6.12,1.19,.34),(1.89,6.35,-5.55,.97,.29),(1.64,5.17,-4.84,.045,.065)]),'white',12,3,unit((0,.75,1)),.45)
    stroke(mirror([(.06,6.17,-5.58,.16,.11),(1.15,6.61,-5.74,.33,.16),(2.12,7.19,-6.68,.40,.2),(2.59,7.38,-7.83,.31,.19)]),'tie',8,2,Y)
# Tie with diagonal woven stripes made of geometry. Follow shirt onto desk.
tiepath=[(0,6.04,-5.15,.42),(0,5.09,-4.56,.52),(-.22,3.87,-4.10,.60),(-.36,2.31,-4.1,.67),(-.71,1.05,-4,.74),(-1.36,.24,-3.65,.79),(-2.15,.166,-2.58,.82),(-2.49,.152,-1.19,.84),(-2.92,.151,-.15,.86),(-3.06,.151,.19,.82),(-3.28,.15,1.02,.02)]
pts=spline(tiepath,4)
def tierow(t,angle):
    j=max(0,min(len(pts)-2,int(t)))
    c=V(pts[j]).lerp(V(pts[j+1]),t-j)
    u=unit(V(pts[j+1][:3])-V(pts[j][:3]))
    out=unit(V((0,u.z,-u.y)))
    across=out.cross(u)
    return V(c[:3])+across*sp(cos(angle),.46)*c[3]+out*.142*sp(sin(angle),.55)
ts=sorted([0,40,38,37,36]+[v for j in range(2,36,5) for v in [j,j+.86,j+2.55,j+3.6]])
ts=[v for v in ts if v<36 or v in (36,37,38,40)]
P.loft([[tierow(t+1.07*sp(cos(a),.46)*min(1,t/2,max(0,36-t)),a) for a in angles(12)] for t in ts],
       ['stripe' if (t-2)%5==0 and t<36 else 'tie' for t in ts[:-1]])
stroke([(0,5.33,-4.77,.34,.26),(0,5.62,-4.78,.64,.43),(.03,6.09,-4.95,.88,.56),(.08,6.43,-5.19,.79,.51),(.09,6.57,-5.32,.56,.34)],'tie',16,3,Z,.61)
stroke([(-.8,5.84,-4.82,.045),(-.58,5.94,-4.48,.082),(0,6.08,-4.38,.091),(.64,6.25,-4.551,.082),(.885,6.31,-4.92,.03)],'stripe',8)
# Two one-piece shirt sleeves with compressed folds. Local limb axes are
# lateral, vertical and distal, with the wrist as station zero.
for side in [-1,1]:
    if side==-1:
        right=P=Part('ArmRight')
        shoulder,elbow,wrist=V((-8,1.4,-9)),V((-7,1.3,-1.5)),V((-5.2,1.2,4.5))
    else:
        left=P=Part('ArmLeft')
        shoulder,elbow,wrist=V((8,1.4,-9)),V((8.6,1.3,2.6)),V((7.5,1.15,16.8))
    D=unit(wrist-elbow); A=unit(Y.cross(D)); B=D.cross(A)
    def local(x,y,t):
        return wrist+x*A+y*B+t*D
    def detail(p,r,col,n=12,m=7,power=1):
        oval(local(*p),r,col,n,m,(A,B,D),power)
    def band(data,color,n=24):
        P.loft([[local(w*cos(a),w*sin(a),t) for a in angles(n)] for t,w in data],color)
    rows=[]
    sections=[(shoulder-D*1.13,.55,0),(shoulder-D*.81,1.38,0),(shoulder,1.77,0),
              (shoulder.lerp(elbow,.33),1.78,.06),(shoulder.lerp(elbow,.69),1.64,0),
              (elbow-D*1.03,1.59,.14),(elbow-D*.78,1.68,.18),(elbow-D*.38,1.75,.17),
              (elbow,1.70,.10),(elbow+D*.29,1.54,0),(elbow+D*.48,1.57,-.07),
              (elbow+D*.75,1.64,-.14),(elbow+D*1.09,1.58,-.1),(elbow+D*1.48,1.51,-.08),
              (wrist-D*3.56,1.46,0),(wrist-D*2.89,1.41,.10),(wrist-D*2.55,1.53,.15),
              (wrist-D*2.22,1.58,.17),(wrist-D*1.94,1.53,.12),(wrist-D*1.71,1.36,.04),(wrist-D*1.45,1.24,0)]
    for p,r,bias in sections:
        rows.append([p+r*(A*cos(a)+B*sin(a)*.96)+D*(bias*sin(a*2+.5)) for a in angles(24)])
    P.loft(rows,'blue')
    band([(-1.86,1.24),(-1.805,1.42),(-1.71,1.46),(-1.62,1.46),(-1.54,1.44),(-.66,1.361),(-.60,1.36),(-.48,1.33),(-.432,1.25),(-.45,1.04)],
         ['ice','ice','white','ice','white','ice','white','white','ice'])
    normal=unit(A*(-side*.87)+B*.5)
    lateral=B*.87+side*.5*A
    button=local(0,0,-1.06)+normal*1.405
    oval(button,(.226,.226,.091),'gold',14,7,(lateral,D*(-side),normal))
    for i in [-1,1]:
        oval(button+normal*.087+D*i*.072,(.032,.032,.029),'leather',7,4)
    # Palm and knuckles, with each fingertip coming to rest on the tabletop.
    detail((0,-.21,.24),(1.03,.90,1.46),'peach',20,11)
    detail((0,-.45,1.03),(1.174,.739,1.08),'peach',20,10,.83)
    for i,(x,l,r) in enumerate([(-.737,1.29,.297),(-.24,1.42,.309),(.277,1.265,.294),(.738,.956,.249)]):
        rows=[]
        # Station, height, radius. Round off the distal joint with a small
        # nail of contrasting vinyl inset directly into the top surface.
        for station,(f,y,w) in enumerate([(0,-.31,.89),(.24,-.324,1.08),(.46,-.43,1.097),(.63,-.59,1.06),
                      (.75,-.765,1.02),(.828,-.885,1.0),(.896,-.96,.96),
                      (.962,-1.012,.847),(1.02,-1.044,.666),(1.07,-1.049,.42),
                      (1.094,-1.047,.19),(1.10,-1.045,.047)]):
            row=[]
            for k,a in enumerate(angles(16)):
                # Round the outline of the nail by drawing the corners in.
                if 6<=station<=10 and 2<=k<=6:
                    a=pi/2+(a-pi/2)*[.47,.72,.78,.72,.47][station-6]
                fall=.086 if i==3 else .047
                centre=local(side*x*(1+.48*f),y-fall*f,1.19+l*f)
                row.append(centre+(A*cos(a)+B*sin(a))*r*w)
            rows.append(row)
        base=len(P.m)
        P.loft(rows,'peach')
        for j in (6,7,8,9):
            for a in range(2,6):
                P.m[base+j*16+a]='nail'
    stroke([(*local(-side*x,y,t),r) for x,y,t,r in [
        (.53,-.36,.27,.32),(.93,-.53,.77,.456),(1.28,-.71,1.13,.389),
        (1.45,-1.035,1.46,.324),(1.414,-1.10,1.70,.221),(1.36,-1.11,1.776,.035)]],'peach',12,2,B)
    detail((-side*1.433,-.781,1.54),(.137,.044,.137),'nail',12,6,.68)
    if side==-1:
        band([(-.455,1.003),(-.37,1.114),(.172,1.105),(.246,1.039)],'leather')
        U=unit(A*.54+B*.69+D*.48)
        H=unit(B.cross(U)); J=U.cross(H)
        center=local(.62,.80,-.047)
        def dial(x,y,h,r,col,n=20):
            oval(center+H*x+J*y+U*h,r,col,n,6,(H,J,U),.91)
        dial(0,0,0,(.71,.71,.191),'navy',26)
        dial(0,0,.137,(.64,.64,.111),'gold',28)
        dial(0,0,.224,(.553,.553,.042),'cream',26)
        for i in range(12):
            a=TAU*i/12
            dial(.45*sin(a),.45*cos(a),.268,(.032,.032,.018),'navy',6)
        for a,l in [(-1.04,.244),(.83,.414)]:
            stroke([(*(center+U*.284+(H*sin(a)+J*cos(a))*q),.034) for q in [-.06,l]],'navy',7,1,U)
        dial(0,0,.31,(.062,.062,.038),'tie',9)

h,m,b,r,l=[part.finish() for part in (head,mouth,back,right,left)]
m.parent=h
# Asleep, he bends forward at the chest until his collar is down behind his head.
# kevin.gd turns this off as he sits up.
def slump(p):
    t=max(0,min(1,(p.y-1.3)/4.7))
    a=radians(62)*t*t*(3-2*t)
    y,z=p.y-2.5,p.z+8.5
    q=V((p.x,2.5+y*cos(a)-z*sin(a),-8.5+z*cos(a)+y*sin(a)))
    if a: q.y=softmax(.17,q.y,.16)
    return q
b.shape_key_add(name='Basis')
key=b.shape_key_add(name='Slump')
for point in key.data:
    # From Blender's axes to the design's, and back.
    q=point.co+b.location
    point.co=blender(slump(V((-q.x,q.z,q.y))))-b.location
bpy.context.view_layer.update()
file=MODELS/'kevin.glb'
bpy.ops.export_scene.gltf(filepath=str(file),export_format='GLB',export_yup=True,
    export_animations=False,export_texcoords=False,export_cameras=False,export_lights=False)
binary=file.read_bytes()
doc=json.loads(binary[20:20+struct.unpack_from('<I',binary,12)[0]])
count=sum(doc['accessors'][p['indices']]['count']//3 for mesh in doc['meshes'] for p in mesh['primitives'])
print('GLB',count,doc['nodes'],flush=True)
# Test the binary, including actual converted positions used by the game.
nodes=doc['nodes']
parts={n['name']:n for n in nodes}
assert count<=40000 and not doc.get('textures')
assert {nodes[i]['name'] for i in doc['scenes'][0]['nodes']}=={'Head','ArmRight','ArmLeft','Back'}
assert parts['Head']['children']==[nodes.index(parts['Mouth'])]
assert len(nodes)==5
def positions(node):
    start=28+struct.unpack_from('<I',binary,12)[0]
    for prim in doc['meshes'][node['mesh']]['primitives']:
        a=doc['accessors'][prim['attributes']['POSITION']]
        v=doc['bufferViews'][a['bufferView']]
        offset=start+v.get('byteOffset',0)+a.get('byteOffset',0)
        for i in range(a['count']):
            yield V(struct.unpack_from('<fff',binary,offset+i*v.get('byteStride',12)))
for name,node in parts.items():
    assert 'rotation' not in node and 'scale' not in node and 'matrix' not in node
    pivot=V(node.get('translation',(0,0,0)))
    assert (pivot-{'Back':V((0,2,12.5)),'Mouth':V((0,-1.55,-2.65))}.get(name,V((0,0,0)))).length<1e-5
    points=list(positions(node))
    for scale in {'Back':[1,1.09],'Mouth':[1,1.5,2]}.get(name,[1]):
        worldpoints=[pivot+p*scale for p in points]
        if name in ('Head','Mouth'):
            minimum=min(2.75+p.x*sin(radians(62))+p.y*cos(radians(62)) for p in worldpoints)
            print('Radius',name,scale,max(p.length for p in worldpoints))
        else:
            minimum=min(p.y for p in worldpoints if p.z<7)
        print('Clearance',name,scale,minimum,flush=True)
        assert minimum>=0, (name,scale,minimum)
        if name=='Head': assert max(p.length for p in worldpoints)<=4
        if name=='Back':
            # No triangle may straddle the corner under the front edge.
            for f in b.data.polygons:
                corners=[b.location+b.data.vertices[i].co*scale for i in f.vertices]
                assert min(v.z for v in corners)>=0 or max(v.y for v in corners)<=-7

if not (draft or os.getenv('KEVIN_STILLS') or os.getenv('KEVIN_TEST')):
    raise SystemExit
# Render set only. Nothing below is exported with Kevin.
scene.render.engine='CYCLES'
scene.cycles.samples=4 if draft else 24
scene.cycles.use_denoising=True
scene.view_settings.exposure=-.78
scene.cycles.max_bounces=4
scene.cycles.diffuse_bounces=2
scene.render.resolution_x=900 if draft else 1600
scene.render.resolution_y=540 if draft else 960
scene.render.resolution_percentage=100
scene.render.image_settings.file_format='PNG'
scene.view_settings.view_transform='Khronos PBR Neutral'
world=scene.world=bpy.data.worlds.new('Morning')
world.use_nodes=True
bg=world.node_tree.nodes.get('Background')
bg.inputs[0].default_value=(.58,.74,1,1)
bg.inputs[1].default_value=.53
def lamp(name,pos,target,size,energy,color):
    light=bpy.data.lights.new(name,'AREA')
    light.energy=energy
    light.shape='DISK'; light.size=size; light.color=color
    obj=bpy.data.objects.new(name,light)
    scene.collection.objects.link(obj)
    obj.location=blender(pos)
    obj.rotation_euler=(blender(target)-obj.location).to_track_quat('-Z','Y').to_euler()
    return obj
lamp('Window',(-9,16,11),(0,2,0),10,5100,(1,.835,.675))
lamp('Bounce',(9,8,14),(0,4,-3),12,2400,(.75,.88,1))
lamp('Sun',(5,16,-11),(0,4,-2),8,6200,(1,.84,.63))
lamp('Fill',(-14,13,-9),(0,6,-6),8,3100,(.60,.83,1))
def cube(pos,r,mat):
    bpy.ops.mesh.primitive_cube_add(size=2,location=blender(pos))
    o=bpy.context.object
    o.scale=(r[0],r[2],r[1]);o.data.materials.append(palette[mat])
paint('oak','D68F4D',.39)
paint('wall','56969B')
paint('trim','3A7885')
paint('window','FFE4A4')
cube((0,-.53,20),(70,.53,27),'oak')
cube((0,8,-27),(100,60,.4),'wall')
for x in range(-55,56,8):
    cube((x,8,-26.5),(.12,50,.14),'trim')
for x in [-24,-16]:
    for y in (5,16,27):
        cube((x,y,-26.2),(3.8,5.34,.14),'window')
# A dimpled scale reference, built only for the stills.
import bmesh
bm=bmesh.new()
bmesh.ops.create_icosphere(bm,subdivisions=3,radius=1)
P=Part('Golf ball')
for v in bm.verts:
    axis=v.co.normalized()
    u=unit((X if abs(axis.x)<.8 else Z).cross(axis))
    w=axis.cross(u)
    corners=[unit(sum((k.co for k in f.verts),V())) for f in v.link_faces]
    corners.sort(key=lambda p:atan2(w.dot(p),u.dot(p)))
    edge=[]
    for i,p in enumerate(corners):
        edge.extend((p,unit(p+corners[(i+1)%len(corners)])))
    rows=[edge]
    for rad,z in [(.121,1),(.105,1.002),(.076,.988),(.04,.98)]:
        rows.append([unit(axis+unit(p-axis*axis.dot(p))*rad)*z for p in edge])
    P.loft([[V((-.32,.352,4.89))+.352*p for p in ring] for ring in rows],'foam',False)
    P.f.append(tuple(range(len(P.v)-len(edge),len(P.v))));P.m.append('foam')
bm.free()
P.finish()
cam=bpy.data.cameras.new('Ball')
camera=bpy.data.objects.new('Ball',cam)
scene.collection.objects.link(camera); scene.camera=camera
def render(name,pos,look,lens,roll,location,scale=1):
    h.location=blender(location)
    h.rotation_euler=(0,-radians(roll),0)
    m.scale=(scale,)*3
    camera.location=blender(pos)
    camera.rotation_euler=(blender(look)-camera.location).to_track_quat('-Z','Y').to_euler()
    cam.lens=lens
    cam.dof.use_dof=True
    cam.dof.focus_distance=(camera.location-blender(location)).length-1.75
    cam.dof.aperture_fstop=.48
    scene.render.filepath=str(ROOT/(name+'.png'))
    bpy.ops.render.render(write_still=True)
render('asleep',(-1.6,1.72,17.6),(-.445,2.83,0),36,62,(0,2.75,0))
render('awake',(-4.65,2.04,22),(0,5.78,-4.5),33,0,(0,9.6,-6.5))
if os.getenv('KEVIN_TEST'):
    render('side',(-8,5,28),(2,3,7),23,62,(0,2.75,0),1.45)
    b.scale=(1.09,)*3
    render('snore',(3.5,1,14),(0,2.72,0),40,62,(0,2.75,0),2)
