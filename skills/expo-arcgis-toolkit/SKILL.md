---
name: expo-arcgis-toolkit
description: Adds the ArcGIS Maps SDK Toolkit components of expo-arcgis-toolkit (Esri's native SwiftUI and Jetpack Compose views) to Expo and React Native apps built on expo-arcgis, and configures its config plugin. Covers the install, the plugin options (camera and microphone descriptions, offlineMapAreas, jobManager, oAuthRedirectUris, ar), where each component goes, and which platform has it. Use when adding a compass, scalebar, overview map, location button, floor filter, basemap gallery, bookmarks, legend, search, floating panel, building explorer, utility network trace, popup, feature form, offline map areas, job manager, sign-in or authenticator (OAuth, IAP, username and password, untrusted hosts), or an augmented reality scene view (tabletop, flyover, world-scale) to an expo-arcgis map or scene, or when a toolkit component renders nothing or acts differently on iOS and Android.
license: MIT
---

# expo-arcgis-toolkit

`expo-arcgis-toolkit` brings the ArcGIS Maps SDK Toolkits (Swift and Kotlin) to apps built on
`expo-arcgis`. Each component is Esri's own native view, driven by the app's `<Map>` / `<MapView>`
or `<Scene>` / `<SceneView>`. Its props are the Toolkit's settings, with the Toolkit's names and
defaults.

- Use the component; don't rebuild its UI in React.
- Use only the components, props and functions named in this skill and its references. There are
  no others: the Toolkit's look and behavior are fixed by Esri.

## Set up

1. Set up `expo-arcgis` first: its config plugin, API key and a development build (it doesn't run
   in Expo Go). The `expo-arcgis` skill covers that; without it, see
   https://mapforge.dev/guides/getting-started/.
2. Install both packages:

   ```sh
   npx expo install expo-arcgis expo-arcgis-toolkit
   ```

3. Add the toolkit's config plugin **after** expo-arcgis's:

   ```js
   // app.config.js
   module.exports = {
     expo: {
       plugins: [
         ['expo-arcgis', { apiKey: process.env.ARCGIS_API_KEY }],
         'expo-arcgis-toolkit',
       ],
     },
   };
   ```

4. Regenerate the native projects and rebuild the app:

   ```sh
   npx expo prebuild --clean
   ```

   Then build again (`npx expo run:ios`, `npx expo run:android`, or EAS Build). A change to the
   plugin's options only applies after a rebuild; reloading the JavaScript doesn't apply it.

The plugin's options, as `['expo-arcgis-toolkit', { … }]`:

| Option | Needed for |
|---|---|
| (none) | By default: iOS camera and microphone descriptions (feature form attachments, barcodes), and what `OfflineMapAreas` needs |
| `cameraUsageDescription`, `microphoneUsageDescription` | Your own wording; `false` leaves one out |
| `offlineMapAreas: false` | Leaving out what `OfflineMapAreas` needs |
| `jobManager: true` | `jobManager` (iOS) |
| `oAuthRedirectUris: ['my-app-auth://auth']` | `Authenticator`'s OAuth and IAP sign-ins on Android |
| `ar: true`, or `ar: { arcore, arcoreApiKey, locationWhenInUseUsageDescription }` | The augmented reality views |

Details, defaults and examples: [references/config-plugin.md](references/config-plugin.md).

## Choose the component

| Component | Kind | iOS | Android | Reference |
|---|---|:-:|:-:|---|
| `Compass` | accessory, map or scene view | ✓ | ✓ | [accessories](references/accessories.md) |
| `Scalebar` | accessory, map view | ✓ | ✓ | [accessories](references/accessories.md) |
| `OverviewMap` | accessory, map or scene view | ✓ | — | [accessories](references/accessories.md) |
| `LocationButton` | accessory, map view | ✓ | — | [accessories](references/accessories.md) |
| `FloorFilter` | accessory, map or scene view with floor-aware data | ✓ | ✓ | [accessories](references/accessories.md) |
| `BasemapGallery` | panel for a `<Map>` | ✓ | ✓ | [panels](references/panels.md) |
| `Bookmarks` | panel for a view | ✓ | — | [panels](references/panels.md) |
| `Legend` | panel for a view | — | ✓ | [panels](references/panels.md) |
| `Search` | panel for a view | ✓ | — | [panels](references/panels.md) |
| `BuildingExplorer` | panel for a `<LocalSceneView>` | ✓ | — | [panels](references/panels.md) |
| `UtilityNetworkTrace` | panel for a map view with utility networks | ✓ | ✓ | [panels](references/panels.md) |
| `FloatingPanel` | your React content in a panel over a view | ✓ | — | [panels](references/panels.md) |
| `PopupView` | panel: a popup from `identifyPopups` | ✓ | ✓ | [popups and forms](references/popups-and-forms.md) |
| `FeatureFormView` | panel: a feature from `identify`, edited | ✓ | ✓ | [popups and forms](references/popups-and-forms.md) |
| `OfflineMapAreas` | panel for a web map (`<Map portalItem>`) | ✓ | ✓ | [offline](references/offline.md) |
| `jobManager` | functions: long jobs kept across launches | ✓ | — | [offline](references/offline.md) |
| `Authenticator` | app-level: sign-in prompts | ✓ | ✓ | [authenticator](references/authenticator.md) |
| `TableTopSceneView`, `FlyoverSceneView`, `WorldScaleSceneView` | a `<SceneView>` in augmented reality | ✓ | ✓ | [augmented reality](references/augmented-reality.md) |

## Where components go

- **Accessories** (`Compass`, `Scalebar`, `OverviewMap`, `LocationButton`, `FloorFilter`) go
  **inside** the `<MapView>` or `<SceneView>`, as its children. The view draws them over the map at
  their `alignment` (default per component), clear of its `contentInsets`. They take no `style` and
  no children. Placed next to the view inside `<Map>`, they throw.
- **Panels for a model** (`BasemapGallery`, `OfflineMapAreas`) go anywhere inside the `<Map>`: next
  to the `<MapView>`, below it, in a sheet. `<Map>` and `<Scene>` draw no view of their own: their
  children lay out in the parent view, so your own views can sit among them too.
- **Panels for a view** (`Bookmarks`, `Legend`, `Search`, `BuildingExplorer`,
  `UtilityNetworkTrace`) go inside the view, laid out over the map with `style`, or anywhere else
  with the view's ref as `geoView`. The view must be mounted when the panel mounts.
- **`PopupView` and `FeatureFormView`** go anywhere. Pass the `ref` of a result from the view's
  `identifyPopups` (`popup`) or of a feature from its `identify` (`feature`).
- Panels are native views that don't size themselves: give each one a size with `style` (a
  `height`, `flex`, or an absolute position with width and height).
