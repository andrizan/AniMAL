# AniMAL — Agents Guide

Rules and conventions for contributing to this project.

## Git Rules

- **NEVER commit without explicit permission** from the user.
- Never push, amend, or force-push unless asked.
- **NEVER run destructive git commands** unless explicitly asked:
  - `git reset --hard` — destroys all uncommitted work
  - `git clean -fd` — deletes all untracked files
  - `git checkout --` — overwrites files without recovery
  - `git restore` — same as above
- If a git operation goes wrong, use `git stash` or `git checkout -b` instead.
- Stage only intended files. Never commit secrets or keys.
- All commit messages MUST be in English and follow Conventional Commits:
  `type(scope): subject` (scope optional, subject imperative, lowercase, no trailing period).
- Allowed types: `feat`, `fix`, `chore`, `docs`, `refactor`, `perf`, `test`, `build`, `ci`, `style`, `revert`.
- Examples: `fix(anilist): cache empty extras to stop repeat fetches`, `feat(airing): throttle background schedule refresh`.
- **NEVER use `git mv`** — use the file tools (Write/Edit/Bash `mv`) instead. `git mv` stages immediately and risks unintended renames.

## Architecture

- **Feature-Based** with strict isolation: features never import from each other.
- Each feature: `data/` → `domain/` → `providers/` → `presentation/`.
- **State management**: `flutter_riverpod` only.
- **List edits**: go through `AnimeRepository.updateAnimeListStatus` /
  `deleteAnimeFromList`. They keep every SQLite snapshot of the personal status
  in sync (user lists, anime rows, stored airing week) and bump
  `animeListVersionProvider`. Do not `ref.invalidate` list providers after an edit.
- A provider that watches `animeListVersionProvider` must be rendered with
  `when(skipLoadingOnReload: true)` (or a `hasValue` check), otherwise an edit
  flashes a spinner and resets the scroll position.
- **Routing**: `go_router` with auth guard in `core/router/route_guards.dart`. The router is built once; the guard reads the live auth status and `AuthRefreshListenable` re-runs it, so never `watch` the auth state in `routerProvider`.
- **Codegen**: `freezed` + `json_serializable` for data layer DTOs only. Run `dart run build_runner build` after model changes.
- **Analysis**: `very_good_analysis` — run `flutter analyze` before reporting done.
- **Formatting**: run `dart format lib/` before commit to auto-format all Dart files.
- **Import ordering**: Dart has no built-in import sorter. Follow the order: `dart:` → `package:` → relative, alphabetically within each group. Use `directives_ordering` lint to catch violations.

### Layer contract

| Layer | Location | What goes there |
|-------|----------|-----------------|
| **Shared DTOs** | `data/models/` | `@freezed` classes matching MAL/AniList API JSON |
| **Shared API clients** | `data/mal/`, `data/anilist/` | Dio-based HTTP/GraphQL clients |
| **Domain entities** | `features/*/domain/entities/` | **Plain Dart classes** (NOT freezed) |
| **Abstract repos** | `features/*/domain/repositories/` | `abstract interface class` |
| **Use cases** | `features/*/domain/usecases/` | Single-purpose classes, named `get_*.dart` |
| **Repo impls** | `features/*/data/` | Implements abstract repo, maps DTO → entity |
| **Providers** | `features/*/providers/` | `@riverpod` providers, file named `*_providers.dart` |
| **Screens** | `features/*/presentation/screens/` | `*_page.dart` |
| **Widgets** | `features/*/presentation/widgets/` or `shared/widgets/` | Feature-specific or shared widgets |
| **Core infra** | `core/` | Logger, network, router, theme, storage, constants |

### Feature isolation rule
```dart
// ALLOWED — feature imports from shared layers
import 'package:animal/data/models/anime.dart';
import 'package:animal/data/mal/mal_api_client.dart';
import 'package:animal/core/logger/app_logger.dart';

// FORBIDDEN — feature imports from another feature
import 'package:animal/features/home/...';  // NO
```

If two features need the same data, lift the provider to `core/providers.dart` or create shared providers.

## API Strategy

