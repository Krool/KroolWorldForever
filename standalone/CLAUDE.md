# Standalone addons

Every bundle feature also ships as its own addon (owner, 2026-11-14). One source: the bundle's
`KroolWorldForever/`. `tools/standalone/build.js` generates each standalone from it; nothing here is
hand-copied code.

## Files

- `addons.json`: the manifest, one entry per standalone.
  - `key` is the feature's registry key, `folder` is `KW_<Name>`, and `title` is "KW <Title>".
  - `features` lists folders under `KroolWorldForever/Features`. `embedded` lists provider folders carried for their data only: Disenchant for Least Valuable and Quest Reward Value, Food Reminder for Least Valuable (its buff food list, 0.31.3), Kill Value for Rare Alert, Reagent Uses for Skill-Up Odds (which recipes can be learned, how and at what skill, 0.34.0).
  - `optionalDeps` go in the TOC. `relations` are CurseForge slugs and types.
  - `curseId` stays empty until the project exists.
  - `held: true`: on the owner's install only, left out of every release. See "Held features" in the repo CLAUDE.md. Nothing is held now.
  - Optional fields: `db` (default `<folder>DB`), `slash` (fallback words when the feature declares none, e.g. Quest Reward Value's `/kwq`) and `bindings` (secure button suffixes for Bindings.xml).
- `published.json` is the upload ledger: key -> {hash, version}. `release.ps1` commits it after a `-Publish`.
- `listings/<key>.md`: the CurseForge name, categories, relations, summary and description. Each description ends with `[Donate](https://ko-fi.com/kroolworld)`: labeled Donate, never the platform name. Before that come the named link back to the bundle and the "Found a bug, or want something added?" paragraph, which names the addon's own slash word plus `errors` (`/kw errors` on the bundle).
- `listings/bundle.md`: the bundle's own CurseForge page (project 1804317). Each feature name in its list links that feature's KW addon, and every KW description links back to the bundle. No CurseForge relations between the bundle and the KW addons (2026-11-15): every relation type (required, optional, embedded library, tool, incompatible) misdescribes "the same feature, packaged alone", and the CurseForge app installs required ones.
- `logos/<key>.png`: 512px placeholder logos, the same style as Reagent Uses' logo. The owner may swap them.

## How a standalone behaves

- **Contents.** It gets the Core files from the bundle TOC minus Hub.lua, plus a generated `Core/Identity.lua` (`root.ID.standalone = true`, its own names). It also gets its feature files, any embedded providers, a generated TOC, and Bindings.xml when needed.
- **Startup.** Nothing happens at ADDON_LOADED. At PLAYER_LOGIN it checks `C_AddOns.IsAddOnLoaded("KroolWorldForever")`.
  - If the bundle is loaded, the standalone yields: no saved table, settings, slash or hooks. It prints one line telling the player to disable one of the two.
- **Settings and commands.**
  - It has one Settings category, named after its title.
  - Its slash command is the feature's own (`/fqt`, `/kws`, ...). `settings`, `errors`, `chars`, `track`, `untrack` and `forget` are answered by Core.
  - The compartment click opens the feature's window or its settings.
- **Embedded providers** load their data but never enable or register events, so their learned data (Disenchant "seen", Kill Value loot) is not recorded by the host.
- **Reagent Uses** keeps its old folder `ReagentUses` and `ReagentUsesDB`, so the first users update in place. Its feature's `MigrateSaved` carries the old options over.

## Rules

- Lockstep versions: a release builds every standalone from the tag. `publish.ps1` uploads a standalone only when the SHA-256 of its files (the TOC Version line removed) differs from the ledger.
- A standalone's CurseForge changelog is the CHANGELOG bullets whose bold lead starts with the feature title. Otherwise it is "Shared fixes from Krool World Forever x.y.z.". So start bullets with the feature name: `- **Quest Trash: ...**`.
- Tests live in `tools/standalone/test/` because everything under `tools/test/` runs as a suite. `npm test` runs them:
  - each standalone alone;
  - the collision suite: the bundle plus every standalone in one Lua state, in both load orders;
  - the API lint over `build/standalone`.
- The `family` list in the bundle's `Core/Identity.lua` must equal the bundle plus every manifest folder (a test checks). Setups never toggles a family member.
- Listings are the source for the live pages, which nothing uploads: after a listing changes, set each page's Description (Markdown editor) and General > Summary in the authors console and save. A summary is at most 256 characters. Description and General save separately: save one tab before opening the other, or the console asks to discard. The editor rewrites the Markdown it stores (bare links become named links, `- ` bullets become `*   `), so compare by content, not by length.
  - **The agent does this, not the owner** (2026-12-01): Claude in Chrome reaches the console logged in (`https://authors.curseforge.com/#/projects/<curseId>/description`, or `/general`). The Markdown pane is the second `.tiptap.ProseMirror`, and its `editor` holds one paragraph per source line. `editor.commands.setContent({type:'doc', content:[one paragraph per line, an empty paragraph per blank line]}, true)` takes the listing text and enables Save. The Summary is a React input: set it with the native `value` setter, then dispatch `input`. A page script times out after 45 s, so a sweep of all 15 pages runs as a background async loop that writes its results to `window`, then a second call reads them. Wait for `document.title` to name the project before reading an editor, because the previous project's text lingers for a moment. Last full sweep: 2026-12-01. All 15 descriptions and summaries matched their listings. Every KW page links the bundle (`krool-world-ui`), and the bundle links every KW slug (15 since KW Food Reminder, 2026-12-02, when the bundle's description and summary were set again). Set since: the bundle's description (0.30.0) and KW Skill-Up Odds' description and summary (0.30.1) and description again (0.30.2), and KW One-Button Fishing's description and summary and the bundle's description (0.31.0), all 2026-12-02; KW Boats And Zeppelins' description and summary and the bundle's description (0.31.1), and KW Least Valuable's description (0.31.3 and 0.31.4), both 2026-12-03; KW Least Valuable's description and the bundle's description (0.32.0), 2026-12-04; KW Kill Value's description (0.33.0), 2026-12-05. A saved page reads back with `*   ` for each `- ` bullet and a bare URL as `[url](url)`: CurseForge's own Markdown, so normalize both before comparing it to a listing. The page script can `fetch` a listing from `raw.githubusercontent.com` at the pushed commit's full hash, so the text needs no retyping. Check a save by a hard reload, not by the toast: the "Changes saved successfully" toast of one save still shows after the next, so a Summary set while the General page was still loading looked saved and was not (0.31.1; set it again once the page settles, and the counter under the field shows the new length when the form has it). A save cut off by a reload is lost, and a read straight after a save can show the old text for a minute: wait a few seconds after Save, and read again before setting it twice. A capability change touches the listing's Summary as well as its Description, `addons.json` `notes`, the bundle TOC `## Notes` and the feature's `ns.blurb`/`ns.description` (0.30.0 missed all but the Description).
