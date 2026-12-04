# How the app works

The plan for Ridiculously Simple Video Diary. Nothing is built yet: this file
records the decisions made so far. The code has to follow it.

## What it is

Cut short clips out of the videos and photos on the phone, give each one a
date and a caption, arrange them as tiles, and render them into a movie
that's saved to the phone. Like 1 Second Everyday, without the extras, the
login, the ads and the branding.

## Decisions

- iPhone only for now (no iPad, no Android). Android may follow later.
- Everything stays on the phone. No account, no server, no analytics, no
  crash-reporting service.
- Light mode only. English and German; the store name stays English.
- Accent colour violet `#6C4BFF`, next to the RS logo green `#4BE895`.
  Font Sora, like the other RS apps.
- Bundle ID `com.globalhead.rsvideodiary`.
- Not in version 1: daily reminders, widget, filters, speed, music, private
  clips, sharing a project with other people, restoring clips from Photos on
  a new phone, transitions.

## Clips

- All clips live in one **library**. A clip is cut once and can be used in
  any number of movies.
- Sources: videos, Live Photos (used as short videos) and still photos from
  the Photos library, plus recording in the app's own camera.
- Length: 1 to 20 seconds in one-second steps. Default 1 second. If the
  original is shorter than the chosen length, the whole original is used and
  the clip is shorter.
- A still photo becomes a clip that shows the photo for the chosen length.
- Cutting screen: a strip of frames with a window of the chosen length that's
  dragged to the start point, frame-by-frame arrows, a length picker and a
  play button.
- Each clip has a **date** and a **caption**. The date starts as the day the
  original was recorded or taken and can be changed. The caption is up to 120
  characters and wraps onto more lines when needed.
- A clip is stored as its own file, so it stays when the original is deleted
  from Photos. It keeps the original's resolution up to 4K, because movies can
  be rendered in 4K. HDR becomes normal colour, slow motion plays at normal
  speed.
- More than one clip per day is allowed, with no limit.
- Every new clip is also saved to the Photos album **RS Video Diary Clips**
  as a backup. Putting it into that album needs Photos access (full or
  limited). If the user only allows adding photos, the copy is saved to
  Photos without the album, and the app says so.
- Deleting a clip from the library warns when movies use it ("Used in 2
  movies") and then removes it from those movies too.

## Movies

- Any number of movies, each with a name.
- A movie is an ordered list of clips from the library, shown as tiles like
  the iPhone camera roll. Clips added to a movie are first sorted by date;
  after that the order is changed by dragging tiles.
- **Removing** a clip from a movie keeps it in the library and in every
  other movie.
- Every movie is landscape 16:9. Portrait clips, and clips in any other
  shape, are shown whole with black bars, never cropped.
- Sound: each clip keeps its original sound; sound is switched on or off per
  movie. No music.
- Clips follow each other with hard cuts, no transitions.
- A preview plays the whole movie with dates and captions before rendering.

## Dates and captions in a movie

Set per movie:

- Show dates: on or off.
- Show captions: on or off.
- Position: top, middle or bottom, each aligned left.
- Size: small, medium or large.
- Font, one of ten bundled free fonts: Sora, Inter, Playfair Display,
  Lora, Bebas Neue, Archivo Black, Space Mono, Caveat, Permanent Marker,
  Pacifico. All are under the SIL Open Font License except Permanent
  Marker, which is under the Apache License 2.0. Each licence ships next to
  its font.
- The date sits above the caption, in the same font, in white with a soft
  shadow so it reads on any picture. Its format follows the phone's language,
  for example "Dec 4, 2026" or "4. Dez. 2026".

## Rendering

- Quality: 720p, 1080p or 4K, at 30 frames a second. 4K is offered only
  when at least one of the movie's clips is 4K; smaller clips are never
  scaled up just to make a 4K file.
- A progress screen shows while rendering; the app stays open until it's done.
- The finished movie is saved to the Photos album **RS Video Diary**, and a
  share button opens the phone's share sheet.