| Data | Source |
|------|--------|
| User list, anime detail, score, ranking, seasonal | MAL API |
| Characters, voice actors, staff | AniList GraphQL |
| Airing schedule (airingAt, episode, countdown) | AniList GraphQL |
| MAL score (mean) | MAL API |

- **MAL is primary** for anime info and user data.
- **AniList is supplementary** for schedule and people data.
- When merging, MAL data takes priority.
- Cache API responses to avoid rate limits (15 min).

### Rate-Limit Protection

- **MAL** allows ~60 req/min. **AniList** ~90 req/min. **Every API call MUST be cached** at the repository layer.
- Use `MemoryCache` from `data/local/memory_cache.dart` for in-memory caching with TTL.
- **Cache durations by data type:**

| Data | TTL | Reason |
|------|-----|--------|
| User anime list | 3 min | Changes on user action; invalidated on edit/delete |
| Search results | 1 min | Results change frequently; debounce 300ms at provider |
| Rankings | 10 min | Stable within a session |
| Seasonal anime | 15 min | Season data is static |
| Anime detail | 15 min | Rarely changes |
| MAL user info | 10 min | Rarely changes |
| AniList extra info | 15 min | Characters/staff stable |
| AniList character/staff | 30 min | Very stable data |
| Airing schedule | 15 min | Already cached in AiringRepository |

- **AniList works lists** (a character's appearances, a staff member's works, a studio's productions) load `AniListClient.worksPageSize` (50, AniList's maximum) per request. The detail carries page 1 and a cursor (`worksCursor`); every further page is appended to SQLite by `AniListCache.appendWorks`, so the next visit starts from everything already loaded and requests only the pages after it. Never change the page size without bumping the schema and dropping the stored details, as `_migrateV3ToV4` did.
- **Invalidate user list cache** on `updateAnimeListStatus` / `deleteAnimeFromList`.
- **Never make uncached API calls** in widget build methods — always go through a cached repository/provider.
- **Avoid per-request methods** when a batched/cached alternative exists (e.g., use cached `getWeeklyAiringSchedule` instead of per-day queries).

## Reminders

- One notification per anime and episode: `AnimeNotificationService.reminderId(animeId, episode)`, with the anime id as the payload (an id with no payload is a reminder from before, and means the anime itself).
- Turning a reminder on follows the anime (persisted in `anime_reminder_follow`). `AnimeNotificationNotifier.sync` asks AniList for the next four scheduled episodes of every followed anime and schedules each one, so reminders carry on without the app being opened in between. It runs at launch and on resume, at most every 30 minutes, and stops following an anime that has finished. There is no background work.
- Reminders pending from before following existed are adopted at launch, so they carry on too.
- **Lead time**: the user picks 5, 15 (default), 30 or 60 minutes in Settings (`reminder_lead_minutes`, `reminderSettingsProvider`); `ApiConstants.notificationLeadMinutes` is only the default. Every text that names the lead time reads the setting. Changing it forces a sync that re-schedules the next four episodes of every followed anime and never creates a reminder that is already too late.
- **Follow what I'm watching** (setting `reminders_follow_watching`, default off): `sync` also follows every anime in the stored Watching list with status `currently_airing` (read from the SQLite cache, never from MAL), in the same batched AniList call. Those reminders are automatic (`anime_reminder_auto`): turning the setting off, leaving Watching or finishing airing cancels only them, and a manual follow always wins. Switching an automatic reminder off per anime records an opt-out (`anime_reminder_opt_out`) so the next sync does not bring it back. Syncs run one at a time and still only at launch, on resume, every 30 minutes at most, and when a setting changes.

## Logging

- Use `appLogger` from `core/logger/app_logger.dart` (standardized `Logger` with PrettyPrinter).
- Providers that need logging inject via `ref.watch(loggerProvider)`.
- Do NOT create new `Logger()` instances — use the shared `appLogger`.

## UI / UX Rules

