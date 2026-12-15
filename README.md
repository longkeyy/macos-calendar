# macOS Calendar CLI

[中文说明](README.zh-CN.md) · MIT · macOS 13+ · Swift 6.2+

Install with `brew install longkeyy/tap/macos-calendar`. Run `macos-calendar --version` to check the installation.

Run `sh build.sh` for a release build. Set SIGN_IDENTITY to select a specific Apple Development certificate. After testing install with `mkdir -p bin && install -m 755 .build/release/macos-calendar bin/macos-calendar`. Use `auth status` for passive diagnosis and `auth request` for interactive access.

Swift CLI for CRUD operations against the macOS Calendar database using EventKit.

```bash
xcrun swift build
.build/debug/macos-calendar calendars
.build/debug/macos-calendar list --from 2026-11-24T00:00:00+08:00 --to 2026-11-25T00:00:00+08:00
.build/debug/macos-calendar create --title "Meeting" --start 2026-11-24T10:00:00+08:00 --end 2026-11-24T10:30:00+08:00
.build/debug/macos-calendar update --id EVENT_ID --title "Updated meeting"
.build/debug/macos-calendar delete --id EVENT_ID
```

The first run asks macOS for Calendar permission. `--calendar` accepts a calendar identifier from `calendars`; otherwise the default calendar is used. All commands print JSON to stdout and errors to stderr.

For list, --calendar ID filters events to that calendar; unknown IDs fail. Omit it to query all calendars. Event JSON includes calendarId.

### Event alerts

Create/update accepts `--alarm 5m` (5 minutes before event start), `1h`, `1d`, or a comma-separated list such as `5m,1h`. `--alarm none` removes alerts. Updating with this option replaces existing alerts; omitting it preserves them. Calendar providers may limit the number of alerts. JSON `alarmOffsets` gives seconds relative to event start (negative means before).

Phone numbers may be included in `--notes`. The public EventKit API does not expose native event attachment or dedicated phone-number setters; notes and links are not native attachments.

Bare create/get/update/delete commands show help without an error. Partially supplied or invalid arguments still return exit code 2 with help.
