/**
 * @schema 2.28
 * @input streak: color = #FFFFFF33
 * @input count: number = 34
 * @input angle: number = 62
 * @input thick: number = 12
 * @input calmX: number = 640
 * @input calmY: number = 128
 * @input calmW: number = 0
 * @input calmH: number = 0
 */
const W=pencil.width,H=pencil.height,a=pencil.input.angle*Math.PI/180;
const n=Math.max(1,Math.floor(pencil.input.count));
const I=pencil.input,rx=I.calmW/2,ry=I.calmH/2;
const inCalm=(px,py)=>rx>0&&ry>0&&((px-I.calmX)/rx)**2+((py-I.calmY)/ry)**2<1;
const out=[];
for(let i=0,tries=0;i<n&&tries<n*20;tries++){
  const L=50+Math.random()*130;
  const t=pencil.input.thick*(0.6+Math.random()*0.6);
  const cx=-100+Math.random()*(W+200), cy=-60+Math.random()*(H+160);
  const x=cx-Math.cos(a)*L/2, y=cy+Math.sin(a)*L/2;
  let hit=false;
  for(let k=0;k<=8;k++){const f=k/8-0.5;if(inCalm(cx+Math.cos(a)*L*f,cy-Math.sin(a)*L*f))hit=true}
  if(hit)continue;
  i++;
  out.push({type:'rectangle',name:'Streak '+i,x:x,y:y,width:L,height:t,cornerRadius:t/2,rotation:pencil.input.angle,fill:pencil.input.streak});
}
return out;
