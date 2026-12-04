#!/usr/bin/env python3
"""Download live App Store screenshots + icon info for a bundle id. Usage: asc_shots.py BUNDLE_ID OUTDIR"""
import os, sys, time, jwt, requests
bundle, out = sys.argv[1:3]
os.makedirs(out, exist_ok=True)
key, kid, iss = os.environ["ASC_PRIVATE_KEY"], os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"]
B = "https://api.appstoreconnect.apple.com"
def get(path, params=None):
    t = jwt.encode({"iss": iss, "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"}, key, algorithm="ES256", headers={"kid": kid})
    r = requests.get(B + path, params=params, headers={"Authorization": "Bearer " + t}, timeout=60)
    if r.status_code >= 400:
        print("HTTP", r.status_code, path, r.text[:600]); return None
    return r.json()
apps = get("/v1/apps", {"filter[bundleId]": bundle})
if not apps or not apps["data"]:
    print("app not found for", bundle); sys.exit(1)
app = apps["data"][0]; print("app", app["id"], app["attributes"]["name"])
vers = get(f"/v1/apps/{app['id']}/appStoreVersions", {"limit": 10})["data"]
for v in vers: print("version", v["attributes"]["versionString"], v["attributes"]["appStoreState"], v["id"])
for v in vers[:2]:
    vs = v["attributes"]["versionString"]
    locs = get(f"/v1/appStoreVersions/{v['id']}/appStoreVersionLocalizations")["data"]
    for l in locs:
        loc = l["attributes"]["locale"]
        sets = get(f"/v1/appStoreVersionLocalizations/{l['id']}/appScreenshotSets")["data"]
        for s in sets:
            dt = s["attributes"]["screenshotDisplayType"]
            shots = get(f"/v1/appScreenshotSets/{s['id']}/appScreenshots", {"limit": 20})["data"]
            for i, sh in enumerate(shots):
                a = sh["attributes"]; tpl = (a.get("imageAsset") or {}).get("templateUrl")
                print("shot", vs, loc, dt, i, a.get("fileName"), a.get("assetDeliveryState", {}).get("state") if a.get("assetDeliveryState") else "")
                if not tpl: continue
                w, h = a["imageAsset"]["width"], a["imageAsset"]["height"]
                url = tpl.replace("{w}", str(w)).replace("{h}", str(h)).replace("{f}", "png")
                r = requests.get(url, timeout=60)
                if r.ok:
                    open(f"{out}/{vs}_{loc}_{dt}_{i:02d}.png", "wb").write(r.content)
                else:
                    print("download failed", r.status_code, url[:100])
    # text metadata
    for l in locs:
        a = l["attributes"]
        open(f"{out}/{vs}_{l['attributes']['locale']}_meta.txt", "w").write(
            f"promo: {a.get('promotionalText')}\nwhatsNew: {a.get('whatsNew')}\ndescription: {a.get('description')}\nkeywords: {a.get('keywords')}\n")
