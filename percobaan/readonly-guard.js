// PERCOBAAN 2.0 · DATA ASLI · HANYA LIHAT
// Membungkus klien Supabase SEBELUM aplikasi memakainya: semua perintah tulis (insert, update, upsert,
// delete, rpc), pendaftaran akun, ganti/reset sandi, dan keluar dari semua perangkat diblokir di
// perangkat ini dan tidak pernah dikirim ke database. Membaca data & masuk/keluar biasa tetap jalan.
(function(){
  if(!window.supabase || !window.supabase.createClient){ alert('Pustaka Supabase gagal dimuat. Periksa koneksi internet.'); return; }
  const MSG='MODE PERCOBAAN (hanya lihat): perubahan tidak disimpan ke database sekolah.';
  const ERR={message:MSG, code:'READ_ONLY'};
  window.__nkReadOnlyBlocked=0;
  const note=()=>{ window.__nkReadOnlyBlocked++; const b=document.getElementById('ro-bar'); if(b){ b.classList.add('flash'); setTimeout(()=>b.classList.remove('flash'),900); } };
  // Objek "query" palsu: bisa dirangkai (.eq().select().maybeSingle()...) dan di-await → {error}.
  function blocked(){ note(); const res={data:null, error:ERR, count:null, status:403, statusText:'READ_ONLY'};
    const pr=Promise.resolve(res);
    const q=new Proxy(function(){}, {get(_,k){ if(k==='then') return pr.then.bind(pr); if(k==='catch') return pr.catch.bind(pr); if(k==='finally') return pr.finally.bind(pr); return ()=>q; }, apply(){ return q; }});
    return q; }
  const WRITE=['insert','update','upsert','delete'];
  const orig=window.supabase.createClient;
  window.supabase.createClient=function(){
    const c=orig.apply(this, arguments);
    const from=c.from.bind(c);
    c.from=function(t){ const b=from(t); return new Proxy(b,{get(o,k){ if(WRITE.includes(k)) return ()=>blocked(); const v=o[k]; return typeof v==='function'? v.bind(o) : v; }}); };
    c.rpc=()=>blocked();
    if(c.storage) c.storage={from:()=>({upload:()=>blocked(), remove:()=>blocked(), update:()=>blocked(), getPublicUrl:()=>({data:{publicUrl:''}})})};
    const a=c.auth;
    const signOut=a.signOut.bind(a);
    a.signOut=()=>signOut({scope:'local'});           // jangan keluarkan perangkat lain milik pengguna
    a.signUp=async()=>{ note(); return {data:{user:null,session:null}, error:ERR}; };
    a.updateUser=async()=>{ note(); return {data:{user:null}, error:ERR}; };
    a.resetPasswordForEmail=async()=>{ note(); return {data:null, error:ERR}; };
    window.__nkReadOnly=true;
    return c;
  };
  // Bilah penanda
  const css=`#ro-bar{position:fixed;left:14px;bottom:14px;z-index:80;max-width:330px;background:#7F1D1D;color:#fff;border-radius:14px;padding:9px 13px;font:600 12px/1.4 Inter,system-ui,sans-serif;box-shadow:0 8px 24px rgba(0,0,0,.3);transition:transform .2s}
    #ro-bar b{color:#FDE68A;display:block;font-size:12.5px} #ro-bar.flash{transform:scale(1.06);background:#B91C1C} #ro-bar.min{max-width:none;padding:7px 12px;cursor:pointer} #ro-bar.min span{display:none}
    @media (max-width:860px){ #ro-bar{left:auto;right:10px;bottom:calc(76px + env(safe-area-inset-bottom,0px));max-width:260px} }`;
  addEventListener('DOMContentLoaded',()=>{
    const st=document.createElement('style'); st.textContent=css; document.head.appendChild(st);
    const bar=document.createElement('div'); bar.id='ro-bar'; bar.title='Klik untuk memperkecil/memperbesar';
    bar.innerHTML='<b>🔒 PERCOBAAN 2.0 · DATA ASLI · HANYA LIHAT</b><span>Data sekolah ditampilkan apa adanya. Semua tombol simpan/ubah/hapus/impor dimatikan dan tidak mengubah database. Aplikasi resmi tetap versi 1.84.</span>';
    bar.addEventListener('click',()=>bar.classList.toggle('min'));
    document.body.appendChild(bar);
    setTimeout(()=>bar.classList.add('min'), 12000);
  });
})();
