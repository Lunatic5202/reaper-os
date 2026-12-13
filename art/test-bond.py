"""The reaper's bond with you (quickshell/bond.js) and what the hill keeps of it
(Scene.qml's keepsakes), without a desktop: days counted once, hours once a
day, the three stages, the once-a-day greeting, a bad file read as nothing,
and the right number of candles and flowers drawn in this computer's order.

    QSG_RENDER_LOOP=basic xvfb-run -a python3 art/test-bond.py
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

pkg = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop"
js = pkg / "quickshell/bond.js"
meta = json.loads((pkg / "scene/scene.json").read_text())
qml = f'''
import QtQuick
import "{js.as_uri()}" as B
import "{(pkg / 'quickshell').as_uri()}"
Item {{
    function at(y, m, d, h) {{ return new Date(y, m - 1, d, h, 5) }}
    property var b0: B.fresh(at(2026, 12, 13, 9))
    property var b1: B.visit(b0, at(2026, 12, 13, 9))
    property var b2: B.visit(b1, at(2026, 12, 13, 21))
    property var b3: B.visit(b2, at(2026, 12, 14, 21))
    property var b4: B.visit(b3, at(2026, 12, 14, 21))
    property var old: Object.assign({{}}, b4, {{ days: 30 }})
    property var out: ({{
        first: b0.first, days0: b0.days, seedOk: b0.seed >= 0 && b0.seed < 1000,
        sameHour: b1.hours[9], newHour: b2.hours[21], days2: b2.days,
        nextDay: b3.days, last: b3.last, hours3: b3.hours[21], again: b4.hours[21], days4: b4.days,
        untouched: b0.hours[9],
        stages: [1, 6, 7, 29, 30, 400].map(B.stage),
        greetNew: B.greets(b4, at(2026, 12, 14, 9)),
        greetOld: B.greets(old, at(2026, 12, 14, 9)),
        greetTwice: B.greets(Object.assign({{}}, old, {{ greeted: "2026-12-14" }}), at(2026, 12, 14, 18)),
        readBack: B.read(JSON.stringify(b4)),
        readBad: [B.read("<html>"), B.read("{{}}"), B.read('{{"first": "yesterday"}}')],
        readOdd: B.read('{{"first": "2026-01-02", "days": -4, "hours": [3, "x"], "candles": 2.7}}'),
        flowers: [B.flowers({{ days: 2 }}, 9), B.flowers({{ days: 31 }}, 9), B.flowers({{ days: 31 }}, 20)],
        candles: B.candles({{ candles: 40 }}, 16),
        words: [1, 5, 59, 90, 900].map(B.known),
        standing: [3, 10, 31].map(B.standing),
        slots: [0, 1, 2, 3, 4, 5].map(i => B.slot(i, 6, 3)),
        stopNew: B.usualStop(b4),
        met: [B.years({{ first: "2025-12-13" }}, at(2026, 12, 13, 9)), B.years({{ first: "2023-12-13" }}, at(2026, 12, 13, 9)),
              B.years({{ first: "2026-12-13" }}, at(2026, 12, 13, 9)), B.years({{ first: "2025-12-14" }}, at(2026, 12, 13, 9)),
              B.years({{ first: "2024-02-29" }}, at(2027, 2, 28, 9)), B.years({{ first: "2024-02-29" }}, at(2028, 2, 28, 9)),
              B.years({{ first: "2024-02-29" }}, at(2028, 2, 29, 9)), B.years(null, at(2026, 1, 1, 9))],
        occasion: [B.occasion({{ first: "2025-12-13" }}, at(2026, 12, 13, 9)), B.occasion({{ first: "2023-12-13" }}, at(2026, 12, 13, 9)),
                   B.occasion({{ first: "2025-12-12" }}, at(2026, 12, 13, 9))],
        lit: (() => {{ let b = B.lit(b4, at(2026, 12, 14, 10)); const r = [b.candles, b.candlesToday, B.streak(b)]
                      b = B.lit(B.lit(b, at(2026, 12, 14, 11)), at(2026, 12, 14, 12)); r.push(b.candlesToday, B.streak(b))
                      b = B.lit(b, at(2026, 12, 15, 9)); r.push(b.candles, b.candlesToday, B.streak(b))
                      return r.concat([B.read(JSON.stringify(b)).candlesToday, B.read('{{"first": "2026-01-02", "candleDay": "x"}}').candleDay]) }})(),
        greetYear: B.greets(Object.assign({{}}, b4, {{ first: "2025-12-14", days: 3 }}), at(2026, 12, 14, 9)),
        owl: (() => {{ const b = B.fresh(at(2026, 12, 1, 9)); b.days = 10
                      for (const h of [10, 11, 14, 22, 23, 0]) b.hours[h] = 8
                      b.hours[1] = 2; b.hours[6] = 1
                      return [B.usualStop(b), B.late(b, 1), B.late(b, 23), B.late(b, 0), B.late(b, 15),
                              B.early(b, 6), B.early(b, 10), B.early(b, 13)] }})(),
        lark: (() => {{ const b = B.fresh(at(2026, 12, 1, 9)); b.days = 10
                       for (const h of [7, 8, 9, 17, 18, 19]) b.hours[h] = 9
                       return [B.usualStop(b), B.late(b, 21), B.late(b, 19), B.late(b, 3)] }})(),
        slots16: Array.from({{ length: 16 }}, (_, i) => B.slot(i, 16, 7)).sort((a, c) => a - c)
    }})
    Scene {{
        id: scene
        width: 1920; height: 1080
        running: false
        dir: "{pkg / 'scene'}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(meta)}
        candles: 5; flowers: 40; keepsakeSeed: 11; lantern: true
    }}
    Scene {{
        id: other
        width: 1920; height: 1080
        running: false
        dir: "{pkg / 'scene'}"; companionDir: "{pkg / 'companion'}"
        meta: {json.dumps(meta)}
        candles: 5; keepsakeSeed: 12
    }}
    property var hill: ({{
        lit: scene.litCandles.length, grown: scene.grownFlowers.length,
        room: [scene.keeps.candles.length, scene.keeps.flowers.length],
        firstHere: scene.litCandles[0].x + "," + scene.litCandles[0].y,
        firstThere: other.litCandles[0].x + "," + other.litCandles[0].y,
        none: other.grownFlowers.length,
        lamp: scene.meta.lantern ? scene.meta.lantern.x : -1
    }})
}}
'''
app = QGuiApplication(sys.argv)
e = QQmlEngine()
c = QQmlComponent(e)
c.setData(qml.encode(), QUrl.fromLocalFile("/tmp/test-bond.qml"))
o = c.create()
if o is None:
    print(c.errorString())
    sys.exit(1)
out = o.property("out").toVariant()
hill = o.property("hill").toVariant()
fails = []


def want(cond, what, seen=None):
    if not cond:
        fails.append(f"{what}: {seen if seen is not None else out}")


want(out["first"] == "2026-12-13" and out["days0"] == 1 and out["seedOk"], "a new bond starts today")
want(out["sameHour"] == 1 and out["untouched"] == 0, "an hour counts once, and the old bond is left alone")
want(out["newHour"] == 1 and out["days2"] == 1, "another hour the same day isn't another day")
want(out["nextDay"] == 2 and out["last"] == "2026-12-14" and out["hours3"] == 2, "the next day counts")
want(out["again"] == 2 and out["days4"] == 2, "the same hour again that day counts nothing")
want(out["stages"] == [0, 0, 1, 1, 2, 2], "wary for a week, used to you, then an old friend")
want(not out["greetNew"] and out["greetOld"] and not out["greetTwice"], "an old friend greets you once a day")
rb = out["readBack"]
want(rb and rb["days"] == 2 and rb["hours"][21] == 2 and rb["first"] == "2026-12-13", "what's saved reads back")
want(out["readBad"] == [None, None, None], "anything else is no bond at all")
odd = out["readOdd"]
want(odd and odd["days"] == 1 and odd["hours"][:3] == [3, 0, 0] and len(odd["hours"]) == 24 and odd["candles"] == 2,
     "odd values made safe")
want(out["flowers"] == [0, 9, 10] and out["candles"] == 16, "a flower every three days, a candle a timer, as room allows")
want(out["words"] == ["The reaper met you today.", "The reaper has known you for 5 days.",
                      "The reaper has known you for 59 days.", "The reaper has known you for 3 months.",
                      "The reaper has known you for 2 years."], "in words")
want(out["standing"][0].startswith("He's still") and "used to you" in out["standing"][1]
     and "glad" in out["standing"][2], "how he feels")
want(sorted(out["slots"]) == list(range(6)) and out["slots16"] == list(range(16)), "every slot once, in a shuffled order")
want(hill["lit"] == 5 and hill["grown"] == hill["room"][1] and hill["none"] == 0, "the hill shows what's earned", hill)
want(hill["room"][0] >= 12 and hill["room"][1] >= 12, "room for at least a dozen of each", hill)
want(out["stopNew"] == -1, "no hours learned in the first week")
want(out["owl"] == [0, True, False, False, False, True, False, False],
     "a night owl: stops at midnight, the lantern at 1 a.m. only, surprised at 6 but not at 10")
want(out["lark"] == [19, True, False, True], "an early one: stops at 7 p.m., the lantern after that")
want(out["met"] == [1, 3, 0, 0, 3, 0, 4, 0], "the day you met, a year on, with the 29th of February kept on the 28th")
want(out["occasion"] == ["a year today with the reaper", "3 years today with the reaper", ""], "the day you met, in words")
want(out["lit"] == [1, 1, False, 3, True, 4, 1, False, 1, ""], "a candle each, counted by the day, a cheer at the third")
want(out["greetYear"], "on the day you met he's glad to see you, even if you've hardly been back")
want(hill["lamp"] > 0, "the lantern has its place", hill)
want(hill["firstHere"] != hill["firstThere"], "another computer, another order", hill)
if fails:
    print("\n".join(fails))
    sys.exit(1)
print("bond: days, hours, stages, greeting, file, words, your usual hours; hill keepsakes and lantern: ok")
