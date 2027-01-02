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

- Clips live **in their movie**. There is no separate clip library. A clip
  is cut straight into a movie; to use it in another movie too, it's copied
  there, and the copy is a clip of its own with its own file, date and
  caption.
- Sources: videos, Live Photos and still photos from the Photos library,
  plus recording in the app's own camera. A Live Photo is cut as its short
  video by default; a Video | Photo switch at the top of the cutting screen
  uses its still picture instead, which can then have a photo effect.
  Editing such a clip later starts from the still again.
- The app only reads the originals in Photos. It never changes, moves or
  deletes them. It keeps no copies of clips in Photos unless "Save clips to
  Photos" is on in the app's settings (the gear on the home screen; off by
  default): then each new clip is also saved to the album "Simple Video
  Diary", made when first needed. Turning it on asks for Photos access;
  refused, it stays off and points to Settings.
- Sound effects (app settings, on by default): a short two-note chime when
  a clip has been cut (not when an edit is saved or a clip is skipped).
  It plays at the media volume, as loud as a video.
  The chime is made from sine waves by tool/make_cut_sound.py.
- Saving a cut clip, or the changes to one, taps the iPhone's success
  haptic (not when a clip is skipped). It follows the phone's own haptics
  setting.
- App settings end with Storage: a bar of the phone's storage with the
  app's share (library, clips and temporary files) in violet, the rest of
  what's used in grey and the free space empty, and under it "This app
  uses 1.2 GB. 20 GB free of 128 GB." Counted when the screen opens.
- Several clips can be cut from one original. Each clip remembers which
  original it came from.
- The app's own picker shows the Photos library newest first, grouped by
  day, or album by album (Photos' own collections, then the user's
  albums), with a heading for each day. It opens scrolled so the
  movie's latest clip sits at the bottom, with everything newer above it.
  Originals already used in the movie being edited are greyed out (no
  label) but can still be picked. Originals used only in other movies look
  normal. When the last pick was cut from an album, the picker opens on
  that album next time (in any movie, also after a restart); after a pick
  from the days, or when that album is gone, it opens on the days.
  This needs Photos read access; with access to only some photos the
  picker offers to share more, and without access it offers Settings or
  the system picker (which can't mark anything).
- Length: 1 to 20 seconds, in half-second steps up to 5 seconds and
  one-second steps after that. Default 1 second. If the
  original is shorter than the chosen length, the whole original is used and
  the clip is shorter.
- A still photo becomes a clip that shows the photo for the chosen length.
  It can be given an effect (default none). First the intros, which move
  only at the start and then hold still, all within about half a second:
  bounce intro, shake left–right intro, shake up–down intro, camera
  bounce intro (each dying away), expand in (grows from the middle to the
  whole frame), spin in (grows while turning once), and swipe in left,
  right, from above and from below (swept in from beyond an edge in under
  a fifth of a second). Then wiggle, which keeps rocking. Clips saved
  with the effects that were taken out (shake left–right, shake up–down,
  bounce, bounce into camera) keep their video; editing one starts it
  with no effect. The
  clip's thumbnail is taken once an intro has settled. Where the movement uncovers the photo's frame, dark grey shows.
  The effect is written into the clip's video, with the same sums as the
  editing screen's live preview. A photo clip's video has a frame every
  1/30 s, so the movement starts on the very first frame.
- Cutting screen: a strip of frames with a window of the chosen length that's
  fixed in the middle; the video slides under it by as far as the finger
  goes, from wherever the finger lands, and a tap moves nothing. Let go
  mid-swipe and the frames glide on, slowing down until they stop (the
  same feel as scrolling in iOS); touching the strip stops the glide.
  While the strip moves, the picture above follows with one seek at a
  time, going straight to the latest frame asked for, so the player never
  falls behind and holds up the strip. A long
  The window is always the same size, a fifth of the strip's width in its
  middle; the frames are scaled so the clip's length fills it, zooming in
  for a short clip and out for a long one. Handles on the window's left and
  right edges change the length in tenths of a second (1 s to 20 s): the
  left one moves the start and keeps the end, the right one moves the end;
  while one is dragged the frames hold still, and on letting go the window
  goes back to its size in the middle, the frames rescaled under it. Frame-by-frame arrows sit above the strip at either end,
  with the chosen part's times between them, and the Length tool's − and
  + jump through the usual lengths. A play arrow over the video plays the whole original
  like any video, and the frame strip slides along with it, a white line
  at the window's left edge marking the playing moment (it stays put while
  paused and slides back to the chosen start when playing stops); the "Preview" button plays only the chosen part, stopping on its last frame
  (checked every frame), so it's exactly what the clip will be.
  While Preview plays the chosen part, a thin violet line in the window
  shows where playback is, following it about every 8 ms.
- Each clip has a **date** and a **caption**. The date starts as the day the
  original was recorded or taken and can be changed. The caption is up to 120
  characters and wraps onto more lines when needed.
- A clip is stored as its own file inside the app, so it stays when the
  original is deleted from Photos. It keeps the original's resolution up to 4K, because movies can
  be rendered in 4K. HDR becomes normal colour, slow motion plays at normal
  speed.
