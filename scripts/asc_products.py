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


# ---------- создание (MODE=create) ----------
def rel(kind, ident):
    return {"data": {"type": kind, "id": ident}}


def pages(path):
    out, inc = [], []
    while path:
        r = call("GET", path)
        if not r:
            break
        out += r["data"]; inc += r.get("included", [])
        nxt = r.get("links", {}).get("next")
        path = nxt.replace(BASE, "") if nxt else None
    return out, inc


def find_point(points, price):
    for p in points:
        try:
            if abs(float(p["attributes"]["customerPrice"]) - price) < 0.005:
                return p["id"]
        except (KeyError, ValueError):
            pass
    return None


SUBS = [
    dict(pid="com.douceur.app.pro.monthly", ref="Pro Monthly", period="ONE_MONTH", usd=1.99, rub=199, trial=False,
         loc={"ru": ("Pro на месяц", "Все возможности Douceur Pro на месяц"),
              "en-US": ("Pro Monthly", "All Douceur Pro features for a month")}),
    dict(pid="com.douceur.app.pro.yearly", ref="Pro Yearly", period="ONE_YEAR", usd=12.99, rub=1490, trial=True,
         loc={"ru": ("Pro на год", "Все возможности Douceur Pro на год"),
              "en-US": ("Pro Yearly", "All Douceur Pro features for a year")}),
]
LIFE = dict(pid="com.douceur.app.pro.lifetime", ref="Pro Lifetime", usd=49.99, rub=3990,
            loc={"ru": ("Pro навсегда", "Все возможности Douceur Pro навсегда"),
                 "en-US": ("Pro Lifetime", "All Douceur Pro features, forever")})


