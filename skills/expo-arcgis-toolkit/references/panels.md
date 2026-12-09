# Panels: BasemapGallery, Bookmarks, Legend, Search, BuildingExplorer, UtilityNetworkTrace, FloatingPanel

## Contents

- How panels work
- BasemapGallery
- Bookmarks
- Legend (Android)
- Search (iOS)
- BuildingExplorer
- UtilityNetworkTrace
- FloatingPanel (iOS)
- Examples

## How panels work

Panels are native views of their own, which the app lays out. They take React Native's
`ViewProps` (`style`, `testID`…) besides their own props.

- **Size.** A panel takes the size its `style` gives it and has no size of its own: without a
  `height` (or `flex`, or an absolute position with a width and height) it collapses to nothing.
- **Panels for a model.** `BasemapGallery` (and `OfflineMapAreas`, see
  [offline.md](offline.md)) work on the nearest `<Map>`: place them anywhere inside it. Outside a
  `<Map>` they throw.
- **Panels for a view.** `Bookmarks`, `Legend`, `Search`, `BuildingExplorer`, `UtilityNetworkTrace`
  and `FloatingPanel` work on a view:
  - placed inside the `<MapView>` / `<SceneView>` / `<LocalSceneView>`, they bind to it; lay them
    out over the map with `position: 'absolute'`;
  - placed anywhere else, pass the view's ref as `geoView` (a `useRef<MapViewHandle>()`,
    `useRef<SceneViewHandle>()` or `useRef<LocalSceneViewHandle>()` from expo-arcgis).
  - The view must be mounted by the time the panel mounts: render the panel with the view, not
    before it.
- A panel that one platform lacks renders nothing there, and warns once in development.

## BasemapGallery

ArcGIS Online's developer basemaps. Picking one makes it the basemap of the nearest `<Map>`. It
has no props besides `ViewProps`, and works for a `<Map>` (not a `<Scene>`).

## Bookmarks

The bookmarks of the view's map or scene (a web map's own, or `<Map bookmarks>`), or the ones
given. Picking one moves the view to it. On Android it is the Kotlin Toolkit's bookmarks list
(ArcGIS 300.2), a plain list that is never presented.

| Prop | Type | Default |
|---|---|---|
| `bookmarks` | `Bookmark[]`, each `{ name: string; viewpoint?: Viewpoint }` | the bookmarks of the view's map or scene |
| `geoView` | ref of a `<MapView>`, `<SceneView>` or `<LocalSceneView>` | the view it is placed in |
| `onSelectionChange` | `(bookmark: Bookmark) => void` | |
| `onIsPresentedChange` | `(isPresented: boolean) => void`: called with `false` when it asks to be hidden (after a pick, or on Done). iOS only. | |

To show it as a pop-over, mount it on a button press and unmount it from `onIsPresentedChange`.
Android never asks to be hidden: unmount it from `onSelectionChange` too.

## Legend (Android)

The symbols of the view's map or scene, its layers' and its basemap's, at the view's current
scale.

| Prop | Type | Default |
|---|---|---|
| `geoView` | ref of a `<MapView>`, `<SceneView>` or `<LocalSceneView>` | the view it is placed in |
| `reverseLayerOrder` | `boolean`: lists the layers from the bottom one up | `false` |
| `respectScaleRange` | `boolean`: leaves out layers that don't draw at the current scale | `true` |
| `title` | `string`; `''` shows none | the Toolkit's ("Legend", localized) |
| `typography` | `{ title?, layerName?, subLayerName?, legendInfoName? }`, each a `LegendTextStyle` `{ fontSize?, color?, fontWeight? }` (`fontSize` in sp) | the Toolkit's (Material 3) |

## Search (iOS)

A search field with suggestions as you type. It searches its sources (the world geocoder by
default) and moves the view to the results.

