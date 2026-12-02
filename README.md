# ButcherShop

PowerShell module + PowerShell Universal app for a small butcher scheduling and cut-sheet workflow.

Quick overview

- Module: `src\ButcherShop` — core functions (orders, slots, cut sheets).
- App: `src\PowerShellUniversal.Apps.ButcherShop` — dashboards and pages (calendar, booking, etc.).
- DB schema: `src\PowerShellUniversal.Apps.ButcherShop\data\Database-Schema.sql` and `src\ButcherShop\data\Schema.sql` (used by tests).

Requirements

- PowerShell 7.x
- `sqlite3` CLI available on PATH
- (Optional) PowerShell Universal to run the dashboards

Quick start

1. Install sqlite3 and ensure it's on PATH.
1. Import the module (from repo root):

```powershell
Import-Module .\src\ButcherShop\ButcherShop.psd1 -Force
# or import the app module
Import-Module .\src\PowerShellUniversal.Apps.ButcherShop\PowerShellUniversal.Apps.Butchershop.psm1 -Force
```

1. Initialize the database:

```powershell
Initialize-Database -DatabasePath .\src\ButcherShop\data\Pester.db
```

Running tests

Integration tests live under `src\ButcherShop\tests` and use Pester. From `src\ButcherShop` run:

```powershell
Invoke-Pester -Script .\tests\Integration.CoreWorkflow.Tests.ps1 -Verbose
```

ButcherShop is a PowerShell project that provides:

- A core PowerShell module that manages orders, scheduling slots, and cut-sheet constructors (src/ButcherShop).
- A PowerShell Universal app that renders dashboards and pages (calendar, booking UI, cut-sheet steppers) for interactive use (src/PowerShellUniversal.Apps.ButcherShop).

This repository contains the code and database schema used to run and test a small butcher shop workflow: creating orders, scheduling slots, and filling cut-sheets for beef and hogs.

## Main features

- Order creation and scheduling (calendar + slots)
- Dynamic cut-sheet constructors and save/load for Don and McConnell shops (beef and hog variants)
- UniversalDashboard / PowerShell Universal pages that render stepper-style cut-sheet UIs
- SQLite-based persistence with helper functions and SQL helpers

## Scheduling calendar

The scheduling page uses `PowerShellUniversal.Component.CalendarKit`. Build and
install its complete module, including the JavaScript bundle, in the PSU
repository's `Modules` directory. CalendarKit requires PowerShell 7 on Windows,
a PSU host with React 18 or 19, and `sqlite3` on the PSU service account's PATH.
See CalendarKit's `docs\getting-started.md` for installation instructions.

The scheduling page uses `New-UDManagedCalendarKit`, including its native gear
icon and General, View, Edit, and Manage settings tabs. Each shop's mapped
calendar shows remaining daily capacity and confirmed bookings as read-only
all-day events. Calendar editing never reserves capacity or changes bookings.
These events follow the shop calendar's visibility and View grants.

Use the gear icon to create calendars and manage names, colors, and permissions.
Calendar creation requires the PSU `Administrator`, `CalendarKit`, or
`CalendarKitEnterprise` role. Existing calendars follow their Manage grants.
Only empty, non-default calendars can be deleted. The native event editor
selects the destination calendar for new events; moving existing events between
calendars is not supported. Reload the page to see external changes.

Calendar events are stored separately at
`C:\ProgramData\ButcherShop\CalendarKit.db`, next to `ButcherShop.db`. Every
calendar database operation passes this path explicitly. The authenticated
`/butchershop-calendarkit` endpoints delegate to CalendarKit's permission-aware
API handlers with this path, not CalendarKit's default database. PSU loads these
endpoints from the app module's `.universal\endpoints.ps1`. The PSU service account
must have read/write access to the directory and SQLite sidecar files. Because
CalendarKit's `-Path` overrides are not secured by its module import, an
administrator must configure appropriate filesystem permissions and backups for
this database. Importing CalendarKit still applies its own security checks to
its configured default database directory, as described in its documentation.

Calendar endpoints import CalendarKit and the isolated scheduling module, not
the entire ButcherShop app.
This avoids app page imports and ButcherShop schema initialization in API
runspaces. After updating endpoint definitions, reload PSU's module endpoints
or restart the service; an app-only restart does not reload those routes.

