/* Cymatics 共用核心：振動物理、音律、頻率資料、安全提示。cymatics.html 與 cymatics-gallery.html 共用 */
'use strict';
const Phys=(()=>{
// 對稱矩陣特徵分解：Householder 三對角化 + 隱式 QL。回傳 {d,V}，V[i][j] 為第 j 個特徵向量
function eigSym(A){
  const n=A.length,V=A.map(r=>Float64Array.from(r)),d=new Float64Array(n),e=new Float64Array(n);
  for(let j=0;j<n;j++)d[j]=V[n-1][j];
  for(let i=n-1;i>0;i--){
    let scale=0,h=0;for(let k=0;k<i;k++)scale+=Math.abs(d[k]);
    if(scale===0){e[i]=d[i-1];for(let j=0;j<i;j++){d[j]=V[i-1][j];V[i][j]=0;V[j][i]=0;}}
    else{
      for(let k=0;k<i;k++){d[k]/=scale;h+=d[k]*d[k];}
      let f=d[i-1],g=Math.sqrt(h);if(f>0)g=-g;
      e[i]=scale*g;h-=f*g;d[i-1]=f-g;for(let j=0;j<i;j++)e[j]=0;
      for(let j=0;j<i;j++){f=d[j];V[j][i]=f;g=e[j]+V[j][j]*f;for(let k=j+1;k<i;k++){g+=V[k][j]*d[k];e[k]+=V[k][j]*f;}e[j]=g;}
      f=0;for(let j=0;j<i;j++){e[j]/=h;f+=e[j]*d[j];}
      const hh=f/(h+h);for(let j=0;j<i;j++)e[j]-=hh*d[j];
      for(let j=0;j<i;j++){f=d[j];g=e[j];for(let k=j;k<i;k++)V[k][j]-=f*e[k]+g*d[k];d[j]=V[i-1][j];V[i][j]=0;}
    }
    d[i]=h;
  }
  for(let i=0;i<n-1;i++){
    V[n-1][i]=V[i][i];V[i][i]=1;const h=d[i+1];
    if(h!==0){for(let k=0;k<=i;k++)d[k]=V[k][i+1]/h;
      for(let j=0;j<=i;j++){let g=0;for(let k=0;k<=i;k++)g+=V[k][i+1]*V[k][j];for(let k=0;k<=i;k++)V[k][j]-=g*d[k];}}
    for(let k=0;k<=i;k++)V[k][i+1]=0;
  }
  for(let j=0;j<n;j++){d[j]=V[n-1][j];V[n-1][j]=0;}
  V[n-1][n-1]=1;e[0]=0;
  for(let i=1;i<n;i++)e[i-1]=e[i];e[n-1]=0;
  let f=0,tst=0;const eps=2**-52;
  for(let l=0;l<n;l++){
    tst=Math.max(tst,Math.abs(d[l])+Math.abs(e[l]));
    let m=l;while(m<n-1&&Math.abs(e[m])>eps*tst)m++;
    if(m>l)do{
      let g=d[l],p=(d[l+1]-g)/(2*e[l]),r=Math.hypot(p,1);if(p<0)r=-r;
      d[l]=e[l]/(p+r);d[l+1]=e[l]*(p+r);const dl1=d[l+1];let h=g-d[l];
      for(let i=l+2;i<n;i++)d[i]-=h;f+=h;
      p=d[m];let c=1,c2=1,c3=1,s=0,s2=0;const el1=e[l+1];
      for(let i=m-1;i>=l;i--){
        c3=c2;c2=c;s2=s;g=c*e[i];h=c*p;r=Math.hypot(p,e[i]);e[i+1]=s*r;s=e[i]/r;c=p/r;p=c*d[i]-s*g;d[i+1]=h+s*(c*g+s*d[i]);
        for(let k=0;k<n;k++){const v=V[k];h=v[i+1];v[i+1]=s*v[i]+c*h;v[i]=c*v[i]-s*h;}
      }
      p=-s*s2*c3*el1*e[l]/dl1;e[l]=s*p;d[l]=c*p;
    }while(Math.abs(e[l])>eps*tst);
    d[l]+=f;e[l]=0;
  }
  return{d,V};
}
// ---------- 自由邊方板：正規化 Legendre 基底的 Rayleigh–Ritz，座標 [-1,1]² ----------
const NB=22,DEG=2*NB;
function legendre(x){ // 回傳 [P,P',P''] 正規化
  const P=[1,x],D=[0,1],E=[0,0];
  for(let n=2;n<DEG;n++){P[n]=((2*n-1)*x*P[n-1]-(n-1)*P[n-2])/n;D[n]=D[n-2]+(2*n-1)*P[n-1];E[n]=E[n-2]+(2*n-1)*D[n-1];}
  for(let n=0;n<DEG;n++){const s=Math.sqrt(n+.5);P[n]*=s;D[n]*=s;E[n]*=s;}
  return[P,D,E];
}
let I1;
function integrals(){
  if(I1)return I1;
  const Q=DEG+2,mk=()=>Array.from({length:DEG},()=>new Float64Array(DEG)),A=mk(),B=mk(),C=mk();
  for(let q=0;q<Q;q++){ // Gauss–Legendre 節點
    let x=Math.cos(Math.PI*(q+.75)/(Q+.5)),dp;
    for(let it=0;it<50;it++){let a=1,b=x;for(let n=2;n<=Q;n++){const t=((2*n-1)*x*b-(n-1)*a)/n;a=b;b=t;}dp=Q*(x*b-a)/(x*x-1);const dx=b/dp;x-=dx;if(Math.abs(dx)<1e-15)break;}
    const w=2/((1-x*x)*dp*dp),[P,D,E]=legendre(x);
    for(let i=0;i<DEG;i++)for(let j=0;j<DEG;j++){A[i][j]+=w*E[i]*E[j];B[i][j]+=w*D[i]*D[j];C[i][j]+=w*E[i]*P[j];}
  }
  return I1={A,B,C};
}
const blockCache={};
// cls: S 偶偶對稱, T 偶偶反對稱, O 奇奇對稱, M 奇(x)偶(y)
function block(cls,nu){
  const key=cls+nu;if(blockCache[key])return blockCache[key];
  const{A,B,C}=integrals(),bas=[],r2=Math.SQRT1_2;
  const k1=(i,j,k,l)=>(j===l?A[i][k]:0)+(i===k?A[j][l]:0)+nu*(C[i][k]*C[l][j]+C[k][i]*C[j][l])+2*(1-nu)*B[i][k]*B[j][l];
  if(cls==='M')for(let a=0;a<NB;a++)for(let b=0;b<NB;b++)bas.push([[2*a+1,2*b,1]]);
  else{const o=cls==='O'?1:0,s=cls==='T'?-1:1;
    for(let a=0;a<NB;a++)for(let b=a;b<NB;b++){const i=2*a+o,j=2*b+o;if(a===b){if(s>0)bas.push([[i,i,1]]);}else bas.push([[i,j,r2],[j,i,s*r2]]);}}
  const n=bas.length,K=Array.from({length:n},()=>new Float64Array(n));
  for(let p=0;p<n;p++)for(let q=0;q<=p;q++){let v=0;for(const[i,j,c]of bas[p])for(const[k,l,g]of bas[q])v+=c*g*k1(i,j,k,l);K[p][q]=K[q][p]=v;}
  const{d,V}=eigSym(K),modes=[];
  for(let m=0;m<n;m++){const v=new Float64Array(n);for(let i=0;i<n;i++)v[i]=V[i][m];modes.push({mu:Math.max(0,d[m]<1e-3?0:d[m]),v});}
  return blockCache[key]={bas,modes};
}
const DRIVES={c:[0,0],e:[1,0],k:[1,1]};
const CLS={c:['S'],e:['S','T','M'],k:['S','O','M','M2']};
function driveAmp(bl,m,at,swap){const Px=legendre(at[0])[0],Py=legendre(at[1])[0];let s=0;
  bl.bas.forEach((t,p)=>{for(const[i,j,c]of t)s+=m.v[p]*c*(swap?Px[j]*Py[i]:Px[i]*Py[j]);});return s;}
const drCache={};
function squareModes(nu,drive){ // 有被激發到的模態
  const key=nu+drive;if(drCache[key])return drCache[key];
  const out=[];
  for(const c of CLS[drive]){const swap=c==='M2',bl=block(swap?'M':c,nu);
    for(const m of bl.modes)out.push({mu:m.mu,m,bl,swap,a:driveAmp(bl,m,DRIVES[drive],swap)});}
  return drCache[key]=out;
}
const ETA=.01;
let PG,PGn=0;
function squareField(k,nu,drive,N){ // k = 波數×半邊長；回傳複數場
  if(PGn!==N){PGn=N;PG=[];for(let i=0;i<N;i++)PG.push(Float64Array.from(legendre(-1+(2*i+1)/N)[0]));}
  const W=k**4,cr=new Float64Array(DEG*DEG),ci=new Float64Array(DEG*DEG),acc=new Map();
  for(const q of squareModes(nu,drive)){
    const re=q.mu-W,im=ETA*q.mu,den=re*re+im*im,gr=q.a*re/den,gi=-q.a*im/den,id=q.swap?1:0;
    let o=acc.get(q.bl);if(!o){o=[null,null];acc.set(q.bl,o);}
    const n=q.m.v.length,t=o[id]||(o[id]={r:new Float64Array(n),i:new Float64Array(n)}),v=q.m.v;
    for(let p=0;p<n;p++){t.r[p]+=gr*v[p];t.i[p]+=gi*v[p];}
  }
  for(const[bl,o]of acc)o.forEach((t,id)=>{if(t)bl.bas.forEach((b,p)=>{for(const[i,j,c]of b){const x=id?j*DEG+i:i*DEG+j;cr[x]+=c*t.r[p];ci[x]+=c*t.i[p];}});});
  const R=new Float64Array(N*N),I=new Float64Array(N*N),tr=new Float64Array(DEG),ti=new Float64Array(DEG);
  for(let y=0;y<N;y++){const Py=PG[y];
    for(let i=0;i<DEG;i++){let a=0,b=0;for(let j=0;j<DEG;j++){a+=cr[i*DEG+j]*Py[j];b+=ci[i*DEG+j]*Py[j];}tr[i]=a;ti[i]=b;}
    for(let x=0;x<N;x++){const Px=PG[x];let a=0,b=0;for(let i=0;i<DEG;i++){a+=tr[i]*Px[i];b+=ti[i]*Px[i];}R[y*N+x]=a;I[y*N+x]=b;}}
  return{R,I};
}
// ---------- Bessel：Miller 向下遞迴，一次得到 0..M 階 ----------
function besselJ(M,x){
  const o=new Float64Array(M+1);if(x<1e-9){o[0]=1;return o;}
  const t=Math.max(M,x),s=2*Math.ceil((t+15+Math.sqrt(40*t))/2);let a=0,b=1e-250,sum=0;
  for(let n=s;n>0;n--){const c=2*n/x*b-a;a=b;b=c;if(Math.abs(b)>1e200){a*=1e-200;b*=1e-200;sum*=1e-200;for(let i=n;i<=M;i++)o[i]*=1e-200;}
    if(n-1<=M)o[n-1]=b;if((n-1)%2===0&&n>1)sum+=2*b;}
  sum+=b;for(let i=0;i<=M;i++)o[i]/=sum;return o;
}
function besselIe(M,x){ // e^-x I_n(x)
  const o=new Float64Array(M+1);if(x<1e-9){o[0]=1;return o;}
  const t=Math.max(M,x),s=2*Math.ceil((t+20+Math.sqrt(60*t))/2);let a=0,b=1e-250,sum=0;
  for(let n=s;n>0;n--){const c=2*n/x*b+a;a=b;b=c;if(b>1e200){a*=1e-200;b*=1e-200;sum*=1e-200;for(let i=n;i<=M;i++)o[i]*=1e-200;}
    if(n-1<=M)o[n-1]=b;if(n>1)sum+=2*b;}
  sum+=b;for(let i=0;i<=M;i++)o[i]/=sum;return o;
}
// ---------- 自由邊圓板（半徑 1） ----------
const CN=44,CL=46,CR=240;
const dJ=(J,n,x)=>n?J[n-1]-n/x*J[n]:-J[1];
const dI=(I,n,x)=>n?I[n-1]-n/x*I[n]:I[1];
function bc(n,l,nu,J,I){const j=J[n],jp=dJ(J,n,l),r=dI(I,n,l)/I[n],n2=n*n,q=1-nu;
  return{MJ:-q*l*jp-(l*l-q*n2)*j,MI:-q*l*r+l*l+q*n2,VJ:-l*l*l*jp-q*n2*(l*jp-j),VI:l*l*l*r-q*n2*(l*r-1)};}
const ccache={};
function circleModes(nu,rimDrive){
  const key=nu+(rimDrive?'e':'c');if(ccache[key])return ccache[key];
  const nm=rimDrive?CN:0,out=[],h=.1;
  const det=(n,l,J,I)=>{const b=bc(n,l,nu,J||besselJ(n+1,l),I||besselIe(n+1,l));return b.MJ*b.VI-b.MI*b.VJ;};
  const prev=new Float64Array(nm+1);
  const push=(n,l,rigid)=>{
    const T=new Float64Array(CR+1);let C=0;
    if(!rigid){const J=besselJ(n+1,l),I=besselIe(n+1,l),b=bc(n,l,nu,J,I);C=-b.MJ/b.MI;}
    const In=rigid?1:besselIe(n,l)[n];let s=0;
    for(let i=0;i<=CR;i++){const r=i/CR;T[i]=rigid?(n?r:1):besselJ(n,l*r)[n]+C*besselIe(n,l*r)[n]/In*Math.exp(l*(r-1));
      s+=T[i]*T[i]*r*(i===CR?.5:1)/CR;}
    out.push({n,l,mu:rigid?0:l**4,T,a:(rimDrive?T[CR]:T[0])/(s*(n?Math.PI:2*Math.PI))});
  };
  push(0,0,true);if(rimDrive)push(1,0,true);
  for(let l=.3;l<CL;l+=h){const J=besselJ(nm+1,l),I=besselIe(nm+1,l);
    for(let n=0;n<=nm;n++){if(l<.8*n+.3){prev[n]=0;continue;}
      const v=det(n,l,J,I);
      if(prev[n]&&v*prev[n]<0){let a=l-h,b=l,fa=prev[n];for(let k=0;k<45;k++){const c=(a+b)/2,fc=det(n,c);if(fa*fc<=0)b=c;else{a=c;fa=fc;}}push(n,(a+b)/2,false);}
      prev[n]=v;}}
  return ccache[key]=out;
}
function circleField(k,nu,drive,N){
  const rim=drive!=='c',W=k**4,nm=rim?CN:0,Tr=[],Ti=[];
  for(let n=0;n<=nm;n++){Tr.push(new Float64Array(CR+2));Ti.push(new Float64Array(CR+2));}
  for(const m of circleModes(nu,rim)){const re=m.mu-W,im=ETA*m.mu,den=re*re+im*im,gr=m.a*re/den,gi=-m.a*im/den,a=Tr[m.n],b=Ti[m.n];
    for(let i=0;i<=CR;i++){a[i]+=gr*m.T[i];b[i]+=gi*m.T[i];}}
  const R=new Float64Array(N*N).fill(NaN),I=new Float64Array(N*N).fill(NaN);
  for(let y=0;y<N;y++)for(let x=0;x<N;x++){const X=-1+(2*x+1)/N,Y=-1+(2*y+1)/N,r=Math.hypot(X,Y);if(r>1+3/N)continue;
    const p=Math.min(r,1)*CR,i=Math.min(CR-1,p|0),t=p-i,c=r?X/r:1;let c0=1,c1=c,a=0,b=0;
    for(let n=0;n<=nm;n++){a+=(Tr[n][i]*(1-t)+Tr[n][i+1]*t)*c0;b+=(Ti[n][i]*(1-t)+Ti[n][i+1]*t)*c0;const c2=2*c*c1-c0;c0=c1;c1=c2;}
    R[y*N+x]=a;I[y*N+x]=b;}
  return{R,I};
}
// ---------- 水波 ----------
const G=9.81,SIG=.0728,RHO=998,H=.005;
const waterOmega2=k=>(G*k+SIG*k**3/RHO)*Math.tanh(k*H);
function waterK(f){const w2=(Math.PI*f)**2;let a=1e-3,b=1e6;for(let i=0;i<90;i++){const c=Math.sqrt(a*b);if(waterOmega2(c)<w2)a=c;else b=c;}return Math.sqrt(a*b);}
function dishMode(X,sym){ // J'_m(x)=0 中最接近 X 者
  const lo=sym==null?0:sym,hi=sym==null?12:sym;let best=null;
  const span=sym==null?4:Math.max(6,sym+8-X),h=.05,prev=new Float64Array(hi+1);
  for(let x=Math.max(.3,X-4);x<=X+span;x+=h){const J=besselJ(hi+1,x);
    for(let m=lo;m<=hi;m++){const v=dJ(J,m,x);if(prev[m]&&prev[m]*v<0){const z=x-h*v/(v-prev[m]);if(!best||Math.abs(z-X)<Math.abs(best.x-X))best={m,x:z};}prev[m]=v;}}
  return best;
}
const MAT={steel:{E:200e9,rho:7850,nu:.3},alu:{E:69e9,rho:2700,nu:.33},brass:{E:100e9,rho:8500,nu:.34}};
const plateC=(m,h)=>h*Math.sqrt(MAT[m].E/(12*MAT[m].rho*(1-MAT[m].nu**2))); // sqrt(D/ρh)
return{eigSym,block,squareModes,squareField,circleModes,circleField,besselJ,besselIe,waterK,dishMode,MAT,plateC};
})();
// ---------- 音律 ----------
const Tune=(()=>{
const NAMES=['C','C♯','D','E♭','E','F','F♯','G','G♯','A','B♭','B'];
const PY=[[1,1],[2187,2048],[9,8],[32,27],[81,64],[4,3],[729,512],[3,2],[6561,4096],[27,16],[16,9],[243,128]];
const JI=[[1,1],[16,15],[9,8],[6,5],[5,4],[4,3],[45,32],[3,2],[8,5],[5,3],[9,5],[15,8]];
const rel=(t,s,tonic)=>{const d=((s-tonic)%12+12)%12,o=Math.floor((s-tonic)/12);if(t==='et')return 2**((s-tonic)/12);const r=(t==='py'?PY:JI)[d];return r[0]/r[1]*2**o;};
// s = 距 C0 的半音數；A4 = 57。A4 永遠等於標準音高
const freq=(t,s,a4,tonic)=>a4*rel(t,s,tonic)/rel(t,57,tonic);
const ratio=(t,s,tonic)=>{const d=((s-tonic)%12+12)%12;return t==='et'?'':(t==='py'?PY:JI)[d].join('/');};
return{NAMES,freq,ratio};
})();
const FMIN=7.83,FMAX=10000;
const DAY=86400,CATS={
pitch:['音高慣例','432、528 等數字是文化慣例，沒有可靠證據顯示有特殊療效或物理地位。',[
 ['432 Hz',432,'常見的替代標準音高 A4。搭配畢氏律，C4 恰為 256 Hz。'],['512 Hz',512,'科學音高的 C5，2 的 9 次方。音叉常用。'],['256 Hz',256,'科學音高的 C4，2 的 8 次方。'],['440 Hz',440,'ISO 16 國際標準 A4。'],['415 Hz',415,'現代演奏巴洛克音樂的慣用 A4。'],['528 Hz',528,'新世紀流行的 Solfeggio 頻率之一。']]],
earth:['地球內部','地球被大地震敲響後的自由振盪。真實頻率遠低於聽覺，以八度移調播放。',[
 ['內核平移模態',1/(5.42*3600),'Slichter 模態：固態內核在液態外核中來回擺動，週期約 5.4 小時。只有理論值，至今未確認觀測到。'],['地球呼吸模態 ₀S₀',.8146e-3,'整顆地球含地核一起脹縮，週期約 20.5 分鐘。大地震後可測得。'],['橄欖球模態 ₀S₂',.3095e-3,'地球最低頻的自由振盪，週期約 54 分鐘。']]],
air:['大氣層','舒曼共振是地表與電離層之間的電磁波，由閃電激發。它不是聲音，也不是地核頻率；這裡以相同數字的聲波呈現。實際值每天略有浮動。',[
 ['舒曼共振 1',7.83,'基頻，波長約等於地球周長。'],['舒曼共振 2',14.3,'第二模態。'],['舒曼共振 3',20.8,'第三模態。'],['舒曼共振 4',27.3,'第四模態。'],['舒曼共振 5',33.8,'第五模態。'],['微氣壓波',.2,'海浪互撞產生的大氣次聲波，約 0.2 Hz。這是真正的聲波。']]],
sun:['太陽','太陽內部充滿聲波，但真空傳不到地球；由表面起伏測得。',[
 ['五分鐘振盪',3.1e-3,'太陽 p 模聲波最強處，約 3.1 mHz。'],['大頻率間距',135e-6,'相鄰泛音的間隔，約 135 µHz，反映太陽平均密度。'],['太陽自轉',1/(25.38*DAY),'恆星自轉週期 25.38 天。']]],
astro:['天文現象','脈衝星是自轉頻率，重力波是時空振動，都與聲音數值相同但不是聲音。',[
 ['船帆座脈衝星',11.2,'每秒自轉約 11 圈，緩慢減速中。'],['蟹狀星雲脈衝星',29.6,'1054 年超新星的遺骸，緩慢減速中。'],['PSR B1937+21',641.93,'第一顆被發現的毫秒脈衝星。'],['PSR J1748−2446ad',716.36,'已知自轉最快的脈衝星之一。'],['重力波 GW150914',150,'首次測得的雙黑洞合併，由 35 掃到 250 Hz，約 150 Hz 時最強。'],['英仙座黑洞聲波',233.08/2**56,'星系團氣體中的壓力波，週期約一千萬年。NASA 描述其音高為 B♭。'],['氫原子 21 公分線',1420405751.77,'宇宙最普遍的電波譜線，1420.4 MHz。往下移調。']]],
orbit:['行星週期','把公轉、自轉週期移高八度成為可聽音，稱為宇宙八度。是數學換算，不是天體發出的聲音。',[
 ['地球日',1/DAY,'平均太陽日 24 小時。'],['地球年',1/(365.2422*DAY),'公轉 365.24 天。'],['月相',1/(29.530589*DAY),'朔望月 29.53 天。'],['金星',1/(224.701*DAY),'公轉 224.7 天。'],['火星',1/(686.98*DAY),'公轉 687 天。'],['木星',1/(4332.59*DAY),'公轉 11.86 年。'],['土星',1/(10759.22*DAY),'公轉 29.46 年。']]]};
