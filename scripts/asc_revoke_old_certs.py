#!/usr/bin/env python3
"""Prune old signing certificates so CI archive can create a fresh one.

Ephemeral CI runners create a new certificate on every archive; the team
eventually hits Apple's certificate cap and archive fails with
"Choose a certificate to revoke" (observed 2026-12-26, run 51944504350).
This keeps the newest KEEP certificates per type and revokes the rest.
Released apps are unaffected; provisioning profiles are recreated by
-allowProvisioningUpdates on the next archive.
"""
import os, sys, time
import jwt, requests

KEEP = 2
key = os.environ["ASC_PRIVATE_KEY"]
kid, iss = os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"]
BASE = "https://api.appstoreconnect.apple.com"


def tok():
    return jwt.encode(
        {"iss": iss, "exp": int(time.time()) + 900, "aud": "appstoreconnect-v1"},
        key, algorithm="ES256", headers={"kid": kid},
    )


def call(method, path, params=None):
    r = requests.request(
        method, BASE + path, params=params,
        headers={"Authorization": "Bearer " + tok()}, timeout=60,
    )
    if r.status_code >= 400:
        print("HTTP", r.status_code, method, path, r.text[:800])
        return None
    return r.json() if r.text else {}


certs = call("GET", "/v1/certificates", params={"limit": 200})
if certs is None:
    print("could not list certificates; continuing without pruning")
    sys.exit(0)

by_type = {}
for c in certs["data"]:
    a = c["attributes"]
    by_type.setdefault(a["certificateType"], []).append(c)

for ctype, group in by_type.items():
    group.sort(key=lambda c: c["attributes"].get("expirationDate", ""), reverse=True)
    print(ctype, len(group))
    for c in group[KEEP:]:
        a = c["attributes"]
        print("revoking", ctype, c["id"], a.get("name"), "expires", a.get("expirationDate"))
        call("DELETE", f"/v1/certificates/{c['id']}")
print("done")