- Gallery images (Media tab): Add media > Choose from device opens a native file picker the agent cannot use. Before clicking it, hook `HTMLInputElement.prototype.click` in the page so a `type=file` input is kept (give it an `aria-label`, append it to `body` if detached) instead of opening the picker, click the button from the script, then `find` that label and `file_upload` a copy of the image placed in the scratchpad. The upload saves at once under a generated name; open the tile to set Title and Description, then Apply. New images show publicly with no review. Each gets a stable `https://media.forgecdn.net/attachments/...` URL (read it from the public gallery page's HTML), for a description to embed as Markdown `![alt](url)` (not tried on our pages yet: check the rendered page the first time); put it in the listing too, since the listing is the source. Empty galleries on 2026-12-02: KW One-Button Fishing, Quest Reward Value (the owner's shot shows the copper coin 0.30.5 replaced with gold: retake it), Rare Alert. A large in-game shot reads better cropped to the window it shows (Market Movers); a tooltip shot with a raw `item:<id>` line waits for a retake.
- Allow Comments (General tab) is on for every project (owner, 2026-11-20): comments and GitHub issues are where players report bugs and ask for features. A new project gets it switched on when it is created.
- CurseForge: every standalone is its own project under the same author, with Ko-fi as the donation method, GitHub source (this repo) and Automatic Packaging off. Check that each uploaded file is tagged Forever 1.60.1.
- A project created minutes ago can refuse its first API upload: 403, errorCode 1006, "You do not have permission to manage files for this project" (KW Boats And Zeppelins, 2026-11-18, about 15 minutes after it was created; a retry a few minutes later went through). By then the bundle is already up, so finish with `scripts\publish.ps1 -Zip dist\KroolWorldForever-<v>.zip -Version <v> -Notes <the CHANGELOG section> -SkipBundle`, which uploads only the standalones still owed, then commit `published.json` as "Record standalone uploads <v>".

## Adding a feature

1. Feature folder, TOC entries and a test suite, as for any bundle feature.
2. A manifest entry, and its folder in `Identity.lua`'s `family`.
3. `listings/<key>.md` and `logos/<key>.png`; create the CurseForge project and put its id in `curseId`. The agent can create it in the console (KW Food Reminder, 2026-12-02): Create A Project > World of Warcraft; name, logo (the crop box starts smaller than the image: drag its corner to cover it all), summary, Main category, Allow Comments; the description through the Markdown editor as above; MIT License and "Allow distribution to 3rd party". Then, on the new project: Source (GitHub, `Krool/KroolWorldForever`, no automatic packaging) and General > Donation Method (Ko-fi, `kroolworld`). Its first upload went through minutes later. Add the feature, linked to its KW page, to `listings/bundle.md` and paste that description into the bundle's CurseForge page.
4. Release: the bundle and the new standalone ship together.
