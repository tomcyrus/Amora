# Atmora identity

A pearl-lavender cloud, a warm sun, and a tilted orbital sweep on deep violet. The simple silhouette stays readable at small Home Screen sizes and carries through to the app’s opening screen.

The artwork is authored as native SwiftUI vectors in `BrandArtwork.swift`; the renderer generates deterministic raster assets without an image-generation service.

- `MyApp/Assets.xcassets/AppIcon.appiconset`: 1024×1024 default, dark and grayscale tinted variants. Each PNG uses opaque RGB. The assets are square; iOS applies the icon mask.
- `MyApp/Assets.xcassets/BrandMark.imageset`: transparent 512×512 shared emblem.
- `MyApp/Assets.xcassets/LaunchBackground.colorset`: the launch screen’s fixed deep-navy background.
- `MyApp/LaunchScreen.storyboard`: native iOS launch screen with Auto Layout for iPhone/iPad and portrait/landscape.
- `MyApp/SplashScreenView.swift`: matching first frame and a short fade into the app. Weather loads underneath it. No minimum wait, fake progress, network dependency, or replay on foreground resume. Reduce Motion shortens the fade.

Regenerate from the `Atmora` project directory:

```sh
DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer xcrun swiftc \
  Design/Branding/BrandArtwork.swift Scripts/render_branding.swift \
  -o /tmp/atmora-render-branding
/tmp/atmora-render-branding .
python3 Scripts/generate_project.py
```

A debug launch with `--run-checks --branding-checks` checks the compiled icon registration, bundled emblem/background, and native launch storyboard, then exports native launch and splash previews to the app’s `Documents/DesignChecks` directory.

Guidance: [Apple launch experiences](https://developer.apple.com/design/human-interface-guidelines/launching) and [app icon appearance variants](https://developer.apple.com/documentation/xcode/configuring-your-app-icon).
