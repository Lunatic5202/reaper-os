// The weather's plain logic, kept apart so it can be tested without a
// network: where to ask (Open-Meteo, no account or key), how to read the
// answers, and what the WMO weather codes mean in words and pictures.
.pragma library

// A town's name to a place. Only the town's name goes out.
function geocodeUrl(name) {
    return "https://geocoding-api.open-meteo.com/v1/search?count=1&format=json&name=" + encodeURIComponent(name.trim())
}
// Rounded to two places (about a kilometre), so the exact spot never goes out.
function round2(x) { return Math.round(x * 100) / 100 }
function forecastUrl(lat, lon, fahrenheit) {
    return "https://api.open-meteo.com/v1/forecast?latitude=" + round2(lat) + "&longitude=" + round2(lon)
        + "&current=temperature_2m,weather_code,is_day&daily=temperature_2m_max,temperature_2m_min"
        + "&timezone=auto&forecast_days=1" + (fahrenheit ? "&temperature_unit=fahrenheit" : "")
}

// The geocoder's answer: { town, lat, lon }, or null when it found nothing.
function place(text) {
    let j
    try { j = JSON.parse(text) } catch (e) { return null }
    const r = j && Array.isArray(j.results) ? j.results[0] : null
    if (!r || typeof r.latitude !== "number" || typeof r.longitude !== "number") return null
    return { town: String(r.name || ""), lat: round2(r.latitude), lon: round2(r.longitude) }
}
// The forecast's answer: { temp, code, isDay, hi, lo } with temperatures in
// whole degrees, or null when it isn't one.
function now(text) {
    let j
    try { j = JSON.parse(text) } catch (e) { return null }
    const c = j && j.current
    if (!c || typeof c.temperature_2m !== "number" || typeof c.weather_code !== "number") return null
    const d = j.daily || {}
    const first = a => Array.isArray(a) && typeof a[0] === "number" ? Math.round(a[0]) : NaN
    return { temp: Math.round(c.temperature_2m), code: c.weather_code, isDay: c.is_day !== 0,
             hi: first(d.temperature_2m_max), lo: first(d.temperature_2m_min) }
}

// Which picture: sun, moon, partly, cloud, fog, rain, snow or storm.
function kind(code, isDay) {
    if (code <= 1) return isDay ? "sun" : "moon"
    if (code === 2) return isDay ? "partly" : "cloud"
    if (code === 3) return "cloud"
    if (code === 45 || code === 48) return "fog"
    if ((code >= 71 && code <= 77) || code === 85 || code === 86) return "snow"
    if (code >= 95) return "storm"
    if (code >= 51 && code <= 82) return "rain"
    return "cloud"
}
// In a few words.
function word(code) {
    const words = { 0: "clear", 1: "mostly clear", 2: "some cloud", 3: "overcast", 45: "fog", 48: "freezing fog",
                    51: "light drizzle", 53: "drizzle", 55: "heavy drizzle", 56: "freezing drizzle", 57: "freezing drizzle",
                    61: "light rain", 63: "rain", 65: "heavy rain", 66: "freezing rain", 67: "freezing rain",
                    71: "light snow", 73: "snow", 75: "heavy snow", 77: "snow grains",
                    80: "showers", 81: "showers", 82: "heavy showers", 85: "snow showers", 86: "snow showers",
                    95: "thunderstorm", 96: "storm and hail", 99: "storm and hail" }
    return words[code] || "weather"
}
// What the graveyard shows for the weather outside: { sky, amount } where
// sky is "" (nothing to show), rain, storm, snow or fog, and amount, 0 to 1,
// how much of it falls.
function sky(code) {
    const rain = { 51: 0.3, 53: 0.45, 55: 0.6, 56: 0.4, 57: 0.6, 61: 0.5, 63: 0.75, 65: 1, 66: 0.5, 67: 0.9,
                   80: 0.5, 81: 0.75, 82: 1 }
    const snow = { 71: 0.45, 73: 0.75, 75: 1, 77: 0.35, 85: 0.6, 86: 1 }
    if (code === 45 || code === 48) return { sky: "fog", amount: 1 }
    if (code >= 95) return { sky: "storm", amount: code === 95 ? 0.85 : 1 }
    if (code in rain) return { sky: "rain", amount: rain[code] }
    if (code in snow) return { sky: "snow", amount: snow[code] }
    return { sky: "", amount: 0 }
}