function real(f){if(f>=1e6)return`${(f/1e6).toFixed(2)} MHz`;if(f>=.1)return`${f} Hz`;if(f>=1e-4)return`${(f*1e3).toFixed(3)} mHz`;if(f>=1e-7)return`${(f*1e6).toFixed(2)} µHz`;return`${f.toExponential(2)} Hz`;}
const TN={et:'十二平均律：每個半音比例相同，可任意轉調，但除了八度都略有偏差。現代標準。',py:'畢達哥拉斯律：全由純五度 3:2 疊成。五度完美，大三度 81/64 偏寬。',ji:'自然律（純律）：採泛音列的簡單整數比，大三度 5/4、五度 3/2。和弦最純淨，但不能任意轉調。'};
const capPts=[[7,.3],[20,.3],[60,.6],[90,1],[1500,1],[2500,.5],[5000,.5],[8000,.35],[10000,.25]];
function cap(f){for(let i=1;i<capPts.length;i++)if(f<=capPts[i][0]){const[a,x]=capPts[i-1],[b,y]=capPts[i];return x+(y-x)*Math.log(Math.max(f,a)/a)/Math.log(b/a);}return .25;}
// 各頻段設備與聽力提示，回傳 [等級, 文字]
function safety(f,pulse){let c='',t;
  if(f<20){c='hi';t=pulse?'人耳聽不到這個頻率。現在改用 220 Hz 音的起伏讓你聽見節奏，對設備安全。':'⚠ 聽不到不代表沒輸出。不要因為沒聲音就開大，大音量會讓喇叭振膜過度位移而損壞。';if(pulse)c='';}
  else if(f<60){c='mid';t='⚠ 手機、筆電和小喇叭發不出這麼低的聲音。聽不清楚時別硬開大，會失真，大音量可能傷喇叭。';}
  else if(f<2000)t='安全頻段。一般音量下，對耳機與喇叭沒有特別風險。';
  else if(f<5000){c='mid';t='⚠ 耳朵最敏感的頻段，已自動降低輸出。先傷的會是耳朵，請小聲、短時間聽。';}
  else if(f<8000){c='mid';t='⚠ 高頻純音刺耳，已自動降低輸出。請小聲、短時間聽。';}
  else{c='hi';t='⚠ 高音單體散熱差，持續大聲的純音可能燒毀它，也傷聽力。聽不到時不要開大。已自動降低輸出。';}
  return[c,t];}
// 超出範圍的真實頻率以八度移入 128–256 Hz，回傳 [可聽頻率, 移動八度數]
function transpose(f){let o=0,g=f;if(f<FMIN)while(g<128){g*=2;o++;}else while(g>FMAX||(o&&g>=256)){g/=2;o--;}return[g,o];}
