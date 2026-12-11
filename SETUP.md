# My Day: install and set up

You already have SideStore and LocalDevVPN from Waypoint, so this is quick.

## 1. Download the app (2 min)

1. On your iPhone, open **github.com/vigneshpullannagari-wq/myday** in Safari and sign in.
2. Go to **Releases → Latest build**.
3. Download **MyDay.ipa**. It saves to Files → Downloads.

There are two versions:

| File | Use it when |
|---|---|
| `MyDay.ipa` | Default. Has WHOOP + Apple Health (steps, calories). |
| `MyDay-NoHealth.ipa` | Only if `MyDay.ipa` won't install. Some free Apple IDs can't sign the Apple Health permission. Everything else is identical. |

## 2. Install with SideStore (1 min)

1. Open **LocalDevVPN** and tap **Connect**.
2. Open **SideStore → My Apps → +** and pick `MyDay.ipa`.
3. If it fails with an entitlement or Health error, repeat with `MyDay-NoHealth.ipa`.

Free Apple IDs allow **3 sideloaded apps at once**. SideStore, Waypoint and My Day use all three.
Refresh in SideStore about once a week, the same as Waypoint.

## 3. First launch

1. Unlock with Face ID.
2. Go through the 3 intro screens and **allow notifications**.
3. Gym tab → **Templates** (or **Custom**) to set up your split.

## 4. Connect WHOOP (5 min, one time)

WHOOP's official API needs your own free developer app:

1. Go to **developer-dashboard.whoop.com** and sign in with your WHOOP account.
2. Create a **Team** (any name), then **Create App**:
   - Name: `My Day`
   - Scopes: tick all of them (`read:recovery`, `read:cycles`, `read:sleep`, `read:workout`, `read:profile`, `read:body_measurement`)
   - Redirect URL: `myday://whoop` (exactly this)
3. Copy the **Client ID** and **Client Secret**.
4. In My Day: **More → Settings → WHOOP** (or tap "Connect WHOOP" on Today), paste both, tap **Connect WHOOP**, and log in.

Your keys are stored in the iPhone Keychain and never leave your phone except to talk to WHOOP.

## 5. Widgets and Siri

- **Home Screen:** long-press → **+** → search "My Day". There are small, medium and large sizes.
- **Lock Screen:** customise your Lock Screen → add **Recovery** (circle) or **Next up** (rectangle).
- **Siri / Action button / Shortcuts:**
  - "Log water in My Day"
  - "Log protein in My Day"
  - "Add a task in My Day"
  - "Start study timer in My Day"
- **Live Activity:** start a study timer and it shows on the Lock Screen and in the Dynamic Island.

## Updating later

When there's a new version, run **Actions → Build IPA**, or let it build automatically on every change. Then download the new IPA and install it over the old one in SideStore. Your data stays.

## Updates through SideStore (recommended)

SideStore → Sources → + → paste:

    https://github.com/vigneshpullannagari-wq/myday/releases/download/latest-build/source.json

Then install My Day from that source. Every new build shows up in SideStore with an Update button.
