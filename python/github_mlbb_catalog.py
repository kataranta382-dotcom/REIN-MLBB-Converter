#!/usr/bin/env python3
"""Build a deduplicated public GitHub MLBB asset archive catalog."""
from __future__ import annotations
import argparse, json, os, re, sys, time, unicodedata
from urllib.error import HTTPError, URLError
from urllib.parse import quote
from urllib.request import Request, urlopen
from pathlib import Path

OWNERS = ("injctr", "azizboy2007", "Johnkurt200", "Meow00001")
EXTRA_REPOS = (
    "injctr/TR4IL", "injctr/REC4L",
    "missnapokita/vulcan-skins", "missnapokita/bagong-custom-skins",
    "missnapokita/maps", "mlbb-toolkit/tikloot-bblm",
)
SKIP = ("codm", "call of duty", "pubg", "free fire", "genshin", "roblox")
TERMS = {
    "recall": ("recall", "rec4l"),
    "trail": ("trail", "tr4il"),
    "map": ("map", "brawl map", "land of dawn"),
    "radiant_kit": ("radiant",),
    "hero_skin": ("skin", "hero", "costume", "aspirant", "collector", "legend",
                  "starlight", "epic", "lightborn", "naruto", "sasuke", "itachi"),
}
def api(url, delay):
    headers={"Accept":"application/vnd.github+json",
        "X-GitHub-Api-Version":"2022-11-28", "User-Agent":"REIN-MLBB-Catalog/1.0"}
    token=os.environ.get("GITHUB_TOKEN")
    if token: headers["Authorization"]="Bearer "+token
    req=Request(url, headers=headers)
    try:
        with urlopen(req, timeout=30) as r: data=json.load(r)
    except (HTTPError, URLError, TimeoutError, ValueError) as e:
        raise RuntimeError(f"{url}: {e}") from e
    time.sleep(delay)
    return data
def pages(url, delay):
    page=1
    while True:
        data=api(url+("&" if "?" in url else "?")+f"per_page=100&page={page}",delay)
        if not data: break
        yield from data
        if len(data)<100: break
        page+=1
def normalize_name(text):
    text = unicodedata.normalize("NFKD", str(text)).encode("ascii", "ignore").decode("ascii")
    return re.sub(r"\s+", " ", re.sub(r"[^a-z0-9]+", " ", text.casefold())).strip()


def load_skin_id_map():
    """Load exact hero + official skin-name to MLBB Skin ID mappings."""
    path = Path(__file__).resolve().parents[1] / "catalog" / "skin_id_map.json"
    try:
        payload = json.loads(path.read_text(encoding="utf-8"))
        return payload.get("items", {})
    except (OSError, ValueError) as exc:
        print(f"Warning: Skin ID map unavailable: {exc}", file=sys.stderr)
        return {}

def lookup_skin_id(title, artwork, skin_id_map):
    """Resolve only exact catalog identities; never infer IDs from arbitrary ZIP names."""
    if artwork and artwork.get("hero_name") and artwork.get("skin_name"):
        key = normalize_name(artwork["hero_name"]) + "|" + normalize_name(artwork["skin_name"])
        if key in skin_id_map:
            return int(skin_id_map[key])
    base = normalize_name(re.sub(r"\.(zip|unity3d)$", "", title, flags=re.I))
    matches = [int(value) for key, value in skin_id_map.items()
               if re.search(r"(?<![a-z0-9])" + re.escape(key.replace("|", " ")) + r"(?![a-z0-9])", base)]
    return matches[0] if len(matches) == 1 else None


def splash_art_index(delay):
    """Load the community splash-art tree; only exact hero + skin-name matches are used."""
    url="https://api.github.com/repos/Sparkies01/Splash/git/trees/main?recursive=1"
    try:
        tree=api(url,delay)
    except RuntimeError as e:
        print(f"Warning: splash-art index unavailable: {e}",file=sys.stderr)
        return {}
    if tree.get("truncated"):
        print("Warning: splash-art tree was truncated; unmatched images will be omitted.",file=sys.stderr)
    index={}
    for node in tree.get("tree",[]):
        path=node.get("path","")
        if node.get("type")!="blob" or not path.casefold().endswith(".png"):
            continue
        parts=path.split("/")
        if len(parts)!=2:
            continue
        hero=normalize_name(parts[0])
        skin=normalize_name(parts[1].rsplit(".",1)[0])
        if hero and skin:
            index.setdefault(hero,[]).append((skin,parts[0],parts[1],path))
    return index

def match_splash_art(title,index):
    base=normalize_name(re.sub(r"\.(zip|unity3d)$","",title,flags=re.I))
    for hero in sorted(index,key=len,reverse=True):
        if not base.startswith(hero+" "):
            continue
        tail=" "+base[len(hero):].strip()+" "
        matches=[entry for entry in index[hero] if (" "+entry[0]+" ") in tail]
        if not matches:
            return None
        # Prefer the longest complete skin-name match; never guess from rarity alone.
        matches.sort(key=lambda entry:(len(entry[0]),entry[0]),reverse=True)
        skin,hero_display,skin_display,path=matches[0]
        return {"hero_name":hero_display,"skin_name":skin_display.rsplit(".",1)[0],
            "artwork_url":"https://raw.githubusercontent.com/Sparkies01/Splash/main/"+"/".join(quote(part) for part in path.split("/")),
            "artwork_source":"Sparkies01/Splash"}
    return None

