# iOS interface verification

This branch replaces the launch/navigation shell and the default Apps, Explore,
app/source details, Settings and import surfaces. It adds a sequential setup
shell and a last-selected shortcut in ReContainer. The app manager, signing
engine, authentication implementation and container runtime are unchanged.

Specialist features that still use their original presentation are intentionally
reachable: the app management tools (backups, activation and App IDs), full
installation options, source editing, advanced settings, and sign-in forms.

## Device checks before merging

- Cold-launch an existing install: verify Apps, Explore, ReContainer and Settings
  all open. Repeat after relaunching with ReContainer last selected.
- Cold-launch a clean install: advance, return, skip optional setup and finish;
  check that a database startup error never opens into an unloaded store.
- Open a Files IPA and an IPA URL: verify confirmation and cancellation, progress,
  resulting app row, and failure message. Repeat by sharing an IPA to ReStore
  while the app is closed and when a specialist sheet is open.
- Refresh one active app and then use Refresh All; verify updated expiry dates
  and that failure does not leave the controls disabled. Open an available
  update and verify the resulting version.
- Search a known source and app; open a source deep link, inspect an app’s
  original permissions and version options, and test pull-to-refresh offline.
- Open pairing, anisette, signing, log and advanced settings; dismiss each and
  verify the selected tab stays correct.
- In ReContainer, open an existing app and return; check its shortcut, search,
  both density modes, app details and canceling deletion.
- Repeat on iPad and at an accessibility text size. Verify swipe-back,
  VoiceOver labels, and light/dark appearance.
- Smoke-test tvOS launch and tab switching; the new home screens are iOS only.
