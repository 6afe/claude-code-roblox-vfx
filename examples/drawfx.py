"""Procedural blocking sheets, no runtime, image library or external assets required."""
from math import sin,cos,pi,tau,ceil
from pathlib import Path
import argparse,json,numpy as np
from pngio import save

PALETTES={'aura':'2C279A 00B8F5 86FFF4 FFFFF4','explosion':'722142 E64E24 FFB936 FFFCE1',
'slash':'4B1369 C751FA 67EBFF FFFFFF','beam':'2120AD 018CFF 63F4FF F1FFFC',
'heal':'136450 26CA84 A2FF70 F9FFE8','sakura':'972461 DB427B FF96B4 FFF0E8',
'time':'443467 466BA8 FFB740 FFF5BA'}
EX={'aura':[0,0,2,2,4,4,6,7,8,8,10,10,12,12,14,15],
'explosion':[0,1,2,3,4,5,6,6,8,8,10,10,12,12,14,15],
'slash':[0,0,2,3,4,5,6,7,8,8,10,10,12,12,14,15],
'beam':[0,1,2,3,4,5,6,6,8,9,10,10,12,13,14,15],
'heal':[0,0,2,2,4,4,6,6,8,8,10,10,12,12,14,14],
'sakura':[0,0,2,2,4,4,6,7,8,8,10,10,12,12,14,14],
'time':[0,0,2,2,4,4,6,7,8,8,8,11,12,13,14,15]}

