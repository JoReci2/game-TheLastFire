// Personnages originaux et adultes, dessinés en SVG. Repère 300 x 400.
// La tête est dessinée dans son propre repère (face à x = 150, menton à y = 247), puis posée sur le corps par TETE.
const INK='#10131c';
const o=(d,f,w=1.1,x='')=>`<path d="${d}" fill="${f}" stroke="${INK}" stroke-width="${Math.min(w,1.1)}" stroke-opacity=".55" stroke-linejoin="round" ${x}/>`;
const f=(d,c,x='')=>`<path d="${d}" fill="${c}" ${x}/>`;
const l=(d,c=INK,w=2.2,x='')=>`<path d="${d}" fill="none" stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${x}/>`;
const M=x=>`<g transform="matrix(-1 0 0 1 300 0)">${x}</g>`, D=x=>x+M(x);
const lg=(id,a,b,y1,y2)=>`<linearGradient id="${id}" gradientUnits="userSpaceOnUse" x1="0" y1="${y1}" x2="0" y2="${y2}"><stop stop-color="${a}"/><stop offset="1" stop-color="${b}"/></linearGradient>`;
const V_F='M103 140Q103 97 150 95Q197 97 197 140L196 178L190 205L169 236L157 247H143L131 236L110 205L104 178Z';
const V_H='M101 142Q101 97 150 95Q199 97 199 142L198 186L192 216L171 242L160 250H140L129 242L108 216L102 186Z';
const TETE=t=>`translate(150 247) rotate(${t}) scale(.9) translate(-150 -262)`;
const C_F='M46 404Q50 306 86 284L132 256H168L214 284Q250 306 254 404Z', C_H='M12 404Q18 296 70 274L126 250H174L230 274Q282 296 288 404Z';
const PERSO={};
function oeil(k,x,m,P){const h=P.homme,id=`o${k}${m>0?'g':'d'}`,b=h?'M-14 0Q-6 -6 4 -6Q11 -5 14 3Q7 5.500 -2 5Q-10 4 -14 0Z':P.lourd?'M-15 -1Q-7 -6.500 4 -6.500Q12 -5 15 4Q7 7 -2 6.500Q-11 5 -15 -1Z':'M-15 -2Q-7 -9 4 -8.500Q12 -7 15 4Q7 7.500 -2 7Q-11 5 -15 -2Z',T=`transform="scale(${m} 1)"`;
 return `<g transform="translate(${x} 179) rotate(${m*(h?4:7)}) scale(1 .86)"><path d="M-19 -3Q-8 -17 8 -15Q17 -13 20 4Q8 -5 -4 -6Z" fill="${P.peau[1]}" opacity=".75" ${T}/><clipPath id="${id}"><path d="${b}" ${T}/></clipPath><path d="${b}" ${T} fill="#f3eee9"/><g clip-path="url(#${id})"><circle cx="${m}" cy="-1.500" r="${h?5.8:6.8}" fill="url(#y${k})" stroke="${P.y[0]}" stroke-width="1.6"/><circle cx="${m}" cy="-1.500" r="2.600" fill="#0b0d12"/><path d="M-20 -20H20V-2Q0 -4.500 -20 -2Z" fill="#10131c" opacity=".55"/></g><circle cx="${m-2}" cy="-2.400" r="1.500" fill="#fff"/>
 <g ${T}>${f(h?'M-16 1Q-7 -8.500 4 -8.500Q13 -7 16 4Q10 -3 4 -4.500Q-6 -5 -12 0Z':'M-16 0Q-8 -12 4 -11.500Q14 -9.500 17 5Q11 -4 4 -6.500Q-6 -7 -12 -1L-22 -5Q-18 -4 -16 0Z',INK)+l('M-9 6Q-1 9 8 6.500',P.peau[1],1.5)}</g></g>`}
