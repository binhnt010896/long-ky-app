# Paint the generator's stray cell lines in the sheet's own background colour.
import sys; from PIL import Image; import numpy as np
a=np.asarray(Image.open(sys.argv[1]).convert('RGB')).copy(); H,W,_=a.shape
bg=np.median(a[12:40,12:40].reshape(-1,3),axis=0).astype(np.uint8)
def dark(s): return s.astype(int).max(-1)<70
for x in [W*i/4 for i in range(5)]:
    lo,hi=max(0,int(x)-7),min(W,int(x)+8)
    for c in range(lo,hi):
        if dark(a[:,c]).mean()>.6: a[:,max(0,c-2):c+3][dark(a[:,max(0,c-2):c+3])|(np.abs(a[:,max(0,c-2):c+3].astype(int)-bg).sum(-1)<220)]=bg
for y in [0,H/2,H]:
    for r in range(max(0,int(y)-7),min(H,int(y)+8)):
        if dark(a[r]).mean()>.6: a[max(0,r-2):r+3][dark(a[max(0,r-2):r+3])|(np.abs(a[max(0,r-2):r+3].astype(int)-bg).sum(-1)<220)]=bg
print(sys.argv[1],'bg',bg); Image.fromarray(a).save(sys.argv[2])