def create(app):
    territories = [t["id"] for t in pages("/v1/territories?limit=200")[0]]
    print("territories:", len(territories), "RUS" in territories)
    terr_rel = {"data": [{"type": "territories", "id": t} for t in territories]}

    # группа подписок
    groups, included = pages(f"/v1/apps/{app}/subscriptionGroups?include=subscriptions&limit=50")
    group = next((g["id"] for g in groups if g["attributes"]["referenceName"] == "Douceur Pro"), None)
    if not group:
        r = call("POST", "/v1/subscriptionGroups", {"data": {"type": "subscriptionGroups",
                 "attributes": {"referenceName": "Douceur Pro"}, "relationships": {"app": rel("apps", app)}}})
        if not r:
            return
        group = r["data"]["id"]
        print("group created")
        for locale in ("ru", "en-US"):
            ok = call("POST", "/v1/subscriptionGroupLocalizations", {"data": {"type": "subscriptionGroupLocalizations",
                      "attributes": {"name": "Douceur Pro", "locale": locale},
                      "relationships": {"subscriptionGroup": rel("subscriptionGroups", group)}}})
            print("  group localization", locale, bool(ok))
    existing = {s["attributes"]["productId"]: s["id"] for s in included if s["type"] == "subscriptions"}

    for level, s in enumerate(SUBS, start=1):
        sid = existing.get(s["pid"])
        if not sid:
            r = call("POST", "/v1/subscriptions", {"data": {"type": "subscriptions",
                     "attributes": {"name": s["ref"], "productId": s["pid"], "familySharable": False,
                                    "subscriptionPeriod": s["period"], "groupLevel": level},
                     "relationships": {"group": rel("subscriptionGroups", group)}}})
            if not r:
                continue
            sid = r["data"]["id"]
            print("subscription created:", s["pid"])
            for locale, (name, desc) in s["loc"].items():
                ok = call("POST", "/v1/subscriptionLocalizations", {"data": {"type": "subscriptionLocalizations",
                          "attributes": {"name": name, "description": desc, "locale": locale},
                          "relationships": {"subscription": rel("subscriptions", sid)}}})
                print("  localization", locale, bool(ok))
        # доступность
        ok = call("POST", "/v1/subscriptionAvailabilities", {"data": {"type": "subscriptionAvailabilities",
                  "attributes": {"availableInNewTerritories": True},
                  "relationships": {"subscription": rel("subscriptions", sid), "availableTerritories": terr_rel}}})
        print("  availability", s["pid"], bool(ok))
        # цены: США как основа, остальные страны по таблице Apple, Россия отдельно
        have = call("GET", f"/v1/subscriptions/{sid}/prices?limit=1")
        if have and have["data"]:
            print("  prices already set", s["pid"])
        else:
            usa, _ = pages(f"/v1/subscriptions/{sid}/pricePoints?filter[territory]=USA&limit=200")
            base = find_point(usa, s["usd"])
            print("  USA point", s["usd"], bool(base))
            chosen = {}
            if base:
                chosen["USA"] = base
                eq, _ = pages(f"/v1/subscriptionPricePoints/{base}/equalizations?include=territory&limit=200")
                for p in eq:
                    t = p.get("relationships", {}).get("territory", {}).get("data", {}).get("id")
                    if t:
                        chosen[t] = p["id"]
            rus, _ = pages(f"/v1/subscriptions/{sid}/pricePoints?filter[territory]=RUS&limit=200")
            rp = find_point(rus, s["rub"])
            print("  RUS point", s["rub"], bool(rp), "of", len(rus))
            if rp:
                chosen["RUS"] = rp
            done = 0
            for t, pp in chosen.items():
                ok = call("POST", "/v1/subscriptionPrices", {"data": {"type": "subscriptionPrices",
                          "attributes": {"preserveCurrentPrice": False},
                          "relationships": {"subscription": rel("subscriptions", sid),
                                            "subscriptionPricePoint": rel("subscriptionPricePoints", pp),
                                            "territory": rel("territories", t)}}})
                done += bool(ok)
                if not ok and done == 0 and t != "USA":
                    break
            print("  prices set:", done, "of", len(chosen))
        if s["trial"]:
            offers = call("GET", f"/v1/subscriptions/{sid}/introductoryOffers?limit=1")
            if offers and offers["data"]:
                print("  trial already set")
            else:
                ok = call("POST", "/v1/subscriptionIntroductoryOffers", {"data": {"type": "subscriptionIntroductoryOffers",
                          "attributes": {"duration": "ONE_WEEK", "offerMode": "FREE_TRIAL", "numberOfPeriods": 1},
                          "relationships": {"subscription": rel("subscriptions", sid)}}})
                print("  7-day trial for all territories", bool(ok))
                if not ok:
                    n = 0
                    for t in territories:
                        n += bool(call("POST", "/v1/subscriptionIntroductoryOffers", {"data": {
                            "type": "subscriptionIntroductoryOffers",
                            "attributes": {"duration": "ONE_WEEK", "offerMode": "FREE_TRIAL", "numberOfPeriods": 1},
                            "relationships": {"subscription": rel("subscriptions", sid), "territory": rel("territories", t)}}}))
                        if n == 0 and t != territories[0]:
                            break
                    print("  7-day trial per territory:", n)

    # покупка «навсегда»
    iaps, _ = pages(f"/v1/apps/{app}/inAppPurchasesV2?limit=50")
    iid = next((i["id"] for i in iaps if i["attributes"]["productId"] == LIFE["pid"]), None)
    if not iid:
        r = call("POST", "/v2/inAppPurchases", {"data": {"type": "inAppPurchases",
                 "attributes": {"name": LIFE["ref"], "productId": LIFE["pid"], "inAppPurchaseType": "NON_CONSUMABLE",
                                "familySharable": False},
                 "relationships": {"app": rel("apps", app)}}})
        if not r:
            return
        iid = r["data"]["id"]
        print("lifetime purchase created")
        for locale, (name, desc) in LIFE["loc"].items():
            ok = call("POST", "/v1/inAppPurchaseLocalizations", {"data": {"type": "inAppPurchaseLocalizations",
                      "attributes": {"name": name, "description": desc, "locale": locale},
                      "relationships": {"inAppPurchaseV2": rel("inAppPurchases", iid)}}})
            print("  localization", locale, bool(ok))
    ok = call("POST", "/v1/inAppPurchaseAvailabilities", {"data": {"type": "inAppPurchaseAvailabilities",
              "attributes": {"availableInNewTerritories": True},
              "relationships": {"inAppPurchase": rel("inAppPurchases", iid), "availableTerritories": terr_rel}}})
    print("  availability lifetime", bool(ok))
    usa, _ = pages(f"/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=USA&limit=200")
    rus, _ = pages(f"/v2/inAppPurchases/{iid}/pricePoints?filter[territory]=RUS&limit=200")
    base, rp = find_point(usa, LIFE["usd"]), find_point(rus, LIFE["rub"])
    print("  USA point", bool(base), "RUS point", bool(rp), "of", len(rus))
    if base:
        manual = [("p1", base)] + ([("p2", rp)] if rp else [])
        ok = call("POST", "/v1/inAppPurchasePriceSchedules", {
            "data": {"type": "inAppPurchasePriceSchedules", "relationships": {
                "inAppPurchase": rel("inAppPurchases", iid), "baseTerritory": rel("territories", "USA"),
                "manualPrices": {"data": [{"type": "inAppPurchasePrices", "id": "${%s}" % k} for k, _ in manual]}}},
            "included": [{"type": "inAppPurchasePrices", "id": "${%s}" % k, "attributes": {"startDate": None},
                          "relationships": {"inAppPurchaseV2": rel("inAppPurchases", iid),
                                            "inAppPurchasePricePoint": rel("inAppPurchasePricePoints", pp)}}
                         for k, pp in manual]})
        print("  lifetime price schedule", bool(ok))


