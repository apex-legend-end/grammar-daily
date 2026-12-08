# Security

Grammar Daily is a small static site. Progress is stored on your device, and optionally in your own account.

## Reporting a problem

If you find a security problem, please do not post the details in a public issue. Use GitHub's private reporting instead: open this repository's Security tab and choose "Report a vulnerability". Say what you found, how to repeat it, and what it lets someone do. We will read it, fix it, and tell you when it is fixed.

## What is protected

- The pages only run their own scripts. A strict Content-Security-Policy refuses any other script, any other site's code, frames and form posts.
- Text from lessons, backups, translations, speech and sign-in replies is always shown as text, never as code.
- Accounts use a one-time email code or Google, with no passwords. Each person's progress is one database row that only they can read or change (row-level security).
- Premium codes are stored only as one-way fingerprints. Wrong guesses are rate limited.
- No tracking, no advertising code and no third-party scripts.

## Known limits

- Premium is a soft gate: the lesson file is public, so it is not a defence against someone reading the lesson text.
- Anything saved only on a device can be edited by the person who owns that device.
