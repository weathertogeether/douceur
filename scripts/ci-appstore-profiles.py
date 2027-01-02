#!/usr/bin/env python3
"""Готовит профили App Store для приложения и виджета через App Store Connect API
и кладёт их туда, где их ищет Xcode. Ключ берётся из переменных окружения CI."""
import base64, json, os, sys, time, urllib.request, urllib.error, urllib.parse
import jwt

KEY_ID, ISSUER = os.environ["ASC_KEY_ID"], os.environ["ASC_ISSUER_ID"]
KEY = open(os.path.expanduser(f"~/.appstoreconnect/private_keys/AuthKey_{KEY_ID}.p8")).read()
TARGETS = {"com.douceur.app": "Douceur CI AppStore", "com.douceur.app.widget": "Douceur CI Widget AppStore"}
API = "https://api.appstoreconnect.apple.com/v1"

def token():
    now = int(time.time())
    return jwt.encode({"iss": ISSUER, "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      KEY, algorithm="ES256", headers={"kid": KEY_ID})

def call(method, path, body=None):
    req = urllib.request.Request(API + path, method=method,
                                 data=json.dumps(body).encode() if body else None,
                                 headers={"Authorization": "Bearer " + token(), "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            raw = r.read()
            return json.loads(raw) if raw else {}
    except urllib.error.HTTPError as e:
        detail = e.read().decode()[:600]
        sys.exit(f"ERR App Store Connect API {method} {path.split('?')[0]}: {e.code} {detail}")

certs = [c["id"] for c in call("GET", "/certificates?limit=200")["data"]
         if c["attributes"]["certificateType"] in ("DISTRIBUTION", "IOS_DISTRIBUTION")]
if not certs: sys.exit("ERR нет сертификата распространения в аккаунте")
bundles = {b["attributes"]["identifier"]: b["id"] for b in call("GET", "/bundleIds?limit=200")["data"]}
dirs = [os.path.expanduser("~/Library/MobileDevice/Provisioning Profiles"),
        os.path.expanduser("~/Library/Developer/Xcode/UserData/Provisioning Profiles")]
for d in dirs: os.makedirs(d, exist_ok=True)

for ident, name in TARGETS.items():
    if ident not in bundles: sys.exit(f"ERR нет идентификатора {ident}")
    found = call("GET", "/profiles?limit=200&filter%5Bname%5D=" + urllib.parse.quote(name))["data"]
    profile = next((p for p in found if p["attributes"]["name"] == name and p["attributes"]["profileState"] == "ACTIVE"), None)
    for p in found:
        if p["attributes"]["name"] == name and p is not profile: call("DELETE", "/profiles/" + p["id"])
    if profile is None:
        profile = call("POST", "/profiles", {"data": {"type": "profiles",
            "attributes": {"name": name, "profileType": "IOS_APP_STORE"},
            "relationships": {"bundleId": {"data": {"type": "bundleIds", "id": bundles[ident]}},
                              "certificates": {"data": [{"type": "certificates", "id": c} for c in certs]}}}})["data"]
        print("создан профиль", name)
    else:
        print("найден профиль", name)
    content = base64.b64decode(profile["attributes"]["profileContent"])
    for d in dirs:
        open(os.path.join(d, profile["attributes"]["uuid"] + ".mobileprovision"), "wb").write(content)