### Shared UI
- **Spacing between cards**: 16px in every list (`AnimeCard` has an 8px vertical margin) and 12px between the cards of the Detail and Profile pages; `SectionCard` pads 18 by default (`SectionCard.defaultPadding`).
- **Cards**: use plain `Card`; the look (radius `AppRadius.card` = 24, `surfaceContainerLow` fill, no border, one soft warm shadow, quieter in dark mode) comes from `cardTheme` in `core/theme/app_theme.dart`. `SectionCard` is the one exception: section blocks round to `AppRadius.hero` (28). Do not override colour or shape per screen. Layers are separated by tone, never by borders.
- **Error / empty states**: use `ErrorView` (message + optional Retry) and `EmptyView` (icon, message, optional hint/Retry) from `shared/widgets/`. Both draw the icon on a rounded-square `StateTile` (soft accent for empty, dropped tint for failure); there is no mascot or illustration anywhere in the app. Do not hand-roll icon + text + button columns.
- **Markdown**: `MarkdownBody` (`shared/widgets/markdown_body.dart`, blocks from `parseMarkdownBlocks` in `core/utils/markdown_blocks.dart`, inline runs from `parseMarkup`/`LinkedText`) renders untrusted release notes: headings (semantic headers), nested lists, quotes and code blocks on tonal blocks without borders, bold, italic, strike-through, inline code and links. Only http/https links open (a label only otherwise), HTML and images are never rendered. The `Update Available` dialog uses it, with the notes scrolling inside a 60% max height. Do not add a markdown package: `flutter_markdown` is deprecated.
- **Section titles**: use `SectionHeader` (`titleLarge` slot, 17/22 w700, optional trailing caption such as a count).
- **Snackbars**: always through `showAppSnackBar` / `showAppSnackBarOn` (`shared/widgets/app_snack_bar.dart`), never a raw `showSnackBar(` or `SnackBar(` (a guard in `design_rules_test.dart` fails on one). A snackbar is a floating card in the inverted page colours (radius 18, padding 12×18) with a 22px icon by `AppSnackKind`: `success` (check) for a confirmed change, `info` for a failure, refusal or offline message, `copy` for a copied text, `download` for the update. The message stays plain `Text`; a button is an `AppSnackBarAction` (15px w800 in `inversePrimary`, which passes 4.5:1 on the inverse surface for every accent).
- **Loading**: a full-area load is a centred `CircularProgressIndicator`; inside a card use a skeleton or `LinearProgressIndicator`.
- **Chips**: `InfoChip` is the only pill (tonal by default, `dense` for cards). Status is never colour alone: `ListStatusChip` / `AiringStatusChip` in `shared/widgets/status_chip.dart` pair a tonal `StatusColors` container with an icon and a word; `CountdownBadge` switches to the alert icon and the dropped tint under six hours.
- **Tabs**: `PillTabBar` takes `labels` (and `icons`) and builds the `Tab`s itself: the selected tab is the primary pill from `tabBarTheme`, the others get their own tonal pill; `segmented` swaps that for a tonal track with a raised card pill. Tests find tabs with `find.widgetWithText(Tab, label)`.
- **Search**: no app bar; a tonal back button and the pill field share one row. Ranking cards carry `AnimeCard.rank` as a badge on the cover. MAL refuses a query under `ApiConstants.malSearchMinLength` (3) characters, so a query of two is answered by AniList instead (`AnimeRepository._searchShort`): hits without a MAL id are dropped, an anime MAL data is stored for is shown from that data (personal status included), and the results stay in memory because stored AniList data would replace MAL's. Under `ApiConstants.searchMinLength` (2) the page shows a hint and sends nothing. A failed search names its cause through `loadErrorMessage` (`core/network/load_error_message.dart`).
- **Library find and sort**: a `Find in list` button in the Library filter row opens an inline pill field that filters the current tab locally (every word must match the title, English title, Japanese title or a synonym, ignoring case and accents; no API call, not persisted, cleared on tab change). The sort menu has Title, Score (the MAL mean), Episodes, Airing, `My score` and `Updated`; entries with no value always sort last, ties break by title, and `ListSort.fromStored` keeps older stored values valid and falls back to Title.
- **Search filters and history**: while a search is active, `MenuPill`s (`shared/widgets/menu_pill.dart`) filter the results by format, airing status and start year on the client, because MAL's search has no filters (`Anime.startYear` comes from `start_date` or `start_season`, stored in the `anime.start_year` column). With a filter set the page asks for up to 100 results instead of 20 (`animeFilteredSearchProvider`, still cached per limit); the filters are page state and are not applied to the ranking. A filter that leaves nothing shows `No results`, `Try removing a filter` and `Clear filters`. Recent searches (`SearchHistoryNotifier`, SharedPreferences key `search_history`, at most 10, newest first, case-insensitive, only queries of `ApiConstants.searchMinLength` or more, saved on submit) show above the ranking when the field is empty, with `Clear` and a remove button per row.
- **Focus**: keyboard focus draws a 3px ring (`_focusRing` in `app_theme.dart`) on buttons, chips and segments and a primary tint on tabs and ink surfaces. Primary-filled buttons ring in `primaryContainer`; `TonalButton` (not `FilledButton.tonal`) is the tonal variant with its own primary ring.
- **Motion**: every route is a 200 ms fade (`fadePage` in `core/router/app_router.dart`), zero when `MediaQuery.disableAnimations` is set; chart animations follow the same flag.
- **Buttons**: primary `FilledButton` 52px (radius 18, soft accent glow), `TonalButton` for secondary actions, `TextButton` for inline ones; sort and filter are menu pills (`Title ↑`, `All airing ▾`; `MenuPill` in `shared/widgets/menu_pill.dart`). Progress bars are 10px rounded bars in the status colour.
- **Navigation bar**: `HomeNavBar` (`features/home/presentation/widgets/home_nav_bar.dart`), a floating rounded card 16px from the screen edges. It is custom, not Material's `NavigationBar`: the whole selected cell is tinted `primaryContainer` with a heavier label, labels are always shown, and each cell keeps the tab semantics (`Tab N of M`), a focus ring, a tooltip equal to its label and a 48px hit area. Find it in tests with `HomeNavBar.cardKey` / `HomeNavBar.cellKey(i)`.
- **Controls on imagery**: `ScrimIconButton` (48px circle on `AppColors.overlayDarker`); `raised: true` gives the card-coloured circle with a shadow used on the Detail and people-page covers.
- **Spacing and radius**: use `AppSpacing` (`xs` 4, `sm` 8, `md` 12, `lg` 16, `xl` 24, `xxl` 32; `page` = 20 is the horizontal gutter of every page and list card) and `AppRadius` (`sm` 8, `md` 12, `lg` 16 inputs, `cover` 18, `card` 24, `hero` 28, `sheet` 32, `pill`) from `core/theme/app_spacing.dart` for page, card and container paddings and corners. Micro offsets inside a component may stay literal.
- **Typography**: never set `fontSize`; pick a slot from `Theme.of(context).textTheme` and adjust only weight or colour. Change the weight with `AppTextStyles.withWeight(style, weight)`, not `copyWith(fontWeight:)` alone: google_fonts loads one file per weight, so `copyWith` keeps the slot's file and only fakes the weight. Colour goes through `copyWith`. `labelSmall` (12, w700) is the micro size for badges and chart labels; nothing is smaller than 12px. Titles and big numerals are w800. Tab labels come from `tabBarTheme`.
- **Targets and semantics**: every control has a 48px hit area (`IconButton` inside a 44–48px box, `SizedBox(height: 48)` buttons). Icon-only buttons carry a `tooltip`; progress bars carry a `semanticsLabel` (the value must stay numeric, Flutter validates it).
- `test/core/theme/design_rules_test.dart` fails on raw `fontSize`, `Colors.*`, `Color(0x...)` and hand-rolled error icons outside their allowed files.

