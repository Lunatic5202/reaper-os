// The moon's age in days (0 new, about 14.77 full) for a date, from a known
// new moon and the mean synodic month: close enough for a bar, within a day.
.pragma library
const SYNODIC = 29.530588853
const NEW_MOON = Date.UTC(2000, 0, 6, 18, 14)
function age(d) {
    const days = (d.getTime() - NEW_MOON) / 86400000
    return ((days % SYNODIC) + SYNODIC) % SYNODIC
}
// How much of the face is lit, 0..1.
function lit(d) { return (1 - Math.cos(2 * Math.PI * age(d) / SYNODIC)) / 2 }
function name(d) {
    const a = age(d) / SYNODIC
    return a < 0.03 || a > 0.97 ? "new moon" : a < 0.22 ? "waxing crescent" : a < 0.28 ? "first quarter"
         : a < 0.47 ? "waxing gibbous" : a < 0.53 ? "full moon" : a < 0.72 ? "waning gibbous"
         : a < 0.78 ? "last quarter" : "waning crescent"
}
// Whole days until the moon is next full (or new).
function daysTo(d, target) {
    const a = age(d), t = target === "full" ? SYNODIC / 2 : SYNODIC
    return Math.round(((t - a) % SYNODIC + SYNODIC) % SYNODIC)
}
