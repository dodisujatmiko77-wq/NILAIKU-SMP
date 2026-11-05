// Bilah MODE PERCOBAAN: data contoh di memori, tidak terhubung ke database sekolah.
(function(){
  const css=`#demo-bar{position:fixed;left:14px;bottom:14px;z-index:80;font:600 12.5px Inter,system-ui,sans-serif}
    #demo-bar .db-pill{display:flex;align-items:center;gap:7px;background:#F59E0B;color:#111;border:0;border-radius:99px;padding:7px 13px;font:800 12px Inter,system-ui,sans-serif;cursor:pointer;box-shadow:0 6px 18px rgba(0,0,0,.25)}
    #demo-bar .db-box{display:none;position:absolute;left:0;bottom:44px;width:270px;background:#14213D;color:#E2E8F0;border-radius:14px;padding:12px;box-shadow:0 12px 30px rgba(0,0,0,.35)}
    #demo-bar.open .db-box{display:block} #demo-bar .db-box p{margin:0 0 10px;font-weight:500;line-height:1.45}
    #demo-bar .db-box b{color:#FBBF24} #demo-bar .db-box button{display:block;width:100%;text-align:left;border:0;border-radius:9px;padding:8px 10px;margin-top:6px;font:700 12.5px Inter,system-ui,sans-serif;cursor:pointer;background:#24365A;color:#fff}
    #demo-bar .db-box button.on{background:#F59E0B;color:#111}
    @media (max-width:860px){ #demo-bar{left:auto;right:10px;bottom:calc(76px + env(safe-area-inset-bottom,0px))} #demo-bar .db-box{left:auto;right:0} }`;
  const st=document.createElement('style'); st.textContent=css; document.head.appendChild(st);
  const ACC=[['admin@demo.nilaiku','Admin'],['guru@demo.nilaiku','Guru (Siti)'],['kepsek@demo.nilaiku','Kepala Sekolah']];
  const bar=document.createElement('div'); bar.id='demo-bar';
  const cur=()=>{ try{ return (typeof profile!=='undefined' && profile) ? profile.email : null; }catch(_){ return null; } };
  const draw=()=>{ const c=cur(); const open=bar.classList.contains('open');
    bar.innerHTML=`<div class="db-box"><p><b>MODE PERCOBAAN 2.0</b><br>Semua data di sini adalah data contoh dan hilang saat halaman dimuat ulang. Tidak terhubung ke database sekolah.</p>`+
      ACC.map(([e,l])=>`<button type="button" data-acc="${e}" class="${c===e?'on':''}">Masuk sebagai ${l}${c===e?' ✓':''}</button>`).join('')+`</div><button type="button" class="db-pill">🧪 Percobaan ${c?'· '+(ACC.find(a=>a[0]===c)||['',''])[1]:''} ▴</button>`;
    if(open) bar.classList.add('open');
    bar.querySelector('.db-pill').addEventListener('click',()=>bar.classList.toggle('open'));
    bar.querySelectorAll('[data-acc]').forEach(b=>b.addEventListener('click',()=>{ bar.classList.remove('open'); login(b.dataset.acc); })); };
  async function login(email){
    try{ if(cur()){ await sb.auth.signOut({scope:'local'}); } }catch(_){}
    for(let i=0;i<40 && !document.getElementById('a-email');i++) await new Promise(r=>setTimeout(r,100));
    const tab=document.querySelector('.gate-tab[data-tab="login"]'); if(tab) tab.click();
    await new Promise(r=>setTimeout(r,150));
    const em=document.getElementById('a-email'), pw=document.getElementById('a-pass');
    if(!em||!pw) return;
    em.value=email; pw.value='percobaan'; document.getElementById('a-submit').click();
    setTimeout(draw,1500); setTimeout(draw,3000);
  }
  window.addEventListener('load',()=>{ document.body.appendChild(bar); draw(); if(!cur()) bar.classList.add('open'), draw(); setInterval(()=>{ const on=bar.querySelector('[data-acc].on'); const c=cur(); if((on&&on.dataset.acc)!==(c||undefined)) draw(); },2000); });
})();
