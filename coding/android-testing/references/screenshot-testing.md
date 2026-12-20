# Screenshot Testing

Load when adding, migrating, or fixing screenshot coverage. Guides framework choice, matrix design, and baseline hygiene.

## Framework choice

| Framework | Runs on | Renders via | Notes |
|-----------|---------|-------------|-------|
| **Roborazzi** | JVM (Robolectric) | Robolectric graphics + `captureRoboImage` | Fast, works with existing Compose/Espresso tests. Diff PNGs on disk. Recommended primary. |
| **Paparazzi** | JVM (no Robolectric) | Android LayoutLib | Faster than Robolectric but incompatible with Robolectric-hosted tests; can't run Compose+Robolectric mixed. Older Compose support caveats. |
| **Compose Preview Screenshot Testing** | Host Gradle task | Compose preview renderer | Select preview cases with `@PreviewTest`. Use the module's configured screenshot suite. |
| **Dropshots** | Device / emulator | Real Android rendering | For real-system scenarios (edge-to-edge with system bars, IME, notification shade, PiP). Slow, needs device. |

Pick **one** primary local framework per module. Add Dropshots on top only for scenarios that require the real system UI. Do not run Roborazzi and Paparazzi in the same module — their setup conflicts.

## Baseline hygiene

- Commit reference PNGs in a tracked directory, e.g. `src/test/screenshots/` for the Roborazzi example below or `src/test/snapshots/` for Paparazzi. Keep generated comparison images out of that directory.
- Store framework version and rendering settings in `AGENTS.md`/`docs/testing.md` — updating Compose UI or LayoutLib can shift pixels.
- Start with an exact comparison on a pinned renderer. If unavoidable rendering noise needs a tolerance, verify it still flags a representative visual defect.

## Rendering determinism

Control rendering noise before relaxing the comparison:

- **Fonts**: record and compare baselines in the same rendering environment with the same fonts.
- **GPU vs CPU rendering**: Robolectric uses CPU. Do not mix baselines from device (Dropshots) with local frameworks.
- **Animation state**: freeze animations. Set `compose.mainClock.autoAdvance = false` and advance to a stable frame before capture; disable indeterminate progress and shimmer effects with a test flag.
- **Time-based rendering**: relative timestamps ("2 min ago") render differently. Inject a `FakeClock` or pass fixed timestamps.
- **RNG-based visuals**: seed any randomness (avatar colors, backgrounds).
- **Locale / RTL**: capture explicitly for RTL if the UI has RTL variants; do not rely on default locale.

## Matrix design

- Capture the layout where it changes. For a list that switches to two panes at a breakpoint, use a representative width on either side. Add a height variant if it can change placement or clipping.
- Cover a shared component's own rendering once. Add a screen baseline when composition can introduce a different defect, such as a parent cropping that component.
- Combine dimensions when they interact. For a known clipping bug with enlarged text in a compact dialog, capture that pair. A theme variant merits its own image when it exercises a distinct contrast, asset or layout risk. [Android screenshot case selection](https://developer.android.com/training/testing/ui-tests/screenshot)

## Roborazzi baseline test

With the default [Roborazzi path strategy](https://github.com/takahirom/roborazzi#gradle-dsl-options-optional), explicit paths are module-relative. If `roborazzi.record.filePathStrategy` is `relativePathFromRoborazziContextOutputDirectory`, set `roborazzi.outputDir` to the baseline directory and pass only `"$name.png"`.

```kotlin
@RunWith(AndroidJUnit4::class)
@GraphicsMode(GraphicsMode.Mode.NATIVE)
@Config(sdk = [34])
class ProfileScreenshotTest {
    @get:Rule val compose = createAndroidComposeRule<ComponentActivity>()

    @Test fun light_compact() = capture("profile_light_compact", dark = false, size = DpSize(400.dp, 500.dp))
    @Test fun dark_compact()  = capture("profile_dark_compact",  dark = true,  size = DpSize(400.dp, 500.dp))
    @Test fun light_wide()    = capture("profile_light_wide",    dark = false, size = DpSize(900.dp, 1000.dp))

    private fun capture(name: String, dark: Boolean, size: DpSize) {
        compose.setContent {
            DeviceConfigurationOverride(DeviceConfigurationOverride.ForcedSize(size)) {
                MyTheme(dark = dark) { ProfileScreen(sampleUser) }
            }
        }
        compose.onRoot().captureRoboImage("src/test/screenshots/$name.png")
    }
}
```

## Compose Preview Screenshot Testing

Mark selected composable previews with `@PreviewTest` in the screenshot test source set. Run the module's validation task and inspect the visual diff before updating its reference. Task names and configuration depend on the Android Gradle Plugin and screenshot suite. [Android setup and IDE integration](https://developer.android.com/studio/preview/compose-screenshot-testing)

## Dropshots (on-device)

- Add plugin `com.dropbox.dropshots` and JUnit rule `@get:Rule val dropshots = Dropshots()`.
- Use `dropshots.assertSnapshot()` for the whole display, including system surfaces. Pass an activity or view for a capture scoped to that target. [Dropshots examples](https://github.com/dropbox/dropshots#usage)
- Baselines stored under `src/androidTest/screenshots/`. Different from local frameworks — do not conflate directories.
- Use only for scenarios that need real system UI. A full Dropshots-only suite is slow and expensive in CI.

## Handling updates

- Inspect expected, actual and diff images from the failing variant. Update the baseline only for an intended visual change, then rerun verification.
- Golden-update commands:
  - Roborazzi: `./gradlew recordRoborazziDebug`.
  - Paparazzi: `./gradlew recordPaparazziDebug`.
  - Compose Preview Screenshot: run the update task for the configured suite.
- Update baselines in a separate PR when the change spans many screens; makes review tractable.

## CI integration

- Screenshot artifacts (diff PNGs) must be uploaded on failure — otherwise a red build is undiagnosable.
- Cache the framework's rendering cache (Robolectric JAR, Paparazzi native libs) between runs to reduce cold-start cost.

## Anti-patterns

- Recording baselines on a dev machine and committing to a CI that renders differently → perma-red or perma-updated baselines.
- Screenshotting scrollable content without deterministic scroll position.
- Testing behavior via screenshot ("clicking should highlight"). Use behavior tests for behavior; screenshots for visuals.
- Skipping baselines under `.gitignore` "to save space" → coverage is meaningless.
