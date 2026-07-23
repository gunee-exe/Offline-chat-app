# Screenshots for the main README

Drop images here with these **exact filenames** — the root `README.md` already links to them.

| Filename | What to capture |
|---|---|
| `welcome.png` | First launch: the logo + "offline chat" + the username field. |
| `online-now.png` | The *Online now* tab with at least one other peer listed (two phones on the same WiFi). |
| `chat.png` | A conversation showing a few text bubbles, an inline photo, a swipe-reply quote, and an emoji reaction — one screenshot that shows off the chat UI. |
| `preview.png` | A received photo opened full-screen in the in-app viewer. |
| `settings.png` | The settings screen (theme options + the about notes). |
| `demo.mp4` | Short screen recording, ideally side-by-side phones: peer appears in *Online now* → tap → send a message → it lands on the other device. 10–15s is plenty. |
| `demo-poster.png` | A single still frame from the video — used as the clickable thumbnail. Pick a frame where both phones are visible. |

## Embedding the video

MP4 is the right format — far better quality and smaller than a GIF. But note:

> **A relative `.mp4` path will not play on GitHub.** `<img src="…mp4">` shows as broken, and
> `<video>` tags are stripped by GitHub's HTML sanitizer. GitHub only plays video served from
> its own asset URLs.

Two options:

1. **Committed fallback (already set up).** `demo-poster.png` is shown as a thumbnail that links
   to `demo.mp4`. Works everywhere — GitHub, local previews, anywhere the repo is browsed.
2. **True inline player on GitHub.** Open any issue / PR / discussion in the repo (you don't have
   to submit it), drag `demo.mp4` into the comment box, and GitHub uploads it and gives you a
   `https://github.com/user-attachments/assets/…` URL. Paste that **bare URL on its own line** in
   the main README where the poster link currently sits. There's an HTML comment there with these
   same steps.

## Tips

- Capture in **dark mode or light mode consistently** so the set looks cohesive; the coral→purple
  gradient reads well in both.
- Portrait orientation, same device (or same resolution) for every shot.
- For `demo.gif`, record both phones in one frame if you can — seeing the message arrive on the
  second device is the whole point of the project.
- Keep usernames friendly and readable (e.g. `ali`, `sara`) since they appear throughout the UI.
