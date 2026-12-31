// Tenues alternatives, données à certains niveaux (scripts/core/rewards.gd) : chacune reprend le visage du héros et change vêtements, coiffe et objets.
const flocon=(x,y,r,c='#ffffff')=>[0,60,120].map(a=>`<g transform="translate(${x} ${y}) rotate(${a})">${l(`M0 ${-r}V${r}M${-r*.3} ${-r*.8}L0 ${-r*.5}L${r*.3} ${-r*.8}M${-r*.3} ${r*.8}L0 ${r*.5}L${r*.3} ${r*.8}`,c,2)}</g>`).join('');
const lampion=(x,y,s,c='#e8283c')=>pose(x,y,0,s,l('M0 -70V-34','#5c3418',2.5)+o('M-30 0Q-32 -32 0 -34Q32 -32 30 0Q32 32 0 34Q-32 32 -30 0Z',c)+f('M4 -32Q32 -30 30 0Q30 30 4 32Q18 0 4 -32Z','#8c0f24','opacity=".5"')+l('M-14 -30Q-22 0 -14 30M0 -33V33M14 -30Q22 0 14 30','#ffb52e',2)+o('M-14 -38H14V-30H-14ZM-14 30H14V38H-14Z','#ffc83d')+l('M-6 38V62M0 38V68M6 38V62','#ffc83d',2.5));
const etoileD=(x,y,r)=>'M'+[0,1,2,3,4,5,6,7].map(i=>{const a=i*Math.PI/4-Math.PI/2,q=i%2?r*.38:r*1.25;return (x+Math.cos(a)*q).toFixed(1)+' '+(y+Math.sin(a)*q).toFixed(1)}).join('L')+'Z';
const TENUES_HEROS={
arthur_hiver:{...HEROS.arthur,dos:()=>longs('arthur_hiver',300),derriere:()=>'',
 corps:()=>cape('#2c4c8c')+armure(C_H,'#5c78a8','#b8d4f0','#2c3c64','#dff0ff')
  +o('M46 300Q36 276 60 266Q62 246 88 250Q98 234 118 244Q150 268 182 244Q202 234 212 250Q238 246 240 266Q264 276 254 300Q248 318 230 308Q220 326 200 312Q186 328 172 312Q150 330 128 312Q114 328 100 312Q80 326 70 308Q52 318 46 300Z','#f4f8ff')
  +l('M70 278L78 294M92 264L98 282M118 268L122 290M182 268L178 290M208 264L202 282M230 278L222 294M150 284V304','#a8bcd8',2.6)
  +o('M132 312L150 298L168 312L162 334L150 342L138 334Z','#38b8ff')+f('M150 298L168 312L162 334L150 342Z','#1468b8','opacity=".6"')+flocon(110,368,14,'#dff0ff')+flocon(192,368,14,'#dff0ff'),
 plus:()=>couronne('#dff0ff','#38b8ff')+l('M100 118Q150 94 200 118','#7ca8d8',3),avant:()=>epee(254,400,10,1.15,'#7cd4ff')+flocon(252,300,11,'#38b8ff')},
mulan_lanternes:{...HEROS.mulan,dos:()=>chignon('mulan_lanternes',112,58,26)+chignon('mulan_lanternes',188,58,26)+l('M92 66Q74 110 82 168M208 66Q226 110 218 168','#ffc83d',5),
 derriere:()=>lampion(38,130,1)+lampion(268,96,.8,'#ff7a1f'),
 corps:()=>robe(C_F,'#d8243c','#fff0dc','#8c0f24','#ffc83d')+colHaut('#ffc83d','#a8660f')+[[66,350,1],[88,384,.8],[232,346,1],[214,386,.8]].map(([x,y,s])=>fleur(x,y,s,'#ffd0dc')).join(''),
 plus:()=>l('M100 128Q150 100 200 128','#ffc83d',5)+fleur(104,82,1,'#ff8fae')+fleur(196,82,1,'#ff8fae')+fleur(150,106,.7,'#ffffff'),
 avant:()=>pose(244,372,14,1,[-60,-40,-20,0,20,40].map((a,i)=>`<g transform="rotate(${a})">${o('M0 0L-15 -92Q0 -104 17 -92Z',i%2?'#ffe6c0':'#ffffff')}</g>`).join('')+[-50,-10,30].map(a=>`<g transform="rotate(${a})">${fleur(0,-74,.55,'#e8283c')}</g>`).join('')+cercle(0,0,8,'#ffc83d'))},
dracula_bal:{...HEROS.dracula,derriere:()=>colMontant('#f4eef6','#a01438'),
 corps:()=>veste(C_H,'#ece4f0','#ffffff','#a898b8','#ffc83d','#8c1030')+jabot('#e8283c','#7a0c24')+cercle(150,272,10,'#ffc83d',2)+l('M66 286Q100 330 108 404','#e8283c',14)+pose(206,322,0,1.05,cercle(0,0,16,'#d81e4e')+l('M-8 -4Q0 -12 8 -3Q4 6 -4 2','#7a0c24',2.4)),
 marque:()=>HEROS.dracula.marque()+o('M98 158Q124 140 150 162Q176 140 202 158Q204 190 180 194Q160 192 150 178Q140 192 120 194Q96 190 98 158ZM110 172Q118 186 142 180Q138 166 122 166Q114 166 110 172ZM190 172Q182 186 158 180Q162 166 178 166Q186 166 190 172Z','#ffffff',1.6,'fill-rule="evenodd"')+l('M102 160Q124 146 150 166Q176 146 198 160','#ffc83d',3)+D(l('M106 188Q118 194 134 184','#ffc83d',2)),
 avant:()=>pose(48,388,-8,1,o('M-5 -84H5V20H-5Z','#2f6b4a')+cercle(0,-92,20,'#d81e4e')+l('M-10 -98Q0 -111 10 -99Q4 -86 -5 -93','#7a0c24',2.8))},
meduse_or:{...HEROS.meduse,h:['#e0a838','#8c5414','#fff0a8'],
 dos:()=>[[88,210,-80,1.3],[212,210,80,1.3],[80,160,-66,1.2],[220,160,66,1.2]].map(a=>serpent(...a,'#e8b040')).join(''),
 corps:()=>robe(C_F,'#241a3c','#5c2c9c','#120c20','#ffc83d')+o('M70 268Q110 250 150 276Q190 250 230 268Q236 304 150 334Q64 304 70 268Z','#ffc83d')+l('M84 284Q150 326 216 284','#6c2cc0',6)+l('M80 274Q150 312 220 274','#fff3a0',2.5)+cercle(150,308,11,'#40e0b0',2),
 plus:()=>[[104,118,-48,1],[196,118,48,1],[122,100,-24,1],[178,100,24,1],[150,94,2,1.05]].map((a,i)=>serpent(...a,i%2?'#ffd860':'#d89428')).join('')+o('M98 134Q150 100 202 134L198 116L176 108L150 78L124 108L102 116Z','#ffc83d')+l('M102 128Q150 100 198 128','#a8660f',2.5)+cercle(150,106,8,'#40e0b0',2)+D(cercle(120,116,4,'#6c2cc0')),
 cote:()=>D(l('M98 206V222','#ffc83d',3)+pose(98,232,0,1,o('M0 -12L9 0L0 14L-9 0Z','#40e0b0')))},
loki_givre:{...HEROS.loki,h:['#e8f4ff','#7ca8d8','#ffffff'],peau:['#9cc4ec','#4468a8','#d8f0ff'],y:['#8c1020','#ff6a5a'],
 dos:()=>longs('loki_givre',300),cote:()=>tresse('loki_givre',98),
 marque:()=>l('M138 222V234M147 224V237M156 223V236M165 220V231','#2c3c7c',2)+l('M126 130Q150 120 174 130M134 140Q150 134 166 140M182 190L176 202L184 206L178 220M116 194L122 208','#e8f8ff',2.6),
 corps:()=>cape('#1c3c74')+armure(C_H,'#2c5c9c','#8cc4ec','#12244c','#dff4ff')+o('M58 300Q46 270 78 262Q92 240 118 250Q150 272 182 250Q208 240 222 262Q254 270 242 300Q222 316 204 302Q186 322 168 306Q150 322 132 306Q114 322 96 302Q78 316 58 300Z','#e4f0fc')+l('M82 272L90 290M106 264L112 284M218 272L210 290M194 264L188 284M150 280V300','#94b4dc',2.6),
 plus:()=>D(o('M104 124Q58 112 50 62Q46 26 74 4Q66 40 84 66Q98 88 126 100Z','#bfe4ff')+f('M104 124Q58 112 50 62Q64 96 112 112Z','#5c94d0','opacity=".7"')+l('M60 70L74 62M68 90L82 80M84 106L94 94','#5c94d0',2.4))+o('M96 132Q150 98 204 132L200 114Q150 82 100 114Z','#dff4ff')+o('M150 78L160 100L150 120L140 100Z','#38b8ff'),
 avant:()=>pose(242,340,0,1.15,[[-20,8,-24,.8],[20,8,24,.8],[0,0,0,1.25]].map(([x,y,a,s])=>pose(x,y,a,s,o('M0 -76L16 -20L10 34H-10L-16 -20Z','#a8e4ff')+f('M0 -76L16 -20L10 34H0Z','#3c94dc','opacity=".75"')+l('M-6 -28L-4 20','#ffffff',2.4))).join(''))},
alice_coeur:{...HEROS.alice,plus:()=>couronne('#ffc83d','#e8283c')+pose(150,104,0,.42,COEUR(0,0,1)),
 corps:()=>robe(C_F,'#d81e3c','#ffffff','#7a0c24','#1c1838')+collerette('#ffffff','#c9b8d0')+COEUR(150,330,.62)+[[70,330],[84,372],[228,330],[218,372]].map(([x,y],i)=>i%2?pose(x,y,0,1,o('M0 -14L11 0L0 14L-11 0Z','#ffffff')):COEUR(x,y,.42)).join(''),
 avant:()=>pose(246,384,10,1,[[-34,'#ffffff'],[-8,'#ffffff'],[18,'#ffffff']].map(([a,c],i)=>`<g transform="rotate(${a})">${o('M-24 -118Q-24 -124 -18 -124H18Q24 -124 24 -118V-46H-24Z',c)+(i==1?pose(0,-84,0,1,o('M0 -20L15 0L0 20L-15 0Z','#e8283c')):COEUR(0,-84,.5))}</g>`).join(''))},
morgane_etoiles:{...HEROS.morgane,h:['#3c4cb0','#141c54','#98b0ff'],dos:()=>longs('morgane_etoiles',388)+[[74,180,6],[84,250,4.5],[70,320,7],[226,200,5],[232,268,7],[218,338,5]].map(([x,y,r])=>f(etoileD(x,y,r),'#ffe9a0')).join(''),
 derriere:()=>cercle(150,150,142,'#ffe9a0',2)+cercle(178,132,122,'#2c2470',1.2),
 corps:()=>robe(C_F,'#1c2468','#4c5cd0','#0e1238','#ffe9a0')+D(o('M118 256L58 208Q58 266 98 292L126 290Z','#2c3890')+l('M118 260L66 218','#ffe9a0',3))+[[66,330,8],[84,372,6],[232,336,7],[214,380,8],[150,366,9]].map(([x,y,r])=>f(etoileD(x,y,r),'#ffe9a0')).join(''),
 plus:()=>o('M98 130Q150 96 202 130L198 142Q150 112 102 142Z','#ffe9a0')+f('M150 48A28 28 0 1 0 176 86A22 22 0 1 1 150 48Z','#ffe9a0',`stroke="${INK}" stroke-width="1.2"`)+D(f(etoileD(114,112,8),'#ffffff')),
 marque:()=>f(etoileD(184,204,7),'#ffe9a0'),avant:()=>pose(246,404,6,1,o('M-5 -150H5V10H-5Z','#c8ccec')+cercle(0,-172,25,'#5c78ff',2)+f(etoileD(0,-172,17),'#fff6c8'))},
wukong_ciel:{...HEROS.wukong,h:['#fff6e0','#d8a860','#ffffff'],marque:()=>f('M106 186L126 206L122 236L104 214ZM194 186L174 206L178 236L196 214Z','#fff0d0'),
 dos:()=>D(o('M112 160Q72 140 70 178Q74 214 112 206Z','#fff0d0')+f('M108 170Q84 160 84 180Q88 200 108 198Z','#f0b890')),
 derriere:()=>cercle(150,150,138,'#ffc83d',2)+cercle(150,150,120,'#fff3c0',1)+D([0,1,2,3,4].map(i=>pose(150,150,-20-i*32,1,o('M-9 -140L0 -166L9 -140Z','#ffc83d'))).join(''))+pose(44,404,-6,1,o('M-8 -390H8V10H-8Z','#2c9c80')+o('M-11 -396H11V-340H-11ZM-11 -60H11V-20H-11Z','#ffc83d')),
 corps:()=>cape('#2c9c80')+armure(C_H,'#ffffff','#fff6d8','#c89c50','#ffc83d')+collerette('#ffc83d','#a8660f')+cercle(150,344,20,'#40e0b0',2)+l('M140 344Q150 328 160 344Q150 358 144 348','#0c6c54',2.6),
 plus:()=>o('M96 134Q150 100 204 134L212 92L182 108L172 64L150 96L128 64L118 108L88 92Z','#ffc83d')+cercle(150,112,9,'#40e0b0',2)+D(cercle(118,120,4.500,'#e8283c')+plume(112,96,-34,'#40c0a0','#0c6c54'))}
};
Object.assign(HEROS,TENUES_HEROS);
const TENUES=Object.keys(TENUES_HEROS); // sans image de carte : une tenue n'habille que le portrait