- More than one clip per day is allowed, with no limit.
- Deleting a clip asks first, then deletes it and its file. Deleting a movie
  deletes its clips too. The originals in Photos stay either way.
- The clips are included in the iPhone's own backup (iCloud or computer),
  like any app's data.

## Movies

- Any number of movies, each with a name.
- The first screen lists the movies, each shown by its cover: a clip
  chosen at the bottom of the movie's settings (from a grid of its clips), else its first
  clip, or the movie's name written large while it has no clips.
- A movie is an ordered list of its clips, shown as tiles like the iPhone
  camera roll. Each tile has an icon in its top left corner: a camera for
  a photo, a video camera for a video, or the Live Photo rings for a clip
  from a Live Photo (whether used as its video or its still). New clips, cut or copied from another movie, always go at
  the end; the order is changed by dragging tiles.
  The grid fills the whole screen, top to bottom edge; the movie's bar and
  the Preview and Render buttons float over it on a dark shade that fades
  into the tiles, and the last row scrolls clear of the buttons. Like Photos,
  the tiles start below the bar, so none is covered and each can be
  held, and slide up under it as the grid scrolls; a grid too long for
  the screen opens scrolled to its end, the newest clips, so its tiles
  fill the screen up to the top edge.
- A new clip's date and caption start with the font, size and place the
  last new clip was cut with (or the movie's, until one is chosen); the
  app keeps that across launches. Editing a clip doesn't change it.
- Editing a clip (from the hold menu) opens the cutting screen for it:
  length, where it starts in the original, rotation in quarter turns,
  mirroring, whole picture or fill frame, brightness, contrast,
  saturation, brilliance, vibrance, vignette, volume, date,
  caption, and the caption's own font, size and place (or the movie's).
  Fill frame enlarges a picture that isn't the movie's shape (such as a
  portrait video in a landscape movie) until it covers the frame; it's dragged to choose the part that
  shows and pinched or slid up to 4× larger. Only that part is kept in
  the clip's file. A frame in the movie's shape shows the clip as the movie will. The clip is cut again from its original, copied in
  again from Photos; when the original is gone, from its base, the
  unchanged cut it keeps from its first edit, so it can still be
  shortened or moved within that. New clips get the same controls.
- Light and colour run the same sums in three places so the saved clip
  looks as the preview did: lib/domain/tone.dart (tested),
  shaders/look.frag (the live preview) and the engine's Tone.swift (the
  saved clip, worked on sRGB values). The vignette darkens the kept
  frame's corners, from 0.4 of half its diagonal outwards.
- The cutting screen keeps the clip in view while it's changed: the
  picture fills the top, a video's frame strip sits under it, then a row
  of tools (Length, which shows the seconds, Text, Text style, Picture,
  Brightness, Contrast, Saturation, Brilliance, Vibrance, Vignette,
  Volume, Effect) above Skip and Save. Tapping a tool opens
  its controls in a light grey card that slides up from the bottom, with Cancel (puts back what the
  tool changed) and Done. A tool that has changed something is violet;
  Volume without sound and Effect for a video are greyed out. While the
  keyboard is up the frame strip steps aside.
- Tapping a clip opens it. Touching and holding a clip and dragging it
  moves it. Holding opens a menu like Photos' as soon as the hold is felt,
  before the finger lifts; moving the finger then closes it and drags. The
  menu blurs the screen, the clip plays on a loop in a rounded card (with its own
  sound setting, also when the phone is on silent), and under it a dark
  menu headed by the clip's date: edit, sound on/off, copy to other
  movies, delete. Copying lists the other movies, last
  worked on first, to tick; each ticked movie gets its own copy, also
  when it already has one. With no other movies the sheet says so,
  and its Copy button is greyed out.
- Options are never hidden, only greyed out when they don't apply: Select
  without clips, Skip with one original or when editing, the Video | Photo
  switch for anything but a new Live Photo, Enlarge with the whole
  picture, Volume without sound, photo effects for a video, Reset and
  "Use the movie's" when there's nothing to undo, Choose cover without
  clips.
- A movie's ••• menu can duplicate it: the name starts as the movie's
  name plus "copy" ("Kopie" in German), and the copy gets its own copies of
  every clip, in order, with the same settings and cover. The copy then
  opens in place of the original.
- Select mode, like selecting photos in Photos: tap Select, then tap clips
  or swipe across them to tick them; Preview and Render then use only the
  ticked clips, in the movie's order.
  Delete, on the left above the clips, deletes the ticked clips after
  asking (greyed out until one is ticked); Select all is on the right.
- A movie is landscape 16:9 or portrait 9:16, chosen in its settings
  (landscape to start with). The cutting screen, the settings preview,
  the preview and the render all use that shape; a portrait 1080p movie
  renders at 1080×1920. Clips in another shape are shown whole with
  black bars unless filled. Date and caption are sized by the frame's
  shorter side, so they look the same either way up. A clip filled
  before the orientation changed, or copied in from a movie the other
  way up, keeps its crop until it's edited again. Home screen cards stay
  16:9.
