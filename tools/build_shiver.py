"""Build the JotLight static Song face. Uses only the Python standard library."""
from pathlib import Path
from struct import unpack_from, pack, pack_into, iter_unpack
from random import Random
import math, sys

base = Path(__file__).resolve().parents[1]
fonts = base / 'assets/fonts'
src = Path(sys.argv[1] if len(sys.argv) > 1 else 'C:/Windows/Fonts/NotoSerifSC-VF.ttf').read_bytes()
def u(data,off=0): return unpack_from('>H',data,off)[0]
def i(data,off=0): return unpack_from('>h',data,off)[0]
def d(data,off=0): return unpack_from('>I',data,off)[0]
def h(*ints): return pack('>'+str(len(ints))+'H',*ints)
def s(*ints): return pack('>'+str(len(ints))+'h',*ints)
def l(*ints): return pack('>'+str(len(ints))+'I',*ints)
def pad(t): return t+bytes(-len(t)%4)
def checksum(t): return sum(j[0] for j in iter_unpack('>I',pad(t)))&0xffffffff
tables={k.decode():src[p:p+size] for k,x,p,size in iter_unpack('>4sIII',src[12:12+u(src,4)*16])}
assert i(tables['head'],50)==1 and u(tables['head'],18)==1000
assert u(tables['maxp'],4)==u(tables['hhea'],34)
c=tables['cmap']
off=next(p for a,b,p in iter_unpack('>HHI',c[4:4+8*u(c,2)]) if (a,b)==(3,10))
assert u(c,off)==12
cm={}
for a,b,g in iter_unpack('>III',c[off+16:off+d(c,off+4)]):
    for cp in range(a,b+1): cm[cp]=g+cp-a
chars=set(range(32,127))|set(range(0xff01,0xff5f))|set(range(0x3000,0x3040))
for sub,ext in [('scripts','*.gd'),('scenes','*.tscn')]:
    for f in (base/sub).rglob(ext):
        chars.update(map(ord,f.read_text(encoding='utf-8-sig')))
chars.update(map(ord,'凌晨三点影子不跟我优畜评优手册，。！？：“”‘’（）／《》【】、…—–·°±×÷∞≈≠≤≥▲△▼▽○●◇◆→←↓↑↔✓☆★¥￥　\xa0'))
chars={n for n in chars if n>=32}
def raw(g):
    p,q=unpack_from('>II',tables['loca'],4*g)
    return tables['glyf'][p:q]
def composite_parts(t):
    p=10
    while True:
        flags,g=unpack_from('>HH',t,p)
        yield p+2,g
        p+=4+(4 if flags&1 else 2)+(2 if flags&8 else 4 if flags&64 else 8 if flags&128 else 0)
        if not flags&32: break
def decoded(t):
    count=i(t)
    ends=unpack_from('>'+str(count)+'H',t,10)
    p=10+2*count
    p+=2+u(t,p)
    flags=[]
    while len(flags)<=ends[-1]:
        byte=t[p]; p+=1
        flags.append(byte)
        if byte&8:
            flags.extend([byte]*t[p]); p+=1
    def axis(short,same):
        nonlocal p
        v=0; out=[]
        for flag in flags:
            if flag&short:
                v+=t[p] if flag&same else -t[p]; p+=1
            elif not flag&same:
                v+=i(t,p); p+=2
            out.append(v)
        return out
    xy=list(zip(axis(2,16),axis(4,32),[f&1 for f in flags]))
    start=0
    for end in ends:
        yield xy[start:end+1]
        start=end+1

def distress(contour,rng):
    # Long flat cuts: small triangular hollows, off-grid peaks, no breaks.
    for j,(x,y,on) in enumerate(contour):
        yield x,y,on
        xx,yy,on2=contour[(j+1)%len(contour)]
        if not (on and on2): continue
        dx,dy=xx-x,yy-y
        ax,ay=abs(dx),abs(dy)
        if ax>=62 and ay<=ax*.09:
            steps=max(2,round(ax/rng.uniform(21,32)))
            amp=7.3 if ax>170 else 4.0
        elif ay>=105 and ax<=ay*.10:
            steps=max(2,round(ay/rng.uniform(43,70)))
            amp=2.7
        elif ax+ay>=180:
            steps=max(2,round((ax+ay)/81))
            amp=2.0
        else: continue
        length=math.hypot(dx,dy)
        side=rng.choice((-1,1))
        for k in range(1,steps):
            z=(k+rng.uniform(-.31,.31))/steps
            side*=-1
            tooth=side*amp*rng.uniform(.26,1.0)
            yield round(x+z*dx-tooth*dy/length),round(y+z*dy+tooth*dx/length),1

def encode(contours):
    points=[];ends=[]
    for contour in contours:
        points.extend(contour)
        ends.append(len(points)-1)
    x,y,flags=zip(*points)
    head=s(len(ends),min(x),min(y),max(x),max(y))+h(*ends)+h(0)
    flags=list(flags)
    def axis(values,short,same):
        buf=bytearray()
        v=0
        for j,next_v in enumerate(values):
            delta=next_v-v
            v=next_v
            if delta==0:
                flags[j]|=same
            elif abs(delta)<=255:
                flags[j]|=short|(same if delta>0 else 0)
                buf.append(abs(delta))
            else: buf+=s(delta)
        return bytes(buf)
    a,b=axis(x,2,16),axis(y,4,32)
    return head+bytes(flags)+a+b

