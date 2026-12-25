// The players' twelve weapons. y runs from the hand (0) to the tip in metres, x is up (over the barrel, the back of a blade), as long as assets/art/held.json says
import * as T from 'three';
import {MATS,LOW,v,mesh,spike,rod,box,plate,ball,lathe,frame,tool,tor,tub,scroll,strand,skull,gear,seal,ext} from './kit.js';
const {hot,rust,rustd,iron,ink,silver,dark,black,wax,glow,paper,red,steel,you,bone,gold,gun,violet,stone,stoned,wood}=MATS;
const hoop=(g,y,r,t,m)=>{const q=mesh(tor(r,t,8,28),m,g);q.position.y=y;q.rotation.x=Math.PI/2;return q};
const wrap=(g,a,b,r,m=wax,t=.011)=>{if(LOW.on)t*=1.5;const n=Math.round((b-a)/(t*1.75));for(let i=0;i<n;i++){const q=hoop(g,a+(b-a)*i/n,r,t,m);q.rotation.y=.28*(i%2?1:-1)}};
// the company's own colour: a strip of cloth tied round, with two short tails. In the game it takes the player's colour
const ribbon=(g,at,l=.2)=>{const r=at[3]??.03;for(let i=0;i<3;i++){const q=hoop(g,at[1]+i*.012,r,.008,you);q.position.x=at[0];q.rotation.y=.2*(i-1)}for(const [k,x]of[[1,.06],[.7,.11]]){const c=new T.CatmullRomCurve3([v(at[0],at[1],r),v(at[0]+x*.5,at[1]-l*.2*k,r+.012),v(at[0]+x*.45,at[1]-l*.6*k,r+.004),v(at[0]+x,at[1]-l*k,r+.01)]);const q=mesh(tub(c,20,.009,6,false),you,g);q.scale.z=1}};
const tag=(g,at,w=.07,h=.11,rot=[0,0,.12])=>{const q=frame(g,at,0);q.rotation.set(...rot);plate(q,[[-w/2,0],[w/2,0],[w/2,-h*.9],[w*.2,-h],[-w*.1,-h*.92],[-w/2,-h]],.003,paper,[0,0,0],[0,0,0],.0015);for(let i=0;i<4;i++)box(q,[(i%2)*-.004,-h*.2-i*h*.16,.004],[w*.66,h*.035,.002],ink);seal(q,[w*.22,-h*.82,.006],w*.16);return q};
// a flat blade between two outlines, thin at the edge
const blade=(g,L,R,th,m)=>{plate(g,[...L,...R.slice().reverse()],th*.35,m,[0,0,0],[0,0,0],th*.5)};
const saw=(g,R,n,r0,m,teeth)=>{const sh=new T.Shape();for(let i=0;i<n;i++){const a=i/n*6.283,b=(i+.35)/n*6.283;i?sh.lineTo(Math.cos(a)*r0,Math.sin(a)*r0):sh.moveTo(r0,0);sh.lineTo(Math.cos(b)*R,Math.sin(b)*R)}const q=mesh(ext(sh,{depth:.012,bevelSize:.005,bevelThickness:.005,bevelSegments:2}),m,g);q.position.z=-.006;for(let i=0;i<n;i++){const b=(i+.35)/n*6.283;spike(g,[Math.cos(b)*(R-.035),Math.sin(b)*(R-.035),0],[Math.cos(b),Math.sin(b),0],.05,.012,{m:teeth,flat:1.3})}};
export const ARMS={
 pipe(g){ // 1.05: an honest length of lead, taped, with the invoice still on it
  rod(g,[0,-.2,0],[0,.68,0],.034,iron);for(const y of[-.2,.36,.66]){rod(g,[0,y-.03,0],[0,y+.03,0],.046,rustd);hoop(g,y-.03,.046,.007,rust);hoop(g,y+.03,.046,.007,rust)}
  const c=new T.CatmullRomCurve3([v(0,.68,0),v(.0,.76,0),v(.05,.82,0),v(.13,.825,0)]);mesh(tub(c,20,.036,14,false),iron,g);const e=tool(g,[.12,.825,0],[1,0,0]);rod(e,[0,0,0],[0,.07,0],.05,rustd);hoop(e,.07,.047,.009,iron);rod(e,[0,.06,0],[0,.072,0],.034,ink);
  for(let i=0;i<6;i++){const a=i*1.047;ball(e,[Math.cos(a)*.052,.035,Math.sin(a)*.052],[.009,.009,.009],iron)}
  wrap(g,-.16,.14,.036);strand(g,[-.03,.2,.045],[.035,.31,.045],.0,.012,silver,'link',0);tag(g,[.045,.33,.05],.1,.15,[0,0,.2]);ribbon(g,[0,.23,0,.037],.13);
  spike(g,[-.04,.5,0],[-1,.4,0],.09,.013,{m:iron});spike(g,[-.04,.57,.01],[-1,.1,.2],.07,.011,{m:rust})},
 sabre(g){ // 1.25
  rod(g,[0,-.13,0],[0,.1,0],.018,black);wrap(g,-.11,.09,.019);skull(g,[0,-.165,0],.045);
  const cv=y=>.15*Math.pow(y,2.1)-.05*Math.sin(y*2.8),L=[],R=[];for(let i=0;i<=28;i++){const y=i/28,w=.042*(1-Math.pow(Math.max(0,y-.72)/.28,2)*.96)*(1+.2*Math.max(0,y-.5));L.push([cv(y)-w,.14+y*.97]);R.push([cv(y)+w*.75,.14+y*.97])}
  blade(g,L,R,.014,steel);for(const z of[-1,1])for(let i=0;i<7;i++){const y=.05+i*.11,f=(a,b)=>v(cv(y+b*.045)+a*.028-.006,.14+(y+b*.045)*.97,z*.0105);scroll(g,f,-.1,.1,.85,i%2?1:-1,1.5,.0028,dark);}
  plate(g,[[-.1,0],[0,.025],[.09,-.01],[.075,.035],[0,.06],[-.08,.03]],.02,silver,[0,.09,0]);
  for(const z of[-.02,.0,.02]){const c=new T.CatmullRomCurve3([v(-.075,.11,z),v(-.125,.03,z*2),v(-.115,-.08,z*1.6),v(-.02,-.155,0)]);mesh(tub(c,24,.0065,8,false),z?silver:gold,g)}
  for(const k of[0,1,2])spike(g,[-.12,.05-.05*k,0],[-1,.25-.3*k,0],.055,.009,{m:silver});seal(g,[0,.115,.022],.024);strand(g,[.09,.105,.0],[.02,-.14,0],.07,.009,silver,'link',.02);ribbon(g,[0,-.115,0,.022],.12)},
 daggers(g){ // 0.75, a pair in the picture, one in the hand
  for(const k of LOW.on?[0]:[-1,1]){const q=frame(g,[k*.085,k*.02,-k*.02],0,0,k*-.16);rod(q,[0,-.1,0],[0,.05,0],.011,bone);for(let i=0;i<4;i++)hoop(q,-.08+i*.036,.0125,.004,gold);seal(q,[0,-.125,.0],.03);
   const L=[],R=[];for(let i=0;i<=16;i++){const y=i/16,w=.021*Math.pow(1-y,.6)*(1+.35*Math.sin(y*3.1));L.push([-w,.08+y*.47]);R.push([w,.08+y*.47])}blade(q,L,R,.01,steel);rod(q,[0,.1,.007],[0,.42,.005],.0035,dark,.001);
   for(const s of[-1,1]){const c=new T.CatmullRomCurve3([v(0,.06,0),v(s*.035,.055,0),v(s*.055,.085,0),v(s*.035,.105,0),v(s*.026,.085,0)]);mesh(tub(c,20,.0055,8,false),silver,q);spike(q,[s*.05,.07,0],[s,-.5,0],.05,.008,{m:silver})}ball(q,[0,.07,.01],[.016,.016,.01],wax)}
  if(LOW.on)return ribbon(g,[0,-.045,0,.016],.1);const n=frame(g,[-.125,.3,.028],0,0,.34);plate(n,[[-.075,-.045],[.075,-.045],[.075,.045],[-.075,.045]],.003,paper,[0,0,0],[0,0,0],.0015);for(const s of[-1,1])rod(n,[s*.074,.044,.004],[0,-.006,.005],.0028,wood);seal(n,[0,-.006,.007],.017);ribbon(g,[.098,.015,-.02,.016],.1)},
 spear(g){ // 2.1, held at a third: the company flag, with a point
  rod(g,[0,-.72,0],[0,1.1,0],.019,wood);for(const y of[-.72,-.3,.3,.62,1.08]){rod(g,[0,y-.025,0],[0,y+.025,0],.027,dark);hoop(g,y,.027,.006,silver)}spike(g,[0,-.74,0],[0,-1,0],.13,.024,{m:iron});wrap(g,-.18,.16,.021);
  blade(g,[[-.012,1.12],[-.03,1.17],[-.062,1.23],[-.03,1.33],[0,1.46]],[[.012,1.12],[.03,1.17],[.062,1.23],[.03,1.33],[0,1.46]],.018,steel);for(const s of[-1,1]){spike(g,[s*.02,1.11,0],[s,.5,0],.15,.016,{m:silver,bend:[0,.08,0]});spike(g,[s*.02,1.07,0],[s,-.3,0],.1,.012,{m:dark,bend:[0,-.04,0]})}skull(g,[0,1.13,.02],.04);
  // torn cloth in folds
  const W=14,Hh=20,ps=[],ix=[];for(let j=0;j<=Hh;j++)for(let i=0;i<=W;i++){const a=i/W,b=j/Hh,lon=.60-.13*Math.abs(Math.sin(a*8.5))-.1*a+.05*Math.sin(a*23);ps.push(.02+a*.36,1.03-b*lon-.09*a,.035*Math.sin(a*10+b*2)*a**.4)}for(let j=0;j<Hh;j++)for(let i=0;i<W;i++){const q=j*(W+1)+i;ix.push(q,q+W+1,q+1,q+1,q+W+1,q+W+2)}const b=new T.BufferGeometry();b.setAttribute('position',new T.Float32BufferAttribute(ps,3));b.setIndex(ix);b.computeVertexNormals();mesh(b,red,g);
  rod(g,[0,1.035,0],[.4,.945,0],.011,iron);spike(g,[.39,.947,0],[1,-.2,0],.07,.014,{m:silver});
  const e=frame(g,[.2,.77,.05],0);gear(e,[0,0,0],.085,bone,[0,0,0]);ball(e,[0,0,.01],[.026,.026,.012],bone);tag(g,[.33,.72,.055],.08,.13,[0,0,-.1]);ribbon(g,[0,.42,0,.024],.2)},
 hammer(g){ // 1.35: a rubber stamp the size of a safe. The stamp leads the blow
  {const q=new T.Group();q.scale.x=-1;g.add(q);g=q}
  rod(g,[0,-.27,0],[0,.8,0],.024,wood);wrap(g,-.22,.12,.026);for(const y of[-.27,.2,.52]){rod(g,[0,y-.02,0],[0,y+.02,0],.034,iron);hoop(g,y,.035,.006,rust)}spike(g,[0,-.28,0],[0,-1,0],.07,.022,{m:iron});
  const h=tool(g,[-.02,.86,0],[1,0,0]);rod(h,[0,-.17,0],[0,.15,0],.115,rustd);for(const y of[-.15,-.02,.12]){rod(h,[0,y-.018,0],[0,y+.018,0],.128,iron);for(let i=0;i<14;i++){const a=i*.449;ball(h,[Math.cos(a)*.13,y,Math.sin(a)*.13],[.011,.011,.011],rust)}}
  rod(h,[0,.15,0],[0,.23,0],.075,iron);rod(h,[0,.22,0],[0,.275,0],.135,dark);rod(h,[0,.27,0],[0,.3,0],.125,wax);for(let i=0;i<8;i++){const a=i*.785;spike(h,[Math.cos(a)*.13,.25,Math.sin(a)*.13],[Math.cos(a),.35,Math.sin(a)],.07,.014,{m:silver})}
  rod(h,[0,-.17,0],[0,-.24,0],.08,rust);for(let i=0;i<5;i++){const a=i*1.257;spike(h,[Math.cos(a)*.05,-.22,Math.sin(a)*.05],[Math.cos(a)*.5,-1,Math.sin(a)*.5],.15,.026,{m:iron})}spike(h,[0,-.22,0],[0,-1,0],.2,.034,{m:iron});
  const d=frame(g,[-.03,.86,.125],0);rod(d,[0,0,0],[0,0,.03],.06,bone);const q=mesh(tor(.062,.01,8,30),iron,d);q.position.z=.03;rod(d,[0,0,.036],[.0,.045,.036],.004,ink);rod(d,[0,0,.036],[.03,.0,.036],.004,ink);
  for(const x of[-.1,.05])strand(g,[x,.74,.06],[x*.3,.52,.03],.02,.014,silver,'link',.03);tag(g,[.05,.72,.06],.09,.15,[0,0,-.12]);ribbon(g,[0,.36,0,.03],.2)},
 ripper(g){ // 1.4: a chain that never stops
  const q=mesh(tor(.075,.017,10,30),black,g);q.position.set(0,-.02,0);q.scale.set(.75,1.25,1);box(g,[0,.2,0],[.2,.24,.13],rustd);box(g,[0,.2,.07],[.13,.15,.02],iron);for(let i=0;i<5;i++)box(g,[0,.145+i*.028,.083],[.1,.011,.01],ink);box(g,[0,.2,.077],[.1,.12,.004],hot);
  for(const [x,y]of[[-.085,.1],[.085,.1],[-.085,.3],[.085,.3]])ball(g,[x,y,.067],[.012,.012,.012],iron);
  for(const [k,h]of[[-.03,.17],[.02,.13]]){rod(g,[-.1,.17+k*2,k],[-.17,.2+k*2,k],.018,iron);rod(g,[-.17,.2+k*2,k],[-.19,.2+h+k*2,k],.02,rust);rod(g,[-.19,.195+h+k*2,k],[-.19,.205+h+k*2,k],.017,hot)}
  gear(g,[.0,.345,.05],.05,iron,[0,0,0]);const L=[],R=[];L.push([-.055,.32],[-.055,1.0],[-.04,1.06],[0,1.085]);R.push([.055,.32],[.055,1.0],[.04,1.06],[0,1.085]);blade(g,L,R,.022,gun);
  for(let i=0;i<5;i++){const f=(a,b)=>v(a*.03,.44+i*.125+b*.05,.02);scroll(g,f,0,0,.8,i%2?1:-1,1.5,.0028,silver)}
  const n=17;for(const s of[-1,1])for(let i=0;i<n;i++){const y=.36+i*.041;box(g,[s*.062,y,0],[.02,.03,.028],i%2?iron:ink);if(i%2)spike(g,[s*.064,y,0],[s,s*.75,0],.05,.015,{m:silver,flat:1.4})}for(let i=0;i<7;i++){const a=(i-3)*.5,x=Math.sin(a)*.062,y=1.03+Math.cos(a)*.062;ball(g,[x,y,0],[.015,.015,.016],iron);if(i%2==0)spike(g,[x,y,0],[Math.sin(a)+.6,Math.cos(a),0],.05,.015,{m:silver})}
  const c=new T.CatmullRomCurve3([v(.09,.12,.03),v(.16,.2,.03),v(.15,.31,.02),v(.08,.34,0)]);mesh(tub(c,22,.014,10,false),black,g);strand(g,[.1,.13,.05],[-.09,.13,.07],.06,.011,silver,'link',.03);tag(g,[.07,.12,.085],.07,.12,[0,0,-.1]);ribbon(g,[-.18,.24,-.03,.024],.14)},
 edge(g){ // 1.6: a splinter of the Warden, bound to a handle. The violet is the Land's
  rod(g,[0,-.19,0],[0,.14,0],.021,stoned);wrap(g,-.16,.1,.022);const root=(p,r)=>mesh(tub(new T.CatmullRomCurve3(p.map(a=>v(...a))),40,r,8,false),wood,g);
  const zig=[0,.3,.62,.92,1.0],L=[[-.05,.17],[-.085,.32],[-.06,.42],[-.1,.6],[-.07,.72],[-.085,.9],[-.045,1.05],[-.05,1.18],[0,1.4]],R=[[.05,.17],[.07,.28],[.1,.45],[.06,.56],[.085,.75],[.055,.86],[.07,1.0],[.03,1.12],[0,1.4]];blade(g,L,R,.05,stone);
  for(let i=0;i<8;i++){const y=.25+i*.13,s=i%2?1:-1;spike(g,[s*.06,y,0],[s,.8,0],.1-.006*i,.024,{m:i%3?stone:stoned,n:5})}
  const path=[[0,.2],[-.02,.33],[.022,.45],[-.015,.6],[.02,.74],[-.018,.88],[.01,1.02],[0,1.22]];for(const z of[-1,1]){for(let i=0;i<path.length-1;i++)rod(g,[...path[i],z*.05*(1-i*.03)],[...path[i+1],z*.05*(1-(i+1)*.03)],.008,violet,.007);for(const i of[1,3,5])rod(g,[...path[i],z*.05*(1-i*.03)],[path[i][0]+(i%4==1?-.05:.045),path[i][1]+.06,z*.044],.006,violet,.002)}
  root([[-.03,-.16,.02],[.04,-.04,.02],[-.03,.08,.03],[.05,.17,.04],[-.05,.28,.045],[.05,.4,.04],[.08,.52,.0]],.011);root([[.03,-.1,-.02],[-.04,.02,.02],[.04,.12,.03],[-.07,.2,.035],[-.02,.36,.05],[-.09,.5,.01]],.009);
  for(const s of[-1,1]){spike(g,[s*.03,.13,0],[s,-.05,0],.2,.028,{m:bone,bend:[0,.11,0]});spike(g,[s*.03,.1,.01],[s,-.6,0],.12,.018,{m:stoned})}skull(g,[0,.14,.035],.05);spike(g,[0,-.19,0],[0,-1,0],.09,.028,{m:bone});ribbon(g,[0,-.165,0,.026],.13)},
 glaive(g){ // 2.0: the Foreman's own saw on a pole
  rod(g,[0,-.6,0],[0,.98,0],.022,iron);for(const y of[-.6,-.25,.25,.55,.85]){rod(g,[0,y-.025,0],[0,y+.025,0],.031,rustd);hoop(g,y,.032,.006,iron)}spike(g,[0,-.62,0],[0,-1,0],.14,.026,{m:iron});wrap(g,-.2,.2,.024);
  const h=frame(g,[.0,1.12,0],0);saw(h,.3,16,.24,gun,silver);const e=mesh(tor(.225,.008,6,50),silver,h);e.scale.z=2.2;rod(h,[0,0,-.04],[0,0,.04],.085,rust);rod(h,[0,0,.03],[0,0,.052],.035,iron);for(let i=0;i<8;i++){const a=i*.785;ball(h,[Math.cos(a)*.062,Math.sin(a)*.062,.042],[.01,.01,.01],iron);rod(h,[Math.cos(a)*.13,Math.sin(a)*.13,.012],[Math.cos(a+.35)*.2,Math.sin(a+.35)*.2,.012],.006,ink)}
  { // guard over the lower half, as on the Foreman's arm
   const s=new T.Shape();s.absarc(0,0,.335,Math.PI*1.02,Math.PI*1.72,false);s.absarc(0,0,.2,Math.PI*1.72,Math.PI*1.02,true);const q=mesh(ext(s,{depth:.05,bevelSize:.006,bevelThickness:.006,bevelSegments:2}),rustd,h);q.position.z=-.025;for(let i=0;i<6;i++){const a=Math.PI*(1.08+i*.115);ball(h,[Math.cos(a)*.305,Math.sin(a)*.305,.034],[.011,.011,.011],iron)}}
  box(g,[0,.82,.0],[.11,.14,.09],rustd);box(g,[0,.82,.04],[.075,.085,.02],hot);for(let i=-1;i<=1;i++)rod(g,[i*.022,.775,.055],[i*.022,.865,.055],.005,ink);for(const s of[-1,1])spike(g,[s*.05,.78,0],[s,-.7,0],.16,.022,{m:iron,bend:[0,-.04,0]});
  strand(g,[.03,.72,.03],[.03,.42,.03],.0,.013,silver,'link',.05);tag(g,[-.05,.7,.04],.08,.14,[0,0,.12]);ribbon(g,[0,.42,0,.028],.2)},
 pistol(g){ // 0.55, the barrel along y, the grip to -x
  grip(g,.0,.15,.055);box(g,[.0,.12,0],[.07,.2,.05],gun);const cyl=tool(g,[-.002,.13,0],[0,1,0]);rod(cyl,[0,-.04,0],[0,.05,0],.047,silver);for(let i=0;i<6;i++){const a=i*1.047;rod(cyl,[Math.cos(a)*.047,-.02,Math.sin(a)*.047],[Math.cos(a)*.047,.055,Math.sin(a)*.047],.009,ink)}
  barrel(g,.018,.2,.44,.021);rod(g,[-.018,.2,0],[-.018,.36,0],.011,dark);hoop(g,.43,.024,.007,silver).position.x=.018;for(const s of[-1,0,1])spike(g,[.018,.4,s*.02],[.5,.7,s],.05,.009,{m:silver});spike(g,[.045,.42,0],[1,.1,0],.03,.007,{m:silver});
  for(const z of[-1,1]){const f=(a,b)=>v(.018+a*.02,.3+b*.05,z*.023);scroll(g,f,0,.5,.7,1,1.5,.0025,gold);scroll(g,f,0,-.6,.6,-1,1.5,.0025,gold)}const c=new T.CatmullRomCurve3([v(.03,.03,0),v(.06,.0,0),v(.075,-.03,0)]);mesh(tub(c,12,.009,8,false),silver,g);guard(g,.1);skull(g,[.0,.03,.03],.024);tag(g,[-.03,.33,.024],.05,.085,[0,0,-.9]);ribbon(g,[-.018,.3,0,.018],.1)},
 shotgun(g){ // 1.0: a golden handshake holds the barrels
  grip(g,.02,.22,.06,wood);box(g,[0,.14,0],[.1,.22,.075],gun);for(const s of[-1,1]){barrel(g,.02,.22,.86,.026,s*.028);spike(g,[.03,.03,s*.02],[.6,-.9,0],.06,.012,{m:gold})}box(g,[-.025,.42,0],[.055,.26,.085],wood);for(let i=0;i<5;i++)box(g,[-.05,.32+i*.045,0],[.012,.014,.088],ink);
  for(const y of[.3,.62,.83])box(g,[.02,y,0],[.066,.028,.12],y==.83?gold:iron);
  // two bone hands in gold cuffs, clasped round the barrels
  const h=frame(g,[.02,.7,.05],0);h.scale.set(1.45,1.0,1.3);for(const s of[-1,1]){rod(h,[0,s*.13,.004],[0,s*.085,.01],.034,gold);hoop(h,s*.128,.034,.007,gold);ball(h,[0,s*.045,.016],[.03,.045,.018],bone);for(let i=0;i<4;i++)rod(h,[-.024+i*.016,s*.02,.03],[-.028+i*.017,-s*.05,.026],.0075,bone,.005);rod(h,[s*.026,s*.04,.02],[s*.036,-s*.005,.034],.008,bone,.006)}
  for(const z of[-1,1]){const f=(a,b)=>v(a*.035,.15+b*.07,z*.044);scroll(g,f,0,.5,.8,1,1.5,.0035,gold);scroll(g,f,0,-.6,.7,-1,1.5,.0035,gold)}guard(g,.1);strand(g,[-.06,.1,.05],[-.05,.32,.05],.03,.011,gold,'link',.02);seal(g,[-.055,.05,.045],.026);ribbon(g,[.02,.55,0,.058],.13)},
 rail(g){ // 1.35: a needle through a row of rings
  grip(g,.02,.16,.05);plate(g,[[-.035,.02],[.045,.02],[.05,-.12],[.055,-.3],[-.09,-.3],[-.075,-.24],[-.02,-.13]],.03,gun,[0,0,0],[0,0,0],.008);box(g,[-.018,-.3,0],[.16,.03,.055],bone);box(g,[0,.14,0],[.1,.28,.07],gun);box(g,[-.02,.14,.036],[.04,.2,.01],iron);
  for(const s of[-1,1])plate(g,[[-.013,0],[.013,0],[.008,.72],[0,.78]],.014,s>0?silver:iron,[.02+s*.034,.26,0],[0,0,0],.005);rod(g,[.02,.26,0],[.02,.98,0],.009,glow,.004);spike(g,[.02,.96,0],[0,1,0],.1,.006,{m:silver});
  for(let i=0;i<6;i++){const y=.34+i*.105,q=hoop(g,y,.058-.004*i,.012,i%2?iron:silver);q.position.x=.02;for(const s of[-1,1])spike(g,[.02+s*.06,y,0],[s,.5,0],.05-.004*i,.01,{m:silver})}
  rod(g,[.1,.05,0],[.1,.29,0],.021,black);for(const y of[.05,.28]){const q=hoop(g,y,.024,.007,gold);q.position.x=.1}rod(g,[.1,.285,0],[.1,.295,0],.018,glow);for(const y of[.1,.23])rod(g,[.04,y,0],[.09,y,0],.009,iron);
  guard(g,.09);strand(g,[-.05,.02,.04],[-.04,.3,.04],.05,.011,silver,'link',.02);seal(g,[-.01,.22,.046],.022);tag(g,[-.03,.36,.03],.06,.1,[0,0,-.9]);ribbon(g,[.1,.15,0,.026],.13)},
 cannon(g){ // 1.2: a safe with a hole in the world behind its door
  grip(g,-.03,.16,.055);const b=frame(g,[.05,0,0],0);lathe(b,[[0,-.12],[.09,-.12],[.13,-.06],[.135,.2],[.115,.26],[.1,.45],[.115,.62],[.17,.76],[.175,.8],[.14,.8],[.1,.66],[.0,.62]],rustd,[0,0,0]);rod(b,[0,.63,0],[0,.655,0],.105,violet,.12);ball(b,[0,.66,0],[.07,.03,.07],ink);
  for(const [y,r]of[[-.04,.136],[.18,.14],[.44,.106],[.6,.122],[.79,.17]]){hoop(b,y,r,.014,iron);for(let i=0;i<12;i++){const a=i*.5236;ball(b,[Math.cos(a)*(r+.008),y,Math.sin(a)*(r+.008)],[.011,.011,.011],rust)}}
  for(let i=0;i<9;i++){const a=i*.698;spike(b,[Math.cos(a)*.16,.77,Math.sin(a)*.16],[Math.cos(a)*.75,1,Math.sin(a)*.75],.17,.026,{m:i%2?iron:bone,bend:[-Math.cos(a)*.05,0,-Math.sin(a)*.05]})}
  hoop(b,.79,.143,.014,violet);const d=frame(b,[0,.08,.13],0);rod(d,[0,0,0],[0,0,.025],.085,iron);const q=mesh(tor(.085,.01,8,34),silver,d);q.position.z=.025;rod(d,[0,0,.02],[0,0,.045],.042,dark);for(let i=0;i<5;i++){const a=i*1.257+.3;rod(d,[0,0,.045],[Math.cos(a)*.066,Math.sin(a)*.066,.045],.0075,silver);ball(d,[Math.cos(a)*.066,Math.sin(a)*.066,.045],[.012,.012,.012],silver)}
  for(let i=0;i<4;i++){const y=.29+i*.05;rod(b,[-.045,y,.113-i*.006],[.045,y,.113-i*.006],.009,violet)}for(const s of[-1,1]){const c=new T.CatmullRomCurve3([v(s*.12,-.02,.05),v(s*.19,.15,.06),v(s*.17,.38,.05),v(s*.1,.5,.04)]);mesh(tub(c,26,.018,10,false),s>0?rust:iron,b)}
  rod(b,[-.09,.36,0],[-.17,.34,0],.018,iron);rod(b,[-.17,.29,0],[-.17,.4,0],.024,black);tag(b,[.03,.56,.12],.08,.12,[0,0,.1]);ribbon(g,[-.12,.35,0,.022],.15)}
};
function grip(g,x,l,w,m=bone){const q=frame(g,[x,0,0],0,0,0);plate(q,[[-.01,.05],[.03,.02],[.0,-.04],[-l*.75,-.075],[-l,-.06],[-l*.97,-.005],[-l*.45,.045]],.022,m,[0,0,0],[0,0,0],.01);for(let i=0;i<4;i++)ball(q,[-l*.25-i*l*.17,-.005-i*.012,.022],[.006,.006,.004],silver);ball(q,[-l,-.033,0],[.022,.038,.024],silver)}
function guard(g,y){const c=new T.CatmullRomCurve3([v(-.03,y+.07,0),v(-.085,y+.055,0),v(-.095,y-.01,0),v(-.05,y-.055,0)]);mesh(tub(c,20,.006,8,false),silver,g);rod(g,[-.03,y,0],[-.07,y+.012,0],.005,dark)}
function barrel(g,x,a,b,r,z=0){rod(g,[x,a,z],[x,b,z],r,iron,r*.9);rod(g,[x,b-.004,z],[x,b+.002,z],r*.62,ink)}
export function arm(k,g){ARMS[k](g)}
