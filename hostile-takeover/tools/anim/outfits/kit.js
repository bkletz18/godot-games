import * as T from 'three';
const M=(c,r=.14,m=1,o={})=>new T.MeshStandardMaterial({color:c,metalness:m,roughness:r,side:T.DoubleSide,...o});
const silver=M('#a39f9a',.36),dark=M('#4a4645',.42),black=M('#1a1718',.5),wax=M('#74121e',.62,.05),glow=M('#1c0f08',.6,0,{emissive:'#e3cba6',emissiveIntensity:.75}),ice=M('#b4cdd2',.18,.2,{emissive:'#7fa6ae',emissiveIntensity:.18}),paper=M('#d3bb98',.9,0),red=M('#7a1420',.8,0),steel=M('#cfc9c0',.3,.35,{emissive:'#34312e',emissiveIntensity:1}),you=M('#1f8f82',.6,0);
const v=(...a)=>new T.Vector3(...a);
// LOW: the same shapes for the game itself: few triangles, nothing thinner than a pixel of the game can show
export const LOW={on:false};
const tor=(R,t,a=8,b=24)=>LOW.on?new T.TorusGeometry(R,Math.max(t*1.25,.006),R<.03?3:4,R<.03?6:10):new T.TorusGeometry(R,t,a,b);
const tub=(c,n,w,k,z)=>{const g=LOW.on?new T.TubeGeometry(c,Math.min(n,w<.008?14:16),w<.008?w*1.7:w,w<.008?3:6,false):new T.TubeGeometry(c,n,w,k,z);g.userData.soft=true;return g};
const sph=(R,a,b,...o)=>LOW.on?new T.SphereGeometry(R,R<.05?5:14,R<.05?4:10,...o):new T.SphereGeometry(R,a,b,...o);
const cyl=(a,b,h,n)=>new T.CylinderGeometry(a,b,h,LOW.on?(Math.max(a,b)<.012?4:8):n);
const ext=(sh,o)=>new T.ExtrudeGeometry(sh,LOW.on?{...o,bevelSegments:1,curveSegments:5}:o);
const lat=(p,n)=>new T.LatheGeometry(p,LOW.on?24:n);
const rig=(P,name)=>{const g=new T.Group();g.userData.rig=name;P.add(g);return g};
function mesh(g,m,p){const q=new T.Mesh(g,m);q.castShadow=q.receiveShadow=true;p&&p.add(q);return q}
// a tapering, curved, flat-able spike from a point along a direction
function spike(P,at,dir,len,r,{bend=v(),flat=1,m=silver,n=8,root=1}={}){if(LOW.on){n=r<.02?3:5;r*=1.2}const N=LOW.on?(r<.02?2:4):16,ps=[],ix=[],d=v(...dir).normalize(),b=Array.isArray(bend)?v(...bend):bend;let up=Math.abs(d.y)>.9?v(1,0,0):v(0,1,0);const sd=v().crossVectors(d,up).normalize(),ot=v().crossVectors(sd,d);
 for(let i=0;i<=N;i++){const t=i/N,c=v(...at).addScaledVector(d,len*t).addScaledVector(b,t*t),w=r*Math.pow(1-t,.85)*(i==0?root:1)+.0008;for(let k=0;k<n;k++){const a=k/n*Math.PI*2;ps.push(...c.clone().addScaledVector(sd,Math.cos(a)*w*flat).addScaledVector(ot,Math.sin(a)*w).toArray())}}
 for(let i=0;i<N;i++)for(let k=0;k<n;k++){const a=i*n+k,q=i*n+(k+1)%n;ix.push(a,a+n,q,q,a+n,q+n)}
 const g=new T.BufferGeometry();g.setAttribute('position',new T.Float32BufferAttribute(ps,3));g.setIndex(ix);g.computeVertexNormals();return mesh(g,m,P)}
function rod(P,a,b,r,m=dark,r2=r){const A=v(...a),B=v(...b),q=mesh(cyl(r2,r,A.distanceTo(B),16),m,P);q.position.copy(A).lerp(B,.5);q.quaternion.setFromUnitVectors(v(0,1,0),B.clone().sub(A).normalize());return q}
function box(P,at,s,m=dark,rot=[0,0,0]){const sh=new T.Shape(),w=s[0]/2,h=s[1]/2,b=Math.min(...s)*.12;sh.moveTo(-w+b,-h);sh.lineTo(w-b,-h);sh.lineTo(w,-h+b);sh.lineTo(w,h-b);sh.lineTo(w-b,h);sh.lineTo(-w+b,h);sh.lineTo(-w,h-b);sh.lineTo(-w,-h+b);const g=ext(sh,{depth:s[2]-2*b,bevelSize:b*.6,bevelThickness:b,bevelSegments:2});g.translate(0,0,-s[2]/2+b);const q=mesh(g,m,P);q.position.set(...at);q.rotation.set(...rot);return q}
function plate(P,pts,th,m,at=[0,0,0],rot=[0,0,0],bev=.012){const sh=new T.Shape();sh.moveTo(...pts[0]);for(const q of pts.slice(1))q.length==2?sh.lineTo(...q):sh.quadraticCurveTo(...q);const g=ext(sh,{depth:th,bevelSize:bev,bevelThickness:bev,bevelSegments:3,curveSegments:20});g.translate(0,0,-th/2);const q=mesh(g,m,P);q.position.set(...at);q.rotation.set(...rot);return q}
function ball(P,at,s,m=silver,o=[]){const q=mesh(LOW.on&&Math.max(...s)<.03?new T.SphereGeometry(1,5,4):sph(1,40,28,...o),m,P);q.position.set(...at);q.scale.set(...s);return q}
function lathe(P,pts,m,at){const q=mesh(lat(pts.map(a=>new T.Vector2(...a)),64),m,P);q.position.set(...at);return q}
function frame(P,at,yaw,pitch=0,roll=0){const g=new T.Group();g.position.set(...at);g.rotation.order='YXZ';g.rotation.set(pitch,yaw,roll);P.add(g);return g}
// tool: y axis points along dir, origin in the palm
function tool(P,at,dir,spin=0){const g=new T.Group();g.position.set(...at);g.quaternion.setFromUnitVectors(v(0,1,0),v(...dir).normalize());g.rotateY(spin);P.add(g);return g}