### Cards
- **Unified card widget** (`anime_card.dart`) used across all pages.
- **Inset cover** (84×120, radius `AppRadius.cover`) on the left, info on the right. The card sizes to its content: never give lists a fixed `itemExtent`.
- Info rows: optional `header` line, title (2 lines) + ⋮, Japanese title, then `★ mean`, the `You 9` pill and the `ListStatusChip` (hidden with `showListStatus: false` on the Library tab, where the tab already says the status). A listed anime shows a progress bar with `watched / total`; a browse card shows `TV · 12 eps · Airing` instead. The footer holds the countdown, reminder bell and broadcast time; an optional `note` (why the card cannot open) goes under it. Genres, rating and media-type badges stay off the card.
- **Completed means every episode**: an entry whose status is Completed always reads as `total / total` (`displayedWatched` in `core/utils/list_progress.dart`, used by the card, the edit sheet and `MyListCard`), even when MAL stored a lower count. Saving Completed fills the count in: the edit sheet and `MyListCard` send the total, and `AnimeRepository.updateAnimeListStatus` looks the total up (stored anime, then the cached detail) when a Completed status arrives with no count; a count the user typed always wins, and an unknown total leaves the count alone.
- **Edit modal** on all cards: via ⋮ button or long press.
- Modal allows: change status (chips), edit episodes (`Episodes` label with a plain `+`/`−` stepper + text input on one row), change score (`ScorePicker` with its label, the hint beside it; tap the score again to clear). The reminder row (it names the lead time the user chose in Settings) is pinned in the footer above `Save`, so it never needs scrolling. `Save` is a footer pinned under the scrolling content, padded for the system bar and the keyboard, so it is never off screen; keep the content short enough that a compact phone (360×800) does not scroll (`on a phone` tests in `anime_card_edit_sheet_test.dart`).
- **Broadcast time**: convert JST → local OS time via `core/utils/date_utils.dart` (`Fri 23:30` on cards, `Fridays, 23:30 your time` on the detail page).
- **Score**: `anime.mean` from MAL (`StatusColors.star`). Personal score from `myListStatus?.score` as the `You N` pill on `primaryContainer`.

