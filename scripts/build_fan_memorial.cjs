const fs=require('fs'),path=require('path');
const root=path.resolve(__dirname,'..'), dir=path.join(root,'maps');
const children=[]; const rgb=c=>c.map(x=>x/255);
const stone=[205,193,174],bronze=[64,85,73],gold=[165,137,77],white=[235,233,218];
function part(name,pos,size,color,mat='Concrete',yaw=0,shape='Block',collide=true){const a=yaw*Math.PI/180,c=Math.cos(a),s=Math.sin(a);const p={Name:name,ClassName:'Part',Properties:{Anchored:true,CanCollide:collide,Color:rgb(color),Material:mat,Size:size,CFrame:[...pos,c,0,s,0,1,0,-s,0,c],TopSurface:'Smooth',BottomSurface:'Smooth',Shape:shape}};children.push(p);return p;}
function line(name,a,b,width,color,y=3.045){const dx=b[0]-a[0],dz=b[1]-a[1];return part(name,[(a[0]+b[0])/2,y,(a[1]+b[1])/2],[width,.035,Math.hypot(dx,dz)],color,'SmoothPlastic',Math.atan2(dx,dz)*180/Math.PI,'Block',false);}
// The existing island is the east half-disc centred at (665,-493.18), radius 23.
// Front faces west, toward the straight diameter. All monument/planting stays inside it.
part('Approach',[668,3.04,-493.18],[8,.18,9],stone);
for(let i=0;i<4;i++) part('StoneStep_'+i,[677,3.2+i*.45,-493.18],[16-i*2,.45,16-i*2],stone);
part('PedestalBase',[677,5.35,-493.18],[8,1.3,8],bronze);
part('PedestalBody',[677,8.05,-493.18],[6.4,4.1,6.4],stone);
for(const y of [6.05,10.15,10.65])part('Cornice_'+y,[677,y,-493.18],[7.4,.35,7.4],bronze);
part('UpperPlinth',[677,11.3,-493.18],[4.8,1,4.8],stone);
part('CrossVertical',[677,18.4,-493.18],[1.2,13.2,1.2],bronze,'Metal');
part('CrossArms',[677,21.2,-493.18],[1.2,1.25,8.2],bronze,'Metal');
part('CrossInlayVertical',[676.37,18.4,-493.18],[.08,12.4,.18],gold,'Metal');
part('CrossInlayArms',[676.37,21.2,-493.18],[.08,.18,7.4],gold,'Metal');
// Relief panels and small crosses on all four faces of the pedestal.
for(let k=0;k<4;k++){
 const a=k*Math.PI/2,nx=Math.cos(a),nz=Math.sin(a),tx=-nz,tz=nx;
 part('ReliefPanel_'+k,[677+nx*3.25,8.1,-493.18+nz*3.25],[.18,3.2,4.6],bronze,'Metal',-k*90);
 part('ReliefCrossStem_'+k,[677+nx*3.38,8.2,-493.18+nz*3.38],[.12,2,.22],gold,'Metal',-k*90);
 part('ReliefCrossArms_'+k,[677+nx*3.38,8.65,-493.18+nz*3.38],[.12,.22,1.35],gold,'Metal',-k*90);
 for(let j=0;j<5;j++) for(const side of [-1,1]){
  const t=side*(1.35+Math.sin(j*.6)*.18);
  part(`OliveRelief_${k}_${j}_${side}`,[677+nx*3.4+tx*t,7.1+j*.45,-493.18+nz*3.4+tz*t],[.14,.28,.46],gold,'Metal',-k*90,'Ball',false);
 }
}
// Open book relief on the front lectern and twelve small stars around the crown.
part('BookStand',[672.5,5.1,-493.18],[1.4,1.3,3],stone);
for(const s of [-1,1])part('BookPage_'+s,[671.75,5.55,-493.18+s*.65],[.18,.9,1.22],white,'Marble');
for(let i=0;i<12;i++){const a=i*Math.PI/6;part('CrownMedallion_'+i,[677+Math.cos(a)*3.7,10.65,-493.18+Math.sin(a)*3.7],[.3,.3,.3],gold,'Metal','0','Ball',false);}
for(let i=0;i<11;i++){
 const a=(-75+i*15)*Math.PI/180,x=665+20*Math.cos(a),z=-493.18+20*Math.sin(a);
 part('GardenLeaf_'+i,[x,3.55,z],[2.5,1.1,2.5],[52,102,55],'Grass',0,'Ball',false);
 for(let j=0;j<3;j++)part(`Flower_${i}_${j}`,[x+Math.cos(j*2.1)*.7,4.16,z+Math.sin(j*2.1)*.7],[.55,.45,.55],i%2?[230,221,184]:[169,80,106],'SmoothPlastic',0,'Ball',false);
}
fs.writeFileSync(path.join(dir,'FanMemorial.model.json'),JSON.stringify({ClassName:'Model',Children:children},null,2));
children.length=0;
// Bus inner lane (9 studs), general inner lane (9), opposing outer lane (10).
const cx=665,cz=-493.18;
function arc(r,start,end,color,w){for(let a=start;a<end;a+=3){let b=Math.min(end,a+3),u=a*Math.PI/180,v=b*Math.PI/180;line(`Lane_${r}_${a}`,[cx+r*Math.cos(u),cz+r*Math.sin(u)],[cx+r*Math.cos(v),cz+r*Math.sin(v)],w,color);}}
arc(36,-88,42,white,.28);arc(45,-88,35,[230,185,70],.22);arc(45.6,-88,35,[230,185,70],.22);
function arrow(r,angle,reverse){const a=angle*Math.PI/180,x=cx+r*Math.cos(a),z=cz+r*Math.sin(a),dx=-Math.sin(a)*reverse,dz=Math.cos(a)*reverse;line('ArrowStem_'+r+'_'+angle,[x-dx*2,z-dz*2],[x+dx*2,z+dz*2],.38,white);for(const s of [-1,1])line('ArrowHead_'+r+'_'+angle+'_'+s,[x+dx*2,z+dz*2],[x+dx*.3+dz*s*1.2,z+dz*.3-dx*s*1.2],.38,white);}
for(const a of [-65,-15,20]){arrow(31.5,a,1);arrow(40.5,a,1);arrow(50.5,a,-1);}
// Crossings on the two straight approaches; stripes stay on existing asphalt.
for(const z of [-534.68,-451.68])for(let i=0;i<7;i++)part('Crosswalk_'+z+'_'+i,[652,3.055,z-11.4+i*3.8],[5,.04,1.7],white,'SmoothPlastic',0,'Block',false);
// BUS road stencil, made from flat strokes (no billboard or extra structure).
const glyph={B:['110','101','110','101','110'],U:['101','101','101','101','111'],S:['111','100','111','001','111']};
for(let c=0;c<3;c++)for(let y=0;y<5;y++)for(let x=0;x<3;x++)if(glyph['BUS'[c]][y][x]==='1')part(`BusStencil_${c}_${x}_${y}`,[694.5+x*.5,3.06,-498+c*2+y*.3],[.45,.045,.25],white,'SmoothPlastic',0,'Block',false);
fs.writeFileSync(path.join(dir,'FanTraffic.model.json'),JSON.stringify({ClassName:'Model',Children:children},null,2));
const old=JSON.parse(fs.readFileSync(path.join(dir,'fan-streets-before.json'),'utf8')).find(x=>x.name==='NE_DataCenter_EastEar_180');
let removed=0;const kept=[];
for(let i=0;i<old.parts.length;i++){
 const p=old.parts[i];
 // Remove the old centre marking in the redesigned section and sidewalks that cross
 // the east-west road surface [665..756] x [-465.7..-437.7].
 const hx=(Math.abs(p.cf[3])*p.size[0]+Math.abs(p.cf[5])*p.size[2])/2,hz=(Math.abs(p.cf[9])*p.size[0]+Math.abs(p.cf[11])*p.size[2])/2;
 const overlap=p.cf[0]+hx>665&&p.cf[0]-hx<756&&p.cf[2]+hz>-465.7&&p.cf[2]-hz<-437.7;
 if(p.name==='Centre'||(p.name==='CurvedFootway'&&overlap)){removed++;continue;}
 kept.push({Name:'Retained_'+i,ClassName:p.class,Properties:{CFrame:p.cf,Size:p.size,Color:p.color,Material:p.material,Transparency:p.transparency,CanCollide:p.collide,Anchored:true}});
}
fs.writeFileSync(path.join(dir,'FanRetainedFootways.model.json'),JSON.stringify({ClassName:'Model',Children:kept},null,2));
const file=path.join(dir,'metropolis-orientation.project.json'),proj=JSON.parse(fs.readFileSync(file,'utf8'));
proj.tree.Workspace.FanMemorial={$path:'FanMemorial.model.json'};
proj.tree.Workspace.FanTraffic={$path:'FanTraffic.model.json'};
proj.tree.Workspace.Map.CityStreets={$className:'Model',$ignoreUnknownInstances:true,Streets:{$className:'Model',$ignoreUnknownInstances:true,NE_DataCenter_EastEar_180:{$path:'FanRetainedFootways.model.json'}}};
fs.writeFileSync(file,JSON.stringify(proj,null,2));
console.log({trafficParts:children.length,retainedFootways:kept.length,removedOldMarkingsAndOverlaps:removed});

