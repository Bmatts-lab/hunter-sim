# Poly Haven (CC0) models as 1k gltf into project/assets/polyhaven/models/<name>/ ; "list" only prints sizes
import json,urllib.request,os,sys
UA={'User-Agent':'Mozilla/5.0'}
def get(u): return urllib.request.urlopen(urllib.request.Request(u,headers=UA),timeout=60).read()
tot=0
for n in sys.argv[2:]:
    f=json.loads(get('https://api.polyhaven.com/files/'+n))['gltf']['1k']['gltf']
    items=[(n+'_1k.gltf',f['url'],f['size'])]+[(k,v['url'],v['size']) for k,v in f['include'].items()]
    s=sum(i[2] for i in items); tot+=s; print(n,round(s/1e6,2),'MB',len(items),'files')
    if sys.argv[1]=='get':
        d='project/assets/polyhaven/models/'+n
        for k,u,z in items:
            assert u.startswith('https://dl.polyhaven.org/') and '..' not in k,u
            p=os.path.join(d,k); os.makedirs(os.path.dirname(p),exist_ok=True)
            b=get(u); assert len(b)==z,(k,len(b),z); open(p,'wb').write(b)
print('total',round(tot/1e6,1),'MB')