- **`FloatingPanel`** goes inside the view and covers it; give its content `flex: 1`.
- **`Authenticator`**: one, at the root of the app, mounted for as long as the app runs.
- **AR views** take the place of `<SceneView>`, inside a `<Scene>`.

```tsx
import { useRef, useState } from 'react';
import { View } from 'react-native';
import { Map, MapView, type MapViewHandle, type PopupRef } from 'expo-arcgis';
import { Bookmarks, Compass, PopupView, Scalebar } from 'expo-arcgis-toolkit';

export default function MapScreen() {
  const mapView = useRef<MapViewHandle>(null);
  const [popup, setPopup] = useState<PopupRef | null>(null);
  return (
    <View style={{ flex: 1 }}>
      <Map portalItem={{ itemId: '<web map id>' }}>
        <MapView
          ref={mapView}
          style={{ flex: 1 }}
          onTap={async ({ nativeEvent }) => {
            const [result] = (await mapView.current?.identifyPopups(nativeEvent.screenPoint)) ?? [];
            setPopup(result?.ref ?? null);
          }}
        >
          {/* Accessories: children of the view. */}
          <Compass />
          <Scalebar units="metric" />
        </MapView>
      </Map>
      {/* A panel for the view, outside it: bound by the view's ref (iOS only). */}
      <Bookmarks geoView={mapView} style={{ height: 200 }} />
      {/* A popup, from identifyPopups. */}
      {popup && <PopupView popup={popup} onDismiss={() => setPopup(null)} style={{ height: 320 }} />}
    </View>
  );
}
```