### Tabs
- Tabs should be **scrollable** when there are many.
- Active tab defaults to **today** (for day-based tabs).
- Don't add badge counts unless requested.

### Calendar Page
- 4 seasons (Winter/Spring/Summer/Fall) + "Later" tab.
- "Later" lists upcoming anime that have no start date yet (MAL `upcoming` ranking, first 3 pages, filtered on `start_date`). It does not depend on the selected year.
- Year selector: current year - 50 to current year + 1.
- Default year: current year.
- Auto-scroll to selected year in picker dialog.
- Anime without broadcast info shown at bottom without header.
- Day headers are upper-cased visually (`semanticsLabel` keeps the plain word) and are semantic headers.
- **No summary text** above cards (e.g. "100 anime · Spring 2026").

### Airing Page
- Data from AniList schedule + MAL scores.
- Grouped by day (Mon–Sun).
- Each card carries the airing time and episode above the title (`AnimeCard.header`); the countdown pill below omits the episode.
- The refresh button lives in the home shell's header (Airing tab only). It and the page's pull-to-refresh share `airingRefreshProvider` in `shared/providers/airing_refresh_providers.dart`, which wraps `refreshWeeklySchedule`, invalidates `weeklyAiringProvider` and reports empty/failed results for the snackbar.
- Countdown timer: `2d 5h`, `3h 20m`, `45m` (via `core/utils/date_utils.dart`).
- Urgent (< 6h): dropped tint plus the alert icon, never colour alone.
- **No header info** above tabs.
- Sort by airing time (earliest first).
- **Next up**: exactly one entry of the week carries a `Next up` tag (a dense `InfoChip`, `AnimeCard.tag`): the earliest airing still in the future, ties to the lowest anime id (`GetNextUp`, `nextUpAiringProvider`). It derives from `weeklyAiringProvider` and the shared `clockProvider`, so it moves on by itself without new requests; nothing is tagged when the week has nothing left. The tag shares the header row only when it fits and otherwise sits on its own line under it.

