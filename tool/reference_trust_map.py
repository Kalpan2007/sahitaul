# Reference implementation of the SahiTaul Trust Map rules (PRD section 9).
# Run: python3 tool/reference_trust_map.py -> regenerates the trust map fixtures.
import json, math

def distance_m(lat1, lng1, lat2, lng2):
    r = 6371000.0
    p1, p2 = math.radians(lat1), math.radians(lat2)
    dp, dl = p2 - p1, math.radians(lng2 - lng1)
    a = math.sin(dp/2)**2 + math.cos(p1)*math.cos(p2)*math.sin(dl/2)**2
    return 2*r*math.asin(math.sqrt(a))

def eligibility(user_lat, user_lng, accuracy_m, shop_lat, shop_lng, counted_today, submitted_today):
    if accuracy_m > 50: return {"eligible": False, "reason": "GPS_NOT_ACCURATE"}
    d = distance_m(user_lat, user_lng, shop_lat, shop_lng)
    if d > 100: return {"eligible": False, "reason": "TOO_FAR_FROM_SHOP", "distanceM": round(d, 1)}
    if submitted_today >= 20: return {"eligible": False, "reason": "DAILY_LIMIT"}
    if counted_today: return {"eligible": True, "counted": False, "reason": "ALREADY_COUNTED_TODAY", "distanceM": round(d, 1)}
    return {"eligible": True, "counted": True, "reason": None, "distanceM": round(d, 1)}

def trust_label(distinct_users, green, yellow, red, red_users):
    total = green + yellow + red
    decided = green + red
    if distinct_users < 5: label = "NOT_ENOUGH"
    elif red_users >= 3 and decided > 0 and red / decided >= 0.3: label = "DIFFERENCES"
    elif green >= 5 and decided > 0 and green / decided >= 0.9 and red_users <= 1: label = "PASSING"
    else: label = "MIXED"
    return {"label": label, "passedText": f"{green} of {total} checks passed"}

lc = []
def L(name, u, g, y, r, ru): lc.append({"name": name, "input": {"distinctUsers": u, "green": g, "yellow": y, "red": r, "redUsers": ru}, "expected": trust_label(u, g, y, r, ru)})
L("no checks", 0, 0, 0, 0, 0)
L("4 users, all green", 4, 4, 0, 0, 0)
L("5 users, all green", 5, 5, 0, 0, 0)
L("one red user among many greens", 12, 19, 2, 1, 1)
L("two red users", 10, 18, 0, 2, 2)
L("3 red users, 30% red", 8, 7, 0, 3, 3)
L("3 red users, under 30% red", 15, 20, 0, 3, 3)
L("only yellows", 6, 0, 6, 0, 0)
L("4 greens and many yellows", 9, 4, 5, 0, 0)
L("exactly 90% green, one red user", 10, 9, 0, 1, 1)
L("one person, many reds", 6, 5, 0, 4, 1)
json.dump(lc, open("test/fixtures/trust_label_cases.json", "w"), indent=2, ensure_ascii=False)

shop = (21.2380, 72.8890)
ec = []
def E(name, ulat, ulng, acc, counted, sub):
    ec.append({"name": name, "input": {"userLat": ulat, "userLng": ulng, "accuracyM": acc, "shopLat": shop[0], "shopLng": shop[1], "countedToday": counted, "submittedToday": sub},
               "expected": eligibility(ulat, ulng, acc, shop[0], shop[1], counted, sub)})
E("at the shop", 21.2380, 72.8890, 10, False, 0)
E("about 56 m away", 21.2385, 72.8890, 15, False, 0)
E("about 111 m away", 21.2390, 72.8890, 10, False, 0)
E("GPS accuracy 80 m", 21.2380, 72.8890, 80, False, 0)
E("already counted today", 21.2380, 72.8890, 10, True, 3)
E("20 submissions today", 21.2380, 72.8890, 10, False, 20)
json.dump(ec, open("test/fixtures/map_eligibility_cases.json", "w"), indent=2)
for c in lc + ec: print(c["name"], c["expected"])
