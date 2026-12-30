import math, struct,zlib,pathlib,json
p=pathlib.Path('Art.xcassets/AppIcon.appiconset');p.mkdir(parents=True,exist_ok=True)
info=dict(author='xcode',version=1)
(p.parent/'Contents.json').write_text(json.dumps(dict(info=info)))
(p/'Contents.json').write_text(json.dumps(dict(info=info, images=[dict(filename='Mint.png',idiom='universal',platform='ios',size='1024x1024')])))
def chunk(t,b):return struct.pack('>I',len(b))+t+b+struct.pack('>I',zlib.crc32(t+b))
out=bytearray()
for y in range(-512,512):
 out.append(0)
 for x in range(-512,512):
  r=math.hypot(x,y);a=math.atan2(y,x);g=max(0,1-r/720);c=(int(7+7*g),int(15+42*g),int(31+32*g))
  if (301<r<340 and (a*12/math.pi)%1<0.7) or 205<r<251 or (x>=-65 and 1.65*abs(y)<134-x):c=(int(98-y/7),247,int(195+y/8))
  out.extend(c)
(p/'Mint.png').write_bytes(b'\x89PNG\r\n\x1a\n'+chunk(b'IHDR',struct.pack('>IIBBBBB',1024,1024,8,2,0,0,0))+chunk(b'IDAT',zlib.compress(out))+chunk(b'IEND',b''))
