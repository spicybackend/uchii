/**
 * @schema 2.28
 * @input streak: color = #FFFFFF33
 * @input count: number = 34
 * @input angle: number = 62
 * @input thick: number = 12
 */
const W=pencil.width,H=pencil.height,a=pencil.input.angle*Math.PI/180;
const n=Math.max(1,Math.floor(pencil.input.count));
const out=[];
for(let i=0;i<n;i++){
  const L=50+Math.random()*130;
  const t=pencil.input.thick*(0.6+Math.random()*0.6);
  const cx=-100+Math.random()*(W+200), cy=-60+Math.random()*(H+160);
  const x=cx-Math.cos(a)*L/2, y=cy+Math.sin(a)*L/2;
  out.push({type:'rectangle',name:'Streak '+(i+1),x:x,y:y,width:L,height:t,cornerRadius:t/2,rotation:pencil.input.angle,fill:pencil.input.streak});
}
return out;