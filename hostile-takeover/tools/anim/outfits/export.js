import * as T from 'three';
import {buildClass,MATS,LOW} from './kit.js';
import {arm,ARMS} from './arms.js';
LOW.on=true;window.tinted=()=>null;
const names=Object.keys(MATS),black=names.length;
// Everything a class wears as plain triangles on the standing hero, each part with what it is fixed to.
// What it holds comes along only for the foes: seen from the palm, along the y axis (the game has its own weapons for the players)
const FOES=['guard','thug','enforcer','repo','board','foreman'];
window.wear=cls=>{const G=new T.Group(),B={material:{}};buildClass(cls,G,B);const scale=G.scale.toArray();G.scale.set(1,1,1);G.updateMatrixWorld(true);const parts=[];
 const heads=G.children[0],chest=G.children[1];
 const go=(o,on,palm)=>{if(o.userData.skip)return;if(o.userData.held){if(!FOES.includes(cls))return;on='held';palm=o.matrixWorld.clone().invert()}const r=o.userData.rig||(o===heads?'head':o===chest?'chest':on);if(o.isMesh){const g=(o.geometry.index?o.geometry:o.geometry).clone();const at=palm?palm.clone().multiply(o.matrixWorld):o.matrixWorld;g.applyMatrix4(at);if(!g.attributes.normal)g.computeVertexNormals();
  let m=names.findIndex(n=>MATS[n]===o.material);if(m<0)m=names.indexOf('black');const n=g.attributes.position.count,ix=g.index?Array.from(g.index.array):[...Array(n).keys()];
  parts.push({on:r,m,soft:!!o.geometry.userData.soft,flip:at.determinant()<0,spike:o.geometry.type=='BufferGeometry',p:Array.from(g.attributes.position.array),n:Array.from(g.attributes.normal.array),i:ix})}
  for(const c of o.children)go(c,r,palm)};go(G,'body');return{scale,parts}};
// The players' weapons, for ../arms.py
window.arms=Object.keys(ARMS);window.arm=id=>{const g=new T.Group();arm(id,g);g.updateMatrixWorld(true);const parts=[];
 g.traverse(o=>{if(!o.isMesh)return;const q=o.geometry.clone().applyMatrix4(o.matrixWorld);if(!q.attributes.normal)q.computeVertexNormals();let m=names.findIndex(n=>MATS[n]===o.material);if(m<0)m=names.indexOf('ink');const n=q.attributes.position.count;
  parts.push({m,flip:o.matrixWorld.determinant()<0,p:Array.from(q.attributes.position.array),n:Array.from(q.attributes.normal.array),i:q.index?Array.from(q.index.array):[...Array(n).keys()]})});return{parts}};
window.names=names;window.cols=names.map(n=>'#'+MATS[n].color.getHexString());window.ready=1;
