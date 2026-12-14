# LIVORA visual language

The mark pairs a small golden sun with a swept leaf and a curved horizon. The wordmark uses tracked system type. Serif greetings are limited to personal moments. Rounded tabular figures carry financial emphasis. Labels, field values and controls use system text styles and SF Symbols. The Today hierarchy is greeting → spending room → interactive agenda. The compact layout and full-size layout use the same reading order.

## Materials and typography

- Deep teal #082525 and adaptive pine #0F5E42 for strong contrast, mint #A6EBC4 for progress, warm near-white #FAF9F2 and a dark evergreen for content. System red and orange indicate danger and warning. State is also expressed in text or a symbol.
- Use 16 pt outer margins, 14–16 pt between sections, 26 pt card radii and 28 pt for the primary balance surface. Use .panel() for groups of related figures. The accent currency label is secondary to the amount.
- Use native tab bars, toolbar buttons, .glassEffect, GlassEffectContainer and glass button styles for actions. Content panels use near-opaque color over material. Reduce Transparency and Increase Contrast raise content opacity.
- The system handles press states. Interactive changes use .snappy and matched geometry, amount updates use numeric transitions, the introduction fades over 580 ms. Background opacity changes take 650 ms. Static backgrounds, Reduce Motion, inactive scenes and Low Power Mode suppress atmospheric animation. The focus clock derives remaining time from dates.
- SoundManager and HapticManager map Feedback values to short envelopes and taps. AmbientAudioManager is an opt-in focus soundscape. Device audio and tactile behavior remain subject to physical validation.

## Reference review

The [Crestly product](https://codeandchill.store/templates/crestly) informed the compact calendar, nearby habits and focus access. The [Instagram reel](https://www.instagram.com/reels/DgSKIc_PDn9/) could not be retrieved. No motion or sound was extracted. [Apple’s glass guidance](https://developer.apple.com/documentation/swiftui/applying-liquid-glass-to-custom-views) informed the separation of control surfaces from financial content. See the [Human Interface Guidelines](https://developer.apple.com/design/human-interface-guidelines/) for interaction and accessibility review. Broader product and design references are listed in requirements §06. No third-party interface or artwork was embedded.

## Local environments and language

The Design constants in Climate.swift define shared margins, panel radius, type, motion, contrast and material values. EvergreenGrove draws six layers of trees and fog natively. Animated light shafts, precipitation and cloud movement respect the static and reduced-motion controls. Optional Core Motion tilt uses 24 Hz while visible. The upper dashboard supports persistent compact cards. Each compact card can expand inline.

The optional Debug-only weather control uses a hand-selected city center from the supported list. It sends no GPS or account data. It fetches daily sunrise and sunset, temperature and weather code over the [Open-Meteo forecast API](https://open-meteo.com/en/docs). Data over 90 minutes old is ignored. The non-commercial integration is excluded from release requests under the [provider terms](https://open-meteo.com/en/terms). The offline clock bands remain available. Localizable.xcstrings includes 136 English-source labels with Arabic and Urdu translations. Numbers, strings and layout follow system language where localized. ELIO’s English and Roman Urdu preferences are independent.