The Default calendar initially allows all signed-in users to view and edit its
events. Review those grants in settings before using it for restricted data.
Restrict app access separately to protect the app-supplied booking display.

### Scheduling workflow and migration

Only Whole and Half bookings are supported. Staff set daily whole-animal
capacity for each shop and species in **Slot Admin**. One whole booking uses
two halves; the booking form shows only future/current dates with enough capacity
for the chosen portion, including dates in later years.

Submitting **Book Slot** atomically creates the customer, order, and confirmed
reservation. The database rechecks capacity under a write lock. Competing
requests cannot overbook, unsuccessful bookings leave no new customer/order,
and retries of the same submission do not duplicate the order. Confirmation
email failures are shown separately without undoing a confirmed reservation.

Staff with the PSU `ButcherShop` or `Administrator` role can cancel or
reschedule confirmed bookings in **Slot Admin**. Cancellation releases capacity.
Rescheduling checks the destination in the same transaction; failure preserves
the original reservation. Setting capacity below existing bookings is rejected.
Customers cannot cancel/reschedule from the calendar.

Slot Admin uses a responsive, app-themed scheduling workspace with separate
capacity and appointment cards, upcoming-capacity summaries, and booking tables.
The calendar shortcut returns to the shop calendar; booking safeguards are unchanged.

Each confirmed booking has a staff-only **Resend email** button in Slot Admin.
It sends to the order's saved customer email, creates the appropriate private
McConnell cut-sheet link, and reports provider acceptance or the actual error.
It does not create or modify a booking. Initial booking emails use the same
`Send-BSOrderConfirmation` helper. Provider acceptance is not proof of inbox delivery.

Don and McConnell bookings also have a **View Cutorder** action. It opens the saved beef
or hog sheet in a new tab, using the PDF-style layout with static answers and a
**Print Cutorder** button. Printing retains the order number, portion and booking
date, expands special instructions, and hides screen-only controls. This view
cannot submit changes and does not create an editable email token. A sheet that
has not been submitted shows an explicit notice instead of a blank cutorder.
Don's print views use a compact, grouped cutting list covering every saved choice
in `DonBeefCutSheets` and `DonPorkCutSheets`, with readable option labels and
explicit "Not specified" answers. The booking portion remains authoritative;
any saved sheet portion is labeled separately. Don's customer email links now use the same private-token endpoint as
McConnell's. Printing never saves answers or generates email tokens.

The GET-only `/butchershop-cutorder/:orderId/print` endpoint requires PSU
authentication and the `ButcherShop` or `Administrator` role, a confirmed
Don or McConnell order, and a saved sheet. It reads the explicit ButcherShop database,
does not depend on an unexpired email link, and disables caching. Deploy the app
including the `CutSheets` folder, reload module endpoints, and restart
ButcherShop to enable the action.

Before enabling this version:

1. Stop the ButcherShop app and prevent other scripts from changing bookings.
2. Deploy the app module and the rebuilt CalendarKit module.
3. Run the migration with explicit paths (it creates SQLite backups):

   ```powershell
   .\src\tools\Initialize-SchedulingWorkflow.ps1 `
       -DatabasePath C:\ProgramData\ButcherShop\ButcherShop.db `
       -CalendarDatabasePath C:\ProgramData\ButcherShop\CalendarKit.db
   ```

4. Reload PSU module endpoints and restart ButcherShop.

The migration resolves CalendarKit from `PSModulePath`, then from the default
PSU repository module directory. For a custom installation, pass
`-CalendarKitModulePath` with the absolute path to the installed CalendarKit
manifest. Dependencies are checked before database changes.

The migration requires one existing calendar named `Don's` and one named
`McConnell`. It stores their IDs in `BSShopCalendars` in the calendar database,
so renaming them does not break routing. Mapped calendars cannot be deleted.
Existing scheduled orders with `Received` status become `Confirmed`; other
order statuses are preserved. Capacity counters are recomputed from orders.
Internal portion units remain Whole=4/Half=2 for database compatibility, but
the UI displays halves. The migration removes legacy animal-count constraints
that incorrectly prevent two half bookings sharing one whole-animal capacity.

