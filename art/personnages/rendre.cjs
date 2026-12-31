// Rend les personnages en images pour le jeu : node rendre.cjs [ids...]
const {chromium}=require('playwright'),fs=require('fs'),path=require('path');
(async()=>{
 const sorties=['personnages','cartes'].map(d=>path.join(__dirname,'../../assets',d));sorties.forEach(d=>fs.mkdirSync(d,{recursive:true}));
 const b=await chromium.launch(),p=await b.newPage({viewport:{width:1920,height:960}});
 p.on('pageerror',e=>console.log('ERR',e.stack));p.on('console',m=>console.log(m.text()));
 await p.goto('file://'+__dirname+'/rendu.html');
 const r=await p.evaluate(ids=>tout(ids),process.argv.slice(2));
 for(const k in r)r[k].forEach((u,i)=>fs.writeFileSync(path.join(sorties[i],k+'.webp'),Buffer.from(u.split(',')[1],'base64')));
 if(process.env.PLANCHE){await p.setContent('<body style="margin:0;background:#c9ccc4"><div style="display:grid;grid-template-columns:repeat(8,240px)">'+Object.entries(r).map(([k,[p,u=p]])=>`<div style="position:relative;height:320px;background:#7fb0d8"><img src="${u}" width=240><b style="position:absolute;left:4px;top:2px">${k}</b></div>`).join('')+'</div>');await p.waitForTimeout(300);await p.screenshot({path:process.env.PLANCHE,fullPage:true})}
 await b.close()})()