def classify(text):
    s=text.casefold()
    if any(x in s for x in SKIP): return None
    for cat, words in TERMS.items():
        if any(w in s for w in words): return cat
    return "unclassified"
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument("--output",default="github_mlbb_catalog.json")
    p.add_argument("--delay",type=float,default=.15)
    p.add_argument("--max-repos",type=int,default=0,help="0 scans all discovered repositories")
    a=p.parse_args(); repos={}
    errors={}
    for owner in OWNERS:
        try:
            for r in pages(f"https://api.github.com/users/{quote(owner)}/repos?type=public&sort=updated",a.delay):
                if not r.get("fork") and not r.get("archived"):
                    repos[r["full_name"].casefold()]=r
        except RuntimeError as e: errors[owner]=str(e)
    for name in EXTRA_REPOS:
        owner, repo=name.split("/",1)
        try:
            r=api(f"https://api.github.com/repos/{quote(owner)}/{quote(repo)}",a.delay)
            repos[r["full_name"].casefold()]=r
        except RuntimeError as e: errors[name]=str(e)
    ordered=sorted(repos.values(),key=lambda r:(r["full_name"].casefold()))
    if a.max_repos: ordered=ordered[:a.max_repos]
    items=[]; repo_summary=[]
    splash_index=splash_art_index(a.delay)
    skin_id_map=load_skin_id_map()
    skin_id_match_count=0
    splash_match_count=0
    for r in ordered:
        full=r["full_name"]
        try:
            tree=api(f"https://api.github.com/repos/{quote(r['owner']['login'])}/{quote(r['name'])}/git/trees/{quote(r['default_branch'],safe='')}?recursive=1",a.delay)
            if tree.get("truncated"): errors[full]="Git tree truncated by GitHub; repository may be incomplete."
            nodes=tree.get("tree",[])
            image_exts=(".png",".jpg",".jpeg",".webp")
            images={}
            for node in nodes:
                path=node.get("path","")
                if node.get("type")=="blob" and path.casefold().endswith(image_exts):
                    stem=re.sub(r"[^a-z0-9]+","",path.rsplit("/",1)[-1].rsplit(".",1)[0].casefold())
                    if stem: images.setdefault(stem,[]).append(path)
            count=0
            for node in nodes:
                path=node.get("path","")
                if node.get("type")!="blob" or not path.casefold().endswith(".zip"): continue
                category=classify(full+" "+path)
                if category is None: continue
                raw=f"https://raw.githubusercontent.com/{full}/{quote(r['default_branch'],safe='')}/{quote(path)}"
                stem=re.sub(r"[^a-z0-9]+","",path.rsplit("/",1)[-1].rsplit(".",1)[0].casefold())
                candidates=images.get(stem,[])
                preview_path=sorted(candidates,key=lambda x:(len(x),x.casefold()))[0] if candidates else None
                item={"repository":full,"title":path.rsplit("/",1)[-1],
                    "path":path,"category":category,"download_url":raw,
                    "repository_url":r["html_url"],"branch":r["default_branch"],
                    "size_bytes":node.get("size"),"sha":node.get("sha"),
                    "updated_at":r.get("updated_at")}
                if category=="hero_skin":
                    artwork=match_splash_art(item["title"],splash_index)
                    if artwork:
                        item.update(artwork)
                        splash_match_count+=1
                    skin_id=lookup_skin_id(item["title"], artwork, skin_id_map)
                    if skin_id is not None:
                        item["skin_id"]=skin_id
                        item["skin_id_source"]="legacy_catalog_portrait_id"
                        skin_id_match_count+=1
                if preview_path:
                    item["preview_url"]=f"https://raw.githubusercontent.com/{full}/{quote(r['default_branch'],safe='')}/{quote(preview_path)}"
                    item["preview_path"]=preview_path
                items.append(item)
                count+=1
            repo_summary.append({"repository":full,"zip_count":count,"status":"scanned",
                "updated_at":r.get("updated_at")})
        except RuntimeError as e:
            errors[full]=str(e); repo_summary.append({"repository":full,"zip_count":0,"status":"error"})
    items.sort(key=lambda x:(x["category"],x["repository"].casefold(),x["path"].casefold()))
    payload={"source":"GitHub public repositories","owners":list(OWNERS),
        "explicit_repositories":list(EXTRA_REPOS),"repositories_discovered":len(ordered),
        "repositories_scanned":len(repo_summary),"archive_count":len(items),
        "categories":{c:sum(i["category"]==c for i in items) for c in
            ("hero_skin","recall","trail","map","radiant_kit","unclassified")},
        "repositories":repo_summary,"errors":errors,
        "preview_count":sum("preview_url" in item for item in items),
        "skin_id_map_entries":len(skin_id_map),"skin_id_match_count":skin_id_match_count,
        "splash_art_source":{"repository":"Sparkies01/Splash","url":"https://github.com/Sparkies01/Splash",
            "description":"Community-maintained MLBB hero and skin splash images; names matched against archive filenames.",
            "matched_archive_count":splash_match_count},
        "items":items}
    output_dir=os.path.dirname(os.path.abspath(a.output))
    os.makedirs(output_dir,exist_ok=True)
    with open(a.output,"w",encoding="utf-8") as f: json.dump(payload,f,ensure_ascii=False,indent=2); f.write("\n")
    print(json.dumps({k:payload[k] for k in ("repositories_discovered","repositories_scanned","archive_count","categories")},indent=2))
    print(f"Saved {len(items)} ZIP entries to {a.output}")
    if not repo_summary: raise SystemExit("No repositories could be scanned.")
if __name__=="__main__": main()
