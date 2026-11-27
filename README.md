# Spanish phrase bank

## After a Spanish conversation
1. In Claude Code (this SUDDY-youtube folder), just type `/spanish` and press Enter.
   Claude opens claude.ai, finds any Spanish chats it hasn't added yet (tracked in `processed-chats.txt`) and reads them.
   - You can still paste a transcript after `/spanish`, or give a file: `/spanish C:\path\to\file.txt`.
2. Conversations about a specific topic (trading, rugby, a trip) get their own category on the site.
3. Claude pulls out the phrases and your mistakes, adds them to the bank (no duplicates), updates the website, and gives you a quiz. Reply with your answers to get them marked.

## Where things live
| File | What it is |
|---|---|
| `phrases.json` | The master phrase bank. Don't edit by hand. |
| `phrase-bank.md` | Backup document of every phrase, grouped by category. Open it any time. |
| `site-url.txt` | Link to the website (works on phone and computer, signed in to claude.ai). |
| `transcripts/` | Your raw conversation transcripts. |
| `tools/Add-Phrases.ps1` | The script that merges new phrases and rebuilds the backup. |

"Learned" ticks are saved on the website itself, so they sync between phone and computer.
