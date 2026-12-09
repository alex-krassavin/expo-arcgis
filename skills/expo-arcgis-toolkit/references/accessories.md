# Accessories: Compass, Scalebar, OverviewMap, LocationButton, FloorFilter

## Contents

- How accessories work
- Compass
- Scalebar
- OverviewMap (iOS)
- LocationButton (iOS)
- FloorFilter
- Examples

## How accessories work

- Place them **inside** a `<MapView>` or `<SceneView>`, as its children. Outside a view they throw:
  next to the view inside `<Map>`, the error says to move them between `<MapView>` and `</MapView>`.
- The view draws them over the map. They render nothing in React: no `style`, no children, no
  ref. Several can share a view.
- Position them with `alignment`, an `AccessoryAlignment`: `'topLeading'`, `'top'`,
  `'topTrailing'`, `'leading'`, `'center'`, `'trailing'`, `'bottomLeading'`, `'bottom'` or
  `'bottomTrailing'`. Leading and trailing follow the layout direction, so `'topTrailing'` is the
  top right in a left-to-right layout. The view keeps its `contentInsets` clear.
- Each accessory sits at its own `alignment`, so two with the same one overlap. `OverviewMap`
  defaults to the corner of `Compass` (top trailing), and `FloorFilter` to that of `Scalebar`
  (bottom leading): with both of a pair, move one.

## Compass

A map or scene view. It shows the heading while the view is rotated, and turns the view back to
north when tapped (a scene keeps its camera's position, pitch and roll).

| Prop | Type | Default |
|---|---|---|
| `alignment` | `AccessoryAlignment` | `'topTrailing'` |
| `autoHide` | `boolean`: hides it while the view points north | `true` |
| `size` | `number`: width and height | 44 on iOS, 50 on Android |

## Scalebar

A map view only: a `<SceneView>` has no single scale, so there it renders nothing.

| Prop | Type | Default |
|---|---|---|
| `alignment` | `AccessoryAlignment` | `'bottomLeading'` |
| `maxWidth` | `number`, in points (dp on Android) | `175` |
| `style` | `ScalebarStyle`: `'alternatingBar' \| 'bar' \| 'dualUnitLine' \| 'graduatedLine' \| 'line'` | `'alternatingBar'` |
| `units` | `'metric' \| 'imperial'` | the device's measurement system |
| `minScale` | `number`: shows only when zoomed in further than this scale | `0` (always) |
| `useGeodeticCalculations` | `boolean` | `true` |

`style` here is the bar's look (`ScalebarStyle`), not a React Native style.

## OverviewMap (iOS)

A map or scene view: a small map marking the view's visible area (a map) or its center (a scene).
iOS only; on Android it renders nothing.

| Prop | Type | Default |
|---|---|---|
| `alignment` | `AccessoryAlignment` | `'topTrailing'` |
| `scaleFactor` | `number`: its scale is the view's times this | `25` |
| `width` | `number`, in points | `200` |
| `height` | `number`, in points | `132` |

## LocationButton (iOS)

A map view only. A tap starts the map's location display, then cycles through auto-pan modes. It
drives the same location display as the `<MapView>`'s `locationDisplay` prop. iOS only; on Android
it renders nothing. The location permission comes from expo-arcgis's plugin option
`locationWhenInUseUsageDescription`.

| Prop | Type | Default |
|---|---|---|
| `alignment` | `AccessoryAlignment` | `'topLeading'` |
| `autoPanModes` | `LocationDisplayAutoPanMode[]` (from expo-arcgis: `'off' \| 'recenter' \| 'navigation' \| 'compassNavigation'`). A tap cycles through them; a long press lists them. | the Toolkit's modes |
| `allowsHidingLocationDisplay` | `boolean`: whether the long-press menu offers "Hide Location", which stops the location display (Toolkit 300.2) | `true` |

## FloorFilter

A map or scene view whose map or scene has floor-aware data. It browses sites, facilities and
levels, and shows only the selected level's features. It appears once the map or scene has loaded
and has a floor manager; on other data it shows nothing.

| Prop | Type | Default | Platform |
|---|---|---|---|
| `alignment` | `AccessoryAlignment` | `'bottomLeading'` | both |
| `onSelectionChange` | `(selection: FloorFilterSelection) => void` | | both |
| `automaticSelectionMode` | `'always' \| 'alwaysNotClearing' \| 'never'`: whether navigating selects the facility in view | `'always'` | iOS |
| `automaticSingleSiteSelectionDisabled` | `boolean` | `false` | iOS |
| `levelSelectorWidth` | `number`, in points | the Toolkit's | iOS |
| `uiProperties` | `FloorFilterUIProperties` | the Toolkit's | Android |

`FloorFilterSelection` is `{ site?, facility?, level? }`:
- `site` and `facility` are `{ id, name } | null`;
- `level` is `{ id, longName, shortName, verticalOrder }`.

`FloorFilterUIProperties` (Android) fields, each optional:
- colors: `selectedBackgroundColor`, `selectedForegroundColor`, `searchBackgroundColor`,
  `textColor`, `backgroundColor`;
- `maxDisplayLevels`;
- `siteFacilityButtonVisibility` and `closeButtonVisibility`: `'visible' | 'invisible' | 'gone'`;
- `closeButtonPosition`: `'top' | 'bottom'`;
- `buttonSize`: `{ width?, height? }`, in dp.

The Swift Toolkit's floor filter has the system's look, so iOS has no styling props.

## Examples

Compass and scalebar over a map:

```tsx
import { Map, MapView } from 'expo-arcgis';
import { Compass, Scalebar } from 'expo-arcgis-toolkit';

export default function CompassAndScalebar() {
  return (
    <Map basemap="arcGISTopographic" initialViewpoint={{ latitude: 34.027, longitude: -118.805, scale: 72_000 }}>
      <MapView style={{ flex: 1 }}>
        <Compass autoHide={false} />
        <Scalebar units="metric" style="line" maxWidth={200} />
      </MapView>
    </Map>
  );
}
```

Over a scene (`OverviewMap` shows on iOS only):

```tsx
import { Scene, SceneView } from 'expo-arcgis';
import { Compass, OverviewMap } from 'expo-arcgis-toolkit';

export default function SceneAccessories() {
  return (
    <Scene basemap="arcGISImagery">
      <SceneView style={{ flex: 1 }}>
        <Compass autoHide={false} />
        <OverviewMap alignment="bottomTrailing" />
      </SceneView>
    </Scene>
  );
}
```

A location button (iOS) and a floor filter configured for both platforms:

```tsx
import { useState } from 'react';
import { Text, View } from 'react-native';
import { Map, MapView } from 'expo-arcgis';
import { FloorFilter, LocationButton, type FloorFilterSelection } from 'expo-arcgis-toolkit';

export default function Campus() {
  const [selection, setSelection] = useState<FloorFilterSelection | null>(null);
  return (
    <View style={{ flex: 1 }}>
      <Map portalItem={{ itemId: '<floor-aware web map id>' }}>
        <MapView style={{ flex: 1 }}>
          <LocationButton autoPanModes={['recenter', 'compassNavigation']} />
          <FloorFilter
            onSelectionChange={setSelection}
            // iOS
            automaticSelectionMode="alwaysNotClearing"
            // Android
            uiProperties={{ selectedBackgroundColor: '#E2F1FB', maxDisplayLevels: 4 }}
          />
        </MapView>
      </Map>
      <Text>{selection?.level?.longName ?? 'Pick a floor'}</Text>
    </View>
  );
}
```