Scheduling facts remain authoritative in `ButcherShop.db`; calendar items are
derived on permission-checked API reads rather than copied into the calendar
event table. Refresh the calendar to see staff changes or other users' bookings.
Use this workflow instead of the old core `Submit-Order`/`Register-OrderSlot`
commands, which manually adjust counters and are not compatible with the new
trigger-maintained counters. Stored custom calendar events remain independent.

## App branding

### Linux / Raspberry Pi data paths

The app, scheduling module, and cut-sheet module share one data-path resolver.
Windows keeps `%ProgramData%\ButcherShop`; Linux uses `$HOME/ButcherShop` for
the account running PSU (for example, `/home/psuniversal/ButcherShop`).
`ButcherShop.db` and `CalendarKit.db` live together there; importing the nested
modules does not require the Windows-only `ProgramData` environment variable.
Scheduling/cut-sheet direct imports still accept explicit database paths via
`-ArgumentList`. The scheduling migration accepts `-DatabasePath` and
`-CalendarDatabasePath`; omitting the latter puts `CalendarKit.db` beside the
specified ButcherShop database. On Linux, install CalendarKit on `PSModulePath`
or provide `-CalendarKitModulePath`. The `sqlite3` executable must be available
to PSU for scheduling and cut-sheet database operations.

Deploy the complete module, including `functions\private`, and
preserve the lowercase `cutsheets` directory name on case-sensitive systems.
This fix does not move existing databases. Ensure the PSU service account's
home directory points to the intended persistent storage before first import.

### Bundled scheduling and cut-sheet modules

The app manifest loads `Scheduling\ButcherShop.Scheduling.psd1` and
`cutsheets\ButcherShop.CutSheets.psd1` as nested modules. Both manifests are
generated with `New-ModuleManifest`, declare PowerShell 7.2 or newer, and list
their public exports explicitly. Each module has:

- A small `.psm1` loader that loads private/public function files and initializes
  its explicit database paths.
- `public` and `private` directories with one function per file.
- Private database/query helpers shared from the app's `functions\private`
  directory, rather than sourcing implementation files from the sibling module.
- No exported variables or aliases. Private functions stay internal.

The cut-sheet module keeps HTML assets under `cutsheets\templates`; renderers
resolve that directory from the module root, not the function file directory.
Standalone imports of these bundled manifests support the existing
`-ArgumentList $databasePath` (cut sheets) and
`-ArgumentList $databasePath,$calendarDatabasePath` (scheduling) overrides.
The bundled directories must stay within the complete app package.

Deploy both nested manifests, loaders, function directories, templates, and
shared private helpers together. Reload the API endpoints and restart the app
in fresh runspaces so previously loaded module implementations are replaced.
This is a code-layout refactor; it does not migrate or move database files.

The public **Know Your Cuts** page (`/butchershop/cuts`) is linked from the
navigation and the homepage's cutting-sheet workflow card. It explains beef
and hog cuts, mutually exclusive cutting choices, packaging, steak thickness
tradeoffs, restaurant menu claims, and a pre-submission checklist. It does not
read or change orders. Shop availability, pricing, and yields must be confirmed
with the processor. Reference links cover USDA grades, labeling, and safe
minimum cooking temperatures. Layout and responsive styles live in `theme.psd1`.

Home is registered at the app root (`/butchershop`), not `/butchershop/Home`.
The header logo and Home navigation link return directly to that root.
Home navigation uses `Invoke-UDRedirect -Url '/'` because PSU adds the app base
path; the header's ordinary hyperlink uses `/butchershop` directly.

The staff scheduling calendar uses a 960px CalendarKit workspace to give the
calendar and its sidebar more vertical room.

The app registration is anonymous: Home and Book Slot are available without
sign-in. Customers use their private email link to fill out a cut sheet; the
order-number page is staff-only. Calendar and Slot Admin require `ButcherShop`
or `Administrator`; Settings requires `Administrator`. Navigation loads per
session and hides staff links from anonymous/customer users. The homepage's
calendar shortcut is staff-only too. Calendar API and print endpoint
authentication remain enabled. Staff sign in through PSU before returning to
the app. Deploy/reload the app registration as well as restarting the app to
apply the anonymous setting; check the deployed app's Authenticated setting is
disabled.

The homepage, shared header and booking introduction use the Gundy Ridge Farms
Custom Meats logo served from `/butchershop/images/GRF-CustomMeats-Dark.svg`.
Configure the PSU static folder with request path `/butchershop/images/` and
physical path `C:\ProgramData\ButcherShop\images`. The dark-background logo
(white lettering) is placed on dark green panels so it stays legible in either
app theme. Images are served in place, not copied into the app module.

