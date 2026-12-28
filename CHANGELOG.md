# Changelog

Each TestFlight upload gets a version (tagged `vX.Y.Z` in git) and a build number (the upload time).
The version shows in the app under **Settings → About**.

## 0.9.2

- Fixed: iOS could shut the app down if it left the screen in the middle of an iCloud sync; it now asks for time to finish first
- Slideshow and night clock: a notification banner or Control Center no longer counts as a touch, which could hold them off

## 0.9.1

- Fixed: tapping the slideshow heart crashed the app

## 0.9.0

- Slideshow: swipe left for the next photo or right for the previous one
- Slideshow: a small heart in the top corner favorites or unfavorites the photo in Photos (tap again to undo). Showing Favorites, an unfavorited photo drops out once you move on; iCloud Shared Album photos can't be favorited, so they show no heart
- A tap anywhere else still goes back to the dashboard

## 0.8.1

- Built with Xcode 27 and the iOS 27 SDK, as App Store Connect now requires (no visible changes)

## 0.8.0

- Holidays are on the calendar: Thanksgiving, Labor Day, Mother's Day, Halloween, the clock changes and more sit at the bottom of the day with a gold star (turn off in Settings → Daily Info)
- Fixed: the daily card called a holiday that's today "Coming Up"; it now says "Today"

## 0.7.0

- Slideshow: each photo shows where and when it was taken in the top corner ("Santa Fe, NM · June 14, 2019"); photos without a location show just the date
- Fixed: the slideshow and night clock started behind an open Daily Moment (or any other open card); it now closes first

## 0.6.2

- Fixed: a fresh install on the kitchen iPad could start a second household with the placeholder family (Joe, Mom, Kid 1, Kid 2) before iCloud finished downloading the real one; it now waits for iCloud first
- One-time cleanup on the kitchen iPad: the extra households (old test data and that placeholder family) are merged into the real one, so everyone shows once on every device

## 0.6.1

- Meals: a meal typed as a list ("Chicken soup, crackers and blackberries") shows as the main dish with its sides, and the editor shows how it will be planned as you type; single dishes like "Mac and cheese" stay whole
- Meals: like Week on the Calendar, today's column is wider; tap a meal to widen its day so it's easy to read (tap again to open it), or tap a date to widen or even out the days
- Family members show once even if a leftover second household ends up on a device (the kitchen iPad showed two Laurens and two Jonahs)

## 0.6.0

- Night clock waits until the lights have been off for 30 seconds (was 10), and stays away for 30 seconds after a touch in the dark; turning the lights on still wakes it right away
- Recipes are now Mains or Sides: filter the Recipe box by All / Mains / Sides, add a recipe from just a name and a photo (no link needed), and switch any recipe between main and side
- Planning a meal: pick a main and any number of saved sides with one tap each, or start with only sides and add the main later (saving with only sides used to delete the meal)
- The Meals grid lists each side under the main dish ("+ Potatoes") instead of "+ 1 side"; a meal with only sides shows "No main yet" so a side never looks like the main
- "Add to plan" on a side recipe adds it as a side instead of replacing the main dish; "Add as a Side" in Find a Recipe works even when nothing is planned yet

## 0.5.2

- The header's daily card moves to its own row instead of shrinking to an icon when the top row is full (seven or more family members, or the TestFlight expiry warning)
- Opening the app no longer drops straight into the slideshow or night clock
- If a change can't be saved, Settings → Household now says so instead of quietly undoing it

## 0.5.1

- Fixed the header banner: on the kitchen iPad it kept jumping to a second row (squeezing the calendar) and sometimes showed only its icon with no text

## 0.5.0
- Calendar Week: today is wider by default; tap anywhere in a day to widen it, double-tap a day to add an event on that day (an entry with no day in it now lands on the day you tapped)
- Meals can have sides, each with its own recipe; the calendar still shows only the main dish
- Meals: press and hold a planned meal for Remove from Plan; keep moving to drag it like before
- Feast-day food: Find a Recipe opens the search inside the app; open a recipe to save it to Recipes, make it that day's dinner, or add it as a side
- Catholic feasts added to the calendar now show at the bottom of the day for the whole household instead of going to Google; "Show every feast on the calendar" puts all of them there
- Header: the rotating daily card is a little bigger and fills the space the family avatars leave; the dinner card is gone from the header (dinner still shows on Week and the slideshow)
- Night clock comes on about 10 seconds after the lights go off, with a built-in darkness level and nothing to set up (tested on the kitchen iPad)
- Settings is simpler: Daily Info and Kitchen Display have their own pages, Google and week start are one Calendar section, status lines show only when something's wrong, and the Ascension choice is gone (always Sunday)

## 0.4.0
- Meals: press and hold a meal to drag it to another day or swap it; recipe suggestions as you type; the week rolls like the Calendar; dinner shows at the bottom of each day on Week
- Adding ingredients to a list starts with nothing ticked
- Daily info near the weather, all optional in Settings: Catholic feast days, coming up, national and world days, today in history, a thought for today
- Catholic days: tap for the story, food ideas, things to do, readings, prayers and indulgences; show them on the calendar or add one to the family calendar
- Feast-day food: Find a Recipe opens a search for the dish, and Plan Dinner puts it on that day's dinner (it asks before replacing anything)
- Slideshow: photos that don't match the screen now show whole over a blurred copy, so nobody loses their head
- Slideshow button in the left bar; choosing photos moved to Settings → Kitchen display

## 0.3.0
- Calendar: Week is now a rolling view with today on the left (5 or 7 days); the Day view is gone
- Week: tap a day's header to widen it; shorter times and tighter cards so titles are readable; a chevron shows when more events are below
- Swipe to change pages on Calendar, Meals and Chores
- Month fits the screen on busy days, with a "+3" for events that don't fit
- The keyboard no longer opens by itself in Add Event and Add Meal
- iPad runs full screen, without the status bar
- Cleaner iPad portrait layouts

## 0.2.0 (build 202611080025)
- Lists use Apple Reminders, including shared lists (e.g. a family Shopping List)
- Recipes: paste a link or Share → CasitaCal from Safari to import photo, ingredients and steps; recipe box; cooking view; photo tiles for dinner
- Night clock also when the room is dark; optional walk-up wake (front camera); waking returns to Calendar/today
- Weather shows the town name
- Family invites: the invite link is verified in iCloud before sharing; Settings shows iCloud sync status and full errors
- Version and build number in Settings → About
- Recipes: **Add to list…** sends the ingredients you tick to a Reminders list (never automatic)
- Tonight's dinner (or tomorrow's, after 8 PM) in the header and on the slideshow
- Settings → About shows when the TestFlight build expires; the header warns 14 days ahead

## 0.1.0 (builds 202611072340, 202611080001, 202611080004)
- First TestFlight builds: calendar, chores, meals, kiosk mode, iCloud sync across your devices
