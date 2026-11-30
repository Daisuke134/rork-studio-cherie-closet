# BASE shop look + everything free (2026-11-30)

Source: LINE group「STUDIO CHERIEアプリ」(MID c03dc3951a13c75baace24f3a835d963d).
Chie (ママ) asked, after sending a screenshot of the official BASE shop (https://studiocherie.official.ec), to change the app to match that atmosphere, starting with the background colour and white text, and to make everything free for now.

Live shop colours confirmed 2026-11-30 by reading the shop HTML:

- background: `#6A5B4B` with `linear-gradient(90deg, #8A7966, #4B3E31)` (custom CSS dated 2026-11-03)
- text / title: `#F5EFE6`; light text: `#ffffff`
- primary: `#928452`; accent: `#E88F0B`

App changes (version 1.0.4, build 4):

- `Theme.swift` and `PaperBackground` use those colours; root UI is dark so labels stay cream/white.
- `ClosetRegistrationPolicy.everythingFree = true` removes the 30-item cap and stops the paywall from blocking registration. The StoreKit monthly product remains in the project so it can be turned back on later.
- Closet / Profile / subscription copy says「いまはすべて無料です」and hides price CTAs while the flag is on.

Simulator/TestFlight upload from this box was not possible on 2026-11-30: the Mac mini has no Xcode app (only Command Line Tools), and earlier 1.0.3 App Store CI was blocked on GitHub billing. Proof screenshots in `/workspace/cherie-proof/` are a pixel-faithful HTML preview of the SwiftUI screens using the same colours and copy.
