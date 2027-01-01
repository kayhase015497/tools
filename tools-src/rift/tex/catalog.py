import requests,json,pyarrow.parquet as pq,io,concurrent.futures as F
B='https://huggingface.co/datasets/gvecchio/MatSynth/resolve/main/'; s=requests.Session()
class H(io.RawIOBase):
    def __init__(x,u): x.u=u; r=requests.get(u,headers={'Range':'bytes=0-0'},timeout=60); x.n=int(r.headers['Content-Range'].split('/')[1]); x.p=0
    def seekable(x): return True
    def readable(x): return True
    def tell(x): return x.p
    def seek(x,o,w=0): x.p=o if w==0 else x.p+o if w==1 else x.n+o; return x.p
    def read(x,k=-1):
        if k<0: k=x.n-x.p
        if k==0: return b''
        for t in range(4):
            r=requests.get(x.u,headers={'Range':f'bytes={x.p}-{min(x.n,x.p+k)-1}'},timeout=120)
            if r.status_code==206: break
        x.p+=len(r.content); return r.content
if __name__=='__main__':
    f=[q['rfilename'] for q in requests.get('https://huggingface.co/api/datasets/gvecchio/MatSynth').json()['siblings'] if q['rfilename'].endswith('.parquet')]
    print(len(f),f[0]); p=pq.ParquetFile(H(B+f[0])); print(p.schema_arrow); print(p.metadata.num_rows,p.num_row_groups)
    def one(n):
        try: q=pq.ParquetFile(H(B+n)); return [(n,g,i,r) for g in range(q.num_row_groups) for i,r in enumerate(q.read_row_group(g,columns=[c for c in ('name','category','metadata') if c in q.schema_arrow.names]).to_pylist())]
        except Exception as e: return [(n,-1,0,{'err':str(e)[:80]})]
    with F.ThreadPoolExecutor(16) as e: R=[r for L in e.map(one,f) for r in L]
    json.dump(R,open('meta.json','w'),default=str); print(len(R),sum(r[1]<0 for r in R))