wanted=sorted({0}|{cm[cp] for cp in chars if cp in cm})
remap={old:new for new,old in enumerate(wanted)}
for old in wanted:
    t=raw(old)
    if t and i(t)<0:
        for _,dep in composite_parts(t):
            if dep not in remap:
                remap[dep]=len(wanted);wanted.append(dep)
print('characters',len(chars),'glyphs',len(wanted),'missing',repr(''.join(map(chr,sorted(chars-set(cm))))))
print('composites',sum(bool(raw(g)) and i(raw(g))<0 for g in wanted))
out={}
out['post']=l(0x30000)+tables['post'][4:32]
out['gasp']=tables['gasp']
n=len(wanted)
glyphs=bytearray(); locs=[]; metrics=bytearray()
bounds=[]; advances=[]; max_points=0; max_contours=0
for g in wanted:
    locs.append(len(glyphs))
    t=raw(g); adv,lsb=unpack_from('>Hh',tables['hmtx'],4*g)
    if t and i(t)>0:
        rng=Random(g*593+59)
        outlines=[list(distress(contour,rng)) for contour in decoded(t)]
        t=encode(outlines)
        max_points=max(max_points,sum(map(len,outlines)))
        max_contours=max(max_contours,len(outlines))
        assert list(decoded(t))==outlines
    elif t and i(t)<0:
        t=bytearray(t)
        for at,dep in composite_parts(t): pack_into('>H',t,at,remap[dep])
    box=unpack_from('>hhhh',t,2) if t else (0,0,0,0)
    if t: lsb=box[0]
    bounds.append(box); advances.append(adv)
    metrics+=pack('>Hh',adv,lsb)
    glyphs+=pad(t)
out['glyf']=bytes(glyphs)
out['loca']=l(*locs,len(glyphs))
out['hmtx']=bytes(metrics)
head=bytearray(tables['head'])
head[4:12]=l(0x10000,0)
x0,y0,x1,y1=zip(*bounds)
head[36:44]=s(min(x0),min(y0),max(x1),max(y1))
out['head']=bytes(head)
hhea=bytearray(tables['hhea'])
hhea[10:18]=h(max(advances))+s(min(x0),min(a-b for a,b in zip(advances,x1)),max(x1))
hhea[34:36]=h(n)
out['hhea']=bytes(hhea)
out['maxp']=l(0x10000)+h(n,max_points,max_contours)+tables['maxp'][10:]
pairs=[(cp,remap[cm[cp]]) for cp in sorted(chars) if cp in cm]
os2=bytearray(tables['OS/2'])
os2[2:4]=s(round(sum(advances)/n))
os2[64:68]=h(pairs[0][0],min(65535,pairs[-1][0]))
os2[94:96]=h(1)
out['OS/2']=bytes(os2)
def ranges(pairs):
    groups=[]
    for cp,g in pairs:
        if groups and groups[-1][1]+1==cp and cp-g==groups[-1][0]-groups[-1][2]:
            groups[-1][1]=cp
        else: groups.append([cp,cp,g])
    return groups
def search(count,unit):
    exp=count.bit_length()-1; end=unit*(1<<exp)
    return h(end,exp,count*unit-end)
groups=ranges(pairs)
cm12=h(12,0)+l(16+12*len(groups),0,len(groups))+b''.join(l(*row) for row in groups)
segments=ranges([(cp,g) for cp,g in pairs if cp<65535])+[[65535,65535,0]]
m=len(segments)
cm4=h(4,16+8*m,0,2*m)+search(m,2)
cm4+=h(*(b for a,b,g in segments))+h(0)+h(*(a for a,b,g in segments))
cm4+=h(*((g-a)&65535 for a,b,g in segments))+bytes(m*2)
out['cmap']=h(0,4)+b''.join(h(a,b)+l(36+off) for a,b,off in [(0,3,0),(0,4,len(cm4)),(3,1,0),(3,10,len(cm4))])+cm4+cm12
name=tables['name']; fields={}
for j in range(u(name,2)):
    p,e,locale,num,size,off=unpack_from('>6H',name,6+12*j)
    if locale==1033 and num in [0,9,13,14]:
        at=off+u(name,4)
        fields[num]=name[at:at+size].decode('utf-16-be')
family='JotLight Shiver'
fields.update({1:family,2:'Regular',3:'1.000;JTLT;JotLightShiver-Regular',4:family,5:'Version 1.000',6:'JotLightShiver-Regular',8:'JotLight',10:'A static subset derived from Noto Serif SC. Irregular cuts follow the contours of the original strokes.'})
strings=b''; records=b''
for key,val in sorted(fields.items()):
    rawname=val.encode('utf-16-be')
    records+=h(3,1,1033,key,len(rawname),len(strings))
    strings+=rawname
out['name']=h(0,len(fields),6+len(records))+records+strings
header=l(0x10000)+h(len(out))+search(len(out),16)
data=bytearray(); records=bytearray(); base_off=12+16*len(out)
for key,value in sorted(out.items()):
    offset=base_off+len(data)
    if key=='head': adjust_at=offset+8
    records+=key.encode()+l(checksum(value),offset,len(value))
    data+=pad(value)
font=bytearray(header+records+data)
pack_into('>I',font,adjust_at,(0xb1b0afba-checksum(font))&0xffffffff)
assert checksum(font)==0xb1b0afba
(fonts/'shiver.ttf').write_bytes(font)
print('Font',family,len(font),len(pairs),'mapped codepoints, longest outline',max_points)