const meche=(a,b,c,w,col,op)=>f(`M${a} 60Q${b} 86 ${c} 214Q${b+w} 92 ${a} 60Z`,col,`opacity="${op}"`);
function tete(k){const P=PERSO[k];if(P.tete)return P.tete();const h=P.homme,[p,s,c]=P.peau,V=h?V_H:V_F;return o(V,p)
 +`<g clip-path="url(#v${h?'h':'f'})">${f('M108 150L140 156L146 200L132 214L112 190Z',c,'opacity=".55"')}${f('M166 90L178 150L157 168L163 206L154 215L168 226L156 238L150 262H214V90Z',s,'opacity=".82"')}${f('M166 188L189 190L172 212Z',p,'opacity=".9"')}${f('M102 186L124 214L132 238L120 250L96 214Z',s,'opacity=".6"')}${f('M136 236L164 236L158 250H142Z',s,'opacity=".45"')}<path d="${P.front}" transform="translate(4 9)" fill="${s}" opacity=".9"/>${P.barbe?f('M101 192L118 212L134 214L150 209L166 214L182 212L199 192V226L172 256H128L101 226ZM138 221L150 218L162 221L160 230L150 232L140 230Z','#2a1a1a','opacity=".5" fill-rule="evenodd"'):''}</g>`
 +(P.yeux?P.yeux(k):oeil(k,127,1,P)+oeil(k,173,-1,P))
 +f('M153 172L161 207L153 214L146 211L151 206Z',s)+f('M148 178L151 178L152 204L146 206Z',c,'opacity=".8"')+f('M140 210Q143 205 146 211ZM154 212Q160 205 162 210Z',s)
 +(P.masque?P.masque():h?f(P.sourire?'M134 226Q150 229 167 219Q160 230 148 231Q139 230 134 226Z':'M136 225Q150 224 164 223Q158 230 149 230Q141 229 136 225Z','#4a2028')+f('M142 235L158 234L154 239H146Z',s,'opacity=".8"'):`<g transform="rotate(-4 150 226)">${f('M134 225L145 219.500L150 221.500L155 219.500L166 224Q150 228 134 225Z',P.levres[0])+f('M137 226Q150 229 163 225Q157 235 150 235Q142 235 137 226Z',P.levres[1])+l('M134 225Q150 228 167 223',INK,1.2)+l('M144 231Q148 232.500 152 231.500','#fff',1.5,'opacity=".55"')}</g>`)
 +(P.marque?P.marque():'')+(P.moustache?P.moustache(k):'')+P.cote()+(P.oreilles?D(o('M106 172Q92 150 52 128Q62 168 82 190Q94 204 107 206Z',p)+f('M101 176Q90 160 66 143Q76 172 90 186Q97 192 102 192Z',s,'opacity=".75"')):'')+o(P.front,`url(#h${k})`)+`<g clip-path="url(#f${k})">${meche(150,84,92,14,P.h[1],.8)+meche(148,104,108,10,P.h[2],.45)+meche(150,122,124,9,P.h[1],.7)+meche(152,138,134,8,P.h[2],.5)+meche(152,172,170,12,P.h[1],.75)+meche(154,190,186,8,P.h[2],.35)+f('M176 58L196 110L200 300H230V58Z',P.h[1],'opacity=".7"')}</g>`
 +D(h?f('M99 168L104 159L124 156L143 166L142 171L122 163Z',P.h[1]):f('M100 164L108 156L125 157L143 168L141 171L124 162Z',P.h[1]))+(P.plus?P.plus():'')}
function perso(k){const P=PERSO[k],h=P.homme,[p,s]=P.peau,T=P.nain?`translate(150 262) rotate(${P.t}) scale(.98 .88) translate(-150 -262)`:TETE(P.t);return (P.derriere?P.derriere():'')+`<g transform="${T}">${P.dos()}</g>`
 +(P.cou===0?'':o(h?'M120 206H180V256Q150 282 120 256Z':'M130 206H170V256Q150 278 130 256Z',p)+f(h?'M120 208H180V262L150 270L156 240L124 226Z':'M130 208H170V262L150 270L154 240L132 226Z',s,'opacity=".9"'))
 +P.corps()+`<g transform="${T}">${tete(k)}</g>`+(P.avant?P.avant():'')}
Object.assign(PERSO,HEROS);
const DEFS=`<clipPath id="vf"><path d="${V_F}"/></clipPath><clipPath id="vh"><path d="${V_H}"/></clipPath>`+Object.entries(PERSO).map(([k,P])=>lg('h'+k,P.h[0],P.h[1],90,330)+`<linearGradient id="y${k}" x1="0" y1="0" x2="0" y2="1"><stop offset=".15" stop-color="${P.y[0]}"/><stop offset=".95" stop-color="${P.y[1]}"/></linearGradient><clipPath id="f${k}"><path d="${P.front||'M0 0'}"/></clipPath>`).join('');
