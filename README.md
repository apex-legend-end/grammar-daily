# Grammar Daily

Free English grammar practice: short lessons, flashcards, irregular verbs, check-ups, and read-and-listen texts.
It runs in the browser, works offline, and can be added to an iPhone or Android home screen. There is no account and no study data is sent to a server: progress is saved on the device, with a backup file you save yourself. The optional English/Russian Translate tool sends the text you type to the free MyMemory service, only when you press Translate.

## Files

| Path | What it is |
| --- | --- |
| `index.html` | Landing page |
| `app.html` | The study app |
| `data.json` | All lessons, cards, verbs and texts |
| `sw.js`, `manifest.webmanifest`, `icons/` | Offline support and home-screen install |
| `fonts/` | Self-hosted fonts (no outside requests) |
| `privacy.html`, `404.html` | Privacy page and not-found page |

It is plain static files, so any static host works (GitHub Pages, Netlify, Cloudflare Pages).
All links are relative, so it also works from a sub-folder such as `/grammar-daily/`.

## Publish with GitHub Pages

1. Settings → Pages.
2. Source: Deploy from a branch. Branch: `main`, folder: `/ (root)`. Save.
3. Wait a minute, then open the address shown at the top of that page.
