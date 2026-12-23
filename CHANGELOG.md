# Reaper OS changelog

Each release is named for something in the reaper's graveyard. A release is
made on GitHub, with its ISO, the first time a build of it boots and
installs in the VM test. Between releases, the latest build is still put up
as a pre-release.

## Next

- **The graveyard sign-in:** an installed Reaper OS now signs you in on the
  lock screen's graveyard instead of a text screen, with the reaper asleep in
  the grass and a cut-in as you get in. With more than one account, Up and
  Down pick whose. If it can't start, the text sign-in takes over.
- **Keys on the screen:** a keyboard along the bottom for a touchscreen
  or a 2-in-1 folded into a tablet, from a quick settings tile (shown when
  there's a touchscreen) or "keys on screen" in the launcher. Windows move
  up out of its way, and it types into whatever you were typing in. On the
  lock screen a tap brings the same keys, so a tablet can unlock.

- **Printing:** a printer on your network or plugged in by USB shows up by
  itself, with no driver to find. Settings > Printers picks which one apps
  print to first, prints a test page, clears a stuck queue and opens the
  printer's own page for its ink and paper.

- **The biggest text size:** in Settings words wrap instead of running off
  the window, labels make room, and a page too long for the window scrolls
  with a bar at the side. The welcome grows taller, and the dashboard and
  launcher keep their words inside.

## 0.4 Stormwatch

The weather reaches the hill, and the desktop learns your laptop.

- **A lighter wallpaper:** the graveyard is drawn at its own pixel size and
  blown up once, the same picture for about half the work. It shows most on
  a computer or VM with no graphics card, where the CPU draws everything.
- **A quicker start:** the live USB no longer rebuilds its library cache at
  every boot, and Hyprland no longer starts itself three times to check for
  Nix before it starts for real. The wallpaper and bar are the first thing
  it starts.
- **What's busy:** Ctrl+Shift+Esc, as on Windows, or "busy" in the
  launcher. Every app you're running with its share of the computer and the
  memory it holds, a browser's tabs added up to the browser and a build to
  its terminal. Pick one and Enter twice ends it; the desktop's own parts
  are never offered. The memory warning has a button that opens it.
- **Change your password:** Settings > About, then "change your password",
  with no terminal. The keyring that apps keep their saved passwords in
  changes with it, so it still opens when you sign in.
- **Sleep in the power menu:** a stone with a crescent moon puts the computer
  to sleep, and where it can hibernate, a frosted stone does that too. Both
  come back to the lock screen.
- **AppImages open:** double-click one in Thunar and it asks once whether to
  run it, then starts. Every install has the FUSE 2 library they need.
- **Hibernate:** new installs with room on the disk can hibernate, and a
  laptop left asleep on battery hibernates by itself before the battery runs
  out, so nothing open is lost. Older installs get it with
  `sudo reaper-hibernate setup`.
- **The weather outside:** with your town on the dashboard, the graveyard
  rains when it rains, in three depths with splashes on the ridge, storms with
  forked pixel bolts striking behind the ruins, fogs low over the graves and snows when it
  snows, under a dithered overcast that hides the moon. Settings > Look can
  turn it off, and lightning stays off with motion turned down.
- **Mark up a screenshot:** Super+Shift+M, or Mark up on a screenshot's
  notice. Quill, box, arrow, words and crop, all on the pixel grid, and a veil
  that turns a password into blocks nobody can read back. Enter copies it and
  saves it beside the original.
- **Reply from a notification:** a message from a chat app that takes quick
  replies, your phone's texts through KDE Connect among them, gets "reply" on
  its card. Type, and Enter sends it.
- **Scan a code on the screen:** Super+Shift+B, then drag over a QR code or
  barcode. A link can be opened, a Wi-Fi code joined, and anything else is
  copied.
- **Clean up my voice:** a switch in Settings > Sound takes keyboard clicks,
  fans and echo out of your microphone for every app, calls included.
- **Headset buttons work:** a Bluetooth headset's play, pause and skip
  buttons control the music player.
- **A headset for music or for calls:** Settings > Sound shows which a
  Bluetooth headset is set to and switches it, picking its best codec, so
  music no longer stays thin after a call.
- **One SSH passphrase per login:** the keyring's SSH agent starts with the
  session, so git pushes and ssh in any terminal stop asking for a key's
  passphrase every time.
- **Hush an app:** "hush" on a notification (it shows while you hover)
  stops that app's pop-ups and chimes. Its notifications still go to the
  dashboard's list, critical ones still come through, and "Let ... notify you
  again" in the launcher undoes it.
- **Share a Wi-Fi network as a code:** "share" on a saved network in
  Settings > Wi-Fi, "share the hotspot", or "Share this Wi-Fi as a code" in
  the launcher, shows a code a phone's camera reads to join without typing
  the password.
- **What starts when you sign in:** Settings > Apps has a second half
  that lists every app that starts by itself, with a switch for each, and
  finds any installed app to start it too.
- **Screen rotation on 2-in-1 laptops:** the screen, touchscreen and pen
  turn as you turn the laptop, and the rotation lock button, a quick
  settings tile or the launcher holds it as it is.
- **Battery health:** Settings' Power page says what the battery holds
  against new, and how many charges it has been through.
- **Caps Lock and Num Lock popup:** each says which way it went, for
  laptops with no light for them.
- **Keyboard light popup:** the keys that step a laptop keyboard's own
  light now show how bright it is, as the screen brightness keys do.
- **The touchpad key:** turns the touchpad off while a mouse does the
  work, with a popup, a switch on Settings' Mouse page and "Touchpad off"
  in the launcher. The next sign-in
  always brings it back.
- **Airplane mode:** the laptop's airplane key, a quick settings tile or
  the launcher switches every radio off at once, with a plane in the bar
  and a popup. Switching it off brings Bluetooth back only if it was on.
- **Touchpad gestures:** on a laptop, three fingers sideways change
  workspace, up show every window and down open the launcher, and a
  three-finger pinch zooms the magnifier. Four fingers handle the window
  under them: sideways to switch, up to fill the screen, down to close it,
  with the window fading as you go so you can lift off and keep it. The key
  sheet gets a touchpad column.
- **A magnifier:** Super+= looks closer around the pointer, Super+- steps
  back and Super+0 returns to normal, for small print or a tiny button.
- **VPNs:** Settings > Wi-Fi lists your VPNs to switch on and off, and
  offers the WireGuard or OpenVPN file your VPN service gave you, from
  Downloads, to add with one click. A new one is added switched off. A key
  in the bar shows while one is on, and the launcher switches each by name.
- **Share your internet:** "Share your internet over Wi-Fi" in the
  launcher makes a hotspot for your phone or a friend's laptop, with a
  notification that gives its name and password, and a small mast in the
  bar while it's on. Quick settings (Super+A) gets a tile for it, and one
  for your VPN.
- **Recordings with sound:** a screen recording now hears the computer's
  own sound, so a game or a video isn't silent, and "Record the screen and
  your voice" in the launcher mixes in your microphone for a game review
  or a voice-over.
- **Force close:** Super+Shift+Q ends a window whose app stopped
  answering, and "Force close a window" in the launcher lets you click it.
  A check now keeps the key sheet within a 720-line screen.
- **Can they hear you:** Super+M, or a laptop's mic key, mutes the
  microphone, and a popup says in words whether it's muted or on.
- **Drives from anywhere:** Everyday reads and writes Windows (NTFS) and
  camera (exFAT) drives, and Thunar opens shared folders on the network.
- **Every update, not just ours:** `> update` takes Arch's own updates even
  when Reaper OS is current, and offers firmware for your laptop, dock or SSD
  through fwupd, which asks before it changes anything. The daily look
  mentions both at most once a week, and Settings > About counts them.
- **Get apps from the launcher:** type `+` and an app's name or what it does,
  and Enter installs it from Arch's packages in a terminal, where pacman
  asks first. `-` and its name removes one the same way. Apps Arch doesn't
  carry, like Spotify and Zoom, come from Flathub the same way.
- **Touchpad swipes:** three fingers sideways move between workspaces, and
  three fingers up show every open window.
- **Before memory runs out:** a notice says which app holds the most memory,
  a browser's tabs counted together, with a button that asks just that app to
  close, so it can still ask about unsaved work.
- **Settings > Apps:** pick the browser, mail app, file manager, picture
  viewer, music and video players, text editor and PDF reader, from what's
  installed.
- **Wi-Fi that wants you to sign in:** on a hotel or airport network, a
  notification offers to open its sign-in page, the launcher keeps "Sign in
  to this Wi-Fi" until you're through, and a notice says when you're online.
- **Steam behaves:** its friends list, settings and other small windows
  float over the library, and its toasts stay in the corner without
  stealing the keyboard from a game.
- **Safely remove a USB drive:** the launcher lists each plugged-in drive
  as "Safely remove" and its name; every part is unmounted and the drive
  powered off, and a notice says when it can come out or what still holds it.
- **Empty the trash from the launcher:** when something's in it, the
  launcher shows how many things and how much room, and a second yes on a
  notification empties it.
- **Your earbuds' battery:** quick settings show how full a connected
  Bluetooth headset, earbuds or mouse is beside its name, and a
  notification says so once when one drops to 15%.
- **The admin password, asked in the graveyard's look:** when an app asks
  to act as the admin (an update, the battery limit, a disk tool), the
  desktop itself asks for your password over a dimmed screen, says plainly
  when it was wrong, and Esc refuses. If the shell can't, hyprpolkitagent
  asks as before.
- **Nothing private on a shared screen:** while you share your screen,
  notifications are held like quiet mode, and one notice afterwards says how
  many came in.
- **Pick up where you left off:** a new session with nothing open offers,
  in one notification, to open the apps from the last one again, each on the
  workspace it was on. Nothing opens unless you press it, and Settings >
  Power turns the offer off.
- **Who's listening:** a mic, an eye or a screen in the bar while an app uses
  the microphone, a camera or shares your screen; hover to see which app.
  A browser's "Stop sharing" bar floats small at the top instead of tiling.
- **A screenshot after a wait:** `screenshot 5` in the launcher takes the
  whole screen 5 seconds later, time to open the menu you want in it.
- **Quiet nights:** Settings > Time can hold notifications and sounds every
  night from 23:00 to 07:00. In the morning one notice says how many came in.
- **Keep a window on top:** Super+K floats the window and keeps it over every
  workspace; again to let it go.
- **Quiet for a while:** type `quiet 1h` or `dnd 45` in the launcher and
  notifications wait that long, then come back on their own. Quick settings
  shows when it ends, and it lasts through a restart. While it's on, a bell
  in the bar counts what it held, and a click on the bell ends it.
- **Notices on the lock screen:** what came in while it was locked, counted
  by app under the date. Never what they say.
- **Quick notes:** Super+N opens one page that's always there, kept in
  Documents. Lists carry their dash, Ctrl+Enter makes and ticks tasks, Ctrl+D
  dates a line.
- **Copy text from the screen:** Super+Shift+T, drag over words in a picture
  or a video and they're copied. Read on your computer, nothing sent.
- **Pick a colour off the screen:** Super+Shift+C, or the dropper on the
  capture panel. Click a pixel and its hex is copied, with a swatch in the
  notice. Nothing new to install: it's grim and slurp, already there.
- **The reaper feels the weather:** two new moods. In the rain he hunches,
  his cloak soaked dark and dripping from the hood, hem and blade; in the
  snow it settles on his hood and scythe, his breath shows, and now and then
  he shakes it off. The first strike of a storm makes him jump. On the
  website too.
- **Sturdier:** on a screen turned upright the graveyard slides to keep the
  reaper in view; the weather gives up on a network that never answers
  instead of waiting forever; an unreadable bond file is kept aside as
  bond.json.broken instead of being lost; with fractional scaling (125%,
  150%) the graveyard, the bar, the panels, mark up and the lock clock keep
  whole, even pixels instead of stripes, and a marked-up screenshot is no
  longer saved a quarter too big and soft at 125%; the capture panel's key
  numbers no longer sit on its rivets.
- **The website glides:** the page scrolls smoothly, and the reaper drifts
  after you every frame on a spring, lifting a little as he crosses from one
  side to the other instead of jumping. The rice install types itself out in
  a terminal you can copy from, the numbers settle out of dither, a wick
  along the top burns down as you read, and panels rise into place in steps.
  All of it stays still for anyone who asks for less motion. The hill on the
  site has weather buttons too: clear, rain, storm, fog and snow.
- **Moon and candles:** at night the moon lights the top of every ridge, blade
  of grass and branch two pixels deep, brightest on the side facing it, and
  the ground sinks into shadow the further it lies from the light. Each
  candle warms the grass and the stones around it, at dusk and dawn too.
- **Stone by day:** the ruins are coursed stone, lit on the sun's side with
  deep window reveals and moss at their foot, the hill under them shaded and
  dotted with scrub, and the clouds lit on top and grey underneath.
- **A cloak that moves like cloth:** the reaper's cloak is pinned down his
  spine and every ripple starts there, small, and runs out to the torn edge,
  growing as it goes, with the lower cloth a beat behind the upper. Folds
  facing the moon catch its light and the ones turned away go dark, so you
  can watch them travel.
- **A moonlit reaper:** cold light on the top of his hood and shoulders, the
  ember rim on his right, a shadowed far side and a glint that runs along
  the scythe's edge.
- **Fonts that fit:** every panel is set in Jersey 10, a pixel font drawn on
  the same grid as the art, with titles in Jacquard 12 blackletter.
- **Look and Access in Settings:** choose Pixel, Blackletter, Clear (Atkinson
  Hyperlegible), Easy reading (Lexend) or Terminal for every panel at once,
  text from 80% to 150%, plain or blackletter titles, a pointer from 24 to 96
  pixels, less movement and sound effects. Kept in `~/.config/reaper-os/look`.
- **Bone pointers:** a pixel pointer theme of its own, bone with an ink
  outline so it shows on the dark desktop and on white pages, an ember-cuffed
  hand, a falling-sand hourglass while things load, and resize, move and
  no-entry pointers, all sharp at 24, 48, 64 and 96 pixels.
- **What people asked for:** from Hyprland forum threads and the most
  wanted requests on other desktop setups:
  - **Fingerprint unlock:** with a reader set up (`fprintd-enroll`), a touch
    unlocks the lock screen, alongside the password box.
  - **Laptop-aware idle:** on battery the screen dims after 5 minutes and the
    laptop sleeps after 20; plugged in, it never sleeps by itself.
  - **Brightness on a desktop monitor:** the brightness keys work over DDC/CI
    when there's no laptop panel (with ddcutil installed).
  - **Keyboard layout in the bar:** with more than one layout, the bar shows
    which is on; a click switches.
  - **Network speed:** the dashboard shows what's coming in and going out.
- **Carved panels:** the big panels have a bevelled stone rim, a rivet in each
  corner and iron straps top and bottom, and the bar ends in a stone ledge
  pinned with iron plates.
- **Apps in the same colours:** GTK 3 and GTK 4 apps (libadwaita ones too)
  and Qt apps take the graveyard palette, ember accents on ink. Your own
  `gtk.css` and a theme you picked yourself are kept; Settings > Look turns
  it off and puts back only what it changed (`reaper-apptheme`).
- **Four seasons on the hill:** spring blossom, summer green, autumn rust and
  a bare winter tree with snow, by the month, or one season of your choice in
  Settings > Look. Petals drift in spring where leaves fall in autumn.
- **Add-ons:** your own bar widgets and panels in plain QML, in
  `~/.config/reaper-os/addons`. They get the desktop's fonts, colours and
  pixel size, and Settings > Add-ons lists them with a switch each.
  `reaper-addon new NAME` starts one from the moon example, which shows the
  moon's phase in the bar and when it's next full.
- **Copies that stay:** copy something, close the app, and it still pastes.
  The clipboard used to empty with the app; now the newest copy goes back on
  it. A password manager's clear stays cleared.
- **Sounds play, fixed:** a brace in a comment at the top of the sound
  file hid it from the shell as a single shared thing, so no sound ever
  played and the Sounds tiles in quick settings, the welcome and Settings
  read as blank. Found in the VM test's own log; check.sh now catches it, and
  the build page lists any script error the shell logs.
- **Add-ons' command line, tidied:** the add-on panel's settings had slipped
  inside the add-ons' command handler, which logged a warning at every start.
- **Checked against the real Hyprland:** the VM test now reads the screens
  the way Super+P and the lid do, and starts an app the way the launcher
  does, and warns on the build if either comes back empty.
- **Apps open from the launcher, fixed:** picking an app sent Hyprland an
  old style command that its Lua config reads as Lua, so nothing opened. It
  now goes as Lua, quotes and all, and so does turning motion down in
  Settings > Look.
- **Super+P for a second screen:** each press moves on: side by side, the
  same picture on both, only the other screen, only the laptop's. The
  laptop's screen key does the same, and so does "second screen" in the
  launcher. A small notice says which, and a shut lid keeps the other one on.
- **The lid with a second screen, fixed:** shutting it never turned the
  laptop's screen off, because the workspaces' names in Hyprland's screen
  list were read as the screens'. Now only a screen's own name counts, and
  the test reads the list as Hyprland writes it.
- **The same picture on a projector:** Settings > Screens can set a screen
  to show what another one shows, for a projector or a TV. It asks "keep
  these?" like any other change.
- **A word before the disk fills up:** a notice when the disk is nearly
  full, with a Make room button that clears pacman's old downloads and old
  thumbnails. Your own files are left alone.
- **More keys that work:** the keyboard light keys, the calculator key and
  the search key (both open the launcher), and the stop key.
- **Candles that call you:** when a window on another workspace asks for
  you, like a link from Discord opening in the browser there, its candle
  lights and bobs until you go and look.
- **The pointer out of the way:** Settings > Mouse can hide the pointer
  while you type. It comes back the moment the mouse moves.
- **When it locks and sleeps:** Settings > Power sets how long the
  computer waits before it locks, turns the screen off and sleeps, on battery
  and plugged in, or never. A desktop can sleep by itself now too.
- **Conversions and the web in the launcher:** type `5 ft in cm` or
  `70 f to c` and the answer is there, for length, weight, volume, speed,
  time, data and temperature. Enter copies it. "Search the web" sits last in
  the list and opens DuckDuckGo only when you pick it.
- **Apps that start with you:** Discord, Steam or anything else set to start
  when you sign in now does. Before, Hyprland ignored them.
- **Resize from the keyboard:** Super+Ctrl and an arrow makes a window
  wider, narrower, taller or shorter, and Super+Shift+F fills the screen with
  a window while the bar stays.
- **Time:** Settings > Time moves your time zone when you travel, picks a
  12-hour clock if you like 9:30 PM, and keeps the clock right when Windows
  shares the computer. Before, the zone was set once at install.
- **A battery that lasts more years:** Settings > Power keeps a laptop's
  charge at 80% or 60% when it lives plugged in, on laptops that allow it.
  It stays set after a restart.
- **Every file has an app:** a link from Discord opens in Firefox, a folder
  in Thunar rather than an editor, a picture in imv, a song in mpv and a text
  file in Mousepad (both new in Everyday). Before, some opened in the wrong
  app or in nothing.
- **Dialogs that float:** Save As, file pickers, the password ask and small
  tools like the volume mixer open over their app instead of taking half
  the screen. A video popped out of the browser sits in the corner on every
  workspace.
- **USB drives that open:** a USB stick or disc plugged in is mounted and
  opened in Thunar, as the installer promised. Before, it only showed in
  Thunar's sidebar until you clicked it. Thunar's windows open at once too.
- **Typing in Settings:** Settings > Keyboard sets how fast a held key
  repeats (slowly, as usual or quickly) and whether Num Lock is on when you
  sign in.
- **Sharp and whole app windows:** VS Code, Discord, Obsidian and other
  Electron apps run on Wayland, so their text is sharp at 125% and 150%. Java
  apps like IntelliJ open whole instead of grey, and Qt apps don't draw a
  second title bar.
- **More from the keyboard:** Super+Shift+arrows move a window, Super and the
  wheel step through workspaces, and the pocket (Super+`) keeps a window out
  of the way until you call it.
- **A laptop on a desk:** with another screen plugged in, shutting the lid
  turns the laptop's screen off and its windows move over; opening it brings
  the screen back as you set it. The mic mute key works.
- **Smoother games:** adaptive sync turns on when a game or video fills the
  screen and stays off on the desktop, where it can flicker. Settings >
  Access can turn it off, or let the game tear for the lowest latency.
- **Printing:** Everyday finds printers on the network or USB, and most
  print with no driver. Network scanners work too.
- **Coming from another rice:** `reaper-clean` finds what an old rice left
  behind that breaks this one (its bar or idle daemon started at login, its
  notification daemon, a portal setting, links into deleted dotfiles, a theme
  or pointer that's gone) and clears it without deleting anything;
  `--undo` puts it back. `>clean` in the launcher, a notice at login, and a
  question in the rice installer.
- **Never stuck at the lock after sleep:** a password check that hangs lets
  go after twenty seconds, a wrong password says when Caps Lock or another
  layout is on, and if the shell falls over while locked it comes back
  locked instead of leaving Hyprland's "lock screen died" page.
- **Fewer of the usual Arch and Hyprland snags:** picking a file in Chrome,
  a Flatpak or OBS works, and those apps go dark with the desktop. Apps keep
  their saved sign-ins with a keyring that unlocks with your login. NVIDIA
  cards wake from sleep with the screen on, apps made for X stay sharp at 125%
  and 150%, Qt apps without Wayland support still open, and waking from sleep
  never flashes the desktop before the lock. The SSD is trimmed weekly, the
  package cache stops growing forever. Thunar shows thumbnails, opens phones,
  USB drives and zips, and terminal apps opened from it start in foot.
- **He listens:** while music plays, the reaper shuts his eyes, nods on the
  beat and taps his scythe along.
- **Music on the lock screen:** what's playing shows above the entry, with
  back, play or pause, and next, and a laptop's battery sits top right. Typing still goes to the password. An ember
  caret no longer stays in the entry after you rub out what you typed.
- **A volume for each app:** Settings > Sound lists what's playing now, each
  app with its own quieter, louder and mute, under the speakers.
- **Each screen its own:** Settings > Screens can take the bar off a screen,
  keep the reaper to the screens you choose, and keep a screen's graveyard at
  one hour or one season, so one monitor can stay at dusk in winter while the
  other follows the clock.

## 0.3 Lanternwake

The reaper keeps more of your days, and winter comes to the hill.

- **Faster under load:** the zen kernel, live and installed, with the
  scx_lavd scheduler keeping the desktop and games smooth while every core
  is busy. NVIDIA's driver is built for it during the install.
- **No more freezes when memory fills:** compressed swap in RAM on the live
  medium too, and memory settings tuned for it.
- **A still wallpaper behind a tiled window:** one tiled window now stops
  the animation, as two windows or a fullscreen one already did.
- **Speed on every build:** the GitHub boot test reports the boot time,
  memory used and how much the shell uses while idle.
- **A good run of work:** at the third hourglass that runs out in a day, and
  every third after, he cheers, and the notification counts them for you.
- **The day you met:** a year after you first logged in, and every year
  after, he's glad to see you that day and the dashboard's greeting says how
  many years it's been.
- **Snow in December:** from the first of December to the sixth of January,
  slow flakes drift down over the hill in three depths, behind the far pines,
  the tree and right in front of you, pale at night and warm by day.
- **A cloak with no purple in it:** the reaper's cloak, and every panel
  and stone drawn in the same greys, now runs from a cool blue-black in the
  shadows to a warm brown where the light falls, instead of one violet grey.
  His cape and body read apart, and nothing on screen leans purple.
- **Game mode:** when a game fills the screen, blur and window animations
  go off, GameMode works for the game if you installed Gaming, desktop sounds
  and all but critical notifications wait, and the reaper goes to sleep.
  A small plate in the corner shows him snuffing out his lantern and wishing
  you good hunting. Leaving the game puts it all back.
- **Focus:** type `focus` in the launcher for 25 minutes, or `focus 50`.
- **Phone link:** a Phone choice in the installer brings KDE Connect: your phone's notifications on the desktop, a shared clipboard, its battery in the bar, and `ring` in the launcher.
- **Finding files:** `/` in the launcher finds files in your home folder by name, newest first, and opens them.
- **Alt+Tab:** goes to the next window on the screen and brings it up, as on other desktops. Super+Tab still shows every window.
- **Battery saver:** power saver at 20% on battery, a warning at 10%, and your power mode back when you plug in.
- **A safety net:** every shell file is now checked to parse before a build, after a missing comma slipped into the launcher.
  A lantern burns down in the bar, notifications and sounds wait, the
  reaper works beside you, and at the end he says how many came in.
- **A faster live USB:** it no longer waits two minutes for a network
  service it doesn't use before running its checks.
- **His eyes follow you on the website:** the new site opens on the living
  hill, and the reaper follows the page down and across as you scroll.

## 0.2 Embertide

More of the everyday desktop, made in the same pixel style, and a reaper
who gets to know you.

- **The reaper's bond:** he's wary of you in the first week and flinches at
  notifications, gets used to you after that, and after a month he's glad to
  see you once a day when you log in or unlock. The hill keeps your time
  together: a candle for each hourglass that runs out and a flower on the
  graves every few days, placed in an order that's your computer's own. It
  all stays in one small file on your computer; Settings > About can make
  him forget you.
- **He learns your hours:** after a week he knows when your day usually
  ends. Up past it at night, he sets a lantern down by his feet and keeps you
  company instead of falling asleep; in at an hour you hardly ever are, he's
  surprised to see you.
- **Settings:** an About page with the release and a look for updates; a
  Sound page to pick the speakers, headphones or mic and nudge or mute each
  (a right click on the speaker in quick settings opens it); a Mouse page for
  the pointer speed, natural scrolling and tap to click, kept for the next
  login.
- **Dashboard:** the weather beside the greeting once you name your town, in
  pixel glyphs for sun, moon, cloud, fog, rain, snow and storm. Nothing goes
  to the network until a town is named.
- **Top bar:** what's playing beside the candles, dim while paused; a click
  plays or pauses, a right click skips.
- **Updates that don't break your desktop:** a new Hyprland or Quickshell
  waits until a Reaper OS build has booted and installed with it; the rest
  of your system updates as usual. It only waits when nothing else in the
  update needs it, and `reaper-update` says what it's waiting on.
- **The rice on your own Arch:** the reaper in fastfetch now shows only
  inside the Reaper session, so installing the rice changes nothing outside
  it. It already left your own Hyprland, terminal and other configs alone.
- **Tools:** an hourglass timer from the launcher ("timer 25", "timer 90s"),
  its sand running down in the bar, with a chime when time is up.

## 0.1 Ashfall

The first release: a whole desktop, built around the reaper.

- **The reaper:** a pixel sprite with seven moods who looks up at
  notifications, startles at critical ones, worries at low battery, perks up
  on the charger, dozes when you're away and reacts to screenshots.
- **Boot and login:** the reaper on the boot menu, a gothic graveyard splash
  with storm cloud over the moon, and a living lock screen with a carved
  pixel clock and a game-style cut-in, with its own sound, each time it opens.
- **Desktop:** a pixel top bar with a tray, an app launcher, quick settings
  (Wi-Fi, Bluetooth, volume, brightness, night light, keep awake, power mode,
  microphone, sounds), a dashboard with the calendar, music, notifications
  and the machine's vitals, and a window overview on Super+Tab.
- **Tools:** clipboard history on Super+V, an emoji picker on Super+.,
  screenshots and screen recording, a key sheet, and a settings window for
  Wi-Fi, Bluetooth, screens and keyboard.
- **Day and night:** living parallax wallpapers for day, dusk, dawn and night,
  with moving skies, grass and candle flames, and stepped pixel corners
  everywhere.
- **Install:** a pixel-art installer that puts on the whole OS or just the
  rice, asks about graphics, what you'll use it for and your language, and
  turns on speech for accessibility.
- **Updates:** updates through the reaper from the Reaper OS package repo,
  with a snapshot before each one that you can boot from the menu.
- **Terminal:** the reaper and Reaper OS in fastfetch and on the console.
- **Light:** foot instead of kitty, and no docs, headers or router firmware on
  the USB.
