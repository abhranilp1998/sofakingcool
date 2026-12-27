# SofaKingCool

[Open SofaKingCool](https://abhranilp1998.github.io/sofakingcool/) to explore Abhranil Paul’s Flutter portfolio. A rotating glass trefoil bends light from four landscapes and casts a moving reflection on the water.

## Run locally

The locked dependencies require Flutter 3.47 or later with Dart 3.13 or later.

```sh
flutter pub get
flutter run -d chrome
```

## Controls

- Click either chevron in the glass lens or swipe across it to change scenes. With the lens focused, use the left and right arrow keys.
- The last scene you select is saved on this device. In a browser, this is specific to the site and browser profile.
- Move anywhere on the page to tilt the panel and steer the knot. Sweep over the glass to send a ripple across it.
- Move across the water to disturb the reflection. Both the sculpture and its reflection follow your drag.
- Drag the knot to change its orientation. Click or tap it to reset.
- Leave the pointer still and the knot eases back into a slow rotation, taking about 40 seconds per turn.
- Tab to the knot, rotate it with the arrow keys and press Enter to reset.
- Turn off **Motion** to freeze the scene. The app also respects the system’s reduced motion setting.

## Scene previews

Blue Hour is the default. Opening a scene link previews that landscape without overwriting a saved choice. The lens switches the scenery, typography, glass tint, action colors and focus indicators together. Fonts and their licenses are bundled locally.

| Scene | Palette | Display type | Body type |
| --- | --- | --- | --- |
| [Blue Hour](https://abhranilp1998.github.io/sofakingcool/?scene=lake) | Midnight blue, ice and gold | Outfit | Inter |
| [Aurora](https://abhranilp1998.github.io/sofakingcool/?scene=aurora) | Pine and mint | Raleway | Rubik |
| [Canyon](https://abhranilp1998.github.io/sofakingcool/?scene=canyon) | Umber, sandstone and apricot | Merriweather | Inter |
| [Harbour](https://abhranilp1998.github.io/sofakingcool/?scene=harbour) | Ink, lavender and rose | Libre Franklin | Rubik |

## Rendering

The app loads scenes on first use and caches them until the page closes. A 680 ms crossfade keeps the sculpture’s orientation intact. Turning off Motion or enabling system reduced motion makes the change immediate.

`lib/glass.dart` loads the landscape and shaders, applies a damped spring to the panel tilt and tracks the pointer trail. The ripples in `shaders/liquid.frag` distort the scene while the text and buttons stay in place.

`lib/knot.dart` controls idle motion, input and lighting. `shaders/knot.frag` refracts rays at both interfaces of the moving tube, follows up to one internal bounce and projects their exit paths onto the same cropped background used by Flutter. The landscape is a flat photo. If the shader cannot load, `lib/knot_mesh.dart` draws a depth-sorted projection of the same curve with simpler lighting.

`lib/water.dart` draws ripples and a mirrored pass of the same 3D pose. `shaders/water_surface.glsl` shares the wave pattern between the water, panel and sculpture. The shorelines and canyon bank mask are specific to the included images.

## Verify and build

```sh
flutter analyze
flutter test
flutter build web --release --no-web-resources-cdn --base-href /sofakingcool/
```

GitHub Pages serves the compiled contents of `build/web` from the root of the `gh-pages` branch with a `.nojekyll` file. The Flutter project lives on `main`. For a server at the root of a domain, omit the base path flag.

Tests cover scene persistence, quick successive changes, responsive layout, project links, keyboard input, reduced motion, color contrast, refraction, the knot silhouette and changing water reflections.
