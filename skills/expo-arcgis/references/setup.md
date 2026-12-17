# Setup, configuration and troubleshooting

## Contents

- [Requirements](#requirements)
- [Install](#install)
- [Config plugin options](#config-plugin-options)
- [API key and license](#api-key-and-license)
- [Permissions and platform setup](#permissions-and-platform-setup)
- [Web and Expo Go](#web-and-expo-go)
- [Troubleshooting](#troubleshooting)

## Requirements

| | Supported |
|---|---|
| Expo | SDK 56, 57 and 58, New Architecture |
| React Native | 0.85 (SDK 56), 0.86 (SDK 57), 0.88 (SDK 58) |
| iOS | 18.0+, built with Xcode 27 |
| Android | API 29+ (Android 10), compileSdk 37 |
| ArcGIS Maps SDK | 300.2 (Kotlin `com.esri:arcgis-maps-kotlin`, Swift package `arcgis-maps-sdk-swift`) |
| Auth | An ArcGIS API key, or a token / OAuth credential |

The iOS and Android minimums come from ArcGIS Maps SDK 300.2, and the config plugin raises the
app to them (it never lowers a higher value). 300.2 dropped Android 9 (API 28), and its Swift
package needs Swift 6.4, so Xcode 26 can't resolve it. On Xcode 27, Expo SDK 56 builds only from
56.0.23 on: run `npx expo install --fix`.

## Install

```bash
npx expo install expo-arcgis
```

Add the config plugin. `app.config.js` runs in Node at prebuild time, so it can read any
environment variable:

```js
// app.config.js
module.exports = {
  expo: {
    plugins: [
      [
        'expo-arcgis',
        {
          apiKey: process.env.ARCGIS_API_KEY,
          locationWhenInUseUsageDescription: 'Show your location on the map',
        },
      ],
    ],
  },
};
```

Regenerate the native projects, then build a development client:

```bash
npx expo prebuild --clean
```

```bash
npx expo run:ios
```

```bash
npx expo run:android
```

Run `prebuild --clean` again whenever the plugin options change. With the Toolkit, add
`'expo-arcgis-toolkit'` after `expo-arcgis` in `plugins` and prebuild again.

## Config plugin options

| Option | Type | Default | What it does |
|---|---|---|---|
| `apiKey` | `string` | none | Writes the key to `strings.xml` (`arcgis_api_key`) and `Info.plist` (`ArcGISAPIKey`); the module reads it at start-up. |
| `androidMavenUrl` | `string` | `https://esri.jfrog.io/artifactory/arcgis` | Esri's Maven repository. |
| `androidMinSdkVersion` | `number` | `28` | Minimum Android SDK. |
| `androidCompileSdkVersion` | `number` | `37` | Android compileSdk. |
| `iosDeploymentTarget` | `string` | `'18.0'` | Minimum iOS deployment target, set on both the Pods and the app target. |
| `locationWhenInUseUsageDescription` | `string` | none | Adds `NSLocationWhenInUseUsageDescription` (iOS) and `ACCESS_FINE_LOCATION` / `ACCESS_COARSE_LOCATION` (Android). Omit it to add no location permissions. |

The plugin also embeds `ArcGIS.framework` in the iOS app, works around Xcode and CocoaPods issues
the SDK triggers, adds the Kotlin metadata flag Expo SDK 56–58 need on Android, and names the
compileSdk minor level (`android-37.0`) for R8. None of this needs configuring, but all of it is
missing if the plugin is not in `plugins` or the app was not prebuilt after adding it.

## API key and license

Create the key in your ArcGIS Location Platform or ArcGIS Online developer account and give it
the privileges the app uses (basemap styles, geocoding, routing...); see Esri's
[API key authentication](https://developers.arcgis.com/documentation/security-and-authentication/api-key-authentication/)
guide. Keep it out of source control: read it from an environment variable.

Three ways to set the API key, use one:

1. The plugin's `apiKey`, baked into the native project at prebuild.
2. `<MapSettings>` at the root of the app. It applies the key synchronously during render, before
   any map below it loads. In Expo only `EXPO_PUBLIC_*` variables reach the JavaScript bundle.
3. `ExpoArcgis.setApiKey(key)` from the default export, before the first map mounts.

```tsx
import { MapSettings } from 'expo-arcgis';
import type { ReactNode } from 'react';

export function ArcGISRoot({ children }: { children: ReactNode }) {
  return (
    <MapSettings
      config={{
        apiKey: process.env.EXPO_PUBLIC_ARCGIS_API_KEY,
        license: process.env.EXPO_PUBLIC_ARCGIS_LICENSE,
      }}
    >
      {children}
    </MapSettings>
  );
}
```

With Expo Router, wrap the root `<Stack>` in `app/_layout.tsx` with `<MapSettings>`.
`useMapSettings()` returns the current `MapSettingsConfig` to components below it.

The **license** (`MapSettingsConfig.license`, or `ExpoArcgis.setLicense(license)`) is separate from
the key: it removes the "Licensed for Developer Use Only" watermark for deployment.
`setLicense` returns the status string (`"valid"`, `"invalid"`, `"expired"` or `"loginRequired"`).

```ts
import ExpoArcgis from 'expo-arcgis';

export function configureArcGIS(apiKey: string, license?: string) {
  ExpoArcgis.setApiKey(apiKey);
  if (license) {
    const status = ExpoArcgis.setLicense(license);
    if (status !== 'valid') console.warn(`ArcGIS license: ${status}`);
  }
}
```

Secured content needs credentials rather than (or as well as) a key: see
[authentication.md](authentication.md).

## Permissions and platform setup

- **Device location.** Set `locationWhenInUseUsageDescription` in the plugin, which only declares
  the permissions. Ask for the runtime permission (for example with expo-location's
  `requestForegroundPermissionsAsync()`) before giving `<MapView>` a `locationDisplay` with the
  `'system'` source. See [real-time-and-location.md](real-time-and-location.md).
- **iOS App Transport Security.** ATS rejects an untrusted host before the SDK can ask about it.
  To trust one (`setAllowUntrustedHosts`, or the Toolkit's Authenticator prompt), add it under
  `ios.infoPlist.NSAppTransportSecurity.NSExceptionDomains` in the app config, with
  `NSExceptionAllowsInsecureHTTPLoads: true`.
- **Android offline downloads.** On Android 13+, request the notification permission at runtime
  to see a download's progress notification.
- **OAuth redirects on Android** with the Toolkit's Authenticator are declared by the
  `expo-arcgis-toolkit` plugin's `oAuthRedirectUris` option. The core `signInWithOAuth` takes a
  browser callback instead (see [authentication.md](authentication.md)).

## Web and Expo Go

- Expo Go does not contain the native module. Opening a screen that imports it fails with
  `Cannot find native module 'ExpoArcgis'`. Use a development build.
- On web, `<MapView>`, `<SceneView>`, `<LocalSceneView>` and `<Callout>` throw ("... is not
  available on the web platform"). Render something else behind `Platform.OS !== 'web'` if the app
  also targets web.

## Troubleshooting

| Symptom | Cause and fix |
|---|---|
| `Cannot find native module 'ExpoArcgis'` | Running in Expo Go, or a dev client built before installing the package. Rebuild with `npx expo run:ios` / `run:android`. |
| iOS: `compiling for iOS 1x.x, but module 'ExpoArcgis' has a minimum deployment target of iOS 18.0` | The plugin is missing or the app was not prebuilt after adding it. Add `'expo-arcgis'` to `plugins` and run `npx expo prebuild --clean`. Do not lower `iosDeploymentTarget` below `'18.0'`. |
| iOS: crash at launch, `Library not loaded: @rpath/ArcGIS.framework/ArcGIS` | The framework embed phase comes from the plugin: prebuild again. |
| iOS archive: `"ArcGIS.xcframework-ios.signature" couldn't be copied to "Signatures"` | Fixed by the plugin's signature cleanup: prebuild again. |
| iOS with Xcode 27 and Expo SDK 56: Swift errors in `expo-modules-jsi` | Expo SDK 56 below 56.0.23. Run `npx expo install --fix`. |
| Android: Kotlin metadata errors ("compiled with an incompatible version of Kotlin") | ArcGIS 300.2 ships Kotlin 2.4 metadata; Expo SDK 56 and 57 compile with Kotlin 2.1, SDK 58 with 2.2. The plugin adds `-Xskip-metadata-version-check`: prebuild again. |
| Android: `checkDebugAarMetadata` fails, "Dependency 'androidx.compose…:1.12.0' requires Android Gradle plugin 9.1.0 or higher" | ArcGIS 300.2 brings Compose 1.12 and AndroidX Core 1.19; Expo SDK 56 and 57 build with AGP 8.x. expo-arcgis 0.9.1 and later skip the check below AGP 9.1: update, then prebuild again. |
| Android: `Failed to find target with hash string 'android-37'` | compileSdk 37 is published as `android-37.0`; the plugin adds `compileSdkMinor`. Prebuild again, and install the Android 37 SDK platform. |
| Android: cannot resolve `com.esri:arcgis-maps-kotlin` | Esri's Maven repository is missing: prebuild with the plugin, or set `androidMavenUrl` if a mirror is required. |
| Plugin error `android/app/build.gradle is not Groovy` | The plugin edits Groovy build files only; Kotlin DSL (`.gradle.kts`) app modules are not supported. |
| Empty map, nothing in the UI | The load failed. Handle `onMapLoadError` / `onSceneLoadError` and read `nativeEvent.message`; usually a missing or invalid API key, an item that does not exist or is not shared, or a service that is down. Call `ref.current?.retryLoad()` after fixing the cause. |
| Dev warning `[expo-arcgis] <MapView> failed to load: ...` | Same as above: the default handler logs it in development builds only. |
| Watermark "Licensed for Developer Use Only" | No deployment license. Set `license` in `<MapSettings>` or call `ExpoArcgis.setLicense`. |
| `[expo-arcgis] <MapView> must be inside a <Map>, or be given a \`map\`.` | Wrap the view in `<Map>`, or pass a `MapRef` (an offline map area from the Toolkit) as `map`. |
| `[expo-arcgis] <X> must be inside a <Map> or <Scene>.` | A layer (or `<SceneView>`) is outside its model. Move it inside `<Map>` / `<Scene>`. |
| `[expo-arcgis] <X> is inside <Map>/<Scene> but not inside the view.` | An overlay, editor or callout sits next to the view. Move it between `<MapView>` and `</MapView>` (or the scene view's tags). |
| `[expo-arcgis] <Graphic> must be inside a <GraphicsOverlay>.` | Wrap graphics in a `<GraphicsOverlay>` inside the view. |
| `[expo-arcgis] <Viewshed> must be inside an <AnalysisOverlay>.` | Also for `<LineOfSight>` and `<DistanceMeasurement>`: wrap them in `<AnalysisOverlay>` inside a `<SceneView>`. |
| `signInWithOAuth on Android requires an openAuthSession callback to open the browser` | Pass the fourth argument on Android (see [authentication.md](authentication.md)). |
| A `<GeometryEditor>` or `<ImageOverlay>` does nothing in 3D | Both are bound to `<MapView>` only. |
| `<AnalysisOverlay>` does nothing in a `<LocalSceneView>`, or a line or polygon graphic doesn't show there | The SDK's local scene view has no analysis overlays, and draws point graphics only (300.2), in dynamic rendering mode. |
| Graphics or features hidden under a mesh or float wrongly in 3D | Set `sceneProperties` on the overlay or layer: see [3d-and-analysis.md](3d-and-analysis.md). |
