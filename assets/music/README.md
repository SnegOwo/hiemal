# The songs of "your year"

Three songs. Somebody picks one on the first page. The one that suits what they
watched is picked already:

| Song | For a year with a lot of |
| --- | --- |
| `snow` | romance, drama, slice of life |
| `fire` | action, horror, thrillers |
| `dawn` | comedy, adventure, fantasy |

## Put in a new song

1. Put the file in this folder. `mp3`, `wav`, `ogg`, `opus` and `m4a` all work.
   Around 90 seconds is plenty. `ogg` (opus, 112k) is the smallest that still
   sounds good. A `wav` makes the app much bigger.
2. Open `songs.json` and change its lines:
   - `file`: the name of the file
   - `icon`: a picture for it, in this folder. White on a see-through
     background, square, around 256 pixels. The app colours it.
   - `title`, `artist`: shown on the page of the song. Empty shows nothing.
   - `link`: opens when the name is tapped. Leave it empty for no link.
   - `bpm`: beats per minute. Ask the artist, they know it.
   - `chorus`: the second where the best part starts. Put it exactly on the
     first beat, the posters jump from there. `30.25` works too.
   - `placeholder`: `false` when you are allowed to publish the song.
3. Delete the old file, build, and look at the page.

Make the 20 or 30 seconds before the chorus good as well: that is what plays on
the first pages.

## Ask the artist for this, in writing

- use in a free app, worldwide, without an end date
- use in trailers and posts about the app
- their name and link in the app

The song files are not in git, the icons are. Keep a copy somewhere safe.
A release refuses to build while a song still says `"placeholder": true`.
