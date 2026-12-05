# Lapse Website
Static website for the iOS app `Lapse`.

## Structure
- `index.html`, `privacy.html`, and `contact.html` are the site pages.
- `styles.css` contains shared styles (light and dark); `site.js` adds the header hairline and scroll reveals.
- `fonts/` holds Nunito and Source Sans 3 as self-hosted variable WOFF2 files (latin subset) with their SIL Open Font Licenses, so the site loads nothing from third parties.
- `images/branding` contains logo and favicon assets.
- `images/app` holds the app's `tools/screenshots` raw captures placed inside Apple's official product bezels (iPhone 17 Pro Max Silver and Deep Blue, iPad Pro 13" Space Black, iPhone Duo Night Sky), as AVIF with a PNG fallback. Keep both sides of each image an even number of pixels: Chrome decodes odd-sized AVIFs with transparency as blank. `images/og.jpg` is the link preview.

## Regenerating device images

`tools/frame-screenshot.swift` composes raw captures inside official Apple product bezels. It finds the enclosed transparent display opening, masks the screenshot to that exact shape, and overlays the untouched bezel. A rectangular screenshot must never be drawn directly beneath the frame without this mask.

Run on macOS with Swift and the original full-size Apple PNG bezel:

```sh
swift tools/frame-screenshot.swift screenshot.png bezel.png 640 1306 images/app/tasks
```

This writes both `tasks.png` and `tasks.avif`, without copying screenshot metadata. Output dimensions must be even. Use `1196 1560` for the iPad image and `1000 726` for the Duo image. Screenshots must match the bezel's display aspect ratio. Apple product artwork is subject to the [Apple Design Resources licence](https://developer.apple.com/design/resources/).
