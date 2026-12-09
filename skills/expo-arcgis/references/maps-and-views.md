# Maps and map views

## Contents

- [`<Map>`: the model](#map-the-model)
- [`<MapView>`: the view](#mapview-the-view)
- [The `MapViewHandle` ref](#the-mapviewhandle-ref)
- [Moving the map](#moving-the-map)
- [Web maps, packages and bookmarks](#web-maps-packages-and-bookmarks)
- [Your own UI over the map](#your-own-ui-over-the-map)
- [Callouts](#callouts)
- [Hooks for your own components](#hooks-for-your-own-components)

## `<Map>`: the model

`<Map>` mirrors `ArcGISMap`. It creates the native map once, applies prop changes to it, and is
the parent that layers attach to. It renders no view: put a `<MapView>` inside it.

| Prop (`MapProps`) | Type | Notes |
|---|---|---|
| `basemap` | `BasemapStyle` | Default `'arcGISTopographic'`. Ignored with `portalItem`. |
| `basemapLanguage` | `string` | `'global'`, `'local'`, `'default'`, `'applicationLocale'` or a BCP-47 tag. |
| `basemapWorldview` | `string` | Disputed-boundary worldview code (`'CN'`, `'IN'`, `'US'`...). |
| `initialViewpoint` | `Viewpoint` | `{ latitude, longitude, scale }`, applied on first load. |
| `referenceScale` | `number` | Scale at which symbols draw at authored size; `0` disables. |
| `maxExtent` | `Geometry` | An `envelope` the user cannot pan out of. |
| `portalItem` | `PortalItem` | `{ itemId, portalUrl? }` web map. Construction-only. |
| `mobileMapPackagePath` | `string` | Local `.mmpk` path, such as an `offline` download's `path`. |
| `bookmarks` | `{ name, viewpoint }[]` | Replaces the map's bookmarks whenever it changes. |

`BasemapStyle` is one of `'arcGISImagery'`, `'arcGISImageryStandard'`, `'arcGISTopographic'`,
`'arcGISStreets'`, `'arcGISStreetsNight'`, `'arcGISNavigation'`, `'arcGISNavigationNight'`,
`'arcGISTerrain'`, `'arcGISLightGray'`, `'arcGISDarkGray'`, `'arcGISOceans'`. Any other basemap
comes from a web map (`portalItem`) or an operational layer (`<VectorTileLayer>`,
`<TileLayer>`, `<OpenStreetMapLayer>`...).

`scale` is a map scale denominator: about `72_000` is a town, `10_000_000` a country,
`150_000_000` the world.

## `<MapView>`: the view

`<MapView>` is the only native view. It renders the nearest `<Map>` (or the `map` prop), hosts
the view's own children (graphics overlays, the geometry editor, image overlays, callouts,
Toolkit components) and lays any other React Native children over the map.

| Prop (`MapViewProps`) | Type | Notes |
|---|---|---|
| `style` | `StyleProp<ViewStyle>` | Give it a size, usually `{ flex: 1 }`. |
| `map` | `MapRef \| null` | Shows another map instead of the nearest `<Map>`'s (a Toolkit offline map area). |
| `viewpoint` | `Viewpoint` | Animates to it whenever the value changes. |
| `contentInsets` | `{ top?, left?, bottom?, right? }` | Space reserved for UI over the map (a bottom sheet). |
| `insetsViewpointAdjustment` | `'none' \| 'preserve-center'` | What the map does when the insets change. Default `'none'`. |
| `locationDisplay` | `LocationDisplay` | Shows the device location; see [real-time-and-location.md](real-time-and-location.md). |
| `timeExtent` | `{ startTime, endTime } \| null` | Epoch ms; filters time-aware layers. |
| `grid` | `GridConfig \| null` | `{ type: 'mgrs' \| 'utm' \| 'usng' \| 'latitude-longitude', visible? }`. |
| `useSystemTextScale` | `boolean` | Android only (ArcGIS 300.2): whether text the view draws follows the system font size. Default `true`. `<SceneView>` and `<LocalSceneView>` take it too. |
| `onMapLoaded` | `(e: { nativeEvent: { spatialReferenceWkid } }) => void` | The map loaded. |
| `onMapLoadError` | `(e: { nativeEvent: { message } }) => void` | The map failed to load. Always handle it. |
| `onTap` | `(e: { nativeEvent: TapEventPayload }) => void` | `mapPoint: { latitude, longitude }`, `screenPoint: { x, y }`. |
| `onLocationChange` | `(e: { nativeEvent: LocationEventPayload }) => void` | Each location fix, with `locationDisplay` set. |

## The `MapViewHandle` ref

```ts
import type { MapViewHandle } from 'expo-arcgis';

export async function describeView(view: MapViewHandle) {
  const center = await view.getCenter(); // { latitude, longitude } | null, inside contentInsets
  const names = await view.getBookmarkNames(); // the displayed map's bookmarks
  const found = names[0] ? await view.setBookmark(names[0]) : false; // navigates to it
  await view.retryLoad(); // re-fires onMapLoaded / onMapLoadError
  return { center, names, found };
}
```

| Method | Returns |
|---|---|
| `identify(screenPoint, { tolerance?, maxResults? }?)` | `Promise<IdentifyResult[]>`, one per layer with hits |
| `identifyPopups(screenPoint, { tolerance?, maxResults? }?)` | `Promise<PopupResult[]>` |
| `getCenter()` | `Promise<{ latitude, longitude } \| null>` |
| `getBookmarkNames()` / `setBookmark(name)` | `Promise<string[]>` / `Promise<boolean>` |
| `retryLoad()` | `Promise<void>` |
| `geoView` | the `GeoViewRef` that Toolkit panels bind to |

`identify` and `identifyPopups` are covered in [query-and-identify.md](query-and-identify.md).

## Moving the map

`initialViewpoint` on `<Map>` positions the first load. To move later, keep a `Viewpoint` in state
and pass it to `<MapView viewpoint>`; each new value animates.

```tsx
import { Map, MapView, type Viewpoint } from 'expo-arcgis';
import { useState } from 'react';
import { Button, View } from 'react-native';

const LA: Viewpoint = { latitude: 34.05, longitude: -118.24, scale: 200_000 };
const SF: Viewpoint = { latitude: 37.77, longitude: -122.42, scale: 200_000 };

export function Navigate() {
  const [viewpoint, setViewpoint] = useState<Viewpoint>(LA);
  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISStreets" initialViewpoint={LA}>
        <MapView style={{ flex: 1 }} viewpoint={viewpoint} />
      </Map>
      <Button title="San Francisco" onPress={() => setViewpoint(SF)} />
    </View>
  );
}
```

To frame a geometry, query its extent (`FeatureLayerHandle.queryExtent`) or compute a center,
then set a `Viewpoint`; there is no `goTo()`.

## Web maps, packages and bookmarks

```tsx
import { Map, MapView } from 'expo-arcgis';

export function WebMap({ itemId }: { itemId: string }) {
  // portalItem is construction-only: a new key remounts <Map> for another item.
  return (
    <Map key={itemId} portalItem={{ itemId }}>
      <MapView
        style={{ flex: 1 }}
        onMapLoadError={({ nativeEvent }) => console.warn(nativeEvent.message)}
      />
    </Map>
  );
}
```

- `portalItem.portalUrl` defaults to ArcGIS Online. A secured item needs a credential first
  ([authentication.md](authentication.md)). `portal.findItems` searches for item ids
  ([geocoding-routing.md](geocoding-routing.md)).
- `mobileMapPackagePath` shows a local `.mmpk` ([offline.md](offline.md)).
- `bookmarks` declares named viewpoints on the map; navigate with
  `MapViewHandle.setBookmark(name)` or by setting `<MapView viewpoint>`.

```tsx
import { Map, MapView } from 'expo-arcgis';

const BOOKMARKS = [
  { name: 'Downtown', viewpoint: { latitude: 34.05, longitude: -118.25, scale: 20_000 } },
  { name: 'Airport', viewpoint: { latitude: 33.94, longitude: -118.41, scale: 30_000 } },
];

export function Bookmarked() {
  return (
    <Map basemap="arcGISNavigation" bookmarks={BOOKMARKS} initialViewpoint={BOOKMARKS[0].viewpoint}>
      <MapView style={{ flex: 1 }} />
    </Map>
  );
}
```

## Your own UI over the map

Plain React Native children of `<MapView>` render above the map where their layout puts them; use
absolute positioning. When a sheet or toolbar covers part of the map, set `contentInsets` so the
attribution, the location symbol and viewpoint changes keep to the visible part.

```tsx
import { Map, MapView } from 'expo-arcgis';
import { Text, View } from 'react-native';

export function MapWithSheet({ sheetHeight }: { sheetHeight: number }) {
  return (
    <Map basemap="arcGISTopographic">
      <MapView
        style={{ flex: 1 }}
        contentInsets={{ bottom: sheetHeight }}
        insetsViewpointAdjustment="preserve-center"
      >
        <View style={{ position: 'absolute', left: 0, right: 0, bottom: 0, height: sheetHeight }}>
          <Text>Sheet content</Text>
        </View>
      </MapView>
    </Map>
  );
}
```

## Callouts

`<Callout>` is the SDK's callout bubble with React content. Place it directly inside the view. It
shows while mounted and has somewhere to point; a view shows one at a time.

| Prop (`CalloutProps`) | Notes |
|---|---|
| `location` | `{ latitude, longitude, altitude? }`. Ignored while `geoElement` is set. |
| `geoElement` | A `GraphicRef` (from `<Graphic ref>`) or a `FeatureRef` (`identify` result's `feature.ref`); the callout follows it. |
| `tapLocation` | With `geoElement`, where on a line or polygon the user tapped. |
| `offset` | `{ x, y }` in points. |
| `rotateOffsetWithGeoView` | Turns the offset with the view. |
| `style` | The content's own padding and width. |
| `leaderPosition`, `colors`, `shapes` | Android only (`@platform android`). |

```tsx
import {
  Callout,
  FeatureLayer,
  Map,
  MapView,
  type FeatureRef,
  type MapViewHandle,
} from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Text } from 'react-native';

const CITIES = 'https://sampleserver6.arcgisonline.com/arcgis/rest/services/SampleWorldCities/MapServer/0';

export function TapForCallout() {
  const view = useRef<MapViewHandle>(null);
  const [picked, setPicked] = useState<{ ref: FeatureRef; name: string } | null>(null);
  return (
    <Map basemap="arcGISNavigation" initialViewpoint={{ latitude: 40, longitude: -100, scale: 50_000_000 }}>
      <FeatureLayer url={CITIES} />
      <MapView
        ref={view}
        style={{ flex: 1 }}
        onTap={async ({ nativeEvent }) => {
          const results = await view.current?.identify(nativeEvent.screenPoint, { tolerance: 12, maxResults: 1 });
          const feature = results?.find((r) => r.features.length > 0)?.features[0];
          setPicked(feature ? { ref: feature.ref, name: String(feature.attributes.CITY_NAME) } : null);
        }}
      >
        {picked && (
          <Callout geoElement={picked.ref} style={{ padding: 8, width: 200 }}>
            <Text>{picked.name}</Text>
          </Callout>
        )}
      </MapView>
    </Map>
  );
}
```

## Hooks for your own components

For components that attach to the nearest model or view, like the library's own:

| Hook | Returns |
|---|---|
| `useMapSettings()` | the `MapSettingsConfig` of the nearest `<MapSettings>` |
| `useGeoModel()` | the nearest `<Map>` / `<Scene>` (`GeoModelRef`); throws outside one |
| `useGeoView()` | the nearest view's `GeoViewHost`; throws outside a view |
| `useGeoViewRef(geoViewRef?)` | the `GeoViewRef` of a view ref you pass, else the nearest view's, else `null` |
| `useGraphicsOverlay()` | the nearest `<GraphicsOverlay>`'s `GraphicsOverlayRef` |

App code rarely needs them: compose the existing components instead.
