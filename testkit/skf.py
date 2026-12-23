import json,sys,urllib.request,urllib.parse
sys.stdout.reconfigure(encoding="utf-8")
for q in sys.argv[1:]:
    seen=set(); print("==",q)
    for lic in ("by","cc0","st","by-sa"):
        for anim in ("true",""):
            p={"type":"models","q":q,"downloadable":"true","license":lic,"count":"24","sort_by":"-likeCount"}
            if anim: p["animated"]="true"
            u="https://api.sketchfab.com/v3/search?"+urllib.parse.urlencode(p)
            try: d=json.load(urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"Mozilla/5.0"}),timeout=30))
            except Exception as e: print("err",lic,e); continue
            for m in d.get("results",[]):
                if m["uid"] in seen: continue
                seen.add(m["uid"])
                nm=(m["name"]+" "+" ".join(t["name"] for t in m.get("tags",[]))).lower()
                if q.split()[0].lower() not in nm: continue
                if m.get("animationCount",0)==0 and anim=="" and len(seen)>60: continue
                print(m["uid"],lic,"anim",m.get("animationCount"),"faces",m.get("faceCount"),"likes",m.get("likeCount"),"|",m["name"][:60],"|",m["user"]["username"])
