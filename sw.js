/* Gerak Ceria service worker
   - halaman (navigate / index.html): SELALU ambil versi terbaru dari server (network-first, cache: 'no-store'), pakai salinan tersimpan hanya bila offline
   - MediaPipe, model pose, font, ikon: simpan sekali, lalu pakai dari perangkat (lebih cepat, bisa offline) */
const V='gc-v40';
const SHELL=['./','index.html','manifest.webmanifest','icon-192.png','icon-512.png'];

self.addEventListener('install',e=>{
  e.waitUntil(
    caches.open(V)
      .then(c=>Promise.all(SHELL.map(u=>fetch(u,{cache:'reload'}).then(res=>{if(res.ok)return c.put(u,res)}).catch(()=>{}))))
      .then(()=>self.skipWaiting())
  );
});

self.addEventListener('activate',e=>{
  e.waitUntil(
    caches.keys()
      .then(ks=>Promise.all(ks.filter(k=>k!==V).map(k=>caches.delete(k))))
      .then(()=>self.clients.claim())
      .then(()=>self.clients.matchAll({type:'window'}).then(cs=>cs.forEach(cl=>cl.postMessage({type:'GC_SW_UPDATED',v:V}))))
  );
});

const HEAVY=/cdn\.jsdelivr\.net\/npm\/@mediapipe|storage\.googleapis\.com\/mediapipe-models|fonts\.(googleapis|gstatic)\.com/;

self.addEventListener('fetch',e=>{
  const r=e.request;
  if(r.method!=='GET')return;
  const u=new URL(r.url);
  const isNav=r.mode==='navigate'||(u.origin===location.origin&&/\/(index\.html)?$/.test(u.pathname));
  if(isNav){
    e.respondWith(
      fetch(u.href,{cache:'no-store'})
        .then(res=>{
          if(res&&res.ok){
            const copy=res.clone();
            caches.open(V).then(c=>c.put('index.html',copy)).catch(()=>{});
          }
          return res;
        })
        .catch(()=>caches.match('index.html'))
    );
    return;
  }
  if(u.origin===location.origin||HEAVY.test(r.url)){
    e.respondWith(
      caches.match(r).then(hit=>hit||fetch(r).then(res=>{
        if(res&&(res.ok||res.type==='opaque')){
          const copy=res.clone();
          caches.open(V).then(c=>c.put(r,copy)).catch(()=>{});
        }
        return res;
      }))
    );
  }
});