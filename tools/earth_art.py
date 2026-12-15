"""Build the mountain pass and articulated actors. Blender 4.3, factory startup."""
from pathlib import Path
from math import sin, cos, pi, tau, exp
from random import Random
import bpy
import sys
from mathutils import Vector, Euler

OUT = Path(__file__).resolve().parents[1] / 'assets' / 'earth'
OUT.mkdir(parents=True, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = Random(309)
rand = rng.uniform
stone, pale, dark = '717073', 'b2a48d', '37424a'
red, wood, gold, roof = 'b22e20', '532524', 'e5ad50', '234657'
light, jade = 'ffcf64', '55edda'
verts, faces, colors = [], [], []
weave = {}


# Modeling coordinates are right, away, up. glTF converts them to X, -Z, Y.
def surface(indices, color):
    faces.append(indices)
    colors.append(color)


def loft(rings, color, caps=True):
    n = len(rings[0])
    start = len(verts)
    for ring in rings:
        verts.extend(ring)
    if caps:
        surface(list(reversed(range(start, start+n))), color)
    for j in range(len(rings)-1):
        for i in range(n):
            a, b = start+j*n+i, start+j*n+(i+1)%n
            surface([a,b,b+n,a+n], color)
    if caps:
        end = len(verts)
        surface(list(range(end-n,end)), color)


def block(p, size, color, rot=(0,0,0), cut=.07):
    w, d, h = [i*.5 for i in size]
    r = min(w*.55,d*.55,cut)
    mat = Euler(rot).to_matrix()
    xy = [(-w+r,-d),(w-r,-d),(w,-d+r),(w,d-r),(w-r,d),(-w+r,d),(-w,d-r),(-w,-d+r)]
    loft([[Vector(p)+mat@Vector((x*k,y*k,z)) for x,y in xy]
          for k,z in [(1,-h),(1,h-min(h*.45,r*.5)),(1-min(.09,r/(2*max(w,d))),h)]],color)


def turn(p, rows, color, n=16, rot=(0,0,0)):
    mat = Euler(rot).to_matrix()
    loft([[Vector(p)+mat@Vector((cos(i*tau/n)*w,sin(i*tau/n)*d,z))
           for i in range(n)] for z,w,d in rows],color)


def oval(p, size, color, rot=(0,0,0), n=16):
    w,d,h = size
    turn(p,[(sin(a)*h,cos(a)*w,cos(a)*d) for a in [-1.55,-1.1,-.6,0,.6,1.1,1.55]],color,n,rot)


def line(a,b,r,c,r2=None,n=10):
    v = Vector(b)-Vector(a)
    top = r if r2 is None else r2
    turn(a,[(0,r,r),(v.length,top,top)],c,n,v.to_track_quat('Z','Y').to_euler())


def ring(p,r,t,c,flat=False,n=48):
    x,y,z = p
    def point(a):
        return (x+cos(a)*r,y+sin(a)*r,z) if flat else (x+cos(a)*r,y,z+sin(a)*r)
    for i in range(n):
        line(point(tau*i/n),point(tau*(i+1)/n),t,c,n=6)


def seal(x,y,z,s):
    ring((x,y,z),s,s*.045,gold)
    ring((x,y,z),s*.83,s*.019,light)
    for dx,dz,w,h in [(0,.14,.94,.11),(0,.03,.12,1.09),(0,-.42,1.18,.12)]:
        block((x+dx*s,y,z+dz*s),(s*w,.06,s*h),light)


def emit(name, origin=(0,0,0), bevel=0, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([Vector(v)-Vector(origin) for v in verts],[],faces)
    mesh.update()
    if weave:
        uv = mesh.uv_layers.new(name='Loom')
        for loop in mesh.loops:
            uv.data[loop.index].uv = weave.get(loop.vertex_index,(0,0))
        weave.clear()
    attr = mesh.color_attributes.new(name='Color',type='BYTE_COLOR',domain='CORNER')
    for poly, color in zip(mesh.polygons,colors):
        poly.use_smooth = smooth
        rgb = [int(color[k:k+2],16)/255 for k in (0,2,4)]+[1]
        for j in poly.loop_indices:
            attr.data[j].color_srgb = rgb
    obj = bpy.data.objects.new(name,mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = origin
    if bevel:
        mod = obj.modifiers.new('Edges','BEVEL')
        mod.width,mod.segments,mod.limit_method = bevel,1,'ANGLE'
        mod.angle_limit = 1.12
    verts.clear()
    faces.clear()
    colors.clear()


def save(name):
    bpy.ops.export_scene.gltf(filepath=str(OUT/(name+'.glb')),export_apply=True,
                              export_vertex_color='ACTIVE',export_materials='NONE',export_yup=True)
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)


def lantern(x,y,z,s):
    line((x,y,z),(x,y,z+s*.8),s*.018,wood)
    oval((x,y,z),(s*.37,s*.37,s*.46),'f3441b')
    for k in [-1,1]:
        line((x,y,z+s*.4*k),(x,y,z+s*.47*k),s*.21,gold)
    for i in range(8):
        a = i*tau/8
        for j in range(6):
            def pt(t):
                r = .375*cos(t)
                return x+s*r*cos(a),y+s*r*sin(a),z+s*.46*sin(t)
            line(pt(j/3-1),pt((j+1)/3-1),.01*s,red)
    line((x,y,z-.45*s),(x,y,z-.96*s),s*.026,gold,s*.073)


def eaves(x,y,z,w,d,h):
    # Swept tile ridges, raised corners and gold ridge ends
    for k in [-1,1]:
        for i in range(33):
            u = i/16-1
            xx = x+w*u
            start = (xx,y+d*k,z+h*.44*u**6)
            mid = (x+.94*w*u,y+d*k*.55,z+h*(.23+.28*u**6))
            end = (x+.83*w*u,y,z+h*(1+.19*u**6))
            color = rng.choice([roof,'285365','2a4e5a','203f4b'])
            for a,b in [(start,mid),(mid,end)]:
                v = Vector(b)-Vector(a)
                block((Vector(a)+Vector(b))*.5,(w*.075,.13,v.length+.12),color,
                      v.to_track_quat('Z','Y').to_euler())
                line(a,b,w*.016,roof)
            oval(start,(w*.017,)*3,gold if i%4==0 else dark,n=8)
            if i in (0,32):
                line(start,mid,.084,gold)
                line(mid,end,.08,gold)
                line(start,(xx+u*.19,start[1],start[2]+.29),.1,gold,.01)
    line((x-w*.9,y,z+h*1.1),(x+w*.9,y,z+h*1.1),.095,dark)
    for k in [-1,1]:
        line((x+k*w*.8,y,z+h*1.1),(x+k*w*.94,y,z+h*1.48),.18,gold,.027)


def gate():
    for k in [-1,1]:
        x = 3.1*k
        for z,w,h,c in [(.18,1.45,.4,stone),(.48,1.24,.24,pale),(.74,.96,.32,dark),
                         (.91,1.14,.1,gold),(2.65,.82,3.5,red),(4.33,1.03,.24,gold)]:
            block((x,0,z),(w,w,h),c)
        for u in [-1,1]:
            block((x+u*.3,-.422,2.57),(.038,.04,3.25),gold)
        for j in range(3):
            block((x,0,4.46+j*.22),(1.38+j*.58,1.2+j*.38,.22),wood if j!=1 else red)
        for j in range(4):
            block((x,-.44,1.1+j*.96),(.21,.057,.21),gold,(0,.785,0))
        lantern(x+k*.95,-.85,4.04,1.08)
        for u in [-1,1]:
            line((x,0,3.55),(x+u*.97,0,4.47),.14,wood)
    for z,w,h,c in [(4.55,8.3,.24,wood),(4.75,8.6,.13,gold),(5.03,9.35,.44,red),
                     (5.28,9.6,.16,wood),(5.4,9.74,.1,gold)]:
        block((0,0,z),(w,1.26,h),c)
    for i in range(-8,9):
        block((i*.51,-.638,5),(.24,.05,.24),gold,(0,.785,0))
    eaves(0,0,5.51,5.27,1.57,1.03)
    turn((0,-.81,4.9),[(-.11,.91,.91),(.11,.91,.91)],dark,32,(pi/2,0,0))
    seal(0,-.95,4.9,.76)
    emit('Pass')
    save('gate')


def props():
    for h,w,d,t,c in [(.12,2,1.37,.25,dark),(.3,1.85,1.2,.13,pale),(.51,1.58,1,.31,stone),
                      (.7,1.68,1.1,.08,gold),(1.92,1.33,.78,2.4,stone),(3.14,1.5,.92,.13,gold),
                      (3.3,1.78,1.04,.21,dark),(3.46,1.54,.89,.14,pale)]:
        block((0,0,h),(w,d,t),c)
    block((0,-.4,1.93),(1.08,.09,2.21),dark)
    seal(0,-.47,2.36,.46)
    for i in [-1,1]:
        block((i*.53,-.47,1.94),(.026,.025,2.18),gold)
    for i in range(5):
        for j in range(4):
            block((i*.145-.29,-.465,1.15+j*.142),(.07,.02,.07),gold,(0,rand(0,.8),0))
    emit('Stele')
    save('stele')
    for z,w,h,c in [(.11,.9,.22,stone),(.28,.69,.15,pale),(.68,.4,.69,dark),
                     (1.08,.81,.16,stone),(1.42,.55,.54,light),(1.76,.94,.15,dark)]:
        block((0,0,z),(w,w,h),c)
    for x in [-.29,.29]:
        for y in [-.29,.29]:
            block((x,y,1.46),(.08,.08,.6),wood)
    turn((0,0,1.8),[(0,.69,.69),(.12,.39,.39),(.38,.13,.13)],roof,4,(0,0,pi/4))
    oval((0,0,2.21),(.095,.095,.16),gold)
    emit('Lamp')
    save('lamp')
    for j in range(3):
        for i in range(3):
            block(((i-1)*1.29,0,.17+j*.35),(1.275,.76,.35),rng.choice([stone,pale,'888583']))
    block((0,0,1.12),(4,.9,.2),pale)
    for k in [-1,1]:
        block((k*1.76,0,.68),(.52,.93,1.37),stone)
        block((k*1.76,0,1.39),(.63,1.02,.18),pale)
    emit('Wall',bevel=.028)
    save('wall')


def sanctum():
    # Recessed brass doors, massive ribbed columns and bands of inset jade.
    ink, lapis, copper = '152333', '204153', 'b05f2b'
    for side in [-1,1]:
        x = side*2.24
        block((x,11.45,4.3),(4.43,.92,8.6),wood)
        for dx in [-1.94,1.94]:
            block((x+dx,10.96,4.24),(.09,.083,8.2),gold)
        for i in range(7):
            for j in range(6):
                oval((x+(.64*i-1.92),10.92,1.05*j+.64),(.077,.084,.077),gold,n=8)
        for z in [.19,.97,6.6,7.3,8.1]:
            block((x,10.92,z),(4.45,.16,.14),copper)
        emit('West' if side<0 else 'East',(x,11.45,0))
    for side in [-1,1]:
        for i in range(3):
            block((side*(5.58+2.17*i),11.4,4.2),(2.15,1.4,8.4),lapis)
            for j in range(8):
                block((side*(5.58+2.17*i),10.56,.59+j*.96),(.55,.22,.55),dark,(0,.785,0))
        for j in range(6):
            block((side*11.27,9.5-j*3.92,3.32),(1.37,3.85,6.8),lapis)
        for x,y in [(5.14,10),(9.5,8.73),(9.5,3.17),(9.5,-2.39),(9.5,-7.95)]:
            x *= side
            for i in range(4):
                block((x,y,.12+i*.24),(2.35-i*.26,2.35-i*.26,.24),ink if i%2==0 else copper)
            line((x,y,.92),(x,y,9),.76,ink,.66,16)
            for i in range(12):
                a = tau*i/12
                line((x+.74*cos(a),y+.74*sin(a),1),(x+.68*cos(a),y+.68*sin(a),9),.052,lapis)
            for h in [1.1,1.42,1.55,4.12,4.3,7.7,8.35]:
                line((x,y,h),(x,y,h+.092),.85,gold if h==1.42 else copper,n=16)
            for i in range(12):
                a = tau*i/12
                block((x+.76*cos(a),y+.76*sin(a),1.26),(.146,.216,.216),light,(.785,0,a))
            for j in range(4):
                block((x,y,8.56+j*.34),(2+j*.44,2+j*.24,.33),wood if j%2==0 else gold)
        for i in range(4):
            block((side*7.23,9.51+i*.24,.15+i*.3),(2.84,2.84-i*.48,.3),dark)
            block((side*7.23,8.1+i*.48,.29+i*.3),(2.84,.02,.03),gold)
    for z,color in [(8.56,wood),(9.13,copper),(9.7,red)]:
        block((0,10.47,z),(21,1.46,.56),color)
    emit('Vault')
    for i in range(32):
        a = tau*i/32
        block((cos(a)*3.12,10.69,4.1+sin(a)*3.12),(.28,.12,.28),gold,(0,.785-a,0))
    ring((0,10.71,4.1),3.42,.055,copper)
    turn((0,10.72,4.1),[(-.06,2.78,2.78),(.06,2.78,2.78)],lapis,48,(pi/2,0,0))
    seal(0,10.61,4.1,2.74)
    emit('Sigil',(0,10.61,4.1))
    save('vault')


def trail():
    # A modular walkway with lacquered balustrades, and a wider landing for the river.
    for width, name in [(2.5, 'bridge'), (7.5, 'pier')]:
        for i in range(10):
            block((0,i*.4-1.8,-.098),(width*2,.392,.19),rng.choice(['80533b','a2744a','996047']),cut=.018)
        for k in [-1,1]:
            x = (width-.17)*k
            block((x,0,-.17),(.42,4,.48),wood)
            block((x-k*.3,0,.012),(.055,4,.024),gold)
            for j in range(2):
                y = -2+j*2
                block((x,y,-.25),(.237,.237,2.78),red)
                block((x,y,1.12),(.294,.294,.147),gold)
                oval((x,y,1.25),(.115,.115,.175),light)
                for r in [.24,.89]:
                    block((x,y+1,r),(.145,2,.14),wood if r<.5 else red)
                for dx in [-1,1]:
                    line((x,y+1-.88*dx,.34),(x,y+1+.88*dx,.85),.031,gold)
        emit('Deck')
        save(name)
    for z,w,d,h,c in [(.11,1.22,.86,.21,wood),(.38,1.19,.81,.49,'a03223'),(.67,1.26,.87,.14,gold),(.8,1.22,.8,.19,red)]:
        block((0,0,z),(w,d,h),c)
    for k in [-1,1]:
        block((.46*k,0,.48),(.089,.893,.89),gold)
    block((0,-.462,.55),(.237,.061,.237),gold,(0,.785,0))
    oval((0,-.495,.55),(.081,.042,.081),jade)
    emit('Lacquer')
    save('coffer')
    for h,w,t,c in [(0,1.5,.36,dark),(.28,1.16,.19,pale),(.47,.91,.22,red)]:
        block((0,0,h),(w,w,t),c)
    line((0,0,.52),(0,0,7.08),.15,wood,.084)
    line((-.24,0,6.74),(2.06,0,6.74),.082,gold)
    for i in range(14):
        z = 6.56-.263*i
        y = .18*sin(i*.56)
        block((1.05,y,z),(1.53,.075,.302),red,(-.31*cos(i*.56),0,0))
        for k in [-1,1]:
            block((1.05+.666*k,y-.05,z),(.057,.047,.312),gold)
    seal(1.05,-.273,5.02,.565)
    for j in range(6):
        line((.42+j*.25,0,3.04),(.42+j*.25,-.15,2.73-.17*(j%2)),.029,gold,.062)
    emit('Pennant')
    save('banner')
    for i in range(4):
        h = i*2.62
        s = 4.5-i*.64
        block((0,0,h+1.28),(s*1.37,s*1.17,2.64),wood)
        for j in range(-3,4):
            block((s*j*.179,-s*.596,h+1.27),(s*.124,.084,1.48),light)
            for k in [-1,1]:
                block((s*j*.179+s*.028*k,-s*.61,h+1.27),(.035,.062,1.48),red)
        for k in [-1,1]:
            block((s*.65*k,-s*.616,h+1.27),(.29,.38,2.54),red)
        eaves(0,0,h+2.18,s,s*.79,1.57)
    line((0,0,11.28),(0,0,14.21),.34,gold,.014)
    for i in range(4):
        oval((0,0,11.78+i*.41),(.41-i*.064,.41-i*.064,.175),gold)
    emit('Tower')
    save('pagoda')


def traveler(ming):
    cloth = 'f09b38' if ming else '158996'
    scarf = '326066' if ming else 'e43323'
    hair = '4d2a1d' if ming else '191729'
    skin, boots, trim = 'f5bf8d','241f2f','ffe3a4'
    for k,side in [(-1,'L'),(1,'R')]:
        x = .124*k
        block((x,-.056,.109),(.19,.34,.21),boots)
        turn((x,0,0),[(.1,.094,.12),(.45,.1,.12),(.49,.14,.14),(.79,.109,.13)],dark)
        for z in [.2,.298,.386]:
            line((x,0,z),(x,0,z+.032),.117,wood if z<.36 else gold)
        emit('Foot'+side,(x,0,.77),.008)
        x = k*.32
        turn((x,0,0),[(.85,.133,.148),(1.07,.133,.15),(1.3,.135,.15),(1.385,.079,.1)],cloth)
        for z,r,c in [(.71,.094,boots),(.81,.134,gold),(.86,.148,boots),(1.19,.161,gold),(1.24,.17,dark),(1.31,.16,gold)]:
            line((x,0,z),(x,0,z+.05),r,c)
        oval((x,-.04,.688),(.092,.108,.119),skin)
        emit('Arm'+side,(x,0,1.31),.006)
        if k==1 and not ming:
            line((x,.23,.65),(x,-.25,.73),.035,boots)
            line((x-.14,-.17,.73),(x+.14,-.17,.73),.032,gold)
            line((x,-.2,.73),(x,-1.44,.962),.071,'d0f7ff',.009,4)
            line((x,.22,.65),(x,.28,.64),.05,gold)
            emit('Blade',(x,-.04,.688))
            line((x,.84,.54),(x,-1.46,.957),.03,wood)
            line((x,-1.44,.952),(x,-1.99,1.048),.097,jade,.001,4)
            for j in range(5):
                line((x,-1.4,.95),(x+rand(-.05,.05),-1.1,.665+rand(-.12,.12)),.036,scarf,.005)
            emit('Lance',(x,-.04,.688))
            line((x,.24,.65),(x,-.96,.87),.052,boots)
            block((x,-.92,.887),(.72,.36,.34),dark,(-.19,0,0))
            for dx in [-.28,.28]:
                block((x+dx,-.92,.887),(.087,.412,.395),gold,(-.19,0,0))
            block((x,-.92,.887),(.18,.407,.42),jade,(-.19,0,0))
            emit('Maul',(x,-.04,.688))
    turn((0,0,0),[(.48,.376,.235),(.65,.336,.21),(.96,.217,.155),(1.28,.313,.176),(1.39,.224,.154)],cloth)
    for z,r,d,t,c in [(.47,.38,.24,.027,gold),(.524,.368,.232,.023,trim),(.87,.266,.2,.127,boots),(.97,.258,.19,.033,gold)]:
        turn((0,0,0),[(z,r,d),(z+t,r,d)],c)
    for k in [-1,1]:
        block((k*.09,-.168,1.197),(.078,.043,.42),trim,(0,k*.57,0))
        block((k*.16,.163,1.18),(.05,.03,.46),gold,(0,k*.15,0))
    block((0,-.204,.918),(.139,.034,.139),gold,(0,pi/4,0))
    block((0,.211,.714),(.235,.04,.44),dark)
    block((0,.235,.69),(.128,.016,.128),gold,(0,pi/4,0))
    if not ming:
        for k in [-1,1]:
            for j in range(3):
                block((k*(.19+j*.043),.19,.67),(.025,.031,.354),gold if j==0 else roof,(0,k*-.22,0))
            block((k*.21,.16,.92),(.174,.102,.18),wood,(0,.25*k,0))
            block((k*.21,.218,.94),(.072,.026,.072),gold,(0,.785,0))
            line((k*.23,.21,.89),(k*.32,.285,.38),.026,scarf,.043)
        ring((0,.187,1.175),.123,.016,gold)
        block((0,.196,1.175),(.115,.025,.115),trim,(0,.785,0))
    for i in range(3):
        oval((0,0,1.345+i*.047),(.341-.018*i,.249,.077),scarf,(0,.1*i,0))
    oval((0,-.025,1.643),(.245,.232,.277),skin,n=24)
    oval((0,.05,1.763),(.275,.263,.267),hair,n=24)
    for i in range(13):
        a = i*.325-.38
        p = (.226*cos(a),.235*sin(a),1.815)
        line(p,(p[0]*1.16,p[1]*1.22,1.405+.053*sin(i)),.082,hair,.012)
    for k in [-1,1]:
        oval((k*.102,-.24,1.663),(.039,.026,.054),hair)
        oval((k*.104,-.265,1.677),(.012,.008,.014),'ffffff',n=8)
        block((k*.101,-.245,1.734),(.117,.016,.019),hair,(0,-.2*k,0))
        oval((k*.247,0,1.602),(.045,.055,.069),skin)
        line((k*.247,0,1.56),(k*.247,0,1.481),.017,gold)
        oval((k*.145,-.159,1.848),(.16,.092,.084),hair,(0,.68*k,0))
    line((-.047,-.24,1.538),(.041,-.24,1.545),.009,'813a2a')
    if ming:
        turn((0,0,0),[(1.9,.49,.49),(1.95,.49,.49),(2.14,.16,.16),(2.19,.08,.08)],'deb068',24)
        ring((0,0,1.94),.485,.02,scarf,True)
    else:
        oval((0,.1,2.113),(.128,.145,.141),hair)
        line((0,.083,1.974),(0,.103,2.061),.103,gold)
        line((-.23,.11,2.066),(.226,.11,2.105),.016,trim)
        for i in range(7):
            x = .031*(i-3)
            line((x,.17,2.135),(x,.42,1.95),.05,hair,.046)
            line((x,.42,1.95),(x-.25,.52,1.31+rand(-.1,.1)),.047,hair,.005)
    emit('Torso',(0,0,.89))
    for k in [-1,1]:
        loft([[(x*k+.115*k,y,z+dz) for x,dz in [(-.058,0),(.058,.018),(.058,.032),(-.058,.018)]]
              for y,z in [(.14,1.4),(.46,1.3),(.77,1.32),(1.18+k*.16,1.15)]],scarf)
    emit('Sash',(0,.17,1.4))
    save('ming' if ming else 'hero')


def guardian(boss=False):
    for k,side in [(-1,'L'),(1,'R')]:
        x = .245*k
        block((x,-.1,.147),(.396,.613,.293),dark)
        for i in range(3):
            block((x,0,.31+i*.197),(.34,.416,.195),stone)
            block((x,-.22,.31+i*.197),(.19,.052,.124),gold)
        emit('Foot'+side,(x,0,.87),.022)
        x = .723*k
        block((x,0,1.79),(.69,.81,.61),stone,(0,k*.22,0))
        for j in range(3):
            block((x,0,1.66+j*.183),(.76,.9,.072),gold if j!=1 else dark,(0,k*.22,0))
        block((x+.12*k,-.09,1.22),(.53,.68,.62),dark)
        for j in range(2):
            block((x+.12*k,-.09,1.04+j*.36),(.56,.7,.082),gold)
        for j in range(4):
            block((x+k*.12-.18+j*.12,-.202,.826),(.122,.466,.326),stone)
        if boss:
            for j in range(4):
                block((x+k*.1*j,0,2.09-j*.131),(.79,.93,.126),gold if j%2==1 else roof,(0,-k*.39,0))
            for j in range(3):
                line((x+.28*k,.22*j-.2,2.09),(x+.67*k,.22*j-.21,2.55-.086*j),.163,gold,.012,5)
            ring((x+.128*k,-.448,1.19),.216,.028,light)
        emit('Arm'+side,(x,0,1.8),.022)
    for z,w,d,h,c in [(1,.92,.65,.39,wood),(1.2,1,.72,.12,gold),
                      (1.57,1.12,.75,.59,dark),(1.85,1.09,.81,.17,stone),(2.22,.81,.64,.65,dark)]:
        block((0,0,z),(w,d,h),c)
    seal(0,-.43,1.55,.303)
    for k in [-1,1]:
        block((k*.181,-.34,2.236),(.25,.055,.07),light,(0,-k*.25,0))
        block((k*.207,-.34,2.35),(.42,.134,.113),gold,(0,-k*.25,0))
        block((k*.231,-.306,2.066),(.184,.14,.32),stone,(0,k*.32,0))
        line((k*.29,0,2.426),(k*.64,.02,2.844),.176,gold,.01,5)
    block((0,-.38,2.49),(.292,.154,.292),gold,(0,.785,0))
    block((0,-.467,2.49),(.16,.06,.16),light,(0,.785,0))
    for i in range(5):
        block(((i-2)*.081,-.359,1.986),(.064,.1,.225),gold)
    ring((0,.43,2.03),.94,.043,gold)
    for i in range(15):
        a = i*tau/15
        block((cos(a)*.94,.43,2.03+sin(a)*.94),(.165,.145,.165),gold,(0,.78,0))
    if boss:
        for k in [-1,1]:
            for j in range(3):
                block((k*.44,0,1.16-.157*j),(.469,.86,.24),red if j!=1 else gold,(0,-.25*k,0))
            line((k*.44,.36,1.78),(k*.87,.86,.41),.134,red,.052)
        ring((0,.57,2.14),1.21,.044,gold)
        for i in range(13):
            a = pi*i/12
            block((cos(a)*1.21,.56,2.14+sin(a)*1.21),(.269,.11,.13),light,(0,-a,0))
            line((cos(a)*1.34,.56,2.14+sin(a)*1.34),(cos(a)*1.57,.56,2.14+sin(a)*1.57),.082,gold,.003,4)
    emit('Torso',(0,0,1.17))
    save('sovereign' if boss else 'guardian')


def maple():
    def branch(start,v,width,depth):
        end = start+v
        line(start,end,width,'482b29',width*.65,7)
        if depth:
            for i in range(3):
                a = rand(0,tau)
                d = Vector((cos(a),sin(a),rand(.19,1.04)))
                branch(end,(v*.32+d*1.2)*.82,width*.62,depth-1)
        else:
            for i in range(8):
                p = end+Vector((rand(-.92,.92),rand(-.8,.8),rand(-.18,.32)))
                line(end,p,.018,'532f2e',.004,5)
            for i in range(262):
                p = end+Vector((rand(-1.5,1.5),rand(-1.25,1.25),rand(-.56,.53)))
                a = rand(0,tau)
                b = Vector((cos(a)*.117,sin(a)*.117,rand(-.09,.09)))
                d = Vector((-b.y,b.x,rand(-.08,.08)))*.78
                idx = len(verts)
                verts.extend([p-b,p+d,p+b*.28+d*.43,p+b*1.39,p+b*.28-d*.43,p-d])
                surface([idx,idx+1,idx+2,idx+3,idx+4,idx+5],rng.choice(['db5927','ff9522','cb311e','8e1717']))
    line((0,0,-.24),(.38,0,1.56),.56,'482b29',.341,10)
    for k in range(6):
        a = k*tau/6
        line((0,0,.48),(cos(a)*1.49,sin(a)*1.49,.01),.26,'482b29',.042)
        branch(Vector((.38,0,1.55)),Vector((cos(a)*rand(1,2.45),sin(a)*1.84,rand(1.2,3.65))),.205,2)
    emit('Maple')
    save('maple')


def silk(path, color, n=10):
    """Elliptical sections with a moving frame for hair, embroidery and fabric."""
    if 4<=len(path)<=10:
        knots = [path[0],*path,path[-1]]
        def sample(i,t):
            return tuple(b+.5*t*((c-a)+t*((2*a-5*b+4*c-d)+t*(3*(b-c)+d-a)))
                         for a,b,c,d in zip(*knots[i:i+4]))
        path = [sample(i,j/5) for i in range(len(path)-1) for j in range(5)]+[path[-1]]
    rows = []
    points = [Vector(v[:3]) for v in path]
    axis = Vector((1,0,0))
    for j, p in enumerate(points):
        d = (points[min(j+1,len(points)-1)]-points[max(j-1,0)]).normalized()
        if abs(d.dot(axis))>.995:
            axis = Vector((0,1,0))
        b = d.cross(axis).normalized()
        axis = b.cross(d)
        rows.append([p+axis*cos(a*tau/n)*path[j][3]+b*sin(a*tau/n)*path[j][4] for a in range(n)])
    # Root-to-tip coordinates for hair fibers and braided trim.
    for j in range(len(rows)):
        for i in range(n):
            weave[len(verts)+j*n+i] = (i/n, j/(len(rows)-1))
    loft(rows,color)


def visage():
    # Height, half breadth, front and back distances from the head pivot.
    profile = [(1.767,.003,.129,-.121),(1.772,.034,.147,-.068),
               (1.784,.058,.154,.009),(1.804,.088,.153,.059),
               (1.841,.117,.151,.104),(1.89,.134,.152,.135),
               (1.917,.137,.151,.14),(1.95,.137,.149,.148),
               (1.977,.14,.154,.152),(2.022,.141,.147,.15),
               (2.055,.14,.14,.141),(2.096,.106,.094,.099),(2.132,.011,.012,.012)]
    def section(z,w,front,back):
        row = []
        for i in range(128):
            a = tau*i/128
            x = w*sin(a)
            c = cos(a)
            y = (back-front)*.5-(front+back)*.5*c
            if c > 0:
                def mound(cx,cz,rx,rz):
                    return exp(-((abs(x)-cx)/rx)**2-((z-cz)/rz)**2)
                # Soften the facial plane, sculpt paired orbits, alae and the philtrum.
                relief = .041*c*(1-c*c) + .011*mound(.076,1.901,.04,.026)
                relief -= .005*mound(.095,1.86,.042,.031)
                relief += .01*mound(.049,1.966,.05,.016)-.013*mound(.049,1.933,.037,.019)
                lid = 1.932+.092*(abs(x)-.049)
                relief += .009*mound(.049,lid,.023,.011)+.004*mound(.049,lid+.008,.026,.003)
                relief += .003*mound(.049,lid-.01,.026,.003)
                relief += .025*mound(0,1.92,.019,.056)+.032*mound(0,1.872,.02,.02)
                relief += .013*mound(.021,1.862,.012,.012)-.004*mound(.015,1.858,.006,.005)
                relief += .008*mound(0,1.827,.037,.007)+.007*mound(0,1.815,.033,.006)
                relief -= .003*mound(0,1.821,.031,.0025)+.004*mound(0,1.802,.026,.005)
                relief += .005*mound(0,1.79,.03,.01)
                y -= relief
            row.append((x,y,z))
        return row
    rows = []
    for a,b in zip(profile,profile[1:]):
        n = max(3,round((b[0]-a[0])/.003))
        rows.extend(section(*(u+(v-u)*i/n for u,v in zip(a,b))) for i in range(n))
    rows.append(section(*profile[-1]))
    loft(rows,'efb790')
    emit('Visage',(0,0,1.738),smooth=True)


def swordsman():
    black, skin = '181722','efb790'
    ink = ['110e15','201821','19141c','231c23']
    visage()
    rows = []
    for z,r in [(1.58,.104),(1.65,.093),(1.71,.089),(1.74,.086),(1.79,.084),(1.84,.088)]:
        row = []
        for i in range(64):
            a = i*tau/64
            tendon = .0035*exp(-((abs(a-pi)-.75-(z-1.72)*3.5)/.21)**2)
            jaw = .01*exp(-((a-pi)/.6)**2-((z-1.76)/.04)**2)
            row.append(((r+tendon)*sin(a),.006-(r+tendon+jaw)*cos(a),z))
        rows.append(row)
    loft(rows,'e6aa89')
    for k in [-1,1]:
        oval((k*.14,-.003,1.899),(.025,.019,.047),skin,n=24)
        oval((k*.149,-.019,1.899),(.013,.006,.026),'bf795c',n=18)
        silk([(k*.144,-.021,1.865,.003,.004),(k*.16,-.018,1.902,.005,.005),
              (k*.151,-.017,1.938,.006,.006),(k*.133,-.019,1.919,.003,.005)],skin)
        oval((k*.15,-.02,1.852),(.008,.008,.01),gold)
        ring((k*.15,-.021,1.829),.014,.002,gold,n=20)
    # Continuous underlayer behind the parted locks. Leave the forehead clear.
    oval((0,.021,2.018),(.151,.144,.135),ink[0],n=48)
    for k in [-1,1]:
        oval((k*.12,-.047,2.024),(.036,.064,.068),ink[0],n=32)
        for j in range(34):
            t = j/33
            w = .009+.005*sin(j*3.7)**2
            silk([(k*(.131-.027*t),-.107-.016*t,1.936+.128*t,.01,.01),
                  (k*(.153-.009*t),-.047,1.967+.105*t,w,w),
                  (k*(.154-.032*t),.031,2.011+.086*t,w,w),
                  (k*(.109-.053*t),.082,2.078+.047*t,w,w),
                  (k*.032,.106,2.143,.008,.007)],ink[j%4],8)
        for j in range(23):
            u = j/22
            silk([(k*.024,.072,2.153,.026,.019),(k*(.032+u*.084),-.076+u*.183,2.112,.035,.029),
                  (k*(.089+.034*u),-.119+.238*u,2.037,.038,.023),
                  (k*.14,-.078+.21*u,1.97,.022,.02),
                  (k*(.133+u*.017),-.064+.231*u,1.833+.059*sin(2*j)+u*.012,.0005,.001)],ink[j%4])
        # Side part with an uneven hairline and tapered flyaways.
        for i in range(16):
            u = i/15
            t = .009 if k>0 else -.008
            path = [(.035,-.056,2.104,.025,.021),
                    (.034+k*.022,-.132,2.113-u*.061,.021,.016),
                    (k*(.081+t),-.163+u*.008,2.126-u*.092,.019,.011),
                    (k*(.126+t*.5),-.144,2.091-u*.097,.016,.011),
                    (k*(.143+.011*cos(i)), -.103,2.002-u*.08,.013,.009),
                    (k*(.139-.009*u),-.09-.009*sin(i),1.931-u*.085,.006,.004),
                    (k*(.132+.015*cos(i)), -.069-.019*u,1.843-u*.084+.044*sin(i),.0004,.0004)]
            silk(path,ink[i%4],12)
            for j in range(5):
                silk([(x+k*.003*(j-2),y-r*1.01-.002*sin(j+h),z+.003*(j-2),.0008*(1-h/7),.00045)
                      for h,(x,y,z,_,r) in enumerate(path)],'382c2c' if j==2 else ink[(i+j)%4],5)
        for j in range(21):
            t = j/20
            r = .002+.004*t
            silk([(.025,-.146,2.101,r,r),
                  (k*(.061+.023*t),-.178,2.106-.063*t,r,r*.7),
                  (k*(.112+.016*t),-.158,2.054-.087*t,r,r*.67),
                  (k*(.125+.015*sin(j)), -.138,1.959-.071*t,r*.41,r*.39),
                  (k*(.104+.025*cos(j)), -.117-.018*sin(j),1.852-.051*t+.08*sin(j),.0002,.0002)],ink[j%4],6)
    for j in range(32):
        x = (j-15.5)/175
        silk([(x,.078,2.127,.036,.035),(x*1.32,.119,1.986,.039,.041),
              (x*1.19,.14,1.765,.033,.034),(x*1.48,.213,1.501+.079*sin(j),.013,.012),
              (x*1.67-.055,.258,1.348+.187*sin(j),.0006,.0005)],ink[j%4])
    line((0,.055,2.081),(0,.133,2.224),.079,black,.057,18)
    line((0,.08,2.132),(0,.13,2.217),.087,'104856',.086,42)
    for z in [2.133,2.143,2.20,2.211]:
        line((0,.083+(z-2.133)*.6,z),(0,.088+(z-2.133)*.6,z+.007),.092,gold,.091,44)
    for i in range(14):
        a = i*tau/14
        p = (.091*cos(a),.107+.091*sin(a),2.173)
        oval(p,(.013,.013,.024),gold,n=10)
        oval(p,(.014,.014,.017),'317977',n=10)
    line((-.176,.082,2.144),(.207,.082,2.2),.009,gold)
    emit('Head',(0,0,1.738),smooth=True)
    for j in range(72):
        x = (j-35.5)/497
        sway = .079*sin(j*2.32)
        w = .008+.012*(.5+.5*cos(j*9.7))
        silk([(x*.55,.116,2.19,w,w),(x,.197,2.255+sway*.48,w,w),
              (x*1.3,.296,2.196+sway,w,w),(x*1.4-.046,.346,2.012+sway,w,w),
              (x*1.4-.098,.369+sway,1.72+sway,w*.9,w*.78),
              (x*1.28-.143,.459+sway,1.38+sway*2.,w*.47,w*.4),
              (x*2.23-.082+.041*sin(j),.515+sway,1.14+.221*sin(j),.0002,.0003)],ink[j%4],8)
    emit('Ponytail',(0,.12,2.19),smooth=True)
    costume()
    rig_costume()
    regalia()
    save('walker')


def guide():
    # Ming shares the anatomical rig but has a reed hat, ties and short tucked hair.
    visage()
    turn((0,.009,0),[(1.58,.12,.11),(1.69,.091,.092),(1.84,.096,.1)],'df9979',36)
    oval((0,.065,1.985),(.155,.132,.17),'201820',n=36)
    for k in [-1,1]:
        oval((k*.137,-.006,1.902),(.019,.014,.04),'df9979')
        for i in range(15):
            y = .014*i-.087
            silk([(k*.071,0,2.122,.027,.03),(k*.123,y,2.027,.026,.017),
                  (k*.142,y+.019,1.939,.019,.012),
                  (k*.13,y+.035,1.816+.07*sin(i),.001,.001)],'221b21',8)
        silk([(k*.19,.016,2.022,.005,.005),(k*.166,-.02,1.896,.006,.006),
              (k*.097,-.095,1.778,.005,.005),(0,-.128,1.731,.004,.004)],'522f26')
    turn((0,0,0),[(2.003,.434,.434),(2.015,.434,.434),(2.021,.416,.416),
          (2.177,.104,.104),(2.189,.058,.058)],'b78445',72)
    for i in range(64):
        a = tau*i/64
        line((.427*cos(a),.427*sin(a),2.02),(.081*cos(a),.081*sin(a),2.189),
             .003,'84532b',.0015,6)
    for z,r in [(2.013,.431),(2.044,.374),(2.113,.24),(2.176,.107)]:
        ring((0,0,z),r,.006,'543425',True,72)
    turn((0,0,0),[(2.156,.151,.151),(2.181,.101,.101)],'214552',48)
    emit('Head',(0,0,1.738),smooth=True)
    for k in [-1,1]:
        silk([(k*.04,.14,1.912,.026,.019),(k*.07,.144,1.804,.022,.015),
              (k*.089,.183,1.721,.019,.012),(k*.131,.229,1.51,.002,.004)],'22191e')
    emit('Ponytail',(0,.14,1.91),smooth=True)
    costume(guide=True)
    rig_costume()
    save('ming')


def cloth(rows, dye, x=0., amplitude=.01, pleats=12):
    # Woven loft: preserve one texture seam down the back, with oblique folds.
    start = len(verts)
    n = 72
    for j,(z,w,d) in enumerate(rows):
        t = j/(len(rows)-1)
        for i in range(n+1):
            a = tau*i/n
            fold = amplitude*(.66*cos(pleats*a+t*2)+.34*sin(pleats*2*a-3*t)+.42*sin(5*a+t*18))
            point = (x-(w+fold)*sin(a),(d+fold)*cos(a),z+amplitude*.42*sin(6*a+t*13))
            v = len(verts)
            weave[v] = (i/n*(2 if w>.15 and x==0 else 1),t)
            verts.append(point)
            if i and j:
                surface([v-n-2,v-n-1,v,v-1],dye)
    surface(list(range(start+n-1,start-1,-1)),dye)
    surface(list(range(len(verts)-n-1,len(verts)-1)),dye)


def cowl(guide):
    # A continuous drape with oblique creases, a bias-cut hem and a low front.
    def point(a,t,bias=0):
        wave = 21*t+2.4*sin(a+.8)-.9*cos(3*a)+.62*sin(a*5+t*3)
        fold = .006*sin(wave)+.003*sin(2*wave+.4)+.002*sin(7*a-5*t)
        radius = .189-.099*t+.006*sin(2*a+1)+fold+bias
        front = max(0,cos(a))
        z = 1.553+.145*t-.105*front**3*(1-t)**2+.012*sin(a-.5)+.006*sin(a*4+3*t)
        return (radius*sin(a),-(radius+.019*(1-t)+.007*front)*cos(a),z)
    n = 112
    for j in range(49):
        t = j/48
        for i in range(n+1):
            v = len(verts)
            weave[v] = (i/n,t)
            verts.append(point(i*tau/n,t))
            if i and j:
                shade = '14414a' if guide else '811623'
                surface([v-n-2,v-n-1,v,v-1], '37222a' if j in (1,2,48) else shade)
    for t,c in [(.011,'48131a'),(.048,'ae4840'),(.96,'641722')]:
        silk([(*point(i*tau/n,t,.001),.0015,.0015) for i in range(n+1)],c,6)
    turn((0,0,0),[(1.607,.098,.101),(1.66,.081,.084),(1.678,.074,.078)],
         '112732' if guide else '481620',72)


def costume(guide=False):
    dye, midnight, leather, trim = '105463','112b38','332124','ab793d'
    if guide:
        dye,midnight = 'bc7c38','56311e'
    cloth([(.965,.179,.119),(1.034,.171,.121),(1.125,.155,.113),(1.18,.153,.117),
           (1.22,.161,.119),(1.27,.169,.129),(1.33,.181,.13),(1.398,.204,.146),
           (1.45,.216,.145),(1.5,.229,.142),(1.551,.235,.119),(1.577,.219,.111),
           (1.608,.132,.096),(1.629,.082,.085)],dye,amplitude=.0055,pleats=15)
    for k in [-1,1]:
        # The outer crossing wraps over a linen inner collar.
        for i,(c,r) in enumerate([('bdb4a2',.011),('171b23',.023), (trim,.0025),('76532e',.0015)]):
            shift = [0,.03,.052,.059][i]
            y = -.154-.005*k-.001*i
            lapel = [(k*(.052+shift),.072,1.566,r,.009),(k*(.055+shift),-.049,1.571,r,.01),
                     (k*(.035+shift),y+.033,1.516,r,.009),(k*(.002+shift),y,1.397,r,.008)]
            if k==1:
                lapel.extend([(-.083+shift,y+.025,1.265,r,.009),(-.151+shift,-.091,1.116,r,.006)])
            else:
                lapel.append((.026,-.132,1.338,.004,.005))
            silk(lapel,c,12)
        for j in range(5):
            silk([(k*(.11+j*.017),.069,1.556,.011,.01),(k*(.125+j*.013),.092,1.429,.014,.009),
                  (k*(.07+j*.016),.111,1.293,.011,.005),(k*.09,.084,1.114,.003,.003)],midnight)
    # Bound belt, plaques, hanging chains and a jade clasp.
    cloth([(1.008,.185,.14),(1.044,.18,.14),(1.08,.176,.14),(1.128,.173,.137),
           (1.164,.17,.133)],'171a22',amplitude=.002)
    for z,r,c in [(1.02,.007,trim),(1.036,.004,'60362c'),(1.116,.014,'651322'),(1.143,.004,trim)]:
        turn((0,0,0),[(z,.184,.146),(z+r,.184,.146)],c,64)
    for i in range(38):
        a = tau*i/38
        p = (.181*sin(a),-.141*cos(a),1.075+.014*sin(a))
        block(p,(.027,.009,.048),'42292a',(0,0,a),.003)
        oval((p[0]*1.032,p[1]*1.034,p[2]),(.0036,)*3,trim,n=8)
    for k in [-1,1]:
        for r,y,c in [(.078,.151,trim),(.071,.157,'202027'),(.064,.16,'cc994e'),(.058,.163,midnight)]:
            block((0,k*y,1.074),(r,.009,r),c,(0,.785,0))
        ring((0,k*.17,1.074),.023,.002,trim)
        oval((0,k*.174,1.074),(.018,.007,.018),'529886')
        for j in range(34):
            a = j/33
            oval((k*(.022+.161*a),-(.165-.082*a*a),1.054-.078*sin(pi*a)),(.003,)*3,trim,n=6)
    cowl(guide)
    emit('Torso',(0,0,1.02),smooth=True)

    # Two overlapping open-front skirts. Each has a bound edge and a ridged hem.
    for side in [-1,1]:
        def panel(u,t,extra=0.):
            a = (pi+.18)*u+.024*t-.63*t*t*u**4
            r = .179+.14*t+.011*sin(21*a+1.9*t)*(.25+t)+.006*sin(39*a-2*t)+extra
            z = 1.051-t*((.57 if guide else .801)-.399*u**3+.049*sin(8*u+side))
            return (side*r*sin(a),r*.83*cos(a)+.128*t*t,z)
        n = 56
        for j in range(36):
            t = j/35
            for i in range(n+1):
                u = i/n
                v = len(verts)
                weave[v] = (u,1.-t)
                verts.append(panel(u,t))
                if i and j:
                    indices = [v-n-2,v-n-1,v,v-1]
                    surface(indices if side>0 else indices[::-1],midnight if i>51 or j>32 else dye)
        for u in [.906,.974,.996]:
            silk([(*panel(u,j/32,.002),.0018,.0018) for j in range(33)],trim,6)
        for t in [.934,.988]:
            silk([(*panel(i/n,t,.003),.0025,.0025) for i in range(n+1)],trim,6)
        for j in range(24):
            u = .92+j*.002
            oval(panel(u,.185+j*.015,.006),(.002,.002,.002),gold,n=6)
        if side>0:
            continue
        p = panel(.843,.321,.012)
        ring(p,.024,.003,trim)
        oval(p,(.014,.006,.02),'61b498')
        for i in range(9):
            silk([(p[0],p[1],p[2]-.021,.003,.003),
                  (p[0]+.014*sin(i),p[1]-.01,p[2]-.084,.004,.004),
                  (p[0]+.022*sin(i),p[1],p[2]-.175,.001,.001)],'861e25')
    emit('Coat',(0,0,1.01),smooth=True)
    for k in [-1,1]:
        for edge,c in [(0,'194952' if guide else '821526'),(.031,'ad4932'),(-.031,'5a121e')]:
            w = .037 if not edge else .0016
            silk([(.043*k+edge,.077,1.634,w,.006),(.092*k+edge,.17,1.576,w,.004),
                  (.189*k+edge,.236,1.424,w,.003),(.23*k+edge,.312,1.213,w,.004),
                  (.268*k+edge,.49,1.04,w,.004),(.24*k+edge,.63+k*.098,.773+k*.132,.002,.001)],c)
    emit('Sash',(0,.087,1.639),smooth=True)
    for k,side in [(-1,'L'),(1,'R')]:
        x = .096*k
        cloth([(.482,.062,.068),(.54,.069,.075),(.583,.077,.078),(.64,.081,.089),
               (.708,.086,.09),(.79,.089,.102),(.938,.093,.108),(1.043,.089,.095)],'222734',x,.006)
        emit('Foot'+side,(x,0,.984),smooth=True)
        cloth([(.077,.051,.054),(.124,.055,.062),(.18,.049,.056),(.256,.057,.061),
               (.354,.068,.074),(.42,.07,.074),(.492,.07,.073),(.573,.066,.07)],'28212a',x,.003)
        for z in [.14,.158,.366,.442,.465]:
            r = .059 if z<.3 else .075
            line((x,0,z),(x,0,z+.007),r,trim if z>.46 else leather,n=32)
        for s in [-1,1]:
            silk([(x+s*.043,-.059,.438,.006,.006),(x-s*.041,-.069,.313,.005,.005),
                  (x+s*.03,-.057,.202,.003,.003)],'654335',8)
        emit('Shin'+side,(x,0,.532),smooth=True)
        # Separate ankle pivot keeps the outsole level in a relaxed staggered stance.
        turn((x,-.055,0),[(0,.061,.14),(.008,.064,.141),(.021,.063,.14)],'15141a',36)
        turn((x,-.055,0),[(.021,.063,.14),(.026,.063,.139)],'603e2c',36)
        loft([[(x+w*cos(a*tau/36),offset+d*sin(a*tau/36),z) for a in range(36)]
             for z,w,d,offset in [(.024,.062,.14,-.055),(.052,.061,.139,-.055),
             (.073,.059,.13,-.05),(.094,.057,.093,-.016),(.12,.054,.071,0),(.16,.052,.057,0)]],'211c24')
        emit('Boot'+side,(x,0,.09),smooth=True)
        x = k*.221
        sleeve = .82 if k<0 and not guide else 1.
        cloth([(1.158,.062,.068),(1.194,.075,.077),(1.21,.082,.079),(1.244,.075,.08),
               (1.272,.081,.089),(1.307,.084,.081),(1.35,.079,.084),(1.398,.086,.091),
               (1.45,.083*sleeve,.093*sleeve),(1.505,.081*sleeve,.093*sleeve),
               (1.549,.073*sleeve,.086*sleeve),(1.578,.052*sleeve,.061*sleeve),
               (1.593,.023,.03)],dye,x,.006,12)
        if k<0 and not guide:
            # Bias-bound, asymmetric shoulder mantle, scalloped along the outside.
            for j in range(3):
                for h,c in [(0,trim),(.004,'28262c' if j<2 else midnight)]:
                    rows = []
                    for t in [0,.1,.56,.79,.92,1]:
                        row = []
                        for i in range(64):
                            a = tau*i/64
                            f = (1-.21*t*t-.012*j)*(1-.95*t**10 if j==2 else 1)
                            z = 1.401+j*.048+.108*t-.034*cos(a)*f+h+.006*cos(4*a)*f
                            row.append((x+k*(.106*f*cos(a)-.018*t),.123*f*sin(a),z))
                        rows.append(row[::-1])
                    loft(rows,c,False)
                for i in range(-6,7):
                    a = i*.245
                    oval((x+k*(.104-.001*j)*cos(a),(.122-.001*j)*sin(a),
                          1.417+j*.048-.034*cos(a)+.006*cos(4*a)),(.003,)*3,trim,n=8)
        else:
            for z,c,h in [(1.41,leather,.038),(1.416,trim,.003),(1.439,trim,.003)]:
                r = .004 if c==trim else 0
                turn((x,0,z),[(0,.094+r,.102+r),(h,.094+r,.102+r)],c,48,(0,.135,0))
        emit('Arm'+side,(x,0,1.522),smooth=True)
        cloth([(.904,.042,.045),(.947,.049,.05),(1.031,.054,.06),(1.109,.066,.067),
               (1.16,.07,.07),(1.203,.068,.069),(1.242,.061,.066)],leather,x,.002)
        for j in range(9):
            z = .923+j*.03
            r = .049+j*.0033
            line((x,0,z),(x,0,z+(.005 if j%7==0 else .014)),r,trim if j in (0,7) else '211f27',n=32)
        for s in [-1,1]:
            silk([(x+s*.028,-.046,.94,.002,.002),(x-s*.04,-.062,1.036,.004,.004),
                  (x+s*.047,-.058,1.141,.003,.003)],'84552c')
        emit('Cuff'+side,(x,0,1.193),smooth=True)
        glove = '251d22'
        oval((x,-.007,.892),(.041,.043,.067),glove,n=20)
        for j in range(4):
            z = .89-.021*j
            r = [.0115,.012,.011,.009][j]
            silk([(x+k*.022,-.011,z+.005,r*1.35,r*1.1),(x+k*.036,-.034,z,r,r),
                  (x+k*.024,-.062,z-.002,r,r),(x-k*.002,-.069,z,r*.93,r*.94),
                  (x-k*.022,-.053,z+.007,r*.69,r*.72)],'38252a',12)
        silk([(x-k*.014,-.011,.922,.021,.017),(x-k*.032,-.037,.908,.016,.015),
              (x-k*.032,-.062,.891,.013,.013),(x-k*.016,-.074,.88,.01,.01)],'402a29')
        emit('Hand'+side,(x,0,.924),smooth=True)


def regalia():
    # Cosmetic meshes in local grip space. All three share the same hand socket.
    socket = (.221,-.041,.865)
    def finish(name):
        emit(name)
        bpy.data.objects[name].location = socket
    brass, steel, ink, jade = 'b98c54','89979e','1e2631','53b6ad'
    def band(z,r,h,c):
        line((0,-z,0),(0,-z-h,0),r,c,n=24)
    def wrapped(start,end,r):
        band(start,r,end-start,ink)
        for i in range(round((end-start)/.019)):
            band(start+i*.019,r+.001,.006,'4b3430')
        for z in (start-.006,end):
            band(z,r+.004,.012,brass)
    def bevels(rows,colors):
        # A ridge catches a different highlight from the inlaid central panel.
        for j,(d,w,h) in enumerate(rows):
            for i,(x,z) in enumerate([(-1,0),(-.64,.74),(-.17,1),(.17,1),(.64,.74),
                                      (1,0),(.64,-.74),(.17,-1),(-.17,-1),(-.64,-.74)]):
                v = len(verts)
                verts.append((x*w,-d,z*h))
                if j:
                    q = v-1 if i else v+9
                    surface([q-10,v-10,v,q],colors[(i-1)%5])
    wrapped(-.165,.125,.018)
    band(-.194,.032,.03,brass)
    band(-.19,.033,.011,jade)
    for k in [-1,1]:
        silk([(0,-.123,0,.029,.023),(k*.042,-.144,0,.018,.016),
              (k*.083,-.161,0,.01,.012),(k*.092,-.186,0,.003,.003)],brass)
        oval((0,-.154,.023*k),(.017,.026,.008),jade)
    bevels([(.128,.04,.013),(.191,.035,.012),(.226,.03,.01),(1.023,.019,.007),
            (1.127,.0004,.0002)],['eaf7f5',steel,'37666d','bbcaca','eaf7f5'])
    for d,w,c in [(.137,.04,brass),(.15,.039,ink),(.178,.036,brass)]:
        block((0,-d,0),(w*2,.02,.031),c)
    finish('Blade')
    band(-.735,.016,2.025,'512824')
    for a,b in [(-.71,-.58),(-.12,.12),(.84,1.056),(1.164,1.275)]:
        wrapped(a,b,.019)
    for d in [-.73,-.562,.173,.809,1.115,1.277]:
        band(d,.023,.019,brass)
    for j in range(34):
        a = tau*j/34
        r = .053+.019*sin(9*a)
        silk([(.023*cos(a),-1.227,.023*sin(a),.008,.008),
              (r*cos(a),-1.18,r*sin(a)-.017,.012,.011),
              (r*1.43*cos(a),-1.1,.047*sin(a)-.047,.009,.007),
              (r*1.86*cos(a),-.977+.049*cos(3*a),.082*sin(a)-.083,.0005,.0005)],
             ['861521','ac2630','581427'][j%3],6)
    bevels([(1.291,.019,.019),(1.324,.067,.021),(1.404,.058,.017),
            (1.661,.001,.001)],['e4eeee',steel,brass,steel,'e4eeee'])
    finish('Lance')
    band(-.216,.027,1.048,'482a24')
    wrapped(-.192,.23,.028)
    wrapped(.509,.657,.029)
    for d in [-.224,.42,.68,.905]:
        band(d,.039,.024,brass)
    for k in [-1,1]:
        turn((0,-.809,0),[(0,.113,.123),(.086,.109,.112),(.132,.095,.1),
             (.204,.128,.132),(.236,.126,.131),(.25,.11,.113)],ink,8,(0,k*pi/2,0))
        for d,r,c in [(.082,.119,brass),(.157,.122,steel),(.197,.138,brass),(.236,.132,steel)]:
            turn((0,-.809,0),[(d,r,r),(d+.011,r,r)],c,8,(0,k*pi/2,0))
        block((0,-.809,k*.124),(.126,.126,.024),brass,(0,0,pi/4))
        block((0,-.809,k*.14),(.092,.092,.019),ink,(0,0,pi/4))
        oval((0,-.809,k*.157),(.043,.043,.019),jade)
    finish('Maul')


def rig_costume():
    parents = {'Torso':None}
    for s in ['L','R']:
        parents.update({'Arm'+s:'Torso','Cuff'+s:'Arm'+s,'Hand'+s:'Cuff'+s,
                        'Foot'+s:None,'Shin'+s:'Foot'+s,'Boot'+s:'Shin'+s})
    parts = {key:bpy.data.objects[key] for key in parents}
    bpy.ops.object.select_all(action='DESELECT')
    bones = bpy.data.armatures.new('Traveler')
    rig = bpy.data.objects.new('CostumeRig',bones)
    bpy.context.collection.objects.link(rig)
    rig.select_set(True)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    for key,parent in parents.items():
        b = bones.edit_bones.new(key)
        b.head = parts[key].location
        b.tail = b.head+Vector((0,0,.08))
        if parent:
            b.parent = bones.edit_bones[parent]
    bpy.ops.object.mode_set(mode='OBJECT')
    for key,obj in parts.items():
        obj.name = 'Silk'+key
        groups = {name:obj.vertex_groups.new(name=name) for name in parts}
        for v in obj.data.vertices:
            p = v.co+obj.location
            secondary = None
            w = 0
            if key.startswith('Arm'):
                if p.z<1.277:
                    secondary,w = 'Cuff'+key[-1], (1.277-p.z)/.168
                elif p.z>1.46 and abs(p.x)<.213:
                    secondary,w = 'Torso',(.213-abs(p.x))/.11
            elif key.startswith('Foot'):
                secondary,w = 'Shin'+key[-1],(.619-p.z)/.174
            elif key.startswith('Shin'):
                secondary,w = 'Foot'+key[-1],(p.z-.445)/.174
            elif key.startswith('Cuff'):
                secondary,w = 'Arm'+key[-1],(p.z-1.109)/.168
            elif key.startswith('Hand'):
                secondary,w = 'Cuff'+key[-1],(p.z-.903)/.05
            elif key.startswith('Boot'):
                secondary,w = 'Shin'+key[-1],(p.z-.084)/.078
            w = min(1,max(0,w))
            w = w*w*(3-2*w)
            if w:
                groups[secondary].add([v.index],w,'REPLACE')
            groups[key].add([v.index],1.-w,'REPLACE')
        obj.parent = rig
        obj.modifiers.new('Skin','ARMATURE').object = rig
    bpy.ops.object.select_all(action='DESELECT')
    for obj in parts.values():
        obj.select_set(True)
    bpy.context.view_layer.objects.active = parts['Torso']
    bpy.ops.object.join()
    bpy.context.object.name = 'Raiment'


def hamlet():
    # Whitewashed, timber-framed houses around the ferry.
    block((0,0,.25),(7.8,5.3,.55),stone)
    block((0,0,2.08),(7.32,4.81,3.32),'f2e4cd')
    for s in [-1,1]:
        for x in [-3.55,-1.08,1.08,3.55]:
            block((x,s*2.42,2.1),(.21,.24,3.67),wood)
        for z in [.68,3.28,3.66]:
            block((0,s*2.45,z),(7.62,.18,.18),wood)
        for x in [-2.28,2.28]:
            block((x,s*2.443,2.2),(1.74,.08,1.77),'603028')
            block((x,s*2.505,2.2),(1.55,.05,1.57),'efac63')
            for k in range(-3,4):
                block((x+k*.217,s*2.56,2.2),(.048,.063,1.63),wood)
                block((x,s*2.56,2.2+k*.217),(1.63,.063,.048),wood)
        block((0,s*2.48,1.86),(1.94,.18,2.78),red)
        block((0,s*2.59,1.86),(.069,.12,2.78),wood)
        for k in [-1,1]:
            oval((k*.21,s*2.63,1.83),(.078,.09,.08),gold)
            lantern(k*3.36,s*2.89,3.,.76)
        for j in range(3):
            block((0,s*(2.67+j*.34),.21-.069*j),(2.31,.41,.43-.14*j),pale)
    eaves(0,0,3.66,4.51,3.43,1.68)
    emit('Dwelling')
    save('hamlet')
    for i in range(7):
        p = Vector((rand(-.72,.72),rand(-.61,.61),-.4))
        step = Vector((rand(-.13,.13),rand(-.1,.1),rand(.55,.79)))
        for j in range(11):
            q = p+step
            r = .076-j*.004
            line(p,q,r,'457853',r-.005,7)
            line(q-step*.045,q,r+.005,'86ac72',n=7)
            if j>=4:
                d = Vector((rand(-1.,1.),rand(-.9,.9),rand(.28,.94)))
                line(q,q+d,.022,'40704e',.005,5)
                for k in range(11):
                    tip = q+d*rand(.4,1.1)
                    a = rand(0,tau)
                    v = Vector((cos(a)*.63,sin(a)*.63,rand(-.48,.13)))
                    mid = tip+v*.45+Vector((0,0,.073))
                    w = Vector((-v.y,v.x,0))*.115
                    idx = len(verts)
                    verts.extend([tip,mid-w,tip+v,mid+w])
                    surface([idx,idx+1,idx+2,idx+3],rng.choice(['245350','29664c','548042','94b756']))
            p = q
    emit('Bamboo')
    save('bamboo')


def mirror_lake():
    # A river skiff with a curved gunwale, slatted deck and woven awning.
    def hull(t, side, rim=1.):
        return (t*3.26, side*(.99-.89*t**4)*rim, .36+.49*t**4)
    for i in range(32):
        a,b = i/16-1, (i+1)/16-1
        t = (a+b)/2
        x,y,z = hull(t,1)
        block((x,0,z-.13),(.197,1.91*y,.064),rng.choice(['825138','70442f','885a3a']),(0,-.55*t**3,0))
        for s in (-1,1):
            def plank(u,k):
                px,py,pz = hull(u,s)
                return (px*(1-.059*k),py*(1-.66*k),pz-.77*k)
            for j in range(4):
                v = len(verts)
                verts.extend([plank(a,j/4),plank(b,j/4),plank(b,(j+1)/4),plank(a,(j+1)/4)])
                surface([v,v+1,v+2,v+3],['733124','563322','4b261c','361d18'][j])
            line(hull(a,s),hull(b,s),.052,'b98747')
    for i in range(26):
        a = pi*i/25
        p = (-1.92, .88*cos(a), .44+1.33*sin(a))
        line(p,(.28,p[1],p[2]),.079,rng.choice(['ad844c','b99057','977046']),n=7)
        if i:
            for x in [-1.94,-1.34,-.49,.3]:
                line((x,old[1]*1.06,old[2]*1.04),(x,p[1]*1.06,p[2]*1.04),.046,wood)
        old = p
    for i in range(6):
        ring((1.62,0,.32+i*.021),.32,.023,'cd9855',True,20)
    line((2.45,0,.31),(2.45,0,1.95),.04,wood)
    line((2.45,0,1.95),(2.45,.58,1.95),.04,wood)
    lantern(2.45,.46,1.54,.52)
    line((1.7,.51,.52),(-1.,1.92,-.2),.032,'a86940')
    emit('Skiff')
    save('skiff')
    for side in (-1,1):
        for depth in (-1,1):
            x,y = side*1.32,depth*.96
            block((x,y,.12),(.57,.57,.51),stone)
            line((x,y,.36),(x,y,3.43),.14,red,.117,16)
            for h in [.45,.55,2.98,3.2]:
                line((x,y,h),(x,y,h+.062),.158,gold,n=16)
            line((x,y,2.51),(x-side*.65,y,3.24),.081,wood)
            lantern(x+side*.29,y*1.17,2.64,.55)
        block((0,side*.96,3.27),(3.64,.29,.22),wood)
        block((side*1.32,0,3.41),(.31,2.98,.23),red)
    eaves(0,0,3.49,2.22,1.75,.96)
    block((0,0,3.26),(.21,2.32,.32),wood)
    line((0,0,2.5),(0,0,3.25),.042,gold)
    turn((0,0,1.51),[(0,.49,.49),(.17,.42,.42),(.66,.37,.37),(.78,.18,.18)],'a27b40',24)
    for h,r in [(1.52,.49),(1.64,.44),(2.06,.39),(2.17,.38)]:
        ring((0,0,h),r,.033,gold,True)
    ring((0,0,2.41),.166,.044,'c49346')
    line((0,0,1.54),(0,0,.83),.03,red)
    oval((0,0,.91),(.064,.064,.19),red)
    emit('Belfry')
    save('belfry')
    for x in (-1.48,1.48):
        for y in (-.78,.78):
            line((x,y,0),(x,y,2.26+.22*y),.054,wood)
            block((x*.86,y*.64,.42),(.12,.12,.84),wood)
        lantern(x,-.77,1.79,.45)
    for y in (-.78,.78):
        line((-1.6,y,2.26+.22*y),(1.6,y,2.26+.22*y),.047,wood)
    for i in range(17):
        x = (i-8)*.2
        fabric = '97342b' if i%4 else 'e4b878'
        for j in range(8):
            y = -1.+j*.25
            block((x,y,2.28+.22*y-.125*cos(y*2)),(.205,.29,.027),fabric,
                  (.22+.25*sin(y*2),0,0))
        block((x,-1.1,2.-.03*cos(i*2)),(.196,.032,.23+.04*cos(i*2)),fabric)
        block((x,0,.85),(.19,1.29,.08),rng.choice(['835433','79512c','653921']))
    for i in range(3):
        x = i*.86-.86
        turn((x,0,.88),[(0,.33,.32),(.2,.41,.41)],'bc8545')
        for j in range(5):
            ring((x,0,.89+j*.048),.34+.018*j,.011,'63361c',True,24)
        for j in range(39):
            a = j*2.4
            r = .055*j**.5
            oval((x+r*cos(a),r*sin(a),1.27-r*.56),(.07,.07,.063),
                 ['ee8827','aca43d','bc3834'][i],n=7)
    emit('Market')
    save('market')
    for i in (-1,1):
        line((i*2,0,0),(i*2,0,2.7),.045,'845030')
    line((-2.1,0,2.55),(2.1,0,2.55),.039,'755935')
    for j,col in enumerate(['984032','20706a','d7b78a','364967']):
        for i in range(15):
            x = j-1.85+i*.05
            block((x,.04*sin(i*1.4),1.78+.07*cos(i*.6+j)),
                  (.065,.08,1.54-.14*cos(i*.6+j)),col)
    emit('Dyeworks')
    save('dyeworks')
    # Open ground floor beneath the island pagoda. Local -Y faces the pier.
    block((0,0,-.11),(10.,8.,.22),dark)
    for i in range(24):
        block((0,i*.33-3.8,.008),(9.93,.32,.022),rng.choice(['68352b','713a2b','64312b']))
    for s in [-1,1]:
        for x in [-4.62,-2.46,2.46,4.62]:
            y = s*3.4
            line((x,y,0),(x,y,4.62),.19,red,n=16)
            for z in [.13,.44,3.62,4.05]:
                line((x,y,z),(x,y,z+.11),.25,gold if z>.3 else stone,n=16)
            line((x,y,3.3),(x,y-s*.72,4.21),.098,wood)
            if y<0:
                lantern(x*.85,y,3.18,.77)
        block((0,s*3.4,4.22),(10.8,.4,.44),red)
        block((0,s*3.18,4.15),(10.75,.042,.065),gold)
        block((s*4.81,0,2.25),(.22,7.65,4.5),wood)
        for y in [-2.12,0,2.12]:
            block((s*4.67,y,2.27),(.08,1.62,2.6),light)
            for i in range(7):
                block((s*4.56,y+.245*(i-3),2.27),(.085,.048,2.7),red)
            for i in range(7):
                block((s*4.57,y,2.27+.4*(i-3)),(.082,1.63,.057),wood)
    block((0,3.82,2.24),(9.72,.23,4.49),dark)
    block((0,0,4.58),(10.3,8.39,.24),wood)
    for i in range(13):
        block((i*.78-4.68,0,4.37),(.17,8.2,.24),red)
    for i in range(3):
        x = 3.*(i-1)
        block((x,3.6,2.2),(2.61,.12,3.72),'652728')
        radius = [.74,.59,.68][i]
        line((x,1.88,3.34),(x,1.88,4.53),.052,gold)
        turn((x,1.88,1.42),[(0,radius,radius),(.29,.58,.58),(1.29,.51,.51),
             (1.54,.41,.41),(1.66,.22,.22)],'a67135',36)
        for z,r in [(1.45,radius),(1.64,.65),(2.5,.54),(2.72,.53)]:
            ring((x,1.88,z),r,.043,gold,True)
        ring((x,1.88,3.24),.217,.061,gold)
        for j in range(i+1):
            oval((x+.196*(j-i*.5),1.33,2.17),(.075,)*3,light)
        line((x,1.88,1.65),(x,1.88,.65),.055,red)
        oval((x,1.88,.75),(.123,.123,.22),red)
        ring((x,.54,.042),.93,.016,gold,True)
    for i in range(48):
        x = i*.225-5.26
        for k in [-1,1]:
            line((x,k*4.53,4.38+.32*(x/5.3)**6),(x*.86,k*2.83,5.09),.15,roof)
    emit('BellChamber')
    save('bell_chamber')


def bamboo_mill():
    cedar, shade, rim = '945331', '462a23', 'cd8c4a'
    # Two bound rims with scoops between them. The shaft is local Y (Godot Z).
    for side in [-1, 1]:
        y = side*.47
        for r, thick, color in [(1.94,.101,shade),(2.07,.074,cedar),(2.12,.032,rim),(.49,.066,cedar)]:
            ring((0,y,0),r,thick,color,n=64)
        for i in range(16):
            a = tau*i/16
            def point(r, angle):
                return (cos(angle)*r,y,sin(angle)*r)
            line(point(.18,a),point(2.06,a),.068,cedar,.049,8)
            line(point(.54,a+.31),point(1.92,a),.031,rim,n=7)
            oval(point(1.96,a),(.106,.128,.106),gold,n=8)
    for i in range(32):
        a = i*tau/32
        block((2.19*cos(a),0,2.19*sin(a)),(.46,1.21,.068),rng.choice([cedar,'754028','894129']),(0,-a-.23,0))
        block((2.36*cos(a),0,2.36*sin(a)),(.054,1.23,.122),rim,(0,-a,0))
    for depth,r,c in [(1.48,.177,shade),(.69,.32,cedar),(.74,.254,rim),(.79,.21,shade)]:
        line((0,-depth,0),(0,depth,0),r,c,n=18)
    emit('Rotor')
    save('waterwheel')
    for s in [-1,1]:
        for p in [-1,1]:
            line((1.45*p,s*1.16,-2.86),(0,s*1.16,.28),.135,shade,.117,8)
            block((1.43*p,s*1.16,-2.33),(.7, .75,1.17),stone)
        block((0,s*1.16,-.27),(1.98,.31,.22),cedar)
        block((0,s*1.16,.25),(1.41,.35,.14),cedar)
        for j in [-1,1]:
            line((j*.25,s*1.16,-.38),(j*.25,s*1.16,.34),.056,rim)
    emit('Axle')
    save('mill_frame')
    for i in range(50):
        y = (i-24.5)*.36
        block((0,y,-.095),(3.7,.348,.19),rng.choice([cedar,'77462f','985e3c','995637']),cut=.021)
    for s in [-1,1]:
        x = 1.73*s
        block((x,0,-.26),(.21,18.,.27),shade)
        for i in range(9):
            y = -8.+2*i
            line((x,y,-1.6),(x,y,1.1),.108,'6e472a')
            for z in [.16,.83,.9,1.08]:
                line((x,y,z),(x,y,z+.057),.12,rim)
            if i==8:
                continue
            for z in [.29,.91]:
                line((x,y,z),(x,y+2,z),.066,'a57739',n=8)
            for j in [-1,1]:
                line((x,y+1+j*.89,.29),(x,y+1-j*.89,.87),.028,cedar,n=7)
    emit('Walk')
    save('bamboo_walk')
    line((0,0,1.1),(0,0,2.41),.062,shade)
    line((0,0,2.26),(.53,0,2.47),.046,cedar)
    lantern(.42,0,1.97,.55)
    emit('BridgeLantern')
    save('bridge_lantern')
    for k in [-1,1]:
        x = k*.87
        block((x,0,1.31),(.21,.29,2.78),shade)
        block((x,0,.21),(.43,.57,.48),stone)
        block((x,0,2.46),(.29,.43,.15),rim)
    block((0,0,2.64),(2.47,.43,.27),cedar)
    line((-1.22,0,1.49),(1.14,0,1.49),.106,rim)
    lantern(1.1,0,2.12,.48)
    emit('Winch')
    ring((0,-.33,1.49),.58,.064,shade)
    for k in range(8):
        a = k*tau/8
        line((0,-.33,1.49),(.72*cos(a),-.33,1.49+.72*sin(a)),.039,rim,n=8)
    line((0,-.46,1.49),(0,.04,1.49),.168,gold)
    emit('Crank',(0,-.33,1.49))
    save('sluice')
    for s in [-1,1]:
        block((0,s*1.73,1.23),(.49,.39,3.95),shade)
        block((0,s*1.73,.19),(.82,.84,1.53),stone)
        block((0,s*1.73,3.17),(.62,.54,.17),rim)
        line((0,s*1.73,1.96),(0,s*.93,2.9),.088,cedar)
    block((0,0,2.96),(.56,4.44,.28),cedar)
    emit('Spillway')
    for i in range(6):
        block((.22,0,i*.244-.26),(.15,3.38,.235),cedar if i%2 else '78412a')
    for s in [-1,1]:
        block((.34,s*1.12,.34),(.086,.13,1.58),shade)
        for i in range(3):
            oval((.39,s*1.12,i*.48-.14),(.047,.051,.051),rim,n=7)
    emit('Gate')
    save('spillway')
    for i in range(61):
        a, radius = rand(0,tau), rand(0,.47)
        root = Vector((radius*cos(a),radius*sin(a),-.07))
        axis = Vector((cos(a),sin(a),0))
        side = Vector((-sin(a),cos(a),0))*rand(.012,.032)
        h = rand(.46,1.21)-radius*.6
        start = len(verts)
        for j in range(5):
            t = j*.25
            center = root+axis*(t*t*(radius+.15))+Vector((0,0,h*t*(1.-t*radius)))
            verts.extend([center+side*(1.-t*t),center-side*(1.-t*t)])
            if j:
                k = start+(j-1)*2
                surface([k,k+1,k+3,k+2],['204036','41633a','728539','9caa52'][j-1])
        if i%13==0:
            tip = root+axis*.18+Vector((0,0,h+.27))
            line(root,tip,.009,'7a7437',n=5)
            oval(tip,(.034,.034,.136),'aa6932',n=6)
    emit('Rush')
    save('rush')


if '--mill' in sys.argv:
    bamboo_mill()
elif '--lake' in sys.argv:
    mirror_lake()
elif '--walker' in sys.argv:
    swordsman()
    guide()
else:
    gate()
    props()
    sanctum()
    traveler(False)
    swordsman()
    guide()
    guardian()
    guardian(True)
    maple()
    trail()
    hamlet()
