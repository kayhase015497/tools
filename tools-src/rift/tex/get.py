import json,io,sys,os,concurrent.futures as F,pyarrow.parquet as pq,pyarrow as pa
from PIL import Image; Image.MAX_IMAGE_PIXELS=None; from catalog import H,B
W=sys.argv[1].split(','); R={r[3]['name']:r for r in json.load(open('meta.json')) if r[1]>=0}; os.makedirs('tex',exist_ok=True)
def one(n):
    if os.path.exists(f'tex/{n}_rgh.png'): return n
    if n not in R: return n+' 沒有'
    f,g,i,m=R[n]; assert m['metadata']['license']=='CC0'
    try:
        q=pq.ParquetFile(H(B+f))
        for c,s in (('basecolor','col'),('normal','nrm'),('height','hgt'),('roughness','rgh')):
            t=q.read_row_group(g,columns=[c]).column(0)[i].as_py(); b=t['bytes'] if t else None
            if b: im=Image.open(io.BytesIO(b)); im=im.convert('RGB') if c in('basecolor','normal') else im.convert('I;16') if im.mode.startswith('I') else im.convert('L'); im=im.point(lambda v:v/256).convert('L') if im.mode=='I;16' else im; im.resize((1024,1024),Image.LANCZOS).save(f'tex/{n}_{s}.png')
            del t
        return n+' ok'
    except Exception as e: return n+' ERR '+str(e)[:100]
with F.ThreadPoolExecutor(3) as e:
    for r in e.map(one,W): print(r,flush=True)
