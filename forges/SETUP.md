# Forges

Forges is a read-only Tangled/GitHub/GitLab work queue for Noctalia v5.8.0
(API 63).
It adapts Shangshui0302's MIT-licensed [GitHub Kanban](https://github.com/noctalia-dev/community-plugins/tree/63150dc53560297140164083b4d14d4aaaf59bc8/github-kanban)
0.2.6. The upstream snapshot declares MIT in its manifest and includes no separate
license file; original author attribution is retained in the manifest and
adapted helpers.

## Accounts and switching

Install `tg`, `gh`, `glab`, `curl`, and `xdg-open`. Authenticate outside the plugin:

```sh
tg auth login your.handle
gh auth login
glab auth login --hostname gitlab.school.edu
```

Select **GitLab** in the panel or as the Default forge. Set **GitLab instance URL
(HTTPS)** to your school's origin, for example `https://gitlab.school.edu`;
the default is `https://gitlab.com`. Do not include `/api/v4`, a project path,
credentials, or query parameters. HTTP and subpath installations are not supported.
Authenticate `glab` against the same hostname (including port when applicable),
using a token with `read_api` access. Credentials remain managed by `glab`.
GitLab lists up to 50 membership projects and 30 open merge requests/issues per
project. Nested groups such as `school/course/project` are supported. All work
unions authored and assigned work, plus review-requested merge requests, across
projects. Each role query loads its latest 30 updates; duplicates are removed and
the latest 30 combined results are shown.

GitLab's contribution calendar uses the experimental `contributionCalendar`
GraphQL field introduced in GitLab 19.5. It is only a fallback for instances
without typed activity counts; older instances can still show MR/issue charts
without it. If neither API is supported, **Open profile activity** remains
available. Neither failure blocks work queues or to-dos. Typed charts use UTC;
the aggregate fallback respects the calendar's reported date/UTC offset.
The **To-dos** tab loads pending and done items together, including snoozed items
returned by GitLab. All/Pending/Done filters and 20-row display pages are local;
Load older to-dos follows GraphQL cursors, up to 500 loaded items. These are
GitLab to-dos, not a complete copy of GitHub's notification model. No read-state
or completion writes are made.
Changing the instance clears GitLab's private caches and rejects pending responses
from the previous instance. No credentials are stored in plugin settings.

The plugin uses each CLI's active account and never reads credentials or changes
remote records. Tangled is the startup default. The panel's forge buttons
switch the current session; the Default forge setting changes the startup default.
Changing the default in settings also switches the current session.

Repositories lists up to 50 repositories returned by the CLI. Inspect a row, or
enter `owner/repository`, to view its open pull requests and issues (up to 30 each).
All forges open on Repositories with no repository scope selected. Inspecting a
repository switches to its work; All work (GitHub/GitLab) or Authored work
(Tangled) returns to the cross-repository scope. All three forges share a
**twelve-calendar-month activity chart**, pinned below the forge selector and above
all queues. It uses twelve month columns, four simultaneous curved metric trends,
compact historical totals and a wider current-month column.
Transparent native `ui.graph` layers and explicitly transparent spacer boxes sit
below a native label/glyph table; no
image is generated. Hover a count for its exact value, metric and month; select
it to highlight it. There is no inspector, explanatory footer, metric selector
or standalone month button strip. The window includes the current partial month
and eleven preceding months, including empty months. Missing month/metric values
are displayed as zero; request failures still retain last-good data with an error.

- **GitHub:** monthly contribution credit for commits, opened pull requests,
  opened issues, and created repositories, fetched with twelve GraphQL aliases.
  These use GitHub's contribution eligibility rules, not all authored commits.
- **Tangled:** public commits and returned pull/issue/repository activity from
  `org.tangled.actor.getProfileActivity`, using the authenticated account's DID.
  Repository activity includes forks. Inactive months are restored as zero.
  When the API truncates activity lists, affected counts show `+` as lower
  bounds; independently computed commit totals remain exact.
  Counts reflect the API's returned/indexed public records, not private activity.
- **GitLab:** authored merge requests and issues, counted independently of the
  experimental calendar. Comparable commits and repository creation are not
  supplied by this API and are displayed as zero. Count queries are capped at
  10,000; the API's 10,001 sentinel is displayed as a lower bound. Instances
  without typed-count support show an aggregate contribution series instead,
  when their calendar is available.

As in Tangled, each metric is scaled independently and its labels are spaced
apart to avoid collisions; vertical positions cannot be compared across metrics.
Curves connect adjacent months, including zero-filled empty months. API-truncated
lower-bound counts leave curve gaps rather than inventing an exact change. Exact
counts and bounds remain available in native count tooltips. Curves use 64 samples
per segment, shader-aligned endpoint guards and 1.5-pixel antialiased strokes.
Each native graph uses a bounded vertical range to reduce 8-bit texture stepping.