def frame(kind,k,colors,res,seed,ink=None):
    N=res*2
    a=np.zeros((N,N,4),np.uint8)
    ph=tau*k/16
    phase=seed*0.731
    t=k/15
    def poly(points,c,alpha=255):
        pts=[(x*N/256,y*N/256) for x,y in points]
        p=pts[-1];edges=[]
        for q in pts:
            if p[1]!=q[1]:
                l,h=sorted((p,q),key=lambda r:r[1])
                edges.append((l[1],h[1],l[0],(h[0]-l[0])/(h[1]-l[1])))
            p=q
        for j in range(max(0,ceil(min(y for x,y in pts)-.5)),min(N,ceil(max(y for x,y in pts)-.5))):
            y=j+.5
            xs=sorted(x+(y-lo)*s for lo,hi,x,s in edges if lo<=y<hi)
            for l,r in zip(xs[::2],xs[1::2]):
                a[j,max(0,ceil(l-.5)):max(0,ceil(r-.5))]=(*colors[c],alpha)
    def at(x,y,r,b):return (x+r*cos(b),y+r*sin(b))
    def arc(x,y,r,w,u,v,c,taper=False,alpha=255):
        ps=[u+(v-u)*j/32 for j in range(33)]
        def half(s):
            return [at(x,y,r+s*w*.5*(sin(pi*j/32)**.65 if taper else 1),b) for j,b in enumerate(ps)]
        poly(half(1)+half(-1)[::-1],c,alpha)
    def star(x,y,r,b,c,n=4,m=.24,alpha=255):
        poly([at(x,y,r*(m if j%2 else 1),b+j*pi/n) for j in range(2*n)],c,alpha)
    if kind=='aura':
        # A rising broken crown. Leave the central actor window transparent.
        for side in (-1,1):
            for j in range(4):
                lift=(k/16+.25*j+.085*side)%1
                y=176-126*lift
                x=128+side*(43+17*sin(ph+.65*j+side))
                length=22+32*sin(pi*lift)
                for c,z in [(0,1),(1,.82),(2,.61),(3,.23)]:
                    poly([(x+side*dx*z,y-dy*length*z) for dx,dy in
                        [(-6,0),(-15,.42),(-7,.34),(-10,1),(3,.48),(9,.66),(7,.24),(3,0)]],c)
        # 2 independent banks. Each polygon has a split, a hook and a concave return.
        for z in [-1,1]:
            for i in range(7):
                f=ph+phase+i*1.77+z*.84
                x=128+z*(19+8*i+4*sin(f))
                y=226-11*i+6*sin(f*2)
                L=65+53*sin(.48*i)+19*sin(f)+8*cos(3*f)
                w=18+4*sin(f+2)
                skew=z*(13+12*sin(f+1))
                for c,sc in enumerate([1,.84,.61,.31]):
                    if c==3 and i%2:continue
                    pts=[(-.85,0),(-1,.38),(-.42,.33),(-.85,.73),(-.06,.56),
                         (.33,1),(.9,.48),(.36,.54),(.95,.24),(.51,0)]
                    poly([(x+z*w*u*sc+skew*h*sc,y-L*h*sc) for u,h in pts],c)
            for j in range(5):
                h=(k/16+.21*j+.07*z)%1
                x=128+z*(77+13*sin(phase+j+ph))
                y=206-h*176
                poly([(x-3,y),(x+2,y-14),(x+4,y-3),(x,y+5)],2)
        arc(128,175,53,9,.08*pi,.92*pi,2,True)
    if kind=='explosion':
        radius=[8,17,44,84,105,109,105,105,98,98,94,94,85,85,76,62][k]
        for c,s in enumerate([1,.86,.64,.39]):
            pts=[]
            for j in range(30):
                b=j*tau/30+phase
                r=radius*s*(.88+.103*sin(17*j+ph) if j%2 else .52+.10*sin(j+ph))
                pts.append(at(128,128-18*t,r,b))
            if k<12:poly(pts,c,255 if k<6 else (202 if k<8 else 130 if k<10 else 51))
        for i in range(9):
            b=i*tau/9+phase
            x,y=at(128,128-23*t,min(81,radius*.71),b)
            if k>=4:
                drift=4*(k-4)
                x,y=at(x,y-drift*.35,min(drift,27),b)
                star(x,y,(13+11*sin(pi*t))*(1-.85*t),b,1+i%2,7,.62,round(255*(1-t)**.65))
        if 2<=k<=8:arc(128,128,min(111,38+12*k),max(2,12-k),0,tau,3)
    if kind=='slash':
        start=2.62+2.91*max(0,(k-5)/10)
        end=2.91+2.99*min(1,(k+1)/7)
        w=2+44*sin(pi*t)**1.4
        for c,s in enumerate([1,.73,.49,.20]):arc(128,128,84,w*s,start,end,c,True,round(255*(1-t**4)))
        if 3<=k<=12:arc(128,128,108,4,start-.22,end-.29,2,True)
        if k<9:star(*at(128,128,84,end),10+9*sin(pi*t),end,3)
    if kind=='beam':
        length=min(220,16+68*max(0,k-1))
        width=[5,13,24,35,29,25,21,21,24,20,18,18,13,8,4,1][k]
        for c,s in enumerate([1,.77,.45,.19]):
            p=[]
            for z in [-1,1]:
                for j in (range(13) if z==1 else reversed(range(13))):
                    p.append((20+length*j/12,128+z*s*width*(1+.16*sin(j*3+ph*3+z))))
            poly(p,c,round(255*min(1,(15-k)/4)))
        if k<15:star(22,128,min(17,width),ph,3,7,.4)
        if 3<k<15:arc(225,128,13,5,-pi/2,pi/2,2,False,round(255*min(1,(15-k)/4)))
    if kind=='heal':
        for j in range(3):
            h=(k/16+j/3)%1
            arc(128,166-h*80,52+24*h,8,ph+j*2,ph+j*2+4.7,1+j%2,True)
        for i in range(8):
            h=(i*.38+k/16)%1
            x=128+75*sin(phase+i*2.2)
            y=216-h*173
            star(x,y,4+13*sin(pi*h),0,3 if i%2 else 2,4,.3)
        for w,h in [(14,39),(39,14)]:
            poly([(128+w*u,128+h*v) for u,v in [(-1,-1),(-1,1),(1,1),(1,-1)]],3)
    if kind=='sakura':
        for j in range(15):
            h=(k/16+j*.381)%1
            b=ph+phase+j*2.117
            x=128+56*sin(phase+j*1.783)+31*sin(b)
            y=38+177*h
            s=(.38+.57*sin(h*pi))*(1+.18*sin(j))
            for c,f in [(0,1),(1,.91),(2,.76),(3,.40)]:
                pts=[(0,16),(-11,4),(-12,-8),(-6,-14),(0,-8),(6,-15),(12,-8),(10,6)]
                pts=[(u*(.2+.8*abs(cos(b))),v) for u,v in pts]
                poly([(x+s*f*(u*cos(b)-v*sin(b)),y+s*f*(v*cos(b)+u*sin(b))) for u,v in pts],c,round(255*sin(h*pi)**.56))
    if kind=='time':
        r=48+50*min(1,k/6)-30*max(0,k-11)/4
        opacity=round(255*min(1,(16-k)/5))
        for j in range(12):
            b=j*pi/6+ph
            arc(128,128,r,8,b,b+.44,2 if j%3 else 3,False,opacity)
            arc(128,128,r*.70,3,-b,-b+.32,1,False,opacity)
            star(*at(128,128,r-13,b),7 if j%3==0 else 3,b,3,4,.44,opacity)
        for b,sc in [(ph*2-1.57,.86),(-ph,.53)]:
            poly([at(128,128,r*sc,b),at(128,128,6,b+pi/2),at(128,128,10,b+pi),at(128,128,6,b-pi/2)],3,opacity)
    if ink:
        if ink.get('replace'):a[:]=0
        for tone,points in ink['cels'][str(k)]:
            if not 0<=tone<4 or len(points)<3 or any(not 3<=v<=253 for point in points for v in point):raise ValueError('stroke')
            poly(points,tone)
    # 2x box filtering in premultiplied coverage. Restore straight RGB for export.
    p=a.reshape(res,2,res,2,4).astype(np.float32)
    p[:,:,:,:,:3]*=p[:,:,:,:,3:4]
    p=p.mean(axis=(1,3))
    p[:,:,:3]/=np.maximum(p[:,:,3:4],.0001)
    return np.clip(p.round(),0,255).astype(np.uint8)

