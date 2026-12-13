# Asset manifest

All paths begin under apps/ios/. Asset catalogs live under LIVORA/Resources/Assets.xcassets. This is a provenance record. Distribution rights still require release review.

| Asset | Origin | Size / format | Purpose and use |
| --- | --- | --- | --- |
| Alpine.imageset/Alpine.jpg | Original generated image for this project using the built-in image tool | 852 × 1847, JPEG quality 92 | Static launch environment after the system screen, mountain, Alps crop, rain and snow bases. Time-of-day light is computed by the app. |
| Ocean.imageset/Ocean.jpg | Original generated image using the built-in image tool | 899 × 1750, JPEG quality 92 | Ocean Horizon |
| Mark.imageset/Mark.png | Project-owned vector paths in Artwork/Render.swift | 1024 × 1024 RGBA PNG | In-app identity, launch storyboard, ELIO core |
| AppIcon.appiconset/{AppIcon,AppIconDark,AppIconTinted}.png | Shared sunrise and leaf paths in Artwork/Render.swift | 1024 × 1024 RGB PNG each | Standard, dark and grayscale tinted iPhone icons |
| EvergreenGrove | Native Canvas scenery authored in this project | Six layered ridges with procedural evergreens | Peaceful Forest theme |
| Watch AppIcon | Standard LIVORA icon from Artwork/Render.swift | 1024 × 1024 PNG | Optional companion |
| WeatherLayer | Project SwiftUI Canvas code | Runtime drawing | Fog, rain, snow and stars. No video decoding. |
| Interaction tones | Original SoundManager synthesis | Mono 44.1 kHz PCM in memory | 15 event mappings, no sampled music |
| Focus loops | Original AmbientAudioManager synthesis | 12 seconds, mono 24 kHz PCM in memory | Seven optional procedural ambiences |
| SF Symbols, system fonts | Apple system resources | Rendered by OS | Apple platforms only, subject to Apple license. No font or SF Symbol files redistributed. |
| docs/screenshots | Local simulator capture of LIVORA using fictional records | PNG, native simulator dimensions | Internal QA |

Generated stills are subject to applicable generation-service terms. No stock media or images from the reel, store template or inspiration sites were copied. No credit purchase, paid generation, remote publication or third-party video loop was used. The user’s custom wallpaper is stored locally and is excluded from the repository. Regenerate the iPhone and Watch icons by running `swift Artwork/Render.swift` from apps/ios. Append `--include-mark` to regenerate the transparent in-app mark as well.