The homepage highlights our partners, Don's Custom Meats (Waynesburg) and
McConnell's Farm Market (Richmond), alongside booking/calendar shortcuts, the
customer workflow, and a role-protected staff shortcut. The header's Administrator-only Settings gear
remains protected. Layouts are responsive and do not change scheduling or
cut-sheet behavior.

The homepage features the motto "Faithfully raised. Gratefully shared." with
the attribution "Serving others through good stewardship - 1 Peter 4:10".

The homepage contact footer contains explicitly labeled fictional placeholders:
123 Example Farm Lane, Sampletown, OH 00000; (202) 555-0142; hello@example.com.
Replace the text and matching `tel:`/`mailto:` links in `pages\homepage.ps1`
before publishing real contact details. Footer styling lives in `theme.psd1`.

Booking uses a centered, full-width workspace with a compact branded intro,
theme-aware step instructions and responsive selectors. Light and dark modes
inherit text colors instead of placing light text on hard-coded pale cards.
The four-step booking flow, control IDs and atomic reservation behavior remain
unchanged.

The shared `dashboards\ButcherShop\theme.psd1` defines green light/dark palettes
and shared component/global styles. The app loads it with
`Import-PowerShellDataFile`, maps shared component definitions to PSU's legacy
`styleOverrides` property for both palettes, and applies page layouts through
`MuiCssBaseline`. PSU's legacy theme adapter discards modern `components` input.
Responsive
rules follow base styles in an array to preserve breakpoint precedence.
Home, booking, Settings and Slot Admin no longer inject CSS here-strings.
The theme supplies styling
for buttons, inputs, navigation, tables and CalendarKit (which inherits the app
palette), with a dark forest-green header. Light mode uses a deeper green for
readable white button labels; dark mode uses the logo's lime green with dark
labels. The header Settings cog stays light against the forest-green header in
both modes, with a lime hover accent. Error/warning colors keep their semantic
meaning. Customer cut-sheet
pages remain white paper for readability and printing. Deploy the theme file
with the app and restart ButcherShop.

## Administrator settings

The header gear opens **Settings** (`/butchershop/settings`). Both the gear and
page content use `New-UDProtect -Role Administrator`, and the page itself has
the Administrator role restriction. Saves also check the server's `$Roles`
before accessing secret-management commands. This PSU release names the native
component `Protect-UDSection`; the app exports a `New-UDProtect` compatibility
wrapper around it.

Settings manages three string PSU Secrets:

| Secret | Purpose | Initial default |
| --- | --- | --- |
| `ResendKey` | Resend API key; replacement-only password field, never displayed | Required to send |
| `ButcherShopPublicUrl` | Public HTTPS origin for both shops' emailed links | `https://psu.willywonka.dev` |
| `ButcherShopEmailDomain` | Sender domain (`Orders <orders@domain>`) | `willywonka.dev` |

The origin includes the PSU hostname, not an app path. The sender domain must
be verified in Resend. Each setting saves separately; empty API-key input does
not erase the existing key. New secrets use PSU's Database vault, and updates
retain the existing vault. The app verifies the saved value through the secret
provider and reports failures without logging credentials. These values are
not saved in the ButcherShop SQLite database or source files. App booking and
staff resend actions read secrets server-side; the API key is never sent to the
browser. Domain/origin defaults apply only when their secrets do not exist;
invalid or unavailable configured secrets fail explicitly.

Deploy **both** the app and core `ButcherShop` modules (including
`Send-ResendMessage.ps1` and `Resolve-EmailTemplate.ps1`), reload endpoints, then
restart ButcherShop. Restart again after changing secrets if your PSU
environment caches them. Previously sent emails keep their old URLs; resend
to generate a link using the current origin.

## McConnell beef and hog cutting sheets

McConnell beef confirmations now link to a paper-style form modeled on
`cutsheets\Beef Cutting Sheet.pdf`. The hog form similarly follows
`cutsheets\Hog Cutting Sheet.pdf`. Don's forms are described below. The beef form
keeps the PDF's heading, contact details, underlined fields and section order.
Whole/Half comes from the booking; the PDF's quarter options are intentionally
omitted. Quarter-pound patties are a patty size, not a booking portion.

