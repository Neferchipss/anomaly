const TD=@@TDATA@@,own=new Set(['00','01','02','10']),BANK=8,cost=k=>(+k[1]>>1)+1,left=()=>BANK-[...own].reduce((a,k)=>a+cost(k),0);let cur='04';
const inLane=k=>[...own].filter(x=>x[0]===k[0]&&x!==k),pairOf=k=>k[0]+(k[1]^1);
const why=k=>{const n=inLane(k),r=+k[1]>>1;if(r===1&&!n.some(x=>x[1]<2))return 'Needs one upgrade above it.';if(r===2&&own.has(pairOf(k)))return 'You took '+TD[k[0]][1][k[1]^1][0]+' instead.';if(r===2&&n.filter(x=>x[1]<4).length<3)return 'Needs three upgrades in this lane.';return ''};
function drawTree(){const p=left();$$('.nd').forEach(b=>{const k=b.dataset.n;b.dataset.st=own.has(k)?2:why(k)?0:1;b.classList.toggle('sel',k===cur)});$$('[data-w]').forEach(g=>g.classList.toggle('own',own.has(g.dataset.w)));
const c=cost(cur),has=own.has(cur),w=why(cur),ok=has||(!w&&c<=p),N=TD[cur[0]];$('[data-pts]').textContent=p;$('[data-dl]').textContent=N[0];$('[data-dn]').textContent=N[1][cur[1]][0];$('[data-dt]').textContent=N[1][cur[1]][1];
$('[data-dr]').textContent=has?'Yours. Take it off to get '+c+(c>1?' points':' point')+' back.':'Costs '+c+(c>1?' points. ':' point. ')+(w||(c>p?'You have '+p+'.':''));$('[data-bt]').textContent=has?'Take it off':ok?'Weld it on':'Locked';$('[data-buy]').classList.toggle('ok',ok)}
$$('.nd').forEach(b=>b.onclick=b.onfocus=()=>{cur=b.dataset.n;drawTree()});
$('[data-buy]').onclick=()=>{if(own.has(cur)){own.delete(cur);for(let g=1;g;){g=0;for(const k of [...own])if(why(k)){own.delete(k);g=1}}}else if(!why(cur)&&cost(cur)<=left())own.add(cur);drawTree()};drawTree();
