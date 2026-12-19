"""Small 8-bit PNG bridge for local, trusted art. Straight alpha, no color conversions."""
import struct as st, zlib
from pathlib import Path
import numpy as np
SIG=b'\x89PNG\r\n\x1a\n'

def save(path,a):
    a=np.asarray(a)
    if a.ndim!=3 or a.shape[2]!=4 or a.dtype!=np.uint8: raise ValueError("need H,W,4 uint8")
    h,w=a.shape[:2]
    def chunk(k,d):
        return st.pack('>I',len(d))+k+d+st.pack('>I',zlib.crc32(k+d))
    raw=b''.join(b'\x00'+r.tobytes() for r in a)
    Path(path).write_bytes(SIG+chunk(b'IHDR',st.pack('>IIBBBBB',w,h,8,6,0,0,0))+
                           chunk(b'IDAT',zlib.compress(raw,6))+chunk(b'IEND',b''))

def read(path):
    with open(path,'rb') as f:
        if f.read(8)!=SIG:raise ValueError('need PNG')
        buf=bytearray()
        while True:
            size,tag=st.unpack('>I4s',f.read(8))
            if size>268435456:raise ValueError('chunk too large')
            d=f.read(size)
            if zlib.crc32(tag+d)!=st.unpack('>I',f.read(4))[0]:raise ValueError('PNG CRC')
            if tag==b'IHDR':
                w,h,b,t,c,m,i=st.unpack('>IIBBBBB',d)
                if b!=8 or t not in (0,2,4,6) or c or m or i or w*h>36000000:
                    raise ValueError('export non-interlaced 8-bit gray, RGB, GA or RGBA')
                n={0:1,2:3,4:2,6:4}[t]
            if tag==b'tRNS':raise ValueError('export with explicit alpha')
            if tag==b'IDAT':buf.extend(d)
            if tag==b'IEND':break
    size=h*(w*n+1)
    z=zlib.decompressobj()
    raw=z.decompress(buf,size+1)
    if len(raw)!=size or not z.eof:raise ValueError('PNG payload')
    out=np.empty((h,w*n),np.uint8)
    for y in range(h):
        j=y*(w*n+1)
        row=bytearray(raw[j+1:j+1+w*n])
        k=raw[j]
        if k==1:
            out[y]=np.cumsum(np.frombuffer(row,np.uint8).reshape(w,n),axis=0,dtype=np.uint8).ravel()
        elif k==2:
            out[y]=np.frombuffer(row,np.uint8)+(out[y-1] if y else 0)
        else:
            if k in (3,4):
                prev=out[y-1].tobytes() if y else bytes(w*n)
                for x in range(w*n):
                    a=row[x-n] if x>=n else 0
                    b=prev[x]
                    if k==3:v=(a+b)//2
                    else:
                        c=prev[x-n] if x>=n else 0
                        pa,pb,pc=abs(b-c),abs(a-c),abs(a+b-c-c)
                        v=a if pa<=pb and pa<=pc else b if pb<=pc else c
                    row[x]=(row[x]+v)&255
            elif k!=0:raise ValueError('PNG filter')
            out[y]=np.frombuffer(row,np.uint8)
    a=out.reshape(h,w,n)
    rgb=a[:,:,:3] if n>2 else np.repeat(a[:,:,:1],3,axis=2)
    alpha=a[:,:,-1:] if n in (2,4) else np.full((h,w,1),255,np.uint8)
    return np.concatenate((rgb,alpha),axis=2)

def mask(p):
    a=read(p)
    if (a[:,:,3]!=255).any():return a[:,:,3]>=128
    if not ((a[:,:,0]==a[:,:,1]) & (a[:,:,1]==a[:,:,2])).all():
        raise ValueError('opaque color image is not a matte')
    return a[:,:,0]>=128