Prepared graphs and selections are cached per provider, host, account and data
version. Switching queues/forges or reopening the panel reuses native graph
nodes and preserves the pinned month. Theme roles and fonts are handled by
Noctalia directly, without palette polling or second/frame ticks. Account
invalidation clears the chart state even while closed. Refresh reloads activity
and the selected queue; failed requests retain same-account last-good data with
an error. No profile HTML is parsed or new image files written. Old SVG files
from the previous renderer are removed when the panel script first loads.
Daily heatmaps and streak metrics are not displayed.

The Tangled activity graph uses the new `org.tangled.*` API. The authored-work integration
below still uses legacy `sh.tangled.*` methods; migrating those queries is separate
from this graph change.

Tangled's Authored work uses Bobbin's public `listIssuesBy`/`listPullsBy` endpoints,
not a scan of your repositories. It inspects the newest 100 authored records,
filters open items locally, and displays up to 30. Closed/merged records can
consume that bound; it is not an exhaustive open-work search. Pulls use their
target repository. Repository DIDs are resolved to repository links with bounded
sequential lookups; failed lookups retain the DID and a labeled author-profile
fallback. Assigned/review-requested work and a Tangled inbox remain unsupported:
no suitable authenticated interface is available through `tg`, and the plugin
does not read tokens or borrow browser sessions.

The separate Tangled, GitHub, and GitLab buttons left of Reload open the
corresponding profiles without switching forge or loading queues. An unvisited
forge resolves only its account when its profile button is clicked. The panel is
580 pixels wide and 800 pixels tall.
GitHub's All work scope shows open PRs/issues involving your account across repos.

GitHub Inbox includes read **and** unread notifications, without marking them
read. All/Unread/Read filters and 20-row display pages are local and issue no
requests. Load older notifications fetches the next 50-item server page, retaining
up to 500 available notifications. The UI labels these as loaded history, not a
complete archive. Search filters loaded results, not the server.
Tangled work links open the repository's pull-request/issue list: `tg` 0.6 returns
AT Protocol record keys, not the numeric AppView IDs required for item deep links.
GitHub and GitLab work links open individual items.

## Fetching and caches

Each forge retains its own verified account and independent in-memory caches for
repositories, contributions, inbox history, and repository-scoped PR/issue lists.
Switching providers or revisiting a fresh view reuses these results immediately;
it does not refetch other lists. The first visit loads only the selected queue
plus the visible contribution header. Repository changes reuse the fresh
calendar and fetch only the requested work list. Up to 60 Tangled repository
metadata lookups are cached per account. Up to eight repository
scopes are retained per forge. Valid empty results are cached too.

Refresh explicitly reloads the selected queue and the visible contribution
header, not every resource. The configured interval controls freshness; stale
visible resources revalidate in the background
while its last-good results remain visible. Inactive providers do not poll. A
failed request neither erases successful results nor advances their freshness.
API results and prepared chart caches are session-local and are not written to
disk.

Tangled CLI requests are pinned with `tg --account` to the verified account.
Public Tangled requests use the verified handle/DID without credentials, with
fixed HTTPS origins, timeouts, and response-size limits. GitLab requests target
the configured host and verify account identity after requests.
GitHub requests target github.com explicitly; REST data is withheld until a postflight
account check, and GraphQL calendars include their viewer identity. A detected
account change or logout clears private caches and invalidates pending callbacks.
The separate `gh`/`glab` processes cannot make credentials atomic against an account
switch and switch-back during a single request; no tokens are read or passed in
arguments. Late same-account responses can fill their own provider/repository
cache without changing the active view.

The following/release feed, Actions dashboard, notification read-state writes,
and independent appearance overrides are still not included. It is not an
editable Kanban board.

## Native surfaces

All custom row radii follow `shell.corner_radius_scale`, including square corners.
Row outlines follow `shell.panel.borders`, `border_width`, and `border_color`.
Controls use Noctalia's native surfaces and palette. Panel placement uses the
shell-generated `panel_placement` setting, with floating as the manifest default;
`position = "auto"` and `open_near_click = true` keep it near the invoking widget.
Attached placement is selectable, but Noctalia (as of v5.6.0) draws the **outer**
outline only for floating panels. The plugin does not draw a counterfeit outer frame.

Infra enables `adam0/forges` and the `adam0/forges:forges` bar widget declaratively.
Infra retains its remote flake input. Test this checkout with a temporary
`--override-input noctalia-plugins path:/absolute/path/to/noctalia-plugins`
and `--no-write-lock-file`; do not persist a local input. The remote plugin source
must contain Forges before activating that declarative configuration. No system
activation is performed by the plugin tests.
