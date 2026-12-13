"""The weather's plain logic (quickshell/weather.js) without a network: the
two addresses it asks, reading both answers, and the codes in words and
pictures.

    QSG_RENDER_LOOP=basic xvfb-run -a python3 art/test-weather.py
"""
import json
import sys
from pathlib import Path

from PySide6.QtCore import QUrl
from PySide6.QtGui import QGuiApplication
from PySide6.QtQml import QQmlComponent, QQmlEngine

js = Path(__file__).resolve().parent.parent / "packages/reaper-os-desktop/quickshell/weather.js"
geo = json.dumps({"results": [{"name": "Kolkata", "latitude": 22.56263, "longitude": 88.36304, "country": "India"}]})
fc = json.dumps({"current": {"temperature_2m": 23.6, "weather_code": 2, "is_day": 0},
                 "daily": {"temperature_2m_max": [28.9], "temperature_2m_min": [16.4]}})
qml = f'''
import QtQuick
import "{js.as_uri()}" as W
QtObject {{
    property var out: ({{
        geo: W.geocodeUrl("  São Paulo "),
        fc: W.forecastUrl(22.56263, 88.36304, false),
        fcF: W.forecastUrl(40.7128, -74.006, true),
        place: W.place({json.dumps(geo)}),
        none: W.place('{{"generationtime_ms": 0.5}}'),
        bad: W.place("<html>"),
        now: W.now({json.dumps(fc)}),
        nowBad: W.now('{{"error": true}}'),
        kinds: [[0, true], [0, false], [2, true], [2, false], [3, true], [45, true], [61, true], [81, true],
                [73, true], [86, true], [95, true], [51, false]].map(a => W.kind(a[0], a[1])),
        words: [0, 63, 99, 1234].map(W.word),
        skies: [0, 3, 45, 51, 63, 65, 82, 73, 86, 95, 99].map(c => W.sky(c))
    }})
}}
'''
app = QGuiApplication(sys.argv)
e = QQmlEngine()
c = QQmlComponent(e)
c.setData(qml.encode(), QUrl.fromLocalFile("/tmp/test-weather.qml"))
o = c.create()
if o is None:
    print(c.errorString())
    sys.exit(1)
out = o.property("out").toVariant()
fails = []


def want(cond, what):
    if not cond:
        fails.append(f"{what}: {out}")


want(out["geo"].endswith("&name=S%C3%A3o%20Paulo"), "the town's name, trimmed and escaped, is all that goes out")
want("latitude=22.56&longitude=88.36&" in out["fc"] and "fahrenheit" not in out["fc"], "the place rounded to two places")
want("latitude=40.71&longitude=-74.01&" in out["fcF"] and out["fcF"].endswith("&temperature_unit=fahrenheit"), "Fahrenheit")
want(out["place"] == {"town": "Kolkata", "lat": 22.56, "lon": 88.36}, "the geocoder's answer")
want(out["none"] is None and out["bad"] is None, "no town, or not an answer, is nothing")
want(out["now"] == {"temp": 24, "code": 2, "isDay": False, "hi": 29, "lo": 16}, "the forecast's answer")
want(out["nowBad"] is None, "a broken forecast is nothing")
want(out["kinds"] == ["sun", "moon", "partly", "cloud", "cloud", "fog", "rain", "rain", "snow", "snow", "storm", "rain"],
     "the pictures")
want(out["words"] == ["clear", "rain", "storm and hail", "weather"], "the words")
sk = [(x["sky"], round(x["amount"], 2)) for x in out["skies"]]
want(sk == [("", 0), ("", 0), ("fog", 1), ("rain", 0.3), ("rain", 0.75), ("rain", 1), ("rain", 1),
            ("snow", 0.75), ("snow", 1), ("storm", 0.85), ("storm", 1)], "what the graveyard shows")
if fails:
    print("\n".join(fails))
    sys.exit(1)
print("weather: addresses, answers, pictures, words and the graveyard's sky")