Customers do not need to sign in. The independent PSU endpoint
`/butchershop-cutsheet/:token` authorizes each GET and POST with a random
256-bit email token. Anyone holding the link can view/edit that order's sheet,
so treat it as private. Only a SHA-256 hash is stored, links expire after 90 days,
and canceled or differently assigned orders cannot use the link. Responses
disable caching and referrer disclosure. New links do not invalidate existing
links, allowing email resends.

New links bind the order's shop and species in `BSCutSheetLinkBindings`; a link
cannot follow an order reassigned to another shop or species. Existing McConnell
links remain usable before and after the idempotent binding upgrade performed
on trusted link generation.

All cut choices save/update in `McConnellBeefCutSheets` in the explicit
`C:\ProgramData\ButcherShop\ButcherShop.db`. Fair number and address are stored
in `BSMcConnellBeefDetails`; token hashes are in `BSCutSheetLinks`. Missing
tables are created when trusted code generates its first link, without changing
existing tables. No scheduling migration is needed.

Deployment requires **both** this app and the core `ButcherShop` module:
the core `Resolve-EmailTemplate` helper now honors the supplied secure
`CutSheetUrl`. Reload module endpoints (an app restart alone is insufficient),
then restart ButcherShop. Include the complete `cutsheets` folder (manifest,
loader, public/private functions, and templates) and the shared
`functions\private` helpers in the deployment.

New McConnell beef bookings generate the link before sending confirmation.
Already-sent emails retain their old URL. Trusted staff can generate a replacement
link or include it on an order object before resending:

```powershell
$order = Get-Order -OrderId 5
$url = New-BSBeefCutSheetLink -OrderId $order.OrderId
$order | Add-Member -NotePropertyName CutSheetUrl -NotePropertyValue $url -Force
# Pass $order to your normal confirmation sender, or privately share $url.
```

`New-BSBeefCutSheetLink -BaseUrl` accepts a public HTTPS origin for custom
installations; the current booking page uses `https://psu.willywonka.dev`.
New McConnell hog bookings now use `New-BSHogCutSheetLink` through the same
private endpoint and email flow. Beef links continue to work. Hog answers
save/update in `McConnellHogCutSheets`; `BSMcConnellHogDetails` holds Fair number,
Custom/Ours, and exact sausage flavor/format pairs. Existing aggregate sausage
columns are also maintained for compatibility. Legacy sheets without exact
pairings ask the customer to reselect those choices rather than infer pairings.

The hog form preserves the PDF's three sausage columns: Regular (bulk, big links,
small links, quarter-pound patties), Sweet Italian (bulk/big links), and Hot Italian
(bulk/big links). Half-hog orders allow at most two selected flavor/format
combinations. Ground pork and sausage are mutually exclusive. No-loin/no-shoulder
choices clear the corresponding cuts; ham cutting choices are mutually exclusive.
Hanging weight is optional and the portion remains fixed to the order.

For a replacement hog link, use `New-BSHogCutSheetLink -OrderId <id>` and attach
it as `CutSheetUrl` before your normal email sender. Deploy the app, reload its
module endpoints and restart it; the core email helper from the beef deployment
already supports these links. No further core changes or scheduling migration
are required.

## Don beef and hog cutting sheets

Don confirmations and **Resend email** now generate fresh random private links
using `New-BSDonBeefCutSheetLink` or `New-BSDonHogCutSheetLink`, with the origin
from Settings. They use `/butchershop-cutsheet/:token` without customer sign-in,
with the same expiration, CSRF, validation, response headers and transactional
authorization recheck as McConnell sheets.

The forms follow the field groups and choices in `cutsheets\Don Beef.pdf` and
`cutsheets\Don Pork.pdf`, including all saved cut fields, cured/fresh ham options,
sausage formats, organs and instructions. They use the same paper-style design
and saved/error info alerts. Whole/Half is fixed to the booking; quartered ham
is a cut option, never a quarter-animal booking. Blank optional fields mean
"Not specified", not an inferred grind choice.

Answers insert/update fully in `DonBeefCutSheets` and `DonPorkCutSheets` in the
explicit `C:\ProgramData\ButcherShop\ButcherShop.db`. The PDF's arm/English roast
bone choice, absent from the legacy schema, saves in `BSDonBeefDetails`. Missing
Don tables and supplemental/binding tables are created idempotently during
trusted link generation; existing Don tables are not altered. The staff print
view reads the same saved answers. No scheduling migration is required.

