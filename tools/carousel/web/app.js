const carousel=document.querySelector('image-carousel');
const defaults=[{src:'assets/photo-0.jpg',alt:'Perto do mar'},{src:'assets/photo-1.jpg',alt:'Entre montanhas'},{src:'assets/photo-2.jpg',alt:'Uma pausa na natureza'}];
const storageKey='carousel-personal-images-v1';
let items=defaults;
try{const saved=JSON.parse(localStorage.getItem(storageKey));if(Array.isArray(saved))items=saved;}catch{}
const message=document.querySelector('#message');
function render(save=true){
  carousel.images=items;document.querySelector('#total').textContent='· '+items.length;
  const list=document.querySelector('#images-list');list.replaceChildren();
  items.forEach((item,index)=>{const li=document.createElement('li'),image=document.createElement('img'),name=document.createElement('span');image.src=item.src;image.alt='';name.textContent=item.alt||'Imagem '+(index+1);li.append(image,name);
    for(const [label,action,disabled] of [['↑',()=>swap(index,-1),index===0],['↓',()=>swap(index,1),index===items.length-1],['Remover',()=>{items.splice(index,1);render();},false]]){const b=document.createElement('button');b.textContent=label;b.disabled=disabled;b.setAttribute('aria-label',label==='↑'?'Mover imagem para antes':label==='↓'?'Mover imagem para depois':'Remover '+name.textContent);b.onclick=action;li.append(b);}list.append(li);
  });
  if(save){try{localStorage.setItem(storageKey,JSON.stringify(items));message.textContent='Imagens salvas neste navegador.';}catch{message.textContent='As imagens estão disponíveis nesta sessão. O armazenamento do navegador está cheio ou indisponível.';}}
}
function swap(i,delta){[items[i],items[i+delta]]=[items[i+delta],items[i]];render();}
async function addFiles(files){
  const valid=[...files].filter(f=>f.type.startsWith('image/'));
  const loaded=await Promise.all(valid.map(file=>new Promise(resolve=>{const r=new FileReader();r.onload=()=>resolve({src:r.result,alt:file.name.replace(/\.[^.]+$/,'')});r.onerror=()=>resolve(null);r.readAsDataURL(file);})));items.push(...loaded.filter(Boolean));render();
  if(valid.length!==files.length)message.textContent='Apenas arquivos de imagem foram adicionados.';
}
document.querySelector('#files').onchange=async e=>{await addFiles(e.target.files);e.target.value='';};
for(const id of ['height','gap'])document.querySelector('#'+id).oninput=e=>{carousel.setAttribute(id,e.target.value);document.querySelector('#'+id+'-value').textContent=e.target.value+' px';};
document.querySelector('#fit').onchange=e=>carousel.setAttribute('fit',e.target.value);
document.querySelector('#clear').onclick=()=>{items=[];render();};
document.querySelector('#add-url').onclick=()=>{const input=document.querySelector('#urls'),lines=input.value.split(/\n/).map(s=>s.trim()).filter(Boolean);let invalid=0;for(const line of lines){try{const url=new URL(line);if(!['https:','http:'].includes(url.protocol))throw Error();items.push({src:url.href,alt:'Imagem '+(items.length+1)});}catch{invalid++;}}render();input.value='';if(invalid)message.textContent=invalid+' link(s) inválido(s) ignorado(s).';};
let dragDepth=0;
document.addEventListener('dragenter',e=>{if(e.dataTransfer.types.includes('Files')){e.preventDefault();dragDepth++;document.body.classList.add('dragging');}});
document.addEventListener('dragover',e=>{if(e.dataTransfer.types.includes('Files'))e.preventDefault();});
document.addEventListener('dragleave',()=>{if(--dragDepth<=0){dragDepth=0;document.body.classList.remove('dragging');}});
document.addEventListener('drop',e=>{if(e.dataTransfer.files.length){e.preventDefault();dragDepth=0;document.body.classList.remove('dragging');addFiles(e.dataTransfer.files);}});
render(false);