- Sound: each clip keeps its original sound, on by default; it's switched
  on or off per clip, and a muted clip shows a crossed-out speaker. Movies
  that had sound switched off as a whole keep it off for their clips. No
  music.
- Clips follow each other with hard cuts, no transitions.
- The date can have a grey pill behind it to set it apart from a busy
  picture (movie settings, Text): none, light, medium or strong (35%,
  55% or 80% cover). It's part of the shared caption layout, so the
  preview and the rendered movie match. Greyed out while dates are off.
- The caption can have its own grey pill, with the same four choices. It
  hugs the caption's lines (rounded like a one-line pill when it wraps)
  and keeps its edge at the margin. Greyed out while captions are off.
- Beat (movie settings): off, or a beat every ½, 1, 1½, 2 or 3 seconds of
  the finished movie, from its start, over the clips' own sound. It suits
  movies whose clips are all as long as the beat or a multiple; the
  setting says how many clips don't fit. A beat sounds like a heartbeat
  (the default: a deep lub on the beat and a softer dub 0.24 s later, or
  sooner in a short beat) or simple techno (a kick on the beat and an open
  hi-hat halfway to the next), greyed out while the beat is off; choosing
  one plays a beat of it. The sounds are made by tool/make_beat_sounds.py,
  driven into soft clipping so their low notes are heard on a phone's
  speaker. The render mixes each beat's hits into one sound file and lays
  it in after speeding up, so it keeps its time; the preview plays the
  same beat, laid in the same way.
- The buttons, big and round, have a fine outline and soft depth, after
  the controls in the iPhone's Photos app: a hairline rim, a faint sheen
  from the top, and a wide, soft shadow (lib/ui/common/buttons.dart,
  Depth). They keep the app's colours; the translucent ones on the dark
  clip grid have no shadow.
- The home screen lists the movies newest first. Touching and holding a
  movie lifts it, to drag it to another place; the order is kept, and
  moving a movie doesn't count as working on it.
- Each movie card has a three-dot menu in its lower right: movie settings
  (opened over the home screen), rename, duplicate and delete, each asking
  first as on the movie's own screen. A copy made here stays on the home
  screen, at the top.
- A preview plays the whole movie with dates and captions before rendering.
  Below the picture a row of the clips' thumbnails shows where it is: the
  clip playing framed in violet, those still to come dimmed; the row
  keeps the playing clip in the middle, and a tapped clip plays from its
  start.
  It opens paused on the first clip's first frame and plays when Play is
  tapped.
  The iPhone side lays the clips, their sound, the speed and the beat out
  with the render's own code (MovieRenderer.compose) and plays them as one
  video (MoviePreview.swift), so the cuts and the beat fall exactly where
  they do in the rendered movie. Only the captions are drawn by the app,
  on top, switching when the player says the next clip has started. A
  change to the speed, the beat or the shape lays the movie out again and
  plays on from the same moment.
  The movie's frame has rounded corners, black where a clip doesn't fill
  it, on a dark grey screen. The app stays upright everywhere else, but the
  preview can be turned: held sideways, the movie fills the screen, with
  the status bar and the controls hidden, and a tap pauses or plays it;
  held upright again, the preview is as it was. Leaving the preview puts
  the app upright again.
  Under its controls, a row of tools (Text, Position, Size, Orientation,
  Speed, Beat, Quality, Font, Cover) opens each movie setting in the same
  sliding grey card as the cutting screen, with Cancel (puts the setting
  back) and Done. Changes save at once and the preview follows them; a
  tool whose setting differs from a new movie's is violet. The movie
  settings sheet lists the same controls one after another.

## Dates and captions in a movie

Set per movie:

- Show dates: on or off.
- Show captions: on or off.
- Position: top, middle or bottom, and left, centre or right (left to
  start with). A clip can choose its own, like its font and size.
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

- Playback speed (movie settings): a slider from 1× (normal) to 3×, in
  quarter steps, with how long the finished movie will be at that speed.
  The render squeezes the whole movie, sound included (its pitch is kept),
  and the captions stay with their clips. The preview plays at the same
  speed; the home screen card keeps showing the normal-speed length. While
  rendering, a movie that isn't at 1× says so with its length, e.g.
  "At 1.5× speed · 0:28".
- While rendering, the movie's clips run along the bottom of the screen as
  a train of thumbnails, from right to left: the clips done so far against
  the right edge, with a grey slot after them for the one being worked on
  (reckoned from the render's progress). Each time one is done, the train
  slides a place to the left and its thumbnail fades into its slot.
- While rendering, "Keep the app open until it's done." stands out in a
  bordered box with a warning sign.
- Movie quality: 720p, 1080p or 4K, at 30 frames a second. Tapping
  Render asks for the quality again, starting at the movie's; that choice
  is for this render only and leaves the movie's setting as it is. 4K is offered only
  when at least one of the movie's clips is 4K; smaller clips are never
  scaled up just to make a 4K file.
- A progress screen shows while rendering; the app stays open until it's done.
- The finished movie is saved to the camera roll, with no album of its own.
  This needs only "add to Photos" permission. A share button opens the
  phone's share sheet.