## Platform rules

- A component that one platform's Toolkit lacks renders nothing on the other platform, and warns
  once in development. It doesn't crash, so don't wrap it in `Platform.OS` checks for safety.
  Branch on `Platform.OS` only to show something else in its place.
- When asked for a component on a platform that lacks it, say so plainly, and offer what that
  platform can have instead. Don't present the Toolkit component as working there.
  - `Search` on Android: a search field of the app's own on expo-arcgis's `geocoder`
    (`geocoder.suggest`, `geocoder.geocode`; the `expo-arcgis` skill covers it).
  - `Legend` on iOS, and `Bookmarks`, `OverviewMap`, `LocationButton`, `BuildingExplorer`,
    `FloatingPanel` on Android: the app's own UI, or nothing there. Neither package has another
    component for them.
- A setting that one platform lacks does nothing on the other. Settings that differ keep each
  platform's own name. To configure both platforms, pass both (on `WorldScaleSceneView`,
  `trackingMode` for iOS and `worldScaleTrackingMode` for Android).
- The full list: [references/platform-differences.md](references/platform-differences.md).

## Mistakes to avoid

- An accessory placed next to the `<MapView>` (inside `<Map>`) instead of inside it.
- `Scalebar` or `LocationButton` in a `<SceneView>`: they are for map views, and render nothing
  there.
- `BuildingExplorer` bound to a `<SceneView>`: it needs a `<LocalSceneView>` with building scene
  layers.
- A panel without a size. It collapses to nothing.
- `UtilityNetworkTrace` without `graphicsOverlay`: it renders nothing. It also needs `mapPoint`
  from the map view's `onTap` to add starting points.
- `Search` results expected on the map without `resultsOverlay`: they only show in its list.
- No close button on an iOS `PopupView` or `FeatureFormView`: pass `onDismiss`, which shows it.
- `FeatureFormView`'s Save taken as saved to the service: it only saves to the feature's table.
  Apply the edits in `onEditingEvent`.
- `OfflineMapAreas` on a `<Map basemap>`: it needs a web map (`portalItem`) enabled for offline use.
- `jobManager` without the plugin's `jobManager: true`: on iOS its functions throw.
- More than one `<Authenticator>`, or one mounted only on a sign-in screen.
- Android OAuth or IAP without the redirect URL in `oAuthRedirectUris`, or with a redirect URL
  that uses the app's own `scheme`.
- AR tried in the iOS simulator or an emulator, or without the plugin's `ar` option, or with an
  opaque scene surface (the camera feed doesn't show).
- Plugin options changed without a rebuild.

## References

Read the reference for the component at hand:

- [references/config-plugin.md](references/config-plugin.md): every plugin option, defaults, examples, iOS App Transport Security.
- [references/accessories.md](references/accessories.md): `Compass`, `Scalebar`, `OverviewMap`, `LocationButton`, `FloorFilter`.
- [references/panels.md](references/panels.md): `BasemapGallery`, `Bookmarks`, `Legend`, `Search`, `BuildingExplorer`, `UtilityNetworkTrace`, `FloatingPanel`.
- [references/popups-and-forms.md](references/popups-and-forms.md): `PopupView`, `FeatureFormView`, applying edits.
- [references/offline.md](references/offline.md): `OfflineMapAreas`, `jobManager`.
- [references/authenticator.md](references/authenticator.md): `Authenticator`, OAuth and IAP on both platforms, sign-out.
- [references/augmented-reality.md](references/augmented-reality.md): `TableTopSceneView`, `FlyoverSceneView`, `WorldScaleSceneView`.
- [references/platform-differences.md](references/platform-differences.md): what each platform has, and the settings that differ.

The full API, with each prop's `@platform`: https://mapforge.dev/api-toolkit/readme/. Guide and
samples: https://mapforge.dev/guides/toolkit/.