### Detail Page
- Cover image with gradient overlay (transparent top → surface bottom). The app bar title is hidden while the cover is expanded and fades in as it collapses (`_CollapsedTitle`), because the heading sits under the cover.
- Back and share buttons: raised circles on the cover (`ScrimIconButton(raised: true)`).
- **Full-screen image viewers** (`FullScreenImageViewer` for a cover or portrait with an optional `caption`, `FullScreenGalleryViewer` for the Gallery row) sit on `AppColors.barrier` (neutral midnight, no purple tint) with Close on a `scrim`. Pinch to zoom up to 4x; swiping is paused while zoomed. The gallery has a counter pill (`Picture N of M` for screen readers), a strip of 52×72 thumbnails under the picture (the current one ringed in the accent, tapping one jumps to it, `Open picture N of M`) and the hint `Swipe to browse, pinch to zoom`; while zoomed the strip and hint fade out and the counter becomes a scale chip (`2.4×`). A picture that fails shows `Couldn't load this picture` with `Retry` (`AppCachedImage.evict` then a rebuild); loading shows a 44px ring. The overlay colours are `AppColors.overlayDarker`, `barrier`, `iconMuted`, `scrimTile`, `scrimTrack` and `scrimDash`; on the barrier a light theme uses `primaryOnBarrier` so the accent keeps its contrast.
- Header, then nine cards 12 apart. Order = importance:
  1. Header: `headlineMedium` title (a semantic header) on a card that floats over the cover, Japanese title, type/episodes/status/rating chips, then three even stat tiles (score with its rating count, rank, popularity) through `HeroPanel`.
  2. Your list: `MyListCard` (status and score picker buttons, `watched / total` with a progress bar, −/"Mark episode N watched"/+ row, remove) or the Add button (`Add to Watching`, or `Add to Plan to Watch` while the anime has not aired yet). The page edits the list only through these; typing an episode number is done from a list card's edit sheet.
  3. Next episode (AniList, when airing): the soft-accent gradient card with the episode, its local air time and the big countdown, and under them the reminder as a white tile of its own (bell, label on one line, a 50×30 `Switch`; the whole tile toggles it); there is no bell in the app bar.
  4. Synopsis with genres (long synopsis collapses behind Read more).
  5. Information: aired/airing, season, broadcast (`Fridays, 23:30 your time`), duration (`24 min per episode`), source, studios, with Alternative Titles (English, synonyms) as a sub-section of the same card.
  6. Characters & voice actors (character on the left, voice actor on the right, side by side), then staff (AniList).
  7. Media: Videos (MAL `videos`: trailers and PVs, opened in the app that handles the link) and Gallery (MAL `pictures`, opened in `FullScreenGalleryViewer`) as two labelled horizontal rows of one `SectionCard`, each left out when MAL lists none, the card left out when both are empty. They ride on the detail request and its cache (`pictures_json`, `videos_json`).
  8. Related anime, then external links.
- Broadcast is stored in JST by MAL; show it converted to the device zone (day included) via `convertJstBroadcastToLocal`.
- Character, staff and studio pages share one hero bar (`ProfileSliverAppBar`, `profileHeroHeight` = 320): the name over its bottom edge on the fade into the page, the back button raised on the left. A character or staff member has a portrait; a studio has no picture in AniList, so its hero is a soft accent gradient with an icon tile, the same height and structure. Chips come right under the hero, then About, then the works.
- Characters & staff from **AniList** (not MAL). Their descriptions are markdown: `cleanAniListDescription` tidies them and `LinkedText(markdown: true)` draws bold, italic, strike-through and links; MAL text stays plain. A link to an AniList character, staff member, studio or anime opens that page in the app (`aniListLink`; an anime goes through `AniListClient.getMalId`); anything else, or a lookup that fails, opens in the browser.
- 4 items default, "See All" button to expand.
- Cards that have nothing to show are left out, never rendered empty.