if MODE == "create" and app:
    create(app)
    print("--- after ---")
    listing()


# ---------- снимок для проверки (MODE=screenshot) ----------
def upload(kind, relation, rel_type, ident, path):
    import hashlib
    data = open(path, "rb").read()
    r = call("POST", f"/v1/{kind}", {"data": {"type": kind,
             "attributes": {"fileName": "pro.png", "fileSize": len(data)},
             "relationships": {relation: rel(rel_type, ident)}}})
    if not r:
        return False
    shot = r["data"]["id"]
    for op in r["data"]["attributes"]["uploadOperations"]:
        chunk = data[op["offset"]:op["offset"] + op["length"]]
        put = requests.request(op["method"], op["url"], data=chunk,
                               headers={h["name"]: h["value"] for h in op["requestHeaders"]}, timeout=120)
        if put.status_code >= 300:
            print("upload failed", put.status_code); return False
    done = call("PATCH", f"/v1/{kind}/{shot}", {"data": {"type": kind, "id": shot,
                "attributes": {"uploaded": True, "sourceFileChecksum": hashlib.md5(data).hexdigest()}}})
    return bool(done)


def screenshots(app):
    path = os.path.join(os.path.dirname(__file__), "asc_review.png")
    _, included = pages(f"/v1/apps/{app}/subscriptionGroups?include=subscriptions&limit=50")
    for s in included:
        if s["type"] == "subscriptions":
            print("screenshot", s["attributes"]["productId"],
                  upload("subscriptionAppStoreReviewScreenshots", "subscription", "subscriptions", s["id"], path))
    iaps, _ = pages(f"/v1/apps/{app}/inAppPurchasesV2?limit=50")
    for i in iaps:
        print("screenshot", i["attributes"]["productId"],
              upload("inAppPurchaseAppStoreReviewScreenshots", "inAppPurchaseV2", "inAppPurchases", i["id"], path))


if MODE == "screenshot" and app:
    screenshots(app)
    time.sleep(40)
    print("--- after ---")
    listing()