| Prop | Type | Default |
|---|---|---|
| `geoView` | ref of a `<MapView>`, `<SceneView>` or `<LocalSceneView>` | the view it is placed in |
| `sources` | `SearchSource[]` (below) | the world geocoder |
| `resultsOverlay` | ref of a `<GraphicsOverlay>` declared in the view (`useRef<GraphicsOverlayRef>()`): the results are drawn there | none: results show in the list only |
| `enableResultListView` | `boolean` | `true` |
| `prompt` | `string`, shown in the empty field | "Find a place or address" (localized) |
| `noResultsMessage` | `string` | "No results found" (localized) |
| `currentQuery` | `string`: the query it starts with | |
| `resultMode` | `'single' \| 'multiple' \| 'automatic'` | `'automatic'` |
| `repeatSearch` | `boolean`: offers "Repeat search here" once the view has moved away from the results | `false` |
| `queryCenter` | `'view'` (the view's center as it moves) or `{ latitude, longitude }`: where results are prioritized | none |
| `onQueryChange` | `(query: string) => void` | |

`SearchSource` is one of:
- `{ type: 'locator', url?, name?, maximumResults?, maximumSuggestions? }`: a geocode service
  (`url` defaults to the ArcGIS World Geocoding Service);
- `{ type: 'smartLocator', name?, maximumResults?, maximumSuggestions?, repeatSearchResultThreshold?, repeatSuggestResultThreshold? }`:
  the world geocoder, searching again with looser settings when it finds too few results. The
  thresholds default to 1 and 6; `null` searches or suggests once.

Results and suggestions default to 6 each.

## BuildingExplorer

For a `<LocalSceneView>` whose scene has building scene layers. It browses their levels,
construction phases and categories, and highlights a level: the levels above hide, and the ones
below turn x-ray. Its "zoom to building" moves the view. A `<SceneView>` doesn't work: use a
`<Scene>` with a local web scene, shown in a `<LocalSceneView>`. Android has it since ArcGIS
300.2.

| Prop | Type | Default |
|---|---|---|
| `geoView` | ref of a `<LocalSceneView>` | the view it is placed in |
| `onSelectionChange` | `(selection: BuildingExplorerSelection \| null) => void`; `null` when it clears. iOS only: the Kotlin Toolkit doesn't report the selection. | |

`BuildingExplorerSelection` is `{ layer: string; level: string; phase: number | null }`.
`layer` is the building scene layer's name, and `level` is empty when all levels show.

## UtilityNetworkTrace

For a `<MapView>` whose web map has utility networks and named trace configurations. The user
picks a configuration, adds starting points by tapping the map, and traces. Starting points and
results are drawn into the app's overlay, and several traces can be compared.

| Prop | Type | Default |
|---|---|---|
| `graphicsOverlay` | **required**: ref of a `<GraphicsOverlay>` declared in the map view. Without it, the trace renders nothing. | |
| `mapPoint` | `{ latitude, longitude } \| null`: where the user tapped. Pass `nativeEvent.mapPoint` from the `<MapView>`'s `onTap`; while adding starting points, it adds one there. | |
| `geoView` | ref of a `<MapView>` | the view it is placed in |

Utility network services are usually secured: sign in with an `<Authenticator>` (see
[authenticator.md](authenticator.md)) or expo-arcgis's own credentials.

## FloatingPanel (iOS)

Your React content in the Toolkit's floating panel. In portrait it rests at the bottom of the view,
like a sheet. Elsewhere (iPad, landscape) it floats at the top, placed by `horizontalAlignment`
and at most `maxWidth` wide. The user drags its handle between the `'summary'`, `'half'` and
`'full'` detents.

- Place it inside the `<MapView>` / `<SceneView>`: it covers the view, and touches outside the
  panel reach the map. Elsewhere, it floats over the frame its `style` gives it, with the view's
  ref as `geoView`.
- The panel decides the content's size, and React lays the content out in it. Give the content
  `flex: 1` to fill it (a `FlatList` with `style={{ flex: 1 }}`, a `View` with `flex: 1`). Don't
  give the content a fixed height.

| Prop | Type | Default |
|---|---|---|
| `children` | the content | |
| `isPresented` | `boolean`: whether the panel shows | `true` |
| `selectedDetent` | `FloatingPanelDetent` | `'half'` |
| `onSelectedDetentChange` | `(detent: FloatingPanelDetent) => void`: the detent the user dragged to | |
| `horizontalAlignment` | `'leading' \| 'center' \| 'trailing'`, outside portrait | `'trailing'` |
| `maxWidth` | `number`, outside portrait | `400` |
| `backgroundColor` | `ColorValue` | the system background color |
| `attributionBarHeight` | `number`: the panel stays above it outside portrait | the `geoView`'s attribution bar, or 0 |
| `geoView` | ref of a `<MapView>`, `<SceneView>` or `<LocalSceneView>` | the view it is placed in |

`FloatingPanelDetent` is `'summary'` (a quarter of the maximum height), `'half'`, `'full'`,
`{ fraction: number }` or `{ height: number }` (points). To keep `selectedDetent` in step with the
user's drags, set it from `onSelectedDetentChange`.

On Android it renders nothing: show your content another way there (see the last example).

## Examples

A basemap gallery below the map:

```tsx
import { Map, MapView } from 'expo-arcgis';
import { BasemapGallery } from 'expo-arcgis-toolkit';

export default function Basemaps() {
  return (
    <Map basemap="arcGISTopographic">
      <MapView style={{ flex: 1 }} />
      <BasemapGallery style={{ height: 280 }} />
    </Map>
  );
}
```

Search over the map (iOS), with its results drawn on it:

```tsx
import { useRef } from 'react';
import { GraphicsOverlay, Map, MapView, type GraphicsOverlayRef } from 'expo-arcgis';
import { Search } from 'expo-arcgis-toolkit';

export default function Places() {
  const results = useRef<GraphicsOverlayRef>(null);
  return (
    <Map basemap="arcGISStreets">
      <MapView style={{ flex: 1 }}>
        <GraphicsOverlay ref={results} />
        <Search
          resultsOverlay={results}
          queryCenter="view"
          repeatSearch
          style={{ position: 'absolute', top: 0, left: 0, right: 0, height: 360 }}
        />
      </MapView>
    </Map>
  );
}
```

A legend over the map (Android):

```tsx
import { FeatureLayer, Map, MapView } from 'expo-arcgis';
import { Legend } from 'expo-arcgis-toolkit';

export default function MapWithLegend() {
  return (
    <Map basemap="arcGISLightGray">
      <FeatureLayer url="https://sampleserver6.arcgisonline.com/arcgis/rest/services/SampleWorldCities/MapServer/0" />
      <MapView style={{ flex: 1 }}>
        <Legend
          title=""
          style={{ position: 'absolute', left: 12, bottom: 36, width: 230, height: 320, backgroundColor: 'white' }}
        />
      </MapView>
    </Map>
  );
}
```

A building explorer below a local scene:

```tsx
import { useRef } from 'react';
import { View } from 'react-native';
import { LocalSceneView, Scene, type LocalSceneViewHandle } from 'expo-arcgis';
import { BuildingExplorer } from 'expo-arcgis-toolkit';

export default function Building() {
  const view = useRef<LocalSceneViewHandle>(null);
  return (
    <View style={{ flex: 1 }}>
      <Scene portalItem={{ itemId: '<local web scene with a building scene layer>' }}>
        <LocalSceneView ref={view} style={{ flex: 1 }} />
      </Scene>
      <BuildingExplorer geoView={view} style={{ height: 360 }} />
    </View>
  );
}
```

A utility network trace below the map, fed the map view's taps:

```tsx
import { useRef, useState } from 'react';
import { View } from 'react-native';
import { GraphicsOverlay, Map, MapView, type GraphicsOverlayRef, type MapViewHandle } from 'expo-arcgis';
import { UtilityNetworkTrace } from 'expo-arcgis-toolkit';

export default function Trace() {
  const mapView = useRef<MapViewHandle>(null);
  const overlay = useRef<GraphicsOverlayRef>(null);
  const [mapPoint, setMapPoint] = useState<{ latitude: number; longitude: number } | null>(null);
  return (
    <View style={{ flex: 1 }}>
      <Map portalItem={{ itemId: '<web map with a utility network>' }}>
        <MapView ref={mapView} style={{ flex: 1 }} onTap={({ nativeEvent }) => setMapPoint(nativeEvent.mapPoint)}>
          <GraphicsOverlay ref={overlay} />
        </MapView>
      </Map>
      <UtilityNetworkTrace geoView={mapView} graphicsOverlay={overlay} mapPoint={mapPoint} style={{ height: 380 }} />
    </View>
  );
}
```

A floating panel on iOS, and the same content in a plain bottom view on Android:

```tsx
import { useState, type ReactNode } from 'react';
import { FlatList, Platform, Pressable, Text, View } from 'react-native';
import { Map, MapView, type Viewpoint } from 'expo-arcgis';
import { FloatingPanel, type FloatingPanelDetent } from 'expo-arcgis-toolkit';

const PLACES: { name: string; viewpoint: Viewpoint }[] = [
  { name: 'Los Angeles', viewpoint: { latitude: 34.05, longitude: -118.24, scale: 300_000 } },
  { name: 'Seattle', viewpoint: { latitude: 47.61, longitude: -122.33, scale: 200_000 } },
];

export default function PlacesPanel() {
  const [detent, setDetent] = useState<FloatingPanelDetent>('half');
  const [viewpoint, setViewpoint] = useState<Viewpoint>(PLACES[0].viewpoint);

  const list: ReactNode = (
    <FlatList
      style={{ flex: 1 }}
      data={PLACES}
      keyExtractor={(place) => place.name}
      renderItem={({ item }) => (
        <Pressable style={{ padding: 12 }} onPress={() => setViewpoint(item.viewpoint)}>
          <Text>{item.name}</Text>
        </Pressable>
      )}
    />
  );

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISTopographic" initialViewpoint={PLACES[0].viewpoint}>
        <MapView style={{ flex: 1 }} viewpoint={viewpoint}>
          {Platform.OS === 'ios' && (
            <FloatingPanel selectedDetent={detent} onSelectedDetentChange={setDetent}>
              {list}
            </FloatingPanel>
          )}
        </MapView>
      </Map>
      {Platform.OS === 'android' && <View style={{ height: 240, backgroundColor: 'white' }}>{list}</View>}
    </View>
  );
}
```
