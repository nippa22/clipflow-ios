# ClipFlow for iPhone (iOS `.ipa` + PWA)

Windows PC ekaka Apple **Xcode** nathi nisa kelinma methana `.ipa` compile karanna ba — eth me folder eke **complete SwiftUI iOS project** ekai **GitHub Actions FREE macOS `.ipa` builder** ekai ready thiyenawa!

## Option A — Danma iPhone eke use karanna (`.ipa` one na!)
1. PC eke **`Start-Mobile.bat`** run karanna (danma run wenne `http://192.168.1.8:8765`).
2. Same Wi-Fi eken iPhone **Safari** eke `http://192.168.1.8:8765` open karanna.
3. **Share → Add to Home Screen** tap karanna — native app wage fullscreen open wei!

## Option B — Real `ClipFlow.ipa` build karala Sideload karanna
1. GitHub eke aluth repo ekak hadala me `clipflow-ios` folder eke **okkoma files** (`.github/workflows/build-ipa.yml` athulathwa) push karanna.
2. GitHub repo eke **Actions** tab ekata gihin **Build ClipFlow iOS IPA** run eka iwara wenakal inna (free macOS runner, winadi 2–4).
3. **Artifacts → ClipFlow-iOS-IPA** eken `ClipFlow.ipa` download karanna.
4. Windows PC eke **Sideloadly** (nathnam **AltStore / SideStore**) open karala `ClipFlow.ipa` iPhone ekata install karanna.
5. iPhone app eke **Settings (gear icon)** gihin oyage PC Wi-Fi URL eka (`http://192.168.1.8:8765`) danna — Videos kelinma **iPhone Photos** & **Files → ClipFlow** wala save wei!
