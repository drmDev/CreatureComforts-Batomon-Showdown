---
name: release
description: Publish a Creature Comforts release to GitHub (tag, package, release, validate). Only when the user types /release.
disable-model-invocation: true
---

# Release Creature Comforts

Automates the release with `dev/release.ps1` (local, gitignored). Do not publish without the user's explicit OK on the changelog.

1. Confirm the version in `mod.json` and `mod_main.gd` match and are already committed and pushed to `main`. Do not bump the version unless asked. If the tree is dirty or unpushed, stop and tell the user.
2. Find the previous tag (`git describe --tags --abbrev=0`) and read `git log <tag>..HEAD`. Draft a changelog for players: extremely brief, plain ASCII (no emoji or curly quotes), 2-5 short bullets, no commit hashes or internal refactors. Show it to the user.
3. Wait for the user to approve or edit the changelog.
4. Write the approved text to a temp file outside the repo (the session scratchpad; `dist/` is wiped by packaging), then run:

   ```powershell
   .\dev\release.ps1 -NotesFile <path> -Yes
   ```

   `-Yes` is only allowed because the user approved the changelog in step 3. The script runs checks, packages, tags, pushes the tag, creates the GitHub release with the zip and `update.json`, then runs `validate_release.ps1`.
5. Report the result: release URL on success; on exit 1 say what failed and do not retry blindly; on validation exit 2 (GitHub did not answer) suggest re-running `.\dev\validate_release.ps1 -Version <ver>` later.

If `gh` is not logged in, tell the user to run `gh auth login` (interactive). Never delete a published release or tag without asking. Nexus Mods upload and the Discord announcement are manual; offer the changelog text for pasting.

## Final report

End with the script's Summary as small bullets (what was checked, tagged, published, validation result, release URL) and the changelog in a code block ready to paste into Discord:

```
**Creature Comforts <version>**
- <approved changelog bullets>
```