Deploy app and core modules as described in Settings, reload PSU module
endpoints, and restart ButcherShop. Resend existing Don confirmations to replace
their legacy order-number links; already-delivered emails cannot be rewritten.

The authenticated order-number page only opens sheets for
`ButcherShop`/`Administrator` staff; customers must use their private email link.
The sheet is printable through the browser's Print command.

Validate cut-sheet, scheduling and calendar behavior:

```powershell
Invoke-Pester -Path .\tests\BeefCutSheet.Tests.ps1, .\tests\DonCutSheet.Tests.ps1, .\tests\DonPrintCutSheet.Tests.ps1, .\tests\Settings.Tests.ps1, .\tests\ConfirmationEmail.Tests.ps1, .\tests\Calendar.Tests.ps1, .\tests\Scheduling.Tests.ps1
```

Run the integration tests with Pester and SQLite:

```powershell
Invoke-Pester -Path .\tests\Calendar.Tests.ps1
```

Tests use the installed CalendarKit module or the adjacent source checkout.
If neither is available, set `CALENDARKIT_MODULE_PATH` to its module directory.

## Quick start (developer)

Prerequisites

- PowerShell 7.x (pwsh)
- sqlite3 available on PATH (used by the DB initializer and tests)
- Optional: PowerShell Universal or Universal Server to host the dashboards

Clone and import the module

From the repo root in a PowerShell prompt:

```powershell
# Import the core module (exports functions used by the app)
Import-Module .\src\ButcherShop\ButcherShop.psd1 -Force

# Import the app module (UD pages / show-* functions)
Import-Module .\src\PowerShellUniversal.Apps.ButcherShop\PowerShellUniversal.Apps.Butchershop.psd1 -Force
```

Initialize a local development database (creates SQLite DB and tables):

```powershell
Initialize-Database -DatabasePath .\src\ButcherShop\data\dev.db
```

Run the dashboards (PowerShell Universal)

- If you have PowerShell Universal: point the dashboard to the `src\PowerShellUniversal.Apps.ButcherShop` folder or import the module in your UD startup script and mount pages.

## File layout

- src/ButcherShop
  - functions/public — constructors and persistence helpers (New-*, Save-*, Get-*)
  - data — SQL schema files
  - tests — Pester tests (integration and unit)
- src/PowerShellUniversal.Apps.ButcherShop
  - functions/public — Show-* pages rendered by the app (UD steppers and pages)
  - dashboards — dashboard page definitions and sample pages

## Important development notes

- Cut-sheet constructors historically reused a single storage schema. Some constructors were refactored to use pork-specific shapes. Check the constructor and save functions before changing schema names.
- The dynamic step builder `Build-CutOrderStepper` generates UD step blocks from constructor metadata and is used by Show-* pages. Use `-ReturnStrings` for debugging its output.
- UD Select options are emitted as scriptblocks with explicit string Values to avoid runspace coercion issues between the app runspace and the module.

## Testing

- Integration and unit tests use Pester. Run tests from the `src/ButcherShop` directory. Example:

```powershell
Push-Location src\ButcherShop
Invoke-Pester -Script .\tests\Integration.CoreWorkflow.Tests.ps1 -Verbose
Pop-Location
```

## Common troubleshooting

- Duplicate-hash-key parse errors in Show-* files usually mean there is a literal hashtable with duplicate keys. Prefer programmatic [ordered]@{} splats or check for accidental pasted blocks.
- If UD step controls show type conversion issues (select values becoming arrays or being typed incorrectly), inspect the builder output and ensure `New-UDSelectOption -Value ([string] '...')` is used.

## Next steps and suggestions

- Sweep Show-* pages to ensure UI labels are consistent (pork vs beef) and mapping back to constructors is explicit.
- Add a migration helper if you plan to consolidate beef/pork schema names in the DB.
- Add more Pester tests for edge cases in the dynamic step builder and Save/Load paths.

## Contact / Contribution

Open issues or PRs on GitHub. Include short descriptions and test updates.

---
Small, self-contained PowerShell app and module for a butcher's scheduling and cut-sheet workflow.
