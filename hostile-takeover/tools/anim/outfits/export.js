import * as T from 'three';
import {buildClass,MATS,LOW} from './kit.js';
LOW.on=true;window.tinted=()=>null;
const names=Object.keys(MATS),black=names.length;
// Everything a class wears as plain triangles on the standing hero, each part with what it is fixed to
window.wear=cls=>{const G=new T.Group(),B={material:{}};buildClass(cls,G,B);const scale=G.scale.toArray();G.scale.set(1,1,1);G.updateMatrixWorld(true);const parts=[];
 const heads=G.children[0],chest=G.children[1];
 const go=(o,on)=>{if(o.userData.skip)return;const r=o.userData.rig||(o===heads?'head':o===chest?'chest':on);if(o.isMesh){const g=(o.geometry.index?o.geometry:o.geometry).clone();g.applyMatrix4(o.matrixWorld);if(!g.attributes.normal)g.computeVertexNormals();
  let m=names.findIndex(n=>MATS[n]===o.material);if(m<0)m=names.indexOf('black');const n=g.attributes.position.count,ix=g.index?Array.from(g.index.array):[...Array(n).keys()];
  parts.push({on:r,m,soft:!!o.geometry.userData.soft,flip:o.matrixWorld.determinant()<0,spike:o.geometry.type=='BufferGeometry',p:Array.from(g.attributes.position.array),n:Array.from(g.attributes.normal.array),i:ix})}
  for(const c of o.children)go(c,r)};go(G,'body');return{scale,parts}};
window.names=names;window.cols=names.map(n=>'#'+MATS[n].color.getHexString());window.ready=1;
