#!/usr/bin/env python3
"""App Store Connect: inspect or submit a version. Usage: asc_submit.py inspect|submit VERSION BUNDLE_ID"""
import os, sys, time, json
import jwt, requests

mode, version, bundle = sys.argv[1:4]
key = os.environ["ASC_PRIVATE_KEY"]
kid, iss = os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"]
BASE = "https://api.appstoreconnect.apple.com"

def tok():
    return jwt.encode({"iss": iss, "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"},
                      key, algorithm="ES256", headers={"kid": kid})

def call(method, path, body=None, params=None):
    r = requests.request(method, BASE + path, params=params, json=body,
                         headers={"Authorization": "Bearer " + tok()}, timeout=60)
    if r.status_code >= 400:
        print("HTTP", r.status_code, method, path, r.text[:1500])
        sys.exit(1)
    return r.json() if r.text else {}

app = call("GET", "/v1/apps", params={"filter[bundleId]": bundle})["data"][0]
app_id = app["id"]
print("app", app_id, app["attributes"]["name"])

vers = call("GET", f"/v1/apps/{app_id}/appStoreVersions", params={"limit": 10})["data"]
for v in vers:
    a = v["attributes"]
    print("version", v["id"], a["versionString"], a["appStoreState"])
builds = call("GET", "/v1/builds", params={"filter[app]": app_id, "sort": "-uploadedDate", "limit": 5})["data"]
for b in builds:
    a = b["attributes"]
    print("build", b["id"], a["version"], a["processingState"], a["uploadedDate"], "expired" if a.get("expired") else "")
subs = call("GET", f"/v1/apps/{app_id}/reviewSubmissions", params={"limit": 5})["data"]
for s in subs:
    print("reviewSubmission", s["id"], s["attributes"]["state"])

if mode == "whatsnew":
    ver = next((v for v in vers if v["attributes"]["versionString"] == version), None)
    if ver is None:
        print("version not found", version); sys.exit(3)
    notes = {"ja": "シェリーメソッド診断（骨格・ベースカラー）を追加しました。お気に入りコーデの保存、メルカリ出品文の自動作成にも対応し、文字が見切れる表示も直しました。",
             "en": "Added the Cherie Method diagnosis (body type and personal color), favorite outfits, and automatic Mercari listing drafts. Also fixed clipped text."}
    locs = call("GET", f"/v1/appStoreVersions/{ver['id']}/appStoreVersionLocalizations")["data"]
    for l in locs:
        txt = notes["ja"] if l["attributes"]["locale"].startswith("ja") else notes["en"]
        print("locale", l["attributes"]["locale"], "current whatsNew:", (l["attributes"].get("whatsNew") or "")[:60])
        if l["attributes"].get("whatsNew") != txt:
            call("PATCH", f"/v1/appStoreVersionLocalizations/{l['id']}", {"data": {"type": "appStoreVersionLocalizations",
                "id": l["id"], "attributes": {"whatsNew": txt}}})
            print("updated whatsNew", l["attributes"]["locale"])
    sys.exit(0)

if mode == "testflight":
    # Add newest VALID build of this version to every internal beta group.
    good = None
    for b in builds:
        if b["attributes"]["processingState"] != "VALID" or b["attributes"].get("expired"):
            continue
        pre = call("GET", f"/v1/builds/{b['id']}/preReleaseVersion")["data"]["attributes"]["version"]
        if pre == version:
            good = b; break
    if not good:
        print("no VALID build for", version); sys.exit(3)
    print("build", good["id"], good["attributes"]["version"])
    groups = call("GET", f"/v1/apps/{app_id}/betaGroups", params={"limit": 50})["data"]
    for g in groups:
        a = g["attributes"]
        print("betaGroup", g["id"], a.get("name"), "internal:", a.get("isInternalGroup"))
        if a.get("isInternalGroup"):
            r = call("POST", f"/v1/betaGroups/{g['id']}/relationships/builds",
                     {"data": [{"type": "builds", "id": good["id"]}]})
            print("added build to internal group", a.get("name"), "ok" if r is not None else "FAILED")
    sys.exit(0)

if mode != "submit":
    sys.exit(0)

ver = next((v for v in vers if v["attributes"]["versionString"] == version), None)
if ver is None:
    ver = call("POST", "/v1/appStoreVersions", {"data": {"type": "appStoreVersions",
        "attributes": {"platform": "IOS", "versionString": version, "releaseType": "AFTER_APPROVAL"},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]
    print("created version", ver["id"])
vid = ver["id"]
state = ver["attributes"]["appStoreState"]
if state not in ("PREPARE_FOR_SUBMISSION", "DEVELOPER_REJECTED", "REJECTED", "METADATA_REJECTED", "INVALID_BINARY"):
    print("version state", state, "- not submittable, stopping"); sys.exit(2)

# newest VALID build whose train matches the version
good = None
for b in builds:
    if b["attributes"]["processingState"] != "VALID" or b["attributes"].get("expired"):
        continue
    pre = call("GET", f"/v1/builds/{b['id']}/preReleaseVersion")["data"]["attributes"]["version"]
    if pre == version:
        good = b; break
if not good:
    print("no VALID build for", version, "yet"); sys.exit(3)
print("using build", good["id"], good["attributes"]["version"])
call("PATCH", f"/v1/appStoreVersions/{vid}/relationships/build", {"data": {"type": "builds", "id": good["id"]}})

# encryption: declare exempt if the build asks
if good["attributes"].get("usesNonExemptEncryption") is None:
    call("PATCH", f"/v1/builds/{good['id']}", {"data": {"type": "builds", "id": good["id"],
        "attributes": {"usesNonExemptEncryption": False}}})

# make sure each locale has What's New
locs = call("GET", f"/v1/appStoreVersions/{vid}/appStoreVersionLocalizations")["data"]
notes = {"ja": "シェリーメソッド診断（骨格・ベースカラー）を追加しました。お気に入りコーデの保存、メルカリ出品文の自動作成にも対応し、文字が見切れる表示も直しました。",
         "en": "Added the Cherie Method diagnosis (body type and personal color), favorite outfits, and automatic Mercari listing drafts. Also fixed clipped text."}
for l in locs:
    if not l["attributes"].get("whatsNew"):
        txt = notes["ja"] if l["attributes"]["locale"].startswith("ja") else notes["en"]
        call("PATCH", f"/v1/appStoreVersionLocalizations/{l['id']}", {"data": {"type": "appStoreVersionLocalizations",
            "id": l["id"], "attributes": {"whatsNew": txt}}})
        print("set whatsNew", l["attributes"]["locale"])

open_sub = next((s for s in subs if s["attributes"]["state"] == "READY_FOR_REVIEW"), None)
if open_sub:
    sid = open_sub["id"]
else:
    sid = call("POST", "/v1/reviewSubmissions", {"data": {"type": "reviewSubmissions",
        "attributes": {"platform": "IOS"},
        "relationships": {"app": {"data": {"type": "apps", "id": app_id}}}}})["data"]["id"]
call("POST", "/v1/reviewSubmissionItems", {"data": {"type": "reviewSubmissionItems",
    "relationships": {"reviewSubmission": {"data": {"type": "reviewSubmissions", "id": sid}},
                      "appStoreVersion": {"data": {"type": "appStoreVersions", "id": vid}}}}})
call("PATCH", f"/v1/reviewSubmissions/{sid}", {"data": {"type": "reviewSubmissions", "id": sid,
    "attributes": {"submitted": True}}})
final = call("GET", f"/v1/reviewSubmissions/{sid}")["data"]["attributes"]["state"]
print("SUBMITTED state:", final)