const held=(...a)=>{const g=tool(...a);g.userData.held=true;return g};
const pearl=M('#dccaa8',.45,0),bone=M('#d8c5a2',.55,.05),gold=M('#a07a55',.42);
// openwork scrolls: 2D spirals on any surface f(u,v)
function tube2(P,pts,f,w,m){const c=new T.CatmullRomCurve3(pts.map(p=>f(p[0],p[1])));return mesh(tub(c,pts.length*2,w,5,false),m,P)}
function scroll(P,f,cx,cy,R,dir,ang,w,m,turns=1.55){const p=[];for(let i=0;i<=26;i++){const t=i/26,q=ang+dir*t*turns*6.283,r=R*Math.pow(1-t,.75)+R*.06;p.push([cx+Math.cos(q)*r,cy+Math.sin(q)*r])}tube2(P,p,f,w,m);const e=f(...p[26]),b=mesh(sph(w*2.1,10,8),m,P);b.position.copy(e);
 if(!LOW.on)for(const t of[2,6,10]){const [x,y]=p[t],a=ang+dir*t/26*turns*6.283,l=R*.5;tube2(P,[[x,y],[x+Math.cos(a+dir*.5)*l*.5,y+Math.sin(a+dir*.5)*l*.5],[x+Math.cos(a+dir*1.2)*l*.8,y+Math.sin(a+dir*1.2)*l*.8]],f,w*.8,m)}}
function filigree(P,f,rows,cols,w,m,{u=1,v=1,gems=null}={}){if(LOW.on){rows=Math.ceil(rows/2);cols=Math.ceil(cols/2)}const du=u/cols,dv=2*v/rows;for(let j=0;j<rows;j++)for(let i=0;i<cols;i++)for(const k of[-1,1]){const cx=k*(i+.5)*du,cy=-v+(j+.5)*dv,o=(i+j)%2?1:-1;scroll(P,f,cx,cy,Math.min(du,dv)*.52,k*o,o>0?Math.PI/2:-Math.PI/2,w,m)}
 if(gems)for(let j=0;j<=rows;j++){const b=mesh(sph(w*3.2,14,10),gems,P);b.position.copy(f(0,-v+j*dv))}}
const ell=(at,s,az,el,k=1.03,a0=0,e0=0)=>(u,v_)=>{const a=a0+u*az,e=e0+v_*el;return v(at[0]+Math.sin(a)*Math.cos(e)*s[0]*k,at[1]+Math.sin(e)*s[1]*k,at[2]+Math.cos(a)*Math.cos(e)*s[2]*k)};
function strand(P,a,b,sag,r,m=pearl,kind='pearl',push=.05){if(LOW.on)r*=1.45;const A=v(...a),B=v(...b),L=A.distanceTo(B)+sag*1.6,n=Math.max(4,Math.round(L/(r*(kind=='pearl'?2.05:2.5))));for(let i=0;i<=n;i++){const t=i/n,c=A.clone().lerp(B,t);c.y-=sag*4*t*(1-t);c.z+=push*4*t*(1-t);let q;
  if(kind=='pearl')q=mesh(sph(r*(.8+.35*Math.sin(t*3.14)),14,10),m,P);else if(kind=='link'){q=mesh(tor(r,r*.32,7,14),m,P);q.scale.y=1.5;q.rotation.set(0,i%2*1.57,(t-.5)*-2.4)}else{q=mesh(cyl(r*1.3,r*1.3,r*.35,20),m,P);q.rotation.set(1.57,0,(i%2-.5)*.4)}q.position.copy(c)}}
function skull(P,at,s,m=bone){const g=new T.Group();g.position.set(...at);g.scale.setScalar(s);P.add(g);ball(g,[0,.15,0],[.5,.52,.55],m);ball(g,[0,-.2,.2],[.33,.32,.33],m);const K=new T.MeshBasicMaterial({color:'#000'});for(const k of[-1,1]){ball(g,[k*.2,.04,.44],[.14,.15,.12],K);ball(g,[k*.36,-.08,.28],[.13,.1,.18],m)}ball(g,[0,-.13,.53],[.05,.09,.05],K);for(let i=-2;i<=2;i++)box(g,[i*.09,-.4,.45],[.075,.15,.07],m);for(let i=-1;i<=2;i++)box(g,[i*.09-.045,-.4,.47],[.012,.16,.07],K)}
function studs(P,pts,r,m=silver,sp=0,dir=[0,0,1]){for(const p of pts)sp?spike(P,p,dir,sp,r,{m}):ball(P,p,[r,r,r],m)}
const line=(a,b,n)=>Array.from({length:n},(_,i)=>a.map((x,k)=>x+(b[k]-x)*i/(n-1)));
function gear(P,at,R,m,rot){const sh=new T.Shape(),n=12;for(let i=0;i<n*4;i++){const a=i/(n*4)*6.283,q=(i%4<2)?R:R*.8;i?sh.lineTo(Math.cos(a)*q,Math.sin(a)*q):sh.moveTo(q,0)}const h=new T.Path();h.absarc(0,0,R*.38,0,6.283,true);sh.holes.push(h);const q=mesh(ext(sh,{depth:R*.2,bevelSize:R*.03,bevelThickness:R*.04}),m,P);q.position.set(...at);q.rotation.set(...rot)}
const seal=(P,at,r=.04)=>{const g=frame(P,at,0);for(let i=0;i<9;i++){const a=i*.7;ball(g,[Math.cos(a)*r*.85,Math.sin(a)*r*.85,0],[r*.3,r*.3,r*.25],wax)}ball(g,[0,0,0],[r*.95,r*.95,r*.32],wax);const T1=mesh(tor(r*.6,r*.09,6,24),wax,g);T1.position.z=r*.3};

