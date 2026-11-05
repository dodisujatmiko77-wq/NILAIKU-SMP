import base64,sys
S='/tmp/claude-0/-home-user/d3ef2fab-ba78-5bb1-84af-20e3675ff600/scratchpad/v2/'
R='/home/user/nilaiku-smp/'
s=open(R+'index.html').read()
tag='<script src="https://cdn.jsdelivr.net/npm/@supabase/supabase-js@2.116.0/dist/umd/supabase.js"></script>'
assert s.count(tag)==1
s=s.replace(tag,'<script>\n'+open(S+'demo-fake.js').read()+'\n</script>')
for fn,mime in [('logo-nilaiku.png','image/png'),('favicon.png','image/png'),('apple-touch-icon.png','image/png')]:
    uri='data:'+mime+';base64,'+base64.b64encode(open(R+fn,'rb').read()).decode()
    s=s.replace('"'+fn+'"','"'+uri+'"').replace("'"+fn+"'","'"+uri+"'")
s=s.replace('</body>','<script>\n'+open(S+'demo-bar.js').read()+'\n</script>\n</body>',1)
out=sys.argv[1]
open(out,'w').write(s); print(out,len(s))
