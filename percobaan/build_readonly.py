import base64,sys
S='/tmp/claude-0/-home-user/d3ef2fab-ba78-5bb1-84af-20e3675ff600/scratchpad/v2/'
R='/home/user/nilaiku-smp/'
s=open(R+'index.html').read()
tag='<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.116.0/dist/umd/supabase.js"></script>'
assert s.count(tag)==1
backend = ('<script>\n'+open(sys.argv[2]).read()+'\n</script>') if len(sys.argv)>2 else tag   # argv[2]=backend tiruan (hanya untuk uji)
s=s.replace(tag, backend+'\n<script>\n'+open(S+'readonly-guard.js').read()+'\n</script>')
for fn in ['logo-nilaiku.png','favicon.png','apple-touch-icon.png']:
    uri='data:image/png;base64,'+base64.b64encode(open(R+fn,'rb').read()).decode()
    s=s.replace('"'+fn+'"','"'+uri+'"').replace("'"+fn+"'","'"+uri+"'")
s=s.replace('<title>NilaiKu SMP — Percobaan Tampilan 2.0</title>','<title>NilaiKu SMP — Percobaan 2.0 (Data Asli, Hanya Lihat)</title>')
open(sys.argv[1],'w').write(s); print(sys.argv[1], len(s))
