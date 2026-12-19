"""Check decoded atlas pixels, including held frames and downsampled mobile read."""
import json,sys,math
from pathlib import Path
import numpy as np
from pngio import read
def audit(name,im,keys,studs):
    if im.shape not in [(512,512,4),(1024,1024,4)] or len(keys)!=16 or len(set(keys))<8:raise ValueError('grid')
    n=im.shape[0]//4
    frames=im.reshape(4,n,4,n,4).transpose(0,2,1,3,4).reshape(16,n,n,4)
    alpha=frames[:,:,:,3]/255
    m=alpha>.06
    if m[:,[0,-1]].any() or m[:,:,[0,-1]].any():raise ValueError('bleed')
    # A single transparent final exposure is deliberate on fading one-shots.
    live=m[:-1] if name in ('explosion','slash','beam') else m
    if not live.any(axis=(1,2)).all() or m.mean()>.68:raise ValueError('coverage')
    if len(set(f.tobytes() for f in frames))!=len(set(keys)):raise ValueError('frozen or changed hold')
    changes=[]
    for i in range(16):
        if not np.array_equal(frames[i],frames[keys.index(keys[i])]):raise ValueError('hold')
        if i and keys[i]!=keys[i-1]:
            changes.append((m[i]^m[i-1]).sum()/(m[i]|m[i-1]).sum())
    if np.median(changes)<.075:raise ValueError('static silhouette')
    if name=='aura':
        if m[:,n//3:n*2//3,n*46//100:n*54//100].mean()>.24:raise ValueError('blocked avatar')
        # At least four independent upper crown intersections.
        runs=np.diff(m[:,:n//2].astype(int),axis=2)==1
        if np.median(runs.sum(axis=2).max(axis=1))<4:raise ValueError('egg contour')
    report=dict(distinct=len(set(keys)),median_change=round(float(np.median(changes)),4))
    for dist in (40,60):
        px=round(720*studs/(2*dist*math.tan(math.radians(35))))
        # Box average with equal area bins, calculated on the actual alpha.
        counts=[]
        for a in alpha:
            if px>n:
                idx=np.minimum(((np.arange(px)+.5)*n/px).astype(int),n-1)
                a=a[np.ix_(idx,idx)]
            grid=np.array_split(a,px,axis=0)
            small=np.stack([p.mean(axis=0) for p in grid])
            small=np.stack([p.mean(axis=1) for p in np.array_split(small,px,axis=1)])
            counts.append(int((small>.35).sum()))
        if np.median(counts)<12:raise ValueError('distance coverage')
        report[str(dist)]=dict(projected_width=px,median_ink_pixels=float(np.median(counts)))
    return report
def run(root):
    info=json.loads((root/'atlas.json').read_text())
    results={}
    for name,rec in info.items():
        im=read(root/(name+'.png'))
        args=(rec['keys'],dict(aura=6,explosion=10,beam=8,slash=7,heal=5,sakura=8,time=8)[name])
        results[name]=audit(name,im,*args)
        for bad in [np.zeros_like(im),np.tile(im[:len(im)//4,:len(im)//4],(4,4,1)),np.roll(im,len(im)//8,0)]:
            try:audit(name,bad,*args)
            except ValueError:continue
            raise AssertionError('mutation escaped')
    if not results:raise ValueError('empty report')
    print(json.dumps(results,indent=2))
if __name__=='__main__':run(Path(sys.argv[1]))
