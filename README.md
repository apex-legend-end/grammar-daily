# Grammar Daily

English grammar practice, free to start: short lessons, flashcards, irregular verbs, check-ups, and read-and-listen texts.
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

## Premium (soft gate)

The 118 main lessons, flashcards, verbs, texts and the daily goal are free. Premium adds a mistakes notebook, "Say it back" speaking practice, a module of advanced lessons, and removes the free daily limits (3 check-ups and 5 online translations a day).

- There are no accounts or payments yet. Premium is unlocked on a device with an access code.
- Codes are made with `scripts/make_codes.py` (kept outside this repo, together with the plain list of codes). Only salted SHA-256 hashes are published inside `app.html`.
- This is a client-side gate and can be bypassed by anyone who edits their own browser storage or reads `data.json`. Real enforcement needs accounts and a server.
- The Premium button for paying is disabled until a payment provider is connected (`PRO.pay` in the app).

