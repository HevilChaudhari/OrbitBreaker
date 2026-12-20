# Orbit Breaker: Android `.aab` export checklist (Google Play)

Project settings already verified in `project.godot`:
`1080x1920` viewport, `canvas_items` stretch, `expand` aspect, `display/window/handheld/orientation = 1` (portrait lock).

## 1. One-time setup
- [ ] Godot **4.8** plus its matching **export templates** (Editor > Manage Export Templates).
- [ ] **JDK 17**, **Android SDK** (command-line tools, platform-tools, build-tools, an Android platform, CMake, NDK).
      Use the exact versions listed on the Godot docs page "Exporting for Android" for your engine version.
- [ ] Editor Settings > Export > Android: set the **Android SDK path** and **Java SDK path**.
- [ ] **Project > Install Android Build Template** (AABs need the Gradle build).
- [ ] Create a **release keystore** and back it up somewhere safe. Never commit it.
      ```
      keytool -genkeypair -v -keystore orbit-breaker-release.keystore -alias orbitbreaker -keyalg RSA -keysize 2048 -validity 10000
      ```
- [ ] Enroll in **Play App Signing** when you create the app (your keystore becomes the *upload* key).

## 2. Export preset (Project > Export > Add > Android)
- [ ] **Gradle Build > Use Gradle Build** = on, **Export Format = Export AAB**.
- [ ] **Package > Unique Name**: your reverse-DNS id (e.g. `com.yourstudio.orbitbreaker`). It can never change after release.
- [ ] **Version**: `Code` (integer, must increase every upload) and `Name` (e.g. `1.0.0`).
- [ ] **Architectures**: `arm64-v8a` on (required); `armeabi-v7a` optional for older phones.
- [ ] **SDK**: Min SDK 24 or higher; **Target SDK = the level Play currently requires** (check the Play Console policy page).
- [ ] **Keystore > Release / Release User / Release Password** point at the release keystore (from environment variables, not saved in the preset file if it is committed).
- [ ] **Screen**: keep it portrait (inherits the project setting). Leave "Immersive Mode" on.
- [ ] **Launcher icons**: replace the placeholder `icon.svg` and supply adaptive icon foreground/background (432x432).
- [ ] **Permissions**: tick **`VIBRATE`** (Project > Export > Android > Permissions). Without it the haptics setting does nothing on the phone and gives no error. When the AdMob plugin goes in, enable `INTERNET` and `ACCESS_NETWORK_STATE` and add the plugin's AdMob App ID.
- [ ] Untick **Export With Debug** for the release export.

## 3. Flip the dev switches before shipping
- [ ] `HangarMenu.debug_unlock_all` = **false** (`scripts/ui/hangar_menu.gd`).
- [ ] `MonetizationManager.use_mock` = **false** and `mock_auto_complete` = **false**; finish `_show_real_rewarded()` with the AdMob plugin and use **real ad unit IDs** (test IDs during QA).
- [ ] `RetentionManager.date_override` is empty (it is by default).
- [ ] Rendering: Android uses the `mobile` renderer by default. If you target very old or low-end GPUs, test the `gl_compatibility` renderer too.

## 4. Test on a real phone before uploading
- [ ] Portrait stays locked when the phone is rotated. Dial and EMP button work with two thumbs.
- [ ] **Resume flow**: mid-run, press Home (or take a call), swipe the app away, reopen: *RESUME RUN* appears on the main menu and restores wave, cores, hull and weapons.
- [ ] Daily login, missions, events, crates and the Tech Core pack behave; the badge dot clears after claiming.
- [ ] Rewarded ads: revive, 2x cores and re-roll each grant only on completion; closing early grants nothing.
- [ ] **Settings** (main menu and pause menu): the volume sliders change loudness live, 0% is silent, and the values are still set after fully closing and reopening the app.
- [ ] **Vibration**: hits, EMP, shield blocks, boss warnings and results buzz; the toggle turns it off, the strength slider changes how hard, and TEST VIBRATION buzzes. Check it is not exhausting over a full run (tune `HapticsManager.PRESETS` if so).
- [ ] No debug text or mock ad dialogs are visible.

## 5. Build and upload
- [ ] Project > Export > **Export Project**, release, file name `orbit-breaker.aab`.
- [ ] Play Console > create app > **Internal testing** > upload the `.aab` and test with real testers first.
- [ ] Store listing: 512x512 icon, 1024x500 feature graphic, at least 2 phone screenshots (portrait), short and full description.
- [ ] Policy forms: **Privacy policy URL**, **Data safety** (declare the advertising ID once ads ship), **Content rating**, target audience, ads declaration.
- [ ] Promote to production only after the internal and closed test runs are clean.
