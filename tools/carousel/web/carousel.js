// Reutilização: <image-carousel height="360" gap="20" fit="contain"></image-carousel>
// elemento.images = [{ src: 'minha-foto.jpg', alt: 'Descrição da foto' }, ...]
class ImageCarousel extends HTMLElement {
  static get observedAttributes() { return ['height', 'gap', 'fit']; }
  constructor() {
    super(); this._images = []; this.attachShadow({mode:'open'});
    this.shadowRoot.innerHTML = `<style>
      :host{display:block;--carousel-height:360px;--carousel-gap:20px;color:#243a30}
      *{box-sizing:border-box}.track{position:relative;display:flex;gap:var(--carousel-gap);height:var(--carousel-height);overflow-x:auto;overflow-y:hidden;scroll-snap-type:x mandatory;scrollbar-width:none;border-radius:18px;overscroll-behavior-x:contain}.track::-webkit-scrollbar{display:none}
      figure{margin:0;flex:none;position:relative;height:100%;scroll-snap-align:start;overflow:hidden;border-radius:18px;background:#e9ede6}img{display:block;width:100%;height:100%;object-fit:contain}.error{position:absolute;inset:0;display:grid;place-items:center;padding:24px;color:#687564;font:14px Arial;text-align:center}.empty{width:100%;height:100%;display:grid;place-items:center;border:1px dashed #cbd6c5;border-radius:18px;color:#75836d;font:14px Arial;text-align:center;padding:24px}
      nav{display:flex;align-items:center;gap:12px;margin-top:18px}.caption{flex:1;font:14px/1.4 Inter,Arial,sans-serif;min-width:0}.count{font:12px Arial;color:#7a8575;white-space:nowrap}button{display:grid;place-items:center;width:46px;height:46px;flex:none;border:1px solid #d6ddd3;border-radius:50%;background:#fff;color:inherit;cursor:pointer}button:hover{background:#edf1e9}button:disabled{opacity:.3;cursor:default}button:focus-visible,.track:focus-visible{outline:3px solid #7aab87;outline-offset:3px}svg{width:20px;height:20px} @media(prefers-reduced-motion:reduce){.track{scroll-behavior:auto}}
      </style><div class="track" tabindex="0" role="region" aria-roledescription="carrossel" aria-label="Galeria de imagens"></div><nav aria-label="Navegação das imagens"><span class="caption" aria-live="polite"></span><span class="count"></span><button class="prev" aria-label="Imagem anterior"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M19 12H5m6-6-6 6 6 6"/></svg></button><button class="next" aria-label="Próxima imagem"><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M5 12h14m-6-6 6 6-6 6"/></svg></button></nav>`;
    this.track = this.shadowRoot.querySelector('.track');
    this.prev = this.shadowRoot.querySelector('.prev'); this.next = this.shadowRoot.querySelector('.next');
    this.prev.onclick = () => this.move(-1); this.next.onclick = () => this.move(1);
    this.track.addEventListener('scroll', () => this.sync(), {passive:true});
    this.track.addEventListener('keydown', e => {
      if (['ArrowLeft','ArrowRight','Home','End'].includes(e.key)) {
        e.preventDefault();
        if(e.key==='Home') this.go(0); else if(e.key==='End') this.go(this.track.scrollWidth); else this.move(e.key==='ArrowLeft'?-1:1);
      }
    });
    this.observer = new ResizeObserver(() => this.layout());
  }
  connectedCallback(){this.observer.observe(this);this.configure();}
  disconnectedCallback(){this.observer.disconnect();}
  attributeChangedCallback(){if(this.track)this.configure();}
  get images(){return this._images.map(x=>({...x}));}
  set images(value){
    this._images = Array.isArray(value) ? value.filter(x=>x&&typeof x.src==='string').map(x=>({...x})) : [];
    this.track.replaceChildren();
    this._images.forEach((item,i)=>{
      const card=document.createElement('figure'), img=document.createElement('img');
      card.setAttribute('role','group'); card.setAttribute('aria-roledescription','slide');card.setAttribute('aria-label',String(i+1)+' de '+this._images.length);
      img.alt=item.alt||'Imagem '+(i+1);img.draggable=false;img.onload=()=>this.layout();
      img.onerror=()=>{const note=document.createElement('span');note.className='error';note.textContent='Não foi possível carregar esta imagem.';card.append(note);this.layout();};
      card.append(img);this.track.append(card);img.src=item.src;
    });
    if(!this._images.length){const e=document.createElement('div');e.className='empty';e.textContent='Adicione ou arraste suas imagens para começar.';this.track.append(e);}
    this.track.scrollLeft=0;this.configure();
  }
  configure(){
    const number=(key,fallback,min,max)=>Math.max(min,Math.min(max,Number(this.getAttribute(key))||fallback));
    this.h=number('height',360,100,1000);this.gap=Math.max(0,Math.min(100,Number(this.getAttribute('gap')??20)||0));
    this.style.setProperty('--carousel-height',this.h+'px');this.style.setProperty('--carousel-gap',this.gap+'px');this.layout();
  }
  layout(){
    const width=this.track.clientWidth;if(!width)return;
    const cover=this.getAttribute('fit')==='cover';
    for(const card of this.track.querySelectorAll('figure')){
      const img=card.querySelector('img'),ratio=(img.naturalWidth&&img.naturalHeight)?img.naturalWidth/img.naturalHeight:1.5;
      card.style.width=(cover?Math.min(width,this.h*1.5):Math.min(width,this.h*ratio))+'px';img.style.objectFit=cover?'cover':'contain';
    }
    this.sync();
  }
  targets(){const max=Math.max(0,this.track.scrollWidth-this.track.clientWidth);return [...new Set([0,...[...this.track.querySelectorAll('figure')].map(c=>Math.min(c.offsetLeft,max)),max])].sort((a,b)=>a-b);}
  move(direction){const x=this.track.scrollLeft,t=this.targets();const target=direction>0?t.find(v=>v>x+3):t.slice().reverse().find(v=>v<x-3);if(target!==undefined)this.go(target);}
  go(left){this.track.scrollTo({left,behavior:matchMedia('(prefers-reduced-motion: reduce)').matches?'instant':'smooth'});}
  sync(){
    const x=this.track.scrollLeft,max=Math.max(0,this.track.scrollWidth-this.track.clientWidth),cards=[...this.track.querySelectorAll('figure')];
    const active=cards.reduce((best,card,i)=>Math.abs(card.offsetLeft-x)<Math.abs(cards[best].offsetLeft-x)?i:best,0);
    this.prev.disabled=x<3;this.next.disabled=max-x<3;
    this.shadowRoot.querySelector('.count').textContent=cards.length?(active+1)+' / '+cards.length:'0 / 0';
    this.shadowRoot.querySelector('.caption').textContent=this._images[active]?.alt||'';
  }
}
customElements.define('image-carousel',ImageCarousel);
