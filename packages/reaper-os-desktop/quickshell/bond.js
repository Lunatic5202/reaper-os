// The plain logic of the reaper's bond with you (Bond.qml), kept apart so it
// can be tested without a desktop. All of it is about this computer only:
// which days you've been here, at which hours, and how many hourglasses ran
// out. Nothing here ever leaves the machine.
.pragma library

// A day as "2026-12-13", in local time.
function dayOf(d) {
    const p = n => (n < 10 ? "0" : "") + n
    return d.getFullYear() + "-" + p(d.getMonth() + 1) + "-" + p(d.getDate())
}

function fresh(now) {
    const hours = []
    for (let i = 0; i < 24; i++) hours.push(0)
    return { first: dayOf(now), days: 1, last: dayOf(now), lastHour: "", hours: hours,
             candles: 0, candleDay: "", candlesToday: 0, greeted: "", seed: Math.floor(Math.random() * 1000) }
}

// Whatever was saved, made safe to use; null when it isn't a bond at all.
function read(text) {
    let v = null
    try { v = JSON.parse(text) } catch (e) { return null }
    if (!v || typeof v !== "object" || !/^\d{4}-\d\d-\d\d$/.test(String(v.first))) return null
    const n = (x, lo, hi) => Math.max(lo, Math.min(hi, Math.floor(Number(x) || 0)))
    const hours = []
    for (let i = 0; i < 24; i++) hours.push(n(v.hours && v.hours[i], 0, 1e6))
    return { first: v.first, days: n(v.days, 1, 1e5), last: /^\d{4}-\d\d-\d\d$/.test(String(v.last)) ? v.last : v.first,
             lastHour: String(v.lastHour || ""), hours: hours, candles: n(v.candles, 0, 1e5),
             candleDay: /^\d{4}-\d\d-\d\d$/.test(String(v.candleDay)) ? v.candleDay : "",
             candlesToday: n(v.candlesToday, 0, 1e4),
             greeted: String(v.greeted || ""), seed: n(v.seed, 0, 999) }
}

// You're here at `now`: a new day counts once, an hour of the day once a day.
// Returns a new bond; the old one is left alone.
function visit(b, now) {
    const out = Object.assign({}, b, { hours: b.hours.slice() })
    const today = dayOf(now)
    if (today > out.last) { out.days += 1; out.last = today }
    const key = today + " " + now.getHours()
    if (out.lastHour !== key) { out.hours[now.getHours()] += 1; out.lastHour = key }
    return out
}

// An hourglass ran out at `now`: one more candle on the hill, and one more
// today. Returns a new bond.
function lit(b, now) {
    const today = dayOf(now)
    const n = b.candleDay === today ? b.candlesToday + 1 : 1
    return Object.assign({}, b, { candles: b.candles + 1, candleDay: today, candlesToday: n })
}
// A good run of work: he cheers at the third hourglass in a day and every
// third after that.
function streak(b) { return b.candlesToday > 0 && b.candlesToday % 3 === 0 }

// 0: still wary of you (the first week). 1: used to you. 2: an old friend (a month on).
function stage(days) {
    return days >= 30 ? 2 : days >= 7 ? 1 : 0
}

// How many years ago today he met you: 0 on any other day. Met on the 29th
// of February, the day is kept on the 28th in the years that have no 29th.
function years(b, now) {
    if (!b || !/^\d{4}-\d\d-\d\d$/.test(String(b.first))) return 0
    const y = Number(b.first.slice(0, 4)), m = Number(b.first.slice(5, 7)), d = Number(b.first.slice(8, 10))
    const n = now.getFullYear() - y
    if (n < 1 || now.getMonth() + 1 !== m) return 0
    const leap = (now.getFullYear() % 4 === 0 && now.getFullYear() % 100 !== 0) || now.getFullYear() % 400 === 0
    const day = (m === 2 && d === 29 && !leap) ? 28 : d
    return now.getDate() === day ? n : 0
}
// The day you met, in words for the dashboard; "" on any other day.
function occasion(b, now) {
    const n = years(b, now)
    return n === 0 ? "" : n === 1 ? "a year today with the reaper" : n + " years today with the reaper"
}

// Once a day, an old friend is glad to see you; and on the day you met, so
// is anyone who has come back for a whole year.
function greets(b, now) {
    return (stage(b.days) >= 2 || years(b, now) > 0) && b.greeted !== dayOf(now)
}

// What the graveyard shows for it: a candle for each hourglass that ran out,
// a flower for every three days, as far as there's room.
function candles(b, room) { return Math.min(room, b.candles) }
function flowers(b, room) { return Math.min(room, Math.floor(b.days / 3)) }

// In words, for the About page.
function known(days) {
    if (days <= 1) return "The reaper met you today."
    if (days < 60) return "The reaper has known you for " + days + " days."
    const m = Math.floor(days / 30)
    if (m < 24) return "The reaper has known you for " + m + " months."
    return "The reaper has known you for " + Math.floor(days / 365) + " years."
}
function standing(days) {
    const s = stage(days)
    return s === 0 ? "He's still a little wary of you." : s === 1 ? "He's used to you now." : "He's glad when you come back."
}

// Which slot the n-th keepsake goes in: the same order every day on this
// computer, another order on the next one.
function slot(n, count, seed) {
    if (count <= 0) return 0
    let step = 7
    while (gcd(step, count) !== 1) step += 1
    return (n * step + seed) % count
}
function gcd(a, b) { return b === 0 ? a : gcd(b, a % b) }

// Your hours, once he's known you a week. The day runs from 5 in the morning
// to 5 the next, so a night owl's 1 a.m. comes after their 11 p.m.
function order(h) { return (h + 19) % 24 }          // 5 -> 0 ... 4 -> 23
function learned(b) { return !!b && b.days >= 7 }
// The last hour you're usually still here, or -1 before he knows.
function usualStop(b) {
    if (!learned(b)) return -1
    let stop = -1
    for (let h = 0; h < 24; h++)
        if (b.hours[h] / b.days >= 0.35 && (stop < 0 || order(h) > order(stop))) stop = h
    return stop
}
// Up past your usual hour, at night: he lights a lantern and keeps you company.
function late(b, hour) {
    const stop = usualStop(b)
    return stop >= 0 && order(hour) > order(stop) && (hour >= 20 || hour < 5)
}
// Here in the morning at an hour you hardly ever are: he's surprised to see you.
function early(b, hour) {
    return learned(b) && hour >= 4 && hour < 12 && b.hours[hour] / b.days < 0.15
}
