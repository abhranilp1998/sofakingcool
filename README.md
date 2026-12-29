# SofaKingCool

[Open SofaKingCool](https://abhranilp1998.github.io/sofakingcool/) to explore Abhranil Paul’s Flutter portfolio. Each landscape has its own rotating glass sculpture. The whole card reflects in the water below it.

## Run locally

The locked dependencies require Flutter 3.47 or later with Dart 3.13 or later.

```sh
flutter pub get
flutter run -d chrome
```

## Controls

- Use the dial on the right edge of the card (above it on narrower screens). Hover over a landscape symbol for a preview inside the lens. Select it to jump directly to the scene. Tap the lens, use the chevrons or swipe to cycle. Scroll over the dial to change scenes. A trackpad flick moves one stop and the dial ignores its decaying momentum. Reverse direction to go back. With the dial focused, use the arrow keys.
- Hover over the illustrated project covers to spread them out. Select **View projects** to open the three live apps or visit the GitHub profile.
- On a Galaxy Tab with S Pen hover enabled, move the tip above the display to preview scenes and steer the glass. Touch down to select or drag, then lift the tip slightly to resume hovering. Hover depends on the browser reporting pen proximity. Taps and drags also work with a finger.
- The last scene you select is saved on this device. In a browser, this is specific to the site and browser profile.
- Move anywhere on the page to tilt the panel and steer the sculpture. Sweep over the glass to send a ripple across it.
- Move across the water to disturb the reflection. Both the sculpture and its reflection follow your drag.
- Drag the sculpture to change its orientation. Click or tap it to reset.
- Leave the pointer still and the sculpture eases back into a slow rotation, taking about 40 seconds per turn.
- Tab to the sculpture, rotate it with the arrow keys and press Enter to reset.
- Turn off **Motion** to freeze the scene. The app also respects the system’s reduced motion setting.

## Scene previews

Blue Hour is the default. Opening a scene link previews that landscape without overwriting a saved choice. The lens switches the scenery, typography, glass tint, action colors and focus indicators together. Fonts and their licenses are bundled locally.

| Scene | Sculpture | Palette | Display type | Body type |
| --- | --- | --- | --- | --- |
| [Blue Hour](https://abhranilp1998.github.io/sofakingcool/?scene=lake) | Trefoil knot | Midnight blue, ice and gold | Outfit | Inter |
| [Aurora](https://abhranilp1998.github.io/sofakingcool/?scene=aurora) | Folded ribbon | Pine and mint | Raleway | Rubik |
| [Canyon](https://abhranilp1998.github.io/sofakingcool/?scene=canyon) | Suspended river stones | Umber, sandstone and apricot | Merriweather | Inter |
| [Harbour](https://abhranilp1998.github.io/sofakingcool/?scene=harbour) | Armillary sphere | Ink, lavender and rose | Libre Franklin | Rubik |

## Rendering

A hover preview and a selection share the same image request. The app caches each scene until the page closes. During each 1.1-second transition, the shader blends the sculptures’ 3D distance fields before tracing the light through the surface. A second swipe continues from the current shape and photo mixture. The sky, water, glass and reflected sculpture use the same four weights and account for different photo crops. A single frame can advance the transition by at most 50 ms, so a rendering pause extends its duration. Orientation and rotation persist throughout. Turning off Motion or enabling system reduced motion makes the change immediate.

`lib/glass.dart` loads the landscape and shaders, applies a damped spring to the panel tilt and tracks the pointer trail. The glass, lettering, sculpture and controls share one perspective transform. The glass and the name share a moving light. The shader in `shaders/liquid.frag` uses the landscape sky for reflections. Up to four waves spread from recent pointer positions and fade in place. Faster sweeps leave stronger waves.

`lib/glass_control.dart` gives the scene switcher, buttons and project links a moving highlight and a spring response to hover and press. The controls keep their hit areas as the surface lifts. Turning Motion off disables the response.

The page fades in once. The scene selector, color palette and type follow the sculpture’s transition clock. The title and body fonts dissolve into each other near the midpoint. The layout reserves room for both body fonts. Opening Selected projects softens the profile behind it as the project list slides into view. Motion and system accessibility settings also control this transition.

`lib/knot.dart` controls idle motion, input and lighting. `shaders/knot.frag` refracts rays at both interfaces of the moving glass, follows up to one internal bounce and projects their exit paths onto the same cropped background used by Flutter. The landscape is a flat photo. If the shader cannot load, `lib/knot_mesh.dart` draws a depth-sorted approximation of the sculpture with simpler lighting.

`lib/water.dart` projects the sculpture and card onto a shared water plane. `lib/card_reflection.dart` caches the lettering and controls when the layout or font changes. `shaders/card_reflection.frag` maps each wave back through the tilted card to reflect its rim, tint and contents. The image fades with distance. Individual button hover animations stay on the original card. `shaders/water_surface.glsl` shares the wave pattern between the water, panel and sculpture. The shorelines and canyon bank mask are specific to the included images.

## Verify and build

```sh
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn --base-href /sofakingcool/
dart tool/prepare_pages.dart
```

GitHub Pages serves the compiled contents of `build/web` from the root of the `gh-pages` branch with a `.nojekyll` file. The Flutter project lives on `main`. Use a fresh release build and bump the version or build number before deploying. The preparation script versions the JavaScript URLs and isolates shaders and assets by build. For a server at the root of a domain, omit the base path flag.

Tests cover interrupted morphs with four textured inputs, wheel momentum, delayed photos, missed frames, S Pen hover, contact and proximity loss, tablet layouts, scene persistence, quick successive changes, responsive layout, project links, keyboard input, reduced motion, color contrast, refraction, the four silhouettes and intermediate shapes and changing water reflections.
