import json,sys,urllib.request,urllib.parse
sys.stdout.reconfigure(encoding="utf-8")
def api(**k):
    k.update(format="json"); u="https://commons.wikimedia.org/w/api.php?"+urllib.parse.urlencode(k)
    return json.load(urllib.request.urlopen(urllib.request.Request(u,headers={"User-Agent":"game-asset-search/1.0"}),timeout=30))
for q in sys.argv[1:]:
    d=api(action="query",generator="search",gsrsearch=q,gsrnamespace=6,gsrlimit=20,prop="imageinfo",iiprop="url|size|extmetadata|mime")
    print("==",q)
    for p in d.get("query",{}).get("pages",{}).values():
        i=p["imageinfo"][0]; m=i["extmetadata"]
        print(p["title"][:95],"|",m.get("LicenseShortName",{}).get("value"),"|",i["size"]//1024,"KB","%.0fs"%i.get("duration",0),"|",i["url"])
