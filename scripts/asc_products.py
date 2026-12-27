"""Продукты Douceur Pro в App Store Connect. MODE=list только читает."""
import os, time, json, jwt, requests

BASE = "https://api.appstoreconnect.apple.com"
BUNDLE = "com.douceur.app"
MODE = open(os.path.join(os.path.dirname(__file__), "asc_mode.txt")).read().strip()


def token():
    now = int(time.time())
    return jwt.encode({"iss": os.environ["ASC_ISSUER_ID"], "iat": now, "exp": now + 900, "aud": "appstoreconnect-v1"},
                      os.environ["ASC_PRIVATE_KEY"].strip() + "\n", algorithm="ES256",
                      headers={"kid": os.environ["ASC_KEY_ID"]})


def call(method, path, body=None, ok=(200, 201, 204)):
    r = requests.request(method, BASE + path, headers={"Authorization": "Bearer " + token()}, json=body, timeout=60)
    if r.status_code not in ok:
        errs = [(e.get("code"), e.get("detail")) for e in r.json().get("errors", [])] if r.text else r.status_code
        print("FAILED", method, path.split("?")[0], r.status_code, errs)
        return None
    return r.json() if r.text else {}


def listing():
    apps = call("GET", f"/v1/apps?filter[bundleId]={BUNDLE}")
    if not apps or not apps["data"]:
        print("app not found"); return None
    app = apps["data"][0]["id"]
    print("app found, name:", apps["data"][0]["attributes"]["name"])
    groups = call("GET", f"/v1/apps/{app}/subscriptionGroups?include=subscriptions&limit=50") or {"data": []}
    print("subscription groups:", [g["attributes"]["referenceName"] for g in groups["data"]])
    for s in groups.get("included", []):
        a = s["attributes"]
        print("  subscription:", a["productId"], a["state"], a.get("subscriptionPeriod"))
    iaps = call("GET", f"/v1/apps/{app}/inAppPurchasesV2?limit=50") or {"data": []}
    for i in iaps["data"]:
        a = i["attributes"]
        print("  in-app purchase:", a["productId"], a["state"], a["inAppPurchaseType"])
    if not iaps["data"]:
        print("in-app purchases: none")
    return app


app = listing()
