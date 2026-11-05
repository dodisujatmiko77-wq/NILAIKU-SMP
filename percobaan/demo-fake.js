// Supabase tiruan (in-memory) untuk merekam video tutorial NilaiKu tanpa database sungguhan.
(function(){
  let seq=1000;
  const uid=()=>'00000000-0000-4000-8000-'+String(++seq).padStart(12,'0');
  const now=()=>new Date().toISOString();
  const Y='y-2026';
  const DB={};
  const T=n=>(DB[n]=DB[n]||[]);
  // ---------- data contoh (PERCOBAAN 2.0) — semua nama & nilai fiktif ----------
  let rs=20261105; const rnd=()=>{ rs=(rs*1103515245+12345)%2147483648; return rs/2147483648; };
  const pick=a=>a[Math.floor(rnd()*a.length)];
  const P=(id,email,name,role,extra)=>({id,email,name,role,is_active:true,created_at:'2026-07-01T00:00:00Z',position:'Guru Mata Pelajaran',employment_status:'PNS',...(extra||{})});
  const TEACH=[
    ['u-admin','admin@demo.nilaiku','Dodi Sujatmiko, S.Pd.','admin',{phone:'085357495414'}],
    ['u-kepsek','kepsek@demo.nilaiku','Suharmaji, S.Pd., M.M.Pd.','kepsek',{position:'Kepala Sekolah'}],
    ['u-guru','guru@demo.nilaiku','Siti Aminah, S.Pd.','guru',{phone:'081234567801',nip:'198501012010012001'}],
    ['u-budi','budi@demo.nilaiku','Budi Santoso, S.Pd.','guru',{phone:'081234567802'}],
    ['u-rahma','rahma@demo.nilaiku','Rahmawati, S.Pd.I','guru',{phone:'081234567803'}],
    ['u-hendra','hendra@demo.nilaiku','Hendra Wijaya, S.Pd.','guru',{phone:'081234567804'}],
    ['u-nur','nur@demo.nilaiku','Nurhayati, S.Pd.','guru',{phone:''}],
    ['u-agus','agus@demo.nilaiku','Agus Salim, S.Or.','guru',{phone:'081234567806'}],
    ['u-dewi','dewi@demo.nilaiku','Dewi Kartika, S.Pd.','guru',{phone:'081234567807'}],
    ['u-yusuf','yusuf@demo.nilaiku','Yusuf Hidayat, S.Kom.','guru',{phone:'081234567808'}],
    ['u-lina','lina@demo.nilaiku','Lina Marlina, S.Sn.','guru',{phone:'081234567809'}],
    ['u-rudi','rudi@demo.nilaiku','Rudi Hartono, S.Pd.','guru',{phone:'081234567810'}],
  ];
  const USERS={};
  TEACH.forEach(([id,email,name,role,extra])=>{ T('profiles').push(P(id,email,name,role,extra)); USERS[email]=id; });
  T('profiles').push({id:'u-new1',email:'rina.baru@gmail.com',name:'Rina Marlina, S.Pd.',role:'guru',is_active:false,created_at:now(),nip:'198903152019032007',position:'Guru Mata Pelajaran'},
                     {id:'u-new2',email:'andi.baru@gmail.com',name:'Andi Nugroho',role:'guru',is_active:false,created_at:now(),position:'Guru Honorer'});
  T('academic_years').push({id:Y,name:'2026/2027',is_active:true,created_at:now()});
  const CLS=['VII-A','VII-B','VII-C','VIII-A','VIII-B','VIII-C','IX-A','IX-B','IX-C'];
  CLS.forEach((n,i)=>T('classes').push({id:'c'+i,name:n,created_at:now(),is_archived:false}));
  const SUBJ=[['s-pai','Pendidikan Agama Islam dan Budi Pekerti','AGAMA','Islam'],['s-ppkn','Pendidikan Pancasila'],['s-bin','Bahasa Indonesia'],['s-mtk','Matematika'],
   ['s-ipa','Ilmu Pengetahuan Alam'],['s-ips','Ilmu Pengetahuan Sosial'],['s-bing','Bahasa Inggris'],['s-pjok','Pendidikan Jasmani, Olahraga, dan Kesehatan'],
   ['s-inf','Informatika'],['s-sbp','Seni Budaya dan Prakarya'],['s-blp','Bahasa Lampung']];
  SUBJ.forEach(([id,name,p,r])=>T('subjects').push({id,name,participation:p||'SEMUA',religion:r||null,created_at:now(),is_archived:false}));
  const FN=['AHMAD','AISYAH','BAGAS','CITRA','DIMAS','FADILA','GILANG','HANA','IQBAL','JIHAN','KEVIN','LAILA','MUHAMMAD','NAYLA','OKTA','PUTRI','RAFI','SALSA','TAUFIK','ULFA','VINO','WULAN','YOGA','ZAHRA','ARYA','BUNGA','DAFFA','ELSA'];
  const LN=['PRATAMA','RAMADHANI','SAPUTRA','LESTARI','AZIZAH','MAULANA','AULIA','FIRMANSYAH','NURHALIZA','HIDAYAT','KURNIAWAN','PERMATA','WIJAYA','SETIAWAN','ANGGRAINI','SANTOSO'];
  let nis=14301;
  CLS.forEach((cn,ci)=>{ const n=22+Math.floor(rnd()*6); for(let k=0;k<n;k++){ const id='st'+ci+'_'+k; const nm=pick(FN)+' '+pick(LN)+(rnd()<.35?' '+pick(LN):'');
    const rel=rnd()<.06?'Kristen':'Islam';
    T('students').push({id,nis:String(nis++),nisn:'01'+String(31000000+Math.floor(rnd()*8999999)),name:nm,gender:rnd()<.5?'L':'P',class_id:'c'+ci,created_at:now()});
    T('student_identity').push({student_id:id,birth_place:'WAY KANAN',birth_date:'201'+(3-Math.floor(ci/3))+'-0'+(1+k%9)+'-1'+(k%9),religion:rel,family_status:'Anak Kandung',child_order:1+k%3,
      address:'Kampung Setia Negara, Kec. Baradatu',father_name:'BAPAK '+nm.split(' ')[0],mother_name:'IBU '+nm.split(' ')[0],father_job:'Petani',mother_job:'Mengurus rumah tangga',
      previous_school:'UPT SDN 01 SETIA NEGARA',admitted_class:'VII',admitted_date:'2026-07-13',entry_year:2026,student_status:'AKTIF',updated_at:now()}); } });
  // guru pengampu per mapel (Siti mengajar MTK VII-A, VII-B, VIII-A)
  const OWNER={'s-pai':'u-rahma','s-ppkn':'u-rudi','s-bin':'u-nur','s-mtk':'u-dewi','s-ipa':'u-budi','s-ips':'u-rudi','s-bing':'u-hendra','s-pjok':'u-agus','s-inf':'u-yusuf','s-sbp':'u-lina','s-blp':'u-nur'};
  let ta=0, gp=0, gc=0, gi=0, sc=0, lo=0, tp=0, ds=0;
  const GR=['VII','VIII','IX'];
  const TPTEXT={'s-mtk':['membandingkan dan mengurutkan bilangan bulat','melakukan operasi hitung bilangan bulat','menyelesaikan persamaan linear satu variabel'],
    's-ipa':['mengidentifikasi ciri makhluk hidup','menjelaskan klasifikasi materi','melakukan pengukuran besaran dengan satuan baku'],
    's-bin':['menemukan gagasan utama teks deskripsi','menulis teks deskripsi sederhana','menyajikan presentasi lisan secara runtut']};
  GR.forEach(g=>SUBJ.forEach(([sid,sn])=>{ const cid='lo'+(++lo); T('learning_outcomes').push({id:cid,subject_id:sid,code:'CP-'+g,grade_level:(g==='IX'&&sid==='s-bin')?null:g,description:'Capaian Pembelajaran '+sn+' Fase D kelas '+g+'.',created_at:now()});
    (TPTEXT[sid]||['memahami konsep pokok materi 1','menerapkan konsep pada materi 2','menganalisis permasalahan pada materi 3']).forEach((t,i)=>T('learning_objectives').push({id:'tp_'+g+'_'+sid+'_'+i,learning_outcome_id:cid,code:'TP '+({VII:7,VIII:8,IX:9}[g])+'.'+(i+1),description:'Peserta didik mampu '+t+'.',sequence:i+1,created_at:now()})); }));
  CLS.forEach((cn,ci)=>{ const cid='c'+ci, g=cn.split('-')[0];
    SUBJ.forEach(([sid],si)=>{
      let teacher=OWNER[sid]; if(sid==='s-mtk' && ['VII-A','VII-B','VIII-A'].includes(cn)) teacher='u-guru';
      T('teacher_assignments').push({id:'ta'+(++ta),teacher_id:teacher,class_id:cid,subject_id:sid,academic_year_id:Y,semester:'Ganjil',created_at:now()});
      if(sid==='s-sbp' && cn==='IX-C') return; // contoh: periode belum dibuka
      const pid='gp'+(++gp);
      T('grade_periods').push({id:pid,academic_year_id:Y,semester:'Ganjil',class_id:cid,subject_id:sid,status:'OPEN',processing_method:'BOBOT',created_at:now()});
      const c1='gc'+(++gc), c2='gc'+(++gc);
      T('grade_components').push({id:c1,grade_period_id:pid,name:'Sumatif Lingkup Materi',weight:60,sequence:1,created_at:now()},{id:c2,grade_period_id:pid,name:'Sumatif Akhir Semester',weight:40,sequence:2,created_at:now()});
      const noLink=(sid==='s-ips'&&cn==='VIII-C')||(sid==='s-mtk'&&cn==='VII-B');
      const its=[0,1,2].map(i=>{ const id='gi'+(++gi); T('grade_component_items').push({id,grade_component_id:c1,component_id:null,name:'SLM '+(i+1),sequence:i+1,learning_objective_id:(noLink&&i===2)?null:'tp_'+g+'_'+sid+'_'+i,created_at:now()}); return id; });
      const sas='gi'+(++gi); T('grade_component_items').push({id:sas,grade_component_id:c2,component_id:null,name:'SAS',sequence:1,learning_objective_id:null,created_at:now()});
      // tingkat kelengkapan contoh
      let fill=[1,1,1,.95,.85,.7,.5,.3,1,1][Math.floor(rnd()*10)];
      if(teacher==='u-guru') fill=cn==='VIII-A'?1:cn==='VII-A'?1:.4;
      if(teacher==='u-nur') fill=.2;
      const studs=T('students').filter(s=>s.class_id===cid && (sid!=='s-pai' || (T('student_identity').find(x=>x.student_id===s.id)||{}).religion==='Islam'));
      const base={};
      studs.forEach(st=>{ base[st.id]=62+Math.floor(rnd()*34); });
      [...its,sas].forEach((it,ii)=>studs.forEach(st=>{ if(rnd()>fill) return; if(ii===3 && fill<1 && rnd()<.5) return;
        const v=Math.max(40,Math.min(100,base[st.id]+Math.floor(rnd()*16)-8));
        T('scores').push({id:'sc'+(++sc),academic_year_id:Y,semester:'Ganjil',class_id:cid,subject_id:sid,student_id:st.id,grade_component_item_id:it,component_id:null,value:v,created_at:now()}); }));
      if(fill>=1){ const dfrac=teacher==='u-guru'?(cn==='VIII-A'?1:.85):pick([1,1,.6,0]); studs.forEach(st=>{ if(rnd()<dfrac) T('descriptions').push({id:'ds'+(++ds),academic_year_id:Y,semester:'Ganjil',class_id:cid,subject_id:sid,student_id:st.id,text:'Menunjukkan penguasaan yang baik dalam materi semester ini.',created_at:now()}); }); }
    });
  });
  [['u-guru','c0'],['u-budi','c1'],['u-dewi','c2'],['u-rahma','c3'],['u-hendra','c4'],['u-rudi','c5'],['u-agus','c6'],['u-yusuf','c7'],['u-lina','c8']].forEach(([t,c],i)=>T('homeroom_assignments').push({id:'ha'+i,teacher_id:t,class_id:c,academic_year_id:Y,semester:'Ganjil',created_at:now()}));
  // status rapor contoh
  T('students').forEach(st=>{ const ci=Number(st.class_id.slice(1)); const s=ci===6?'DISAHKAN':ci===3?'DIKUNCI':ci===1&&rnd()<.6?'DIVERIFIKASI_WALI':ci===7&&rnd()<.3?'DIVERIFIKASI_WALI':null;
    if(s) T('report_status').push({id:'rs_'+st.id,academic_year_id:Y,semester:'Ganjil',student_id:st.id,class_id:st.class_id,status:s,created_at:now()}); });
  // KKTP per tingkat (4 kotak sengaja kosong)
  let kk=0; GR.forEach(g=>SUBJ.forEach(([sid])=>{ if(g==='IX' && ['s-inf','s-sbp','s-blp','s-pjok'].includes(sid)) return; T('grade_level_subject_kkm').push({id:'kk'+(++kk),academic_year_id:Y,semester:'Ganjil',grade_level:g,subject_id:sid,kkm:sid==='s-mtk'?70:72,created_at:now()}); }));
  T('predikat_settings').push({id:'p1',label:'A',min:86,max:100},{id:'p2',label:'B',min:71,max:85},{id:'p3',label:'C',min:56,max:70},{id:'p4',label:'D',min:0,max:55});
  T('app_settings').push({id:1,kkm:70});
  T('school_profile').push({id:1,name:'UPT SMPN 1 BARADATU',npsn:'10806686',nss:'201120311012',address:'Jl. Gajah Mada No. 25',village:'Setia Negara',district:'Baradatu',regency:'Way Kanan',province:'Lampung',postal_code:'34761',report_place:'Baradatu',principal_name:'SUHARMAJI, S.Pd., M.M.Pd.',principal_nip:'19690710 199903 1 004',website:'www.smpn1baradatu.sch.id',email:'smpn1baradatu@gmail.com',logo_url:'logo-nilaiku.png',ministry_name:'Dinas Pendidikan dan Kebudayaan\nKabupaten Way Kanan\nProvinsi Lampung'});
  T('report_settings').push({id:'rs1',academic_year_id:Y,semester:'Ganjil',issue_date:'2026-12-19',identity_date:'2026-07-13'});
  T('extracurriculars').push({id:'e1',name:'Pramuka',created_at:now()},{id:'e2',name:'Futsal',created_at:now()},{id:'e3',name:'Rohis',created_at:now()});
  T('kokurikuler_themes').push({id:'kt1',academic_year_id:Y,grade_level:'VII',name:'Gaya Hidup Berkelanjutan',form:'LINTAS_DISIPLIN',description:'Mengelola sampah di lingkungan sekolah',sequence:1,created_at:now()});
  ['components','conversions','subject_kkm','grade_component_templates','grade_component_template_items','grade_component_template_subitems','student_attendance','student_extracurriculars','achievements','homeroom_notes','kokurikuler_notes',
   'student_promotions','report_handovers','student_subjects','activity_log','audit_log','student_class_history','profile_photos'].forEach(T);
  window.__DB=DB;

  // ---------- query builder ----------
  const PK={school_profile:'id',app_settings:'id',student_identity:'student_id'};
  function val(row,col){ return row[col]; }
  class Q{
    constructor(t){ this.t=t; this.f=[]; this.op='select'; this.ord=[]; this.lim=null; this.mode=null; this.head=false; this.cnt=false; this.ret=false; }
    select(cols,opt){ if(this.op==='select'){ this.op='select'; } else this.ret=true; if(opt&&opt.head) this.head=true; if(opt&&opt.count) this.cnt=true; return this; }
    eq(c,v){ this.f.push(r=>String(val(r,c))===String(v) || (v===null && val(r,c)==null)); return this; }
    neq(c,v){ this.f.push(r=>val(r,c)!==v); return this; }
    in(c,a){ const s=(a||[]).map(String); this.f.push(r=>s.includes(String(val(r,c)))); return this; }
    is(c,v){ this.f.push(r=>(v===null? val(r,c)==null : val(r,c)===v)); return this; }
    not(){ return this; } gte(c,v){ this.f.push(r=>val(r,c)>=v); return this; } lte(c,v){ this.f.push(r=>val(r,c)<=v); return this; }
    gt(c,v){ this.f.push(r=>val(r,c)>v); return this; } lt(c,v){ this.f.push(r=>val(r,c)<v); return this; }
    ilike(c,p){ const re=new RegExp('^'+String(p).replace(/[.*+?^${}()|[\]\\]/g,'\\$&').replace(/%/g,'.*')+'$','i'); this.f.push(r=>re.test(String(val(r,c)||''))); return this; }
    or(){ return this; } contains(){ return this; } filter(c,op,v){ if(op==='eq') return this.eq(c,v); return this; }
    match(o){ Object.entries(o).forEach(([k,v])=>this.eq(k,v)); return this; }
    order(c,o){ this.ord.push([c,!(o&&o.ascending===false)]); return this; }
    limit(n){ this.lim=n; return this; } range(a,b){ this.rng=[a,b]; return this; }
    maybeSingle(){ this.mode='maybe'; return this; } single(){ this.mode='single'; return this; }
    insert(rows){ this.op='insert'; this.rows=[].concat(rows); return this; }
    upsert(rows,opt){ this.op='upsert'; this.rows=[].concat(rows); this.conf=(opt&&opt.onConflict||PK[this.t]||'id').split(','); return this; }
    update(v){ this.op='update'; this.vals=v; return this; }
    delete(){ this.op='delete'; return this; }
    match_(r){ return this.f.every(fn=>fn(r)); }
    run(){
      if(window.__fail===this.t && this.op==='select') return {data:null,error:{message:'Simulasi gangguan jaringan'},count:0};
      const tb=T(this.t); let out=[];
      if((this.op==='insert')&&this.t==='grade_component_items'){ for(const r of this.rows){ if(tb.some(x=>x.grade_component_id===r.grade_component_id&&Number(x.sequence)===Number(r.sequence))) return {data:null,error:{message:'duplicate key value violates unique constraint "grade_component_items_unique"'}}; } }
      if(this.op==='insert'){ out=this.rows.map(r=>{ const row={id:uid(),created_at:now(),updated_at:now(),...r}; tb.push(row); log(this.t,'INSERT',row); return row; }); }
      else if(this.op==='upsert'){ out=this.rows.map(r=>{ const ex=tb.find(x=>this.conf.every(k=>String(x[k])===String(r[k]))); if(ex){ Object.assign(ex,r,{updated_at:now()}); log(this.t,'UPDATE',ex); return ex; } const row={id:uid(),created_at:now(),...r}; tb.push(row); log(this.t,'INSERT',row); return row; }); }
      else if(this.op==='update'){ out=tb.filter(r=>this.match_(r)); out.forEach(r=>{ Object.assign(r,this.vals); log(this.t,'UPDATE',r); }); }
      else if(this.op==='delete'){ out=tb.filter(r=>this.match_(r)); DB[this.t]=tb.filter(r=>!out.includes(r)); }
      else { out=tb.filter(r=>this.match_(r)); }
      out=out.map(r=>({...r}));
      this.ord.slice().reverse().forEach(([c,asc])=>out.sort((a,b)=>{ const x=a[c],y=b[c]; if(x==y) return 0; return (x>y?1:-1)*(asc?1:-1); }));
      if(this.rng) out=out.slice(this.rng[0],this.rng[1]+1);
      if(this.op==='select' && !this.head && !this.cnt) out=out.slice(0,1000); // batas PostgREST
      if(this.lim!=null) out=out.slice(0,this.lim);
      const count=out.length;
      if(this.mode) return {data:out[0]||null,error:null,count};
      if(this.head) return {data:null,error:null,count};
      return {data:(this.op==='select'||this.ret)?out:null,error:null,count};
    }
    then(res,rej){ return new Promise(r=>setTimeout(r,12)).then(()=>this.run()).then(res,rej); }
  }
  function log(t,action,row){ if(t==='activity_log'||t==='audit_log') return; const actor=DB.profiles.find(p=>p.id===(session&&session.user.id)); DB.activity_log.unshift({id:++seq,created_at:now(),actor_id:actor&&actor.id,actor_name:actor&&actor.name,action,table_name:t,record_id:String(row.id||row.student_id||''),new_data:row}); }

  // ---------- auth ----------
  let session=null; const cbs=[];
  const mk=id=>({access_token:'demo',user:{id,email:(DB.profiles.find(p=>p.id===id)||{}).email,user_metadata:{}}});
  const fire=(ev)=>cbs.forEach(cb=>setTimeout(()=>cb(ev,session),0));
  const auth={
    getSession:async()=>({data:{session}}),
    onAuthStateChange:cb=>{ cbs.push(cb); return {data:{subscription:{unsubscribe(){}}}}; },
    signInWithPassword:async({email})=>{ await new Promise(r=>setTimeout(r,250)); const id=USERS[String(email).toLowerCase()]; if(!id) return {data:{},error:{message:'Invalid login credentials'}}; session=mk(id); fire('SIGNED_IN'); return {data:{session},error:null}; },
    signUp:async({email,options})=>{ await new Promise(r=>setTimeout(r,400)); const id=uid(); USERS[String(email).toLowerCase()]=id;
      DB.profiles.push({id,email,name:(options&&options.data&&options.data.name)||email,role:'guru',is_active:false,created_at:now(),...((options&&options.data&&options.data.ptk)||{})}); session=mk(id); fire('SIGNED_IN'); return {data:{session,user:session.user},error:null}; },
    signOut:async()=>{ session=null; fire('SIGNED_OUT'); return {error:null}; },
    updateUser:async()=>({data:{},error:null}),
    resetPasswordForEmail:async()=>({data:{},error:null}),
  };
  const client={auth, from:t=>new Q(t), rpc:async()=>({data:null,error:null}),
    channel:()=>({on(){return this}, subscribe(){return this}}), removeChannel(){}};
  window.supabase={createClient:()=>client};
  window.__demo={DB, approve:email=>{ const p=DB.profiles.find(x=>x.email===email); if(p) p.is_active=true; }};
})();