def build(out,name,res,seed,palette=None,ink=None):
    colors=[tuple(bytes.fromhex(h)) for h in (palette or PALETTES[name]).split()]
    if len(colors)!=4 or any(len(c)!=3 for c in colors):raise ValueError('four RRGGBB required')
    frames={k:frame(name,k,colors,res,seed,ink) for k in sorted(set(EX[name]))}
    tiles=[frames[i] for i in EX[name]]
    grid=np.vstack([np.hstack(tiles[i:i+4]) for i in range(0,16,4)])
    save(out/(name+'.png'),grid)
    a=np.stack([p[:,:,3] for p in tiles])>15
    changes=[round(float(np.count_nonzero(x^y)/max(1,(x|y).sum())),3) for x,y in zip(a,a[1:])]
    return dict(cell=res,keys=EX[name],colors=colors,seed=seed,alpha_change=changes,
        min_pixels=int(a.sum((1,2)).min()),border_pixels=int(a[:,[0,-1],:].sum()+a[:,:,[0,-1]].sum()))

if __name__=='__main__':
    p=argparse.ArgumentParser()
    p.add_argument('out',type=Path)
    p.add_argument('--fx',choices=[*EX,'all'],default='all')
    p.add_argument('--cell',type=int,choices=[128,256],default=256)
    p.add_argument('--seed',type=int,default=5)
    p.add_argument('--ink',type=Path)
    p.add_argument('--palette')
    o=p.parse_args()
    o.out.mkdir(parents=True,exist_ok=False)
    ink=json.loads(o.ink.read_text()) if o.ink else None
    if ink and o.fx=='all':raise ValueError('one exposure sheet per theme')
    report={n:build(o.out,n,o.cell,o.seed,o.palette,ink) for n in (EX if o.fx=='all' else [o.fx])}
    (o.out/'atlas.json').write_text(json.dumps(report,indent=2))
    from cel_gate import run
    run(o.out)
    print({k:(v['min_pixels'],v['border_pixels']) for k,v in report.items()})
