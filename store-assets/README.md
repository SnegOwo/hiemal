# hiemal — store assets

Built from real app captures with `build.py` (Python + PIL). No emulator, no
app code touched. Re-run with `python store-assets/build.py`.

## Files

| File | Size | Layout | Base capture |
| --- | --- | --- | --- |
| `feature-graphic.png` | 1024x500 | wordmark + snowflake left, tilted phone bleeding off right/bottom | `store-assets\source-detail-erased.png` (Boku dake ga Inai Machi detail) |
| `phone-01-home.png` | 1080x1920 | headline top, straight phone | `%TEMP%\opencode\home_top_black.png` |
| `phone-02-detail.png` | 1080x1920 | headline bottom, phone tilted -7° | `store-assets\source-detail-erased.png` (Erased detail, poster whole above the tabs) |
| `phone-03-profile.png` | 1080x1920 | headline top, straight phone | `%TEMP%\opencode\final19_profile.png` |
| `phone-04-explore.png` | 1080x1920 | headline bottom, straight phone | search screen capture (see build.py) |
| `phone-05-settings.png` | 1080x1920 | headline top, phone tilted 6.5° | `%TEMP%\opencode\settings_bento_lower.png` |
| `phone-06-forums.png` | 1080x1920 | headline bottom, straight phone | `%TEMP%\opencode\forum_no_line.png` |
| `phone-07-connect.png` | 1080x1920 | headline top, straight phone | `store-assets\source-mal-connect.png` (onboarding "bring your list." connect page, pre-login) |

Every screen is a real capture scaled into a black-bezel phone mockup (bezel,
rounded corners, soft shadow) — including `source-detail-erased.png`, the raw
capture that both the detail mockup and the feature graphic are cut from (its
4px emulator edge glow was trimmed). Status bar, home indicator and nav bar come
from the capture, never drawn in. Background is `#111111` with the same faint grain
as the app background; type is Poppins Bold (headline) and Geist Medium
(subline), both from `assets/fonts`. All text sits inside a 64px safe margin.

## Captions

1. **this season, sorted** — airing now, ranked by score
2. **know before you start** — scores, studios and reviews
3. **no account needed** — your stats stay on this device
4. **one search, every answer** — anime, manga, people, clubs
5. **set it once, forget it** — dubs, tabs, themes, storage
6. **same show, same people** — forums, clubs, episode threads
7. **your list, everywhere** — connect once, sync stays optional

Feature graphic: `hiemal` / *anime & manga, without the noise.* / seasonal ·
rankings · lists · forums.

## Store requirements

- **Play**: phone screenshots 1080x1920 are exactly 9:16 and between the 320px
  and 3840px limits; 2–8 accepted, 7 supplied. Feature graphic is 1024x500,
  24-bit PNG, no alpha, under the 1MB hint (check size after regeneration).
- **F-Droid**: accepts portrait phone screenshots at these sizes; no
  device-frame policy, mockups are fine.
- Backgrounds are flat `#111111`; no gradients, no accent colour. Posters supply
  the only colour.