### Profile Page
- Real data from MAL `/users/@me`.
- Header: avatar, name, one caption (`Member since March 2019 · Indonesia`), plus days watched, episodes and mean score. The connection state lives in Settings (the `Active` chip), not in the header, and the header has no refresh button: the data refreshes when its cache expires and `Retry` appears on a failed load.
- Library donut centred over 44px legend rows (dot, label, count, share); time invested as one bar per status sorted by days; then insight charts: score distribution and activity label only their highlighted bar, top genres, formats. Insights are computed from the cached user lists by `GetProfileInsights` (`profileInsightsProvider`), never from extra API calls.
- API status rows stay on one line whatever the error. An error or rate limit says `Error (400) · tap for details` and the tap opens a dialog with the code, the full message, the counts and a Copy button; never put the raw message in the row.
- Year in review: a card in the Insights group after Activity (`YearRecapCard`), computed by `GetYearRecap` from the same cached lists as the insights (`profileListsProvider` loads the five lists once for both), never from extra API calls. MAL gives no start or finish dates in a list, so a year counts the titles whose last list update fell in it (local time), and the card says so (`Counted from each title's last list update in 2026.`). It shows titles updated, completed, mean score given, top genres, busiest month, episodes finished and the top three rated titles; a menu pill chooses the year (default: the latest year with activity) and the card is left out when no year has any.
- Settings: the theme is a `SegmentedButton<ThemeMode>` (Light | Dark), styled by `segmentedButtonTheme`, with the `Accent` swatches under it. Logout is a full-width tonal button in the dropped tint.
- Charts are custom-painted widgets in `profile_charts.dart` (no chart dependency, to keep the APK small). Chart colours come from `AppColors` (`chartPalette`, status colours); bars that are not highlighted use `StatusColors.mark` and the highlighted one the primary colour.

## Font

- **Primary**: Plus Jakarta Sans only (400 body, 500 label, 600 label large, 700 title, 800 headings and big numerals).
- **Fallback**: platform system font (Japanese text uses the OS CJK font).
- Configured via `google_fonts` package in `core/theme/app_text_styles.dart`.
- Plus Jakarta Sans is bundled in `assets/google_fonts/` (static 400 to 800, Latin subset, `PlusJakartaSans-<Weight>.ttf`) and runtime
  fetching is disabled in `main.dart`. Adding another weight requires adding
  its `PlusJakartaSans-<Weight>.ttf` file there. No second family is shipped.

## Theme

- **Dark mode** by default (`ThemeMode.dark`).
- Material 3 with hand-tuned warm cream (light) and midnight (dark) neutrals and one Sky accent (`primary`, both the button fill and the link/active text colour); the schemes in `app_colors.dart` are explicit, not seeded.
- Theme built in `core/theme/app_theme.dart` (not hardcoded in `app.dart`).
- **Colors**: ALL colors MUST be defined in `lib/core/theme/app_colors.dart` — NEVER use raw `Colors.blue`, `Colors.green`, etc. Theme-aware colours come from `StatusColors.of(context)` (solid `list*` marks, `star`, and the `*Container` / `on*Container` pairs); static `AppColors.*` is only for overlays on imagery and the chart palettes.
- **Pure black**: a Settings switch (`amoled`, `amoledProvider`) turns the dark surfaces into `AppColors.amoled*` (page `#000000`, card `#0F1116`, tonal, high and highest steps lighter) through `buildDarkTheme(amoled: true)`; every contrast test runs on those surfaces for every accent. There is no `System` (Material You) accent: the `dynamic_color` package uses deprecated Material APIs, and deprecated code is not allowed here.
- **Accent**: Sky is the default; Rose, Apricot and Sage are chosen in Profile > Settings (`Accent` row of swatches, `accentProvider`, SharedPreferences key `accent`). `AccentPreset` and its light and dark sets live in `app_colors.dart`; `AppColors.schemeFor(accent, brightness)` swaps only the primary family (primary, onPrimary, primaryContainer, onPrimaryContainer, surfaceTint, inversePrimary). Neutrals, status colours, chart palette, `AppMark` and the launcher icon stay Sky-era fixed and do not follow the accent. Every accent must pass the contrast tests in both brightnesses.
- **WCAG 2.2 AA**: every text pair is at least 4.5:1 and every icon, border or chart mark at least 3:1. When adding a colour, check it with the same formula and keep the five chart colours as a set (they are validated for colour-vision deficiency together).

## App icon

- The mark is a check made of linked nodes (tracking, kept in step with its sources). It carries no logo of any service: never add MyAnimeList or AniList branding to it.
- `AppMarkPainter` (`shared/widgets/app_mark.dart`) is the only source of the geometry; the login page shows it through `AppMark`. The colours are the Sky gradient `AppColors.brandGradient`, a white glyph and the amber highlighted node `AppColors.markAccent`; change them there and nowhere else.
- Launcher icons are generated, not drawn by hand: `flutter test tool/render_app_icon.dart` rewrites the Android (legacy, adaptive background/foreground/monochrome) and iOS (opaque, no alpha) files. Add `--dart-define=PREVIEW_DIR=<dir>` to write a contact sheet instead.