const rust=M('#5e2f1a',.85,.15),rustd=M('#38201a',.88,.15),iron=M('#6a625c',.5,.8),lamp=M('#3a2208',.6,0,{emissive:'#e8a850',emissiveIntensity:.8}),sack=M('#3a2a1e',1,0),ink=M('#17110f',.9,0),slit=M('#120c0a',.7,0,{emissive:'#d3bb98',emissiveIntensity:.5});
export const MATS={silver,dark,black,wax,glow,ice,paper,red,steel,you,pearl,bone,gold,rust,rustd,iron,lamp,sack,ink,slit};
const F=-.69,PALM=[-.63,1.02,-.29],LEFT=[.0,1.17,.56];
export function buildClass(c,G,B){
 const H=frame(G,[-.212,1.735,.283],F,.3),C=frame(G,[-.12,1.46,.05],F,.25); // head, chest: +z forward, +x the wearer's left
 const tint=(x,foe)=>{B.material.map=window.tinted(x,foe)};
 const mask=(m=silver)=>{ball(H,[0,.0,.0],[.136,.168,.155],m);};
 const collar=(h,m=dark,s=1)=>{for(const k of[-1,1])plate(C,[[0,0],[k*.16*s,.02],[k*.22*s,h],[k*.09*s,h*.55]],.012,m,[k*.05,.08,.0],[-.2,k*-.45,0])};

 const gorget=(m=silver,p=silver,kind='link')=>{for(let i=0;i<3;i++)strand(C,[-.15-.02*i,.09-.01*i,.1],[.15+.02*i,.09-.01*i,.1],.07+.075*i,.0125+.0015*i,p,kind,.045)};
 const pauldron=(k,s,m,rows=3,cols=2)=>{const U=rig(C,k<0?'R':'L');ball(U,[k*.235,.055,-.01],s,m);filigree(U,ell([k*.235,.055,-.01],s,1.5,1.0,1.03,k*.35,.45),rows,cols,.0045,silver,{gems:wax});
  for(let i=0;i<22;i++){const a=i/22*6.283;spike(U,[k*.235+Math.cos(a)*s[0],.05,-.01+Math.sin(a)*s[2]],[Math.cos(a),-.35,Math.sin(a)],.055,.012,{m:i%2?silver:dark})}};
 const belt=(m=silver)=>{for(let i=0;i<15;i++){const a=(i/14-.5)*3.0;box(C,[Math.sin(a)*.2,-.4,-.03+Math.cos(a)*.17],[.036,.05,.016],i%2?m:dark,[0,a,0]);}filigree(C,(u,q)=>v(u*.07,-.4+q*.06,.165),1,1,.004,gold,{gems:wax})};
 const hem=(m=silver)=>{for(let i=0;i<13;i++){const a=(i/12-.5)*3.6;spike(C,[Math.sin(a)*.24,-.68,-.13-Math.cos(a)*.2],[Math.sin(a)*.25,-1,-Math.cos(a)*.3],.17+.05*(i%2),.022,{m:i%2?m:dark})}};
 const gaunt=(m=silver)=>{for(let i=0;i<4;i++){const t=.42+i*.17,g=tool(G,[-.29-.25*t,1.27-.18*t+.0,-.283],[-.25,-.18,0]);const q=mesh(tor(.062-.006*i,.011,8,28),m,g);q.rotation.x=1.57;for(let j=0;j<8;j++){const a=j*.785;spike(g,[Math.cos(a)*.066,0,Math.sin(a)*.066],[Math.cos(a),-.7,Math.sin(a)],.05,.009,{m:j%2?m:dark})}}
  for(let i=-1.5;i<2;i++)spike(G,[-.655,1.02,-.283+i*.022],[-.7,-.75,i*.12],.13,.011,{bend:[.05,-.03,0],m})};
 const wrap=(t,a,b,rr)=>{const n=Math.round((b-a)/.022);for(let i=0;i<n;i++){const q=mesh(tor(rr,.0125,8,20),wax,t);q.position.set(0,a+(b-a)*i/n,0);q.rotation.set(1.57+.28*(i%2?1:-1),0,0)}};
 const armchain=(m=silver,hip=true)=>{for(let i=0;i<(LOW.on?2:3);i++){const t=.2+i*.13,g=tool(G,[-.29-.25*t,1.27-.18*t,-.283],[-.25,-.18,0]);for(let j=0;j<12;j++){const a=j/12*6.283,q=mesh(tor(.017,.0055,7,14),m,g);q.scale.y=1.4;q.position.set(Math.cos(a)*.078,.02*Math.sin(a),Math.sin(a)*.078);q.rotation.set(0,-a,j%2?1.2:.2)}}
  if(LOW.on)return;strand(G,[-.36,1.17,-.24],[-.33,.62,-.2],.0,.017,m,'link',.05);if(hip)strand(G,[-.42,1.14,-.22],[-.22,1.0,.1],.24,.017,m,'link',.05)};
 const sash=()=>{for(const [x,l,w]of[[.1,.42,.05],[.15,.3,.04]])plate(C,[[-w,0],[w,0],[w*1.2,-l*.6],[w*.4,-l],[-w*.9,-l*.85]],.008,wax,[x,-.42,.17],[-.05,.15,.08],.004);for(let i=0;i<4;i++){const y=-.35-.026*i,c=new T.CatmullRomCurve3([v(-.225,y+.012*(i%2),-.02),v(-.17,y-.008,.12),v(-.05,y-.02+.008*(i%2),.185),v(.07,y-.012,.185),v(.17,y+.004*i,.12),v(.225,y+.012,-.02)]);mesh(tub(c,50,.0165,10),wax,C)}ball(C,[.12,-.4,.18],[.035,.032,.022],wax)};
 const cuffs=(n,len,m=silver)=>{for(let i=0;i<n;i++){const t=.25+i/n*.6;spike(G,[-.29+t*-.25,1.27-t*.18+.03,-.3],[.35,.8,-.45],len*(1-.12*i),.017,{m})}};
 if(c=='sword'){tint('#ffffff');G.scale.set(1,1,1);collar(.26,silver);pauldron(-1,[.15,.1,.155],dark);pauldron(1,[.1,.07,.11],dark,2,2);gorget();belt();hem();gaunt();for(const k of[-1,1])studs(C,line([k*.2,.12,.0],[k*.265,.34,-.045],5),.009,silver);strand(C,[-.24,.0,.12],[-.05,-.36,.17],.06,.015,silver,'link');armchain();sash();seal(C,[.12,-.13,.185],.042);seal(C,[.135,-.24,.18],.034);box(C,[.125,-.33,.165],[.05,.16,.004],paper);
  for(let i=0;i<4;i++)spike(C,[-.24,.09,.07-i*.06],[-.75,.7,-.25-i*.15],.44-.06*i,.032,{bend:[-.02,-.05,-.1]});
  spike(C,[.2,.07,-.02],[.6,.5,-.5],.15,.022);
  for(const k of[-1,0,1])spike(C,[k*.17,-.55,-.27],[k*.25,-1,-.35],.36,.05,{flat:1.6,m:dark});
  plate(C,[[-.026,0],[.026,0],[.036,-.3],[0,-.42],[-.036,-.3]],.006,you,[0,.05,.16],[-.12,0,0],.004);
  const t=held(G,PALM,[-.3,.95,.05],.15);rod(t,[0,-.13,0],[0,.13,0],.018,black);spike(t,[0,-.13,0],[0,-1,0],.09,.022);plate(t,[[-.1,.0],[0,.03],[.12,-.03],[.09,.03],[0,.07],[-.07,.04]],.02,silver,[0,.12,0]);
  const cv=y=>-.02-.22*Math.pow(y/1.2,2.2)+.05*Math.sin(y*2.6),wd=y=>.062*(1-Math.pow(Math.max(0,y-.75)/.45,2)*.97);const Lf=[],Rt=[];for(let i=0;i<=30;i++){const y=i/30*1.2;Lf.push([cv(y)-wd(y),y]);Rt.unshift([cv(y)+wd(y),y])}
  plate(t,[...Lf,...Rt],.006,steel,[0,.18,0],[0,0,0],.006);for(let i=1;i<24;i++){const y=i/24*1.12;spike(t,[cv(y)+wd(y)-.006,.18+y,0],[1,-.45,0],.075*(1-y*.35),.02,{bend:[0,.045,0],flat:.5,m:silver,n:6})}
  for(const z of[-1,1])for(let i=0;i<8;i++){const y=.08+i*.115;const f=(a,b)=>v(cv(y+b*.05)+a*.045*(wd(y)/.062),.18+y+b*.05,z*.014);scroll(t,f,-.35,.1,.6,1,1.5,.0032,dark);scroll(t,f,.4,-.1,.5,-1,-1.5,.0032,dark);ball(t,[cv(y+.057),.18+y+.057,z*.013],[.011,.011,.006],i%2?wax:silver)}
  for(const k of[-1,1])for(let i=0;i<3;i++)spike(t,[k*.05,.14+i*.015,0],[k,.35+i*.5,0],.17-.03*i,.018,{bend:[0,.07,0]});skull(t,[0,.15,.03],.05);wrap(t,-.12,.1,.02);strand(t,[.0,-.14,0],[.1,-.36,.05],.02,.013,silver,'link')}
 if(c=='gun'){tint('#e8dccb');G.scale.set(.9,1.03,.9);mask(silver);box(H,[0,.0,.12],[.2,.018,.06],glow);
  lathe(H,[[0,.17],[.1,.165],[.13,.09],[.2,.07],[.42,.02],[.435,.0],[.43,-.012]],silver,[0,.075,-.02]).rotation.x=-.42;lathe(H,[[.12,.055],[.2,.045],[.425,-.004]],wax,[0,.07,-.02]).rotation.x=-.42;const HB=frame(H,[0,.075,-.02],0,-.42);
  for(let i=0;i<48;i++){const a=i/48*6.283;rod(HB,[Math.cos(a)*.432,-.012,Math.sin(a)*.432],[Math.cos(a)*.437,.01,Math.sin(a)*.437],.009,dark)}
  collar(.2,dark);filigree(H,ell([0,0,0],[.136,.168,.155],1.15,.75,1.03,0,-.1),4,2,.0042,gold);for(const k of[-1,1])pauldron(k,[.105,.06,.115],silver,2,2);gorget(silver,gold,'coin');belt(gold);hem();gaunt();
  for(let i=0;i<4;i++)strand(C,[-.2+.015*i,-.02,.13],[.19-.015*i,-.05,.12],.12+.075*i,.014,gold,i%2?'link':'coin',.05);
  filigree(HB,(u,q)=>{const a=u*3.14,R0=.3+q*.09;return v(Math.sin(a)*R0,.075-R0*.135,Math.cos(a)*R0)},1,9,.0045,dark);for(let i=0;i<26;i++){const a=i/26*6.283;if(Math.cos(a)<.35&&i%3==0)strand(HB,[Math.sin(a)*.425,-.01,Math.cos(a)*.425],[Math.sin(a)*.425,-.09-.05*(i%2),Math.cos(a)*.425],0,.011,silver,'link',0)}
  const L=v(...LEFT),A=v(...PALM),d=L.clone().sub(A).normalize(),t=held(G,[A.x,A.y+.02,A.z],d.toArray(),0);
  rod(t,[0,.05,0],[0,1.55,0],.016,silver);rod(t,[0,.95,0],[0,1.45,0],.028,dark);box(t,[0,.12,0],[.05,.42,.1],silver);rod(t,[0,.05,.085],[0,.42,.085],.024,black);
  spike(t,[0,1.54,-.0],[0,1,0],.42,.03,{flat:.35,m:silver});plate(t,[[0,0],[.12,-.36],[.06,-.4],[-.05,-.02]],.03,silver,[0,-.03,0],[0,-1.57,0]);
  for(const z of[-1,1])filigree(t,(a,b)=>v(z*.031,.14+a*.18,b*.042),1,4,.003,dark);for(let i=0;i<9;i++)spike(t,[0,.5+i*.06,.02],[0,.55,1],.075,.012,{m:i%2?dark:silver});for(let i=0;i<7;i++){const q=mesh(tor(.034,.007,8,24),i%2?gold:silver,t);q.position.set(0,.95+i*.08,0);q.rotation.x=1.57}skull(t,[0,1.5,.03],.055);wrap(t,.45,.72,.03);strand(t,[0,.45,.08],[0,.95,.03],.1,.014,silver,'link',.09);sash()}
 if(c=='bomb'){tint('#c9c4c2');G.scale.set(1.24,1.03,1.24);
  ball(H,[0,0,0],[.155,.172,.168],dark);box(H,[0,.02,.16],[.17,.022,.04],glow);plate(H,[[-.1,0],[.1,0],[.06,-.13],[-.06,-.13]],.05,silver,[0,-.02,.135]);
  for(const k of[-1,1]){spike(H,[k*.11,.06,0],[k,.12,.1],.4,.055,{bend:[k*.0,.26,.1],m:silver});const U=rig(C,k<0?'R':'L');ball(U,[k*.25,.05,-.02],[.19,.16,.19],k<0?silver:dark);
   for(let i=0;i<9;i++){const a=i*2.4,r=.35+.08*i;const d=[k*(.35+Math.cos(a)*r*.6),.85-.06*i,Math.sin(a)*r];const n=v(...d).normalize();spike(U,[k*.25+n.x*.17,.05+n.y*.14,-.02+n.z*.17],n.toArray(),.13+.03*(i%3),.02,{m:i%2?dark:silver})}}
  for(const k of[-1,1])filigree(rig(C,k<0?'R':'L'),ell([k*.25,.05,-.02],[.19,.16,.19],1.3,.8,1.02,k*.4,.1),3,3,.005,silver);filigree(H,ell([0,0,0],[.155,.172,.168],1.2,.45,1.03,0,.75),2,3,.0045,silver,{gems:wax});
  for(const k of[-1,1])for(let i=0;i<9;i++){const q=mesh(tor(.053*Math.pow(1-(i+.5)/11,.85)+.003,.0065,8,20),i%2?dark:gold,H),t=(i+.5)/11;q.position.set(k*(.11+.395*t),.06+.048*t+.26*t*t,.04*t+.1*t*t);q.quaternion.setFromUnitVectors(v(0,0,1),v(k*.4,.05+.52*t,.04+.2*t).normalize())}
  gorget(silver,silver,'link');belt();hem(dark);gaunt();skull(C,[0,-.39,.2],.1);for(const k of[-1,1])skull(C,[k*.13,-.39,.17],.065);for(let i=0;i<4;i++)strand(C,[-.19,.04-.03*i,.14],[.19,-.04-.05*i,.14],.1+.07*i,.017,i%2?silver:dark,'link',.06);strand(C,[-.12,-.44,.18],[.12,-.44,.18],.16,.014,silver,'link',.03);skull(rig(C,'R'),[-.25,.1,.18],.085);
  box(C,[.25,-.42,.05],[.13,.2,.22],wax,[0,0,.1]);for(let i=0;i<3;i++)rod(C,[.25,-.31,-.02+i*.07],[.25,-.22,-.02+i*.07],.028,silver);
  const t=held(G,PALM,[-.22,.97,.05],.9);rod(t,[0,-.35,0],[0,.75,0],.026,black);ball(t,[0,-.38,0],[.055,.07,.055],silver);
  lathe(t,[[.028,.62],[.05,.66],[.045,.74],[.1,.8],[.17,.84],[.17,.9],[0,.9]],silver,[0,0,0]);box(t,[0,1.0,0],[.52,.22,.34],dark);box(t,[0,1.13,0],[.47,.05,.3],wax);for(const [ax,R0] of[[0,.17],[1,.262]])for(const z of[-1,1])filigree(t,(a,b)=>ax?v(z*R0,1.0+b*.085,a*.14):v(a*.23,1.0+b*.085,z*(R0+.005)),2,ax?2:4,.005,silver,{gems:wax});for(let i=0;i<5;i++){const q=mesh(tor(.032,.009,8,22),i%2?gold:silver,t);q.position.set(0,.2+i*.1,0);q.rotation.x=1.57}skull(t,[0,.76,.1],.1);wrap(t,-.1,.14,.03);wrap(t,-.34,-.22,.03);armchain(dark);strand(t,[.15,.88,.17],[-.15,.88,.17],.13,.014,silver,'link',.03);
  for(const k of[-1,1])for(const z of[-1,1])spike(t,[k*.24,.98,z*.15],[k*.8,-.45,z*.4],.17,.03)}
 if(c=='eng'){tint('#d8c3a8');G.scale.set(1.13,.93,1.13);
  mask(dark);plate(H,[[-.12,.13],[.12,.13],[.135,0],[.07,-.2],[-.07,-.2],[-.135,0]],.03,silver,[0,.0,.15],[.05,0,0],.02);box(H,[0,.035,.19],[.17,.045,.03],glow);
  gorget(silver,dark,'link');belt(gold);hem();gaunt();for(const k of[-1,1])pauldron(k,[.12,.075,.13],dark,2,2);filigree(H,(u,q)=>v(u*.11,-.075+q*.06,.185),1,2,.0045,gold);studs(H,[...line([-.11,.115,.185],[.11,.115,.185],8)],.0095,gold);
  for(const [x,y,R0]of[[-.33,-.05,.12],[.33,.02,.1],[-.31,-.22,.08],[.32,-.18,.09],[-.2,.29,.1],[.06,.3,.075]])gear(C,[x,y,-.22],R0,R0>.095?gold:silver,[0,0,x*3]);
  for(let i=0;i<6;i++){const k=i%2?1:-1,y=-.2+i*.05;const c=new T.CatmullRomCurve3([v(k*.22,y,-.24),v(k*(.34+.01*i),y-.05,-.08),v(k*.26,y-.12,.1),v(k*.12,-.28,.17)]);mesh(tub(c,30,.011,8),i%3?dark:silver,C)}
  for(let i=0;i<4;i++)strand(C,[-.18,.02-.02*i,.14],[.18,.0-.04*i,.14],.08+.06*i,.012,i%2?gold:silver,'link',.05);strand(C,[.1,-.42,.17],[.24,-.38,.05],.16,.013,silver,'link');
  box(C,[0,-.02,-.36],[.5,.56,.3],dark);box(C,[0,.12,-.53],[.36,.14,.05],silver);
  for(const [x,h,z]of[[-.18,.5,-.4],[-.07,.36,-.44],[.19,.6,-.4]]){rod(C,[x,.2,z],[x,.2+h,z],.042,silver);for(let i=0;i<7;i++){const q=mesh(tor(.046,.009,8,24),i%2?gold:dark,C);q.position.set(x,.24+(h-.06)*i/6,z);q.rotation.x=1.57}for(let i=0;i<8;i++)spike(C,[x+Math.cos(i*.785)*.04,.2+h-.03,z+Math.sin(i*.785)*.04],[Math.cos(i*.785),.9,Math.sin(i*.785)],.09,.012);spike(C,[x,.2+h-.02,z],[-.1,1,-.35],.13,.045,{m:dark})}
  for(const k of[-1,1]){rod(C,[k*.22,.18,-.34],[k*.52,.46,-.25],.034,silver);ball(C,[k*.52,.46,-.25],[.055,.055,.055],dark);rod(C,[k*.52,.46,-.25],[k*.62,.28,.12],.026,dark);for(const q of[-1,1])spike(C,[k*.62,.28,.12],[q*.5,-.35,1],.2,.024,{bend:[-q*.08,-.04,0]})}
  plate(C,[[-.1,0],[.1,0],[.13,-.26],[0,-.34],[-.13,-.26]],.012,wax,[.0,-.3,.2],[-.06,0,0]);
  const t=held(G,PALM,[-.42,-.9,.0],.8);for(let i=0;i<9;i++){const q=mesh(tor(.035,.008,8,22),i%2?gold:dark,t);q.position.set(0,-.22+i*.08,0);q.rotation.x=1.57}for(const k of[-1,1])for(let i=0;i<6;i++){const a=.5+i*.42;spike(t,[k*(.05+.13*Math.sin(a)+.03),.72-.17*Math.cos(a),0],[k*Math.sin(a),-Math.cos(a),0],.09,.016)}for(const z of[-1,1])for(const k of[-1,1])scroll(t,(a,b)=>v(k*(.14+a*.045),.64+b*.05,z*.04),0,0,.9,k,1.5,.0045,dark);gear(t,[0,.5,-.03],.09,gold,[0,0,0]);rod(t,[0,-.3,0],[0,.55,0],.03,silver);for(const k of[-1,1])plate(t,[[0,0],[.13,.03,.15,.16],[.15,.28,.03,.38],[.1,.24,.07,.17],[.05,.11,0,.1]],.05,silver,[k*.05,.52,0],[0,k>0?0:Math.PI,0]);
  wrap(t,-.14,.1,.034);armchain(silver,false);const D=frame(G,[.5,0,.75],F);D.userData.skip=true;for(const a of[0,2.1,4.2]){spike(D,[Math.cos(a)*.08,.3,Math.sin(a)*.08],[Math.cos(a),-.2,Math.sin(a)],.2,.03,{m:dark});spike(D,[Math.cos(a)*.24,.27,Math.sin(a)*.24],[Math.cos(a)*.15,-1,Math.sin(a)*.15],.28,.03)}ball(D,[0,.38,0],[.13,.12,.13],silver);box(D,[0,.4,.11],[.09,.025,.04],glow);rod(D,[0,.42,.08],[0,.45,.42],.026,dark);spike(D,[0,.48,-.05],[0,1,-.5],.18,.03)}
 if(c=='mage'){tint('#ffffff');G.scale.set(.95,1.1,.95);ball(H,[0,-.005,.0],[.136,.185,.158],silver);plate(H,[[-.012,.12],[.012,.12],[.004,-.17],[-.004,-.17]],.01,black,[0,0,.157],[0,0,0],.003);
  filigree(H,ell([0,-.005,0],[.136,.185,.158],1.25,.9,1.03,0,-.05),5,3,.0042,gold,{gems:wax});gorget();belt(gold);gaunt();for(const k of[-1,1])pauldron(k,[.13,.075,.14],silver,3,2);
  for(let i=0;i<13;i++){const a=i/13*6.283;ball(H,[Math.cos(a)*.128,.088+.012*Math.sin(a*3),Math.sin(a)*.145],[.013,.013,.013],i%3?silver:wax)}for(const k of[-1,1])for(let i=0;i<1;i++)strand(H,[k*.125,.06,.06-.05*i],[k*(.13+.01*i),-.27-.05*i,.06-.05*i],0,.0095,pearl,'pearl',0);
  for(let i=0;i<4;i++)strand(C,[-.21+.012*i,.03,.12],[.21-.012*i,.03,.12],.12+.09*i,i==1?.0125:.016,i==1?pearl:silver,i==1?'pearl':'link',.055);armchain();sash();
  for(let i=0;i<9;i++){const a=(i/8-.5)*2.6;spike(H,[Math.sin(a)*.12,.07,-Math.cos(a)*.1],[Math.sin(a)*.55,1,-.45],.3+.12*(i%2),.013,{m:i%2?silver:dark})}
  [.16,.22,.3,.42,.6].forEach((h,i)=>{const x=-.11+i*.055;spike(H,[x,.08,.03-Math.abs(i-2)*.02],[x*.5,1,-.18],h,.022,{m:i==4?wax:silver});spike(H,[x,.06,-.07],[x*.6,1,-.35],h*.8,.018,{m:dark})});
  collar(.3,silver,1.15);for(let i=0;i<7;i++){const a=(i/6-.5)*3.6;spike(C,[Math.sin(a)*.19,-.5,-.08-Math.cos(a)*.18],[Math.sin(a)*.22,-1,-Math.cos(a)*.22],.62,.085,{flat:1.3,m:i%2?silver:dark})}
  for(const [x,y,z,s]of[[-.75,1.55,-.35,.2],[-.92,1.2,-.2,.14],[-.62,1.42,-.55,.11],[-.86,1.85,-.35,.13],[.25,1.42,.78,.17],[.42,1.7,.72,.11],[.4,1.12,.85,.1]]){const q=mesh(new T.OctahedronGeometry(s),ice,G);q.position.set(x,y,z);q.scale.set(.42,1.25,.42);q.rotation.set(.15,x*3,.12);filigree(G,(a,b)=>v(x+a*s*.2,y+b*s*.35,z+s*.46*(1-Math.abs(b)*.35)),1,1,.004,silver);for(const k of[-1,1])spike(G,[x,y+k*s*1.1,z],[0,k,0],s*.7,.012);for(let i=0;i<8;i++){const p=i*.785;if(i%2)spike(G,[x+Math.cos(p)*s*.42,y,z+Math.sin(p)*s*.42],[Math.cos(p),0,Math.sin(p)],s*.35,.008)}}}
 if(c=='med'){tint('#dcdcdc');G.scale.set(.88,.95,.88);mask(silver);plate(H,[[-.105,.045],[0,.02],[.105,.045],[.09,-.02],[0,-.05],[-.09,-.02]],.02,glow,[0,.0,.148],[0,0,0],.004);
  for(const k of[-1,1]){spike(H,[k*.115,.03,0],[k*.35,.55,-1],.34,.035,{flat:.5})}
  gorget(silver,silver,'link');belt();hem();gaunt();filigree(H,ell([0,0,0],[.136,.168,.155],1.1,.4,1.03,0,.72),2,3,.0042,gold);filigree(H,ell([0,0,0],[.136,.168,.155],.8,.3,1.04,0,-.6),1,3,.0042,gold);for(const k of[-1,1])pauldron(k,[.1,.06,.11],dark,2,2);
  for(let i=0;i<4;i++)strand(C,[-.17,.03-.02*i,.13],[.17,.02-.03*i,.13],.09+.07*i,.0125,i%2?silver:gold,'link',.05);for(let i=0;i<4;i++){const x=-.1+i*.03;box(C,[x,-.33-.02*(i%2),.19],[.05,.075,.006],i%2?red:paper,[0,0,(i-1.5)*.22])}
  for(let i=0;i<5;i++){const x=.08+i*.028,y=-.5-.02*(i%3);const q=mesh(tor(.017,.005,6,16),silver,C);q.position.set(x,y,.16);rod(C,[x,y-.017,.16],[x+.004*(i-2),y-.09,.16],.005,silver);box(C,[x+.01,y-.08,.16],[.018,.012,.006],silver)}
  for(const y of[-.12,.18])for(const z of[-1,1])filigree(C,(a,b)=>v(z*(y<0?.215:.185),y+b*.11,-.3+a*.1),2,2,.0045,gold);filigree(C,(a,b)=>v(a*.17,-.12+b*.12,-.435),2,3,.0045,gold);strand(C,[-.2,.32,-.18],[.2,.32,-.18],.1,.014,silver,'link',.04);
  box(C,[0,-.12,-.3],[.42,.3,.26],silver);box(C,[.02,.18,-.31],[.34,.24,.24],dark);box(C,[-.03,.4,-.3],[.24,.17,.2],silver);for(const y of[-.12,.18])box(C,[0,y,-.3],[.05,.31,.28],wax);
  for(const k of[-1,1])rod(C,[k*.05,.1,.12],[0,-.2,.2],.006,wax);box(C,[0,-.25,.2],[.09,.13,.012],paper);
  spike(C,[-.17,.06,0],[-.8,.5,-.2],.13,.02);spike(C,[.17,.06,0],[.8,.5,-.2],.13,.02);
  const t=held(G,[-.64,1.03,-.29],[-.1,1,-.02],.6);rod(t,[0,-.98,0],[0,1.05,0],.017,silver);spike(t,[0,-.95,0],[0,-1,0],.1,.02);lathe(t,[[0,.86],[.1,.87],[.105,.89],[0,.9]],dark,[0,0,0]);spike(t,[0,.9,0],[0,1,0],.68,.03);for(let i=0;i<9;i++){const q=mesh(tor(.021,.006,8,20),i%2?gold:dark,t);q.position.set(0,-.7+i*.17,0);q.rotation.x=1.57}for(let i=0;i<8;i++)spike(t,[Math.cos(i*.785)*.09,.88,Math.sin(i*.785)*.09],[Math.cos(i*.785),.5,Math.sin(i*.785)],.09,.012);skull(t,[0,.8,.03],.075);strand(t,[.09,.87,0],[.03,.55,.03],0,.013,silver,'link');strand(t,[-.09,.87,0],[-.07,.62,.03],0,.013,silver,'link');wrap(t,-.12,.16,.02);armchain();
  [.96,1.02,1.07,1.15,1.2].forEach((y,i)=>box(t,[.02*Math.sin(i*3),y,.015*Math.cos(i*2)],[.17,.006,.12],i%2?paper:red,[.12*Math.sin(i*5),i*.9,.14*Math.cos(i*4)]))}

 // ---- the company's own people: worn paper, wax and rusted steel. Same bones, no teal
 const note=(P,at,w,h,rot=[0,0,0],o={})=>{const g=new T.Group();g.position.set(...at);g.rotation.set(...rot);P.add(g);const j=o.rag??.012;
  plate(g,[[-w/2,h/2],[w/2,h/2-j*.4],[w/2-j,0],[w/2,-h/2+j],[w*.2,-h/2-j],[0,-h/2+j*.6],[-w*.3,-h/2-j*.8],[-w/2+j*.5,-h/2]],.004,paper,[0,0,0],[0,0,0],.0015);
  const n=o.lines??5;for(let i=0;i<n;i++)box(g,[(i%3-1)*w*.03,h*.33-i*h*.62/n,.005],[w*(i?.68-.12*(i%2):.5),i?.006:.013,.003],ink);if(o.seal!==0)seal(g,[w*.2,-h*.33,.008],o.seal||.022);return g};
 const nails=(P,pts,r=.008)=>studs(P,pts,r,iron);
 const lock=(P,at,k=1)=>{box(P,at,[.055*k,.05*k,.025*k],rust);const q=mesh(tor(.02*k,.006*k,8,20),iron,P);q.position.set(at[0],at[1]+.03*k,at[2]);ball(P,[at[0],at[1],at[2]+.014*k],[.007*k,.009*k,.003],ink)};
 if(c=='guard'){tint(new T.Color(.85,.83,.86),1);G.scale.set(1,1,1);
  ball(H,[0,.03,-.005],[.15,.17,.168],iron,[0,6.3,0,1.75]);lathe(H,[[.13,.0],[.17,-.012],[.225,-.04],[.228,-.05],[.165,-.028],[.13,-.015]],iron,[0,.055,0]);for(let i=-4;i<=4;i++){const q=i*.33;box(H,[0,.03+Math.cos(q)*.175,-.005+Math.sin(q)*.172],[.04,.014,.062],rust,[q,0,0])}
  for(let i=-3;i<=3;i++)rod(H,[i*.034,.05,.165-Math.abs(i)*.013],[i*.028,-.15,.15-Math.abs(i)*.013],.0065,iron);for(const y of[-.02,-.085])tube2(H,[[-1,y],[-.5,y],[0,y],[.5,y],[1,y]],(a,b)=>v(a*.115,b,.172-a*a*.05),.0065,iron);
  ball(H,[0,-.04,.02],[.122,.13,.125],ink);box(H,[0,.015,.142],[.12,.012,.01],lamp);
  for(let i=0;i<14;i++){const a=i/14*6.283;ball(H,[Math.cos(a)*.15,.052,Math.sin(a)*.162],[.009,.009,.009],rust)}
  for(const k of[-1,1]){const U=rig(C,k<0?'R':'L');for(let i=0;i<3;i++)plate(U,[[-.09,0],[.09,0],[.1,-.07],[-.1,-.07]],.012,i%2?rust:iron,[k*(.2+.035*i),.1-.05*i,0],[0,k*1.57,k*(.55-.12*i)],.006);nails(U,line([k*.215,.115,-.07],[k*.215,.115,.07],5),.009)}
  plate(C,[[-.15,.06],[-.06,.02],[.06,.02],[.15,.06],[.16,-.12],[.1,-.26],[-.1,-.26],[-.16,-.12]],.02,iron,[0,-.03,.215],[-.1,0,0],.012);nails(C,[...line([-.14,.02,.235],[-.15,-.13,.25],4),...line([.14,.02,.235],[.15,-.13,.25],4)]);
  note(C,[-.03,-.12,.25],.15,.18,[-.1,0,-.05],{seal:.026});
  belt(iron);for(let i=0;i<4;i++){const x=.1+i*.03;rod(C,[x,-.44,.17],[x+.006*(i-2),-.55-.02*(i%2),.17],.006,i%2?iron:gold);ball(C,[x,-.445,.17],[.016,.016,.006],i%2?iron:gold);box(C,[x+.012,-.54-.02*(i%2),.17],[.022,.012,.006],i%2?iron:gold)}
  // a small shield on the arm he shoves with, his orders pasted on it
  const S=frame(rig(G,'forearm'),[.05,1.16,.62],F+.15,.05);plate(S,[[-.17,.24],[0,.27],[.17,.24],[.18,-.1],[.1,-.27],[0,-.31],[-.1,-.27],[-.18,-.1]],.025,rustd,[0,0,0],[0,0,0],.012);plate(S,[[-.14,.2],[.14,.2],[.15,-.08],[0,-.26],[-.15,-.08]],.012,iron,[0,0,.018],[0,0,0],.006);note(S,[-.01,.03,.04],.2,.25,[0,0,.06],{seal:.036,lines:6});for(const k of[-1,1])nails(S,line([k*.155,.2,.03],[k*.16,-.1,.03],5),.011);
  const t=held(G,PALM,[-.35,-.75,.5],.3);rod(t,[0,-.12,0],[0,.16,0],.022,ink);wrap(t,-.1,.08,.024);rod(t,[0,.16,0],[0,.2,0],.036,iron);rod(t,[0,.2,0],[0,.6,0],.019,lamp);for(let i=0;i<5;i++){const q=mesh(tor(.036,.006,8,20),iron,t);q.position.set(0,.22+i*.09,0);q.rotation.x=1.57}for(let i=0;i<4;i++){const a=i*1.57;rod(t,[Math.cos(a)*.036,.2,Math.sin(a)*.036],[Math.cos(a)*.036,.6,Math.sin(a)*.036],.005,iron)}spike(t,[0,.59,0],[0,1,0],.1,.034,{m:iron})}
 if(c=='thug'){tint(new T.Color(1.25,.78,.5),1);G.scale.set(.93,1,.93);
  ball(H,[0,.02,-.025],[.158,.19,.175],sack);spike(H,[0,.14,-.06],[0,.75,-1],.22,.1,{m:sack,bend:[0,-.12,0]});const q=mesh(tor(.118,.026,10,32),sack,H);q.position.set(0,-.005,.1);q.scale.set(.95,1.25,1);ball(H,[0,-.005,.085],[.108,.14,.06],ink);
  for(let i=0;i<9;i++){const a=i*2.1;note(H,[Math.sin(a)*.166,.07+.02*(i%5),-.03+Math.cos(a)*.185],.1,.12,[-.45,a,.2*(i%3-1)],{seal:0,lines:3})}
  note(H,[.0,-.06,.16],.12,.3,[-.06,0,.04],{seal:.034,lines:7,rag:.02});
  strand(C,[-.17,.08,.1],[.17,.08,.1],.09,.018,iron,'link',.05);strand(C,[-.2,.06,.11],[.17,-.36,.13],.03,.021,iron,'link',.08);strand(C,[.2,.06,.11],[-.17,-.36,.13],.03,.021,rust,'link',.08);lock(C,[0,-.17,.24],1.5);lock(C,[-.13,-.36,.2],1);lock(C,[.15,-.38,.18],1.1);
  {const U=rig(C,'R');for(let i=0;i<3;i++)plate(U,[[-.1,0],[.1,.01],[.09,-.08],[.02,-.07],[-.03,-.095],[-.1,-.07]],.012,i%2?rustd:rust,[-(.2+.04*i),.11-.055*i,0],[0,-1.57,-(.5-.1*i)],.005);for(let i=0;i<4;i++)spike(U,[-.23,.1,.08-i*.05],[-.8,.7,.1*(1.5-i)],.13-.02*(i%2),.016,{m:iron})}
  for(let i=0;i<7;i++){const a=(i/6-.5)*2.6;note(C,[Math.sin(a)*.27,-.5-.03*(i%2),.0+Math.cos(a)*.24],.115,.24,[-.2,a,.1*(i%3-1)],{seal:i%3==1?.022:0,lines:4,rag:.02})}
  for(let i=0;i<4;i++){const u=.35+i*.15,g=tool(G,[-.29-.25*u,1.27-.18*u,-.283],[-.25,-.18,0]);const r=mesh(tor(.066-.004*i,.012,8,24),i%2?rust:iron,g);r.rotation.x=1.57}
  // what he has taken so far
  ball(C,[.03,-.05,-.3],[.2,.24,.17],sack);strand(C,[-.17,.05,-.2],[.2,.05,-.2],.08,.017,iron,'link',-.2);note(C,[.02,-.06,-.475],.16,.18,[0,3.14,.1],{seal:.028});box(C,[-.1,.2,-.28],[.09,.18,.07],rust,[.2,.3,.3]);rod(C,[.12,.1,-.28],[.2,.38,-.33],.014,gold);ball(C,[.2,.39,-.33],[.034,.034,.034],gold);
  const t=held(G,PALM,[-.35,-.72,.55],.2);rod(t,[0,-.2,0],[0,.62,0],.021,iron);const cc=new T.CatmullRomCurve3([v(0,.6,0),v(0,.7,.01),v(.05,.77,.02),v(.12,.76,.03),v(.16,.69,.03)]);mesh(tub(cc,24,.021,10),iron,t);spike(t,[.16,.7,.03],[.25,-1,0],.09,.022,{m:iron,flat:1.5});wrap(t,-.14,.12,.023);for(let i=0;i<6;i++)spike(t,[0,.3+i*.05,0],[Math.cos(i*2.2),.15,Math.sin(i*2.2)],.075,.007,{m:rust});note(t,[.0,.24,.035],.07,.12,[0,0,.15],{seal:.014,lines:3})}
 if(c=='enforcer'){tint(new T.Color(.62,.55,.52),1);G.scale.set(1.26,1.05,1.26);
  // a safe with a man in it: the door on his chest, drawers on his shoulders
  box(H,[0,-.01,0],[.27,.3,.28],iron);box(H,[0,.15,0],[.3,.045,.31],rust);box(H,[0,.03,.143],[.2,.026,.02],slit);box(H,[0,.075,.15],[.24,.03,.03],rustd);for(let i=0;i<5;i++)box(H,[0,-.05-i*.022,.143],[.12,.008,.012],ink);nails(H,[...line([-.115,.1,.145],[-.115,-.13,.145],4),...line([.115,.1,.145],[.115,-.13,.145],4)],.011);for(let i=0;i<5;i++)spike(H,[(i-2)*.055,.165,.0],[(i-2)*.12,1,-.15],.11+.05*(2-Math.abs(i-2)),.02,{m:i%2?rust:iron});
  const D=frame(C,[0,-.12,.2],0,-.08);rod(D,[0,0,-.06],[0,0,.03],.215,rustd);rod(D,[0,0,.0],[0,0,.05],.185,iron);const e=mesh(tor(.19,.016,10,40),rust,D);e.position.z=.045;for(let i=0;i<12;i++){const a=i*.5236;rod(D,[Math.cos(a)*.15,Math.sin(a)*.15,.04],[Math.cos(a)*.15,Math.sin(a)*.15,.062],.012,rust)}
  const w=mesh(tor(.085,.011,10,32),gold,D);w.position.z=.1;rod(D,[0,0,.04],[0,0,.11],.024,gold);for(let i=0;i<5;i++){const a=i*1.2566+.3;rod(D,[0,0,.1],[Math.cos(a)*.115,Math.sin(a)*.115,.1],.008,gold);ball(D,[Math.cos(a)*.118,Math.sin(a)*.118,.1],[.014,.014,.014],gold)}note(D,[.12,-.13,.075],.13,.17,[0,0,-.2],{seal:.028,lines:4});
  for(const k of[-1,1]){const U=rig(C,k<0?'R':'L');const g=new T.Group();g.position.set(k*.31,.06,-.02);g.rotation.z=-k*.22;U.add(g);box(g,[0,0,0],[.25,.29,.31],k<0?rust:rustd);for(let i=0;i<2;i++){box(g,[0,.07-i*.135,.16],[.21,.115,.02],iron);box(g,[0,.085-i*.135,.176],[.06,.03,.008],paper);rod(g,[-.035,.05-i*.135,.185],[.035,.05-i*.135,.185],.008,gold)}for(let i=0;i<5;i++)box(g,[-.07+i*.035,.17,.03*(i%2)],[.006,.11+.02*(i%3),.2],paper,[0,0,.12*(i-2)]);for(let i=0;i<4;i++)spike(g,[k*.12,.09-i*.02,.1-i*.07],[k,.5,0],.13,.022,{m:iron})}
  for(const k of[-1,1])plate(C,[[-.09,0],[.09,0],[.1,-.2],[0,-.27],[-.1,-.2]],.02,k<0?rust:iron,[k*.13,-.4,.16],[-.12,k*.35,0],.008);belt(iron);seal(C,[0,-.4,.2],.055);hem(rustd);
  for(let i=0;i<9;i++)rod(C,[-.18+i%5*.09,-.28+(i>4?.085:0),-.42],[-.18+i%5*.09,-.28+(i>4?.085:0),-.2],.04,paper);box(C,[0,-.06,-.3],[.42,.24,.2],rustd);strand(C,[-.2,-.2,-.44],[.2,-.2,-.44],.06,.017,iron,'link',-.02);
  for(let i=0;i<3;i++){const u=.35+i*.2,g=tool(G,[-.29-.25*u,1.27-.18*u,-.283],[-.25,-.18,0]);rod(g,[0,-.035,0],[0,.035,0],.082-.006*i,i%2?rust:iron)}
  const L=v(...LEFT),A=v(...PALM),d=L.clone().sub(A).normalize(),t=held(G,[A.x,A.y+.02,A.z],d.toArray(),0);box(t,[0,.16,.0],[.06,.34,.09],rustd);for(const k of[-1,1])rod(t,[k*.026,.3,0],[k*.026,1.32,0],.027,iron);box(t,[0,.85,.045],[.085,.3,.06],rust);for(const y of[.5,1.05,1.25])box(t,[0,y,0],[.125,.035,.07],rust);plate(t,[[0,0],[.13,-.34],[.05,-.38],[-.05,-.02]],.045,rustd,[0,0,0],[0,-1.57,0]);for(let i=0;i<4;i++)spike(t,[0,1.1+i*.055,-.03],[0,.5,-1],.08,.014,{m:iron});note(t,[-.05,.62,.02],.08,.14,[0,-1.57,0],{seal:.018,lines:3});wrap(t,.36,.48,.05)}
}