## README images

- `docs/screenshots/` is generated, not captured: `flutter test tool/render_screenshots.dart` pumps the real pages with fake providers. Data must stay invented (fictional titles and user, generated artwork) and carry no MyAnimeList or AniList logos or artwork.
- `AppCachedImage.debugImageProvider` exists only so that tool (and tests) can show generated covers instead of network images; leave it null in the app.

## CI

- `quality.yml` (format check, strict `flutter analyze`, tests) runs on pushes to `main` and on pull requests only. A new push cancels a running PR check, never a run on `main`. It never builds APKs: do not add a build to the per-push or per-PR workflows.
- `release-apk.yml` builds and publishes the APKs on a `v*` tag (or by hand). It does not re-run the tests: a tag is released only when the tagged commit has a successful `quality.yml` run and none that failed, was cancelled or is still running, so wait for the checks on `main` before tagging. Generated files (`*.freezed.dart`, `*.g.dart`) are committed, so CI does not run `build_runner`.
- Release tags are `vX.Y.Z` or `vX.Y.Z-prerelease` (dot-separated letters, digits and hyphens, e.g. `v2.21.0-beta.1`); the workflow writes the tag into `pubspec.yaml`, and any other form is not a valid pub version. A run by hand builds `0.0.0-manual.<run>`.
- `security.yml` runs Trivy on `pubspec.lock`: weekly, by hand, and when `pubspec.lock` changes. `secret-scan.yml` runs Trivy's secret scan on every pull request and push to `main`. Dependabot (`.github/dependabot.yml`) opens at most one grouped weekly PR for pub packages and one for GitHub Actions.
- Third-party actions are pinned to a commit SHA with the version in a comment (Dependabot keeps them current); `actions/*` stay on their major tag. Secrets reach `run:` scripts only through `env:`, never as `${{ secrets.* }}` inside the script.
- Every job has a `timeout-minutes`. CodeQL is not used: it does not support Dart.

## Environment

- Credentials via `--dart-define` compile-time constants, NOT `flutter_dotenv`.
- Loaded by `core/config/env.dart` using `String.fromEnvironment()`.
- Variables: `MAL_CLIENT_ID`, `MAL_CLIENT_SECRET`, `MAL_REDIRECT_URI`.
- `.env` file is gitignored (for local script convenience, NOT used by the app).

## File Naming

| Type | Pattern | Example |
|------|---------|---------|
| Pages/Screens | `*_page.dart` | `home_page.dart`, `login_page.dart` |
| Providers | `*_providers.dart` | `home_providers.dart`, `airing_providers.dart` |
| Data models (DTOs, freezed) | `*.dart` | `anime.dart`, `mal_user.dart` |
| Domain entities (plain) | `*_entity.dart` | `anime_entity.dart`, `airing_entry.dart` |
| Abstract repositories | `*_repository.dart` | `home_repository.dart` |
| Repo implementations | `*_repository_impl.dart` | `home_repository_impl.dart` |
| Use cases | `get_*.dart` | `get_trending_anime.dart` |
| Shared widgets | `*.dart` | `anime_card.dart`, `loading_shimmer.dart` |
| API clients | `*_client.dart` | `mal_api_client.dart`, `anilist_client.dart` |

## Don'ts

- Don't remove broadcast time from cards (needed for countdown).
- Don't add unnecessary info/headers above tab content.
- Don't use AniList external links for character/staff (not supported by API).
- **Don't import from other features** — use shared data layer or lift providers.
- **Don't put freezed models in domain layer** — domain entities are plain Dart.
- **Don't create new Logger()** — use `appLogger` from `core/logger/`.
- **Don't hardcode API endpoints** — use `core/constants/mal_endpoints.dart`.
- **Don't hardcode GraphQL queries** — use `core/constants/anilist_queries.dart`.
- Don't add comments unless asked.
- Don't use emojis unless asked.
- Don't commit without explicit permission.
