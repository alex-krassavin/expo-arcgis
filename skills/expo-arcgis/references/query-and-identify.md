# Query, identify and popups

## Contents

- [Identify what was tapped](#identify-what-was-tapped)
- [Popups](#popups)
- [Query a feature layer](#query-a-feature-layer)
- [Statistics](#statistics)
- [Selection and related features](#selection-and-related-features)

## Identify what was tapped

`<MapView onTap>` gives `nativeEvent.screenPoint` (and `mapPoint`). Pass the screen point to the
view handle's `identify`. `<SceneView>` has the same method on `SceneViewHandle`.

```text
identify(screenPoint: { x: number; y: number }, options?: { tolerance?: number; maxResults?: number }): Promise<IdentifyResult[]>
```

| `IdentifyResult` | |
|---|---|
| `layerName` | the layer the hits belong to |
| `features` | `IdentifiedFeature[]`: `{ attributes, geometry, ref: FeatureRef }` |
| `vectorTileFeatures` | hits on a `<VectorTileLayer>`: `{ id, styleLayerId, styleLayerType, attributes, geometry }` |

One result per layer that has hits. `tolerance` is in points around the tap (default `12`);
`maxResults` is per layer and defaults to `1`, so pass a larger number to get every overlapping
feature. `feature.ref` is the
native feature: give it to `<Callout geoElement>`, to the Toolkit's `<FeatureFormView>`, or call
`await feature.ref.getLayer()` for a `FeatureLayerRef` (the same methods as
`FeatureLayerHandle`) of the layer it belongs to.

```tsx
import { FeatureLayer, Map, MapView, type FeatureLayerHandle, type MapViewHandle } from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Text, View } from 'react-native';

const CITIES = 'https://sampleserver6.arcgisonline.com/arcgis/rest/services/SampleWorldCities/MapServer/0';

export function IdentifyCity() {
  const view = useRef<MapViewHandle>(null);
  const cities = useRef<FeatureLayerHandle>(null);
  const [name, setName] = useState('Tap a city');

  async function onTap(screenPoint: { x: number; y: number }) {
    const results = await view.current?.identify(screenPoint, { tolerance: 12, maxResults: 1 });
    const feature = results?.find((r) => r.features.length > 0)?.features[0];
    if (!feature) {
      cities.current?.clearSelection();
      setName('Nothing here');
      return;
    }
    setName(String(feature.attributes.CITY_NAME ?? 'Unnamed'));
    const objectId = feature.attributes.OBJECTID;
    if (typeof objectId === 'number') await cities.current?.selectFeatures([objectId]);
  }

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISNavigation" initialViewpoint={{ latitude: 40, longitude: -100, scale: 50_000_000 }}>
        <FeatureLayer ref={cities} url={CITIES} />
        <MapView ref={view} style={{ flex: 1 }} onTap={({ nativeEvent }) => onTap(nativeEvent.screenPoint)} />
      </Map>
      <Text>{name}</Text>
    </View>
  );
}
```

Attribute values are typed `unknown`: narrow them (`typeof v === 'number'`, `String(v)`,
`Number(v)`). Field names come from the service, not from expo-arcgis: open the layer URL with
`?f=pjson` to see its `fields` and its `objectIdField` (usually `OBJECTID`), or log
`Object.keys(feature.attributes)`. Graphics are not identified: compare the tap's `mapPoint` with
your own data, or use a `<FeatureCollectionLayer>` instead.

## Popups

`identifyPopups` (same arguments) evaluates the layers' popup definitions:

| `PopupResult` | |
|---|---|
| `title` | the evaluated title |
| `fields` | `{ label, value }[]`, formatted, in the popup's order |
| `media` | `{ title, caption, alternativeText, type, sourceUrl, linkUrl }[]` (images and charts) |
| `ref` | `PopupRef`, for the Toolkit's `<PopupView>` |

Same defaults as `identify` (`tolerance` 12, `maxResults` 1 per layer). A plain `url` feature
layer returns popups too (the library's popups sample uses one); web map layers and
`<FeatureLayer portalItem>` bring the popups authored in the item (custom title, field labels,
media). Layers with popups disabled return nothing.

```ts
import type { MapViewHandle } from 'expo-arcgis';

export async function popupText(view: MapViewHandle, screenPoint: { x: number; y: number }) {
  const [popup] = await view.identifyPopups(screenPoint, { tolerance: 12, maxResults: 1 });
  if (!popup) return null;
  return `${popup.title}\n${popup.fields.map((f) => `${f.label}: ${f.value}`).join('\n')}`;
}
```

## Query a feature layer

`FeatureLayerHandle` (from `<FeatureLayer ref>`):

| Method | Returns |
|---|---|
| `queryFeatures(query?)` | `Promise<Feature[]>`, each `{ attributes, geometry }` |
| `queryFeatureCount(query?)` | `Promise<number>` |
| `queryExtent(query?)` | `Promise<Geometry \| null>` (an envelope) |
| `queryStatistics(query)` | `Promise<StatisticRecord[]>` |
| `queryFeatureTemplates()` | `Promise<{ name, prototypeAttributes }[]>` |
| `queryRelatedFeatures(objectId)` | `Promise<{ relationshipId, features }[]>` |

`QueryParameters` (all optional):

| Field | Type |
|---|---|
| `whereClause` | SQL, e.g. `"POP > 1000000 AND COUNTRY = 'US'"` |
| `geometry`, `spatialRelationship` | a `Geometry` and `'intersects'` (default), `'contains'`, `'crosses'`, `'disjoint'`, `'envelopeIntersects'`, `'equals'`, `'overlaps'`, `'touches'`, `'within'`, `'relate'` |
| `objectIds` | `number[]` |
| `maxFeatures`, `resultOffset` | paging |
| `orderBy` | `{ field, ascending? }[]` |
| `orderByFields` | `['POP DESC', 'NAME ASC']` |
| `returnGeometry` | default `true` |
| `outFields` | `['NAME', 'POP']`; all fields by default |

```ts
import { geometryEngine, type FeatureLayerHandle } from 'expo-arcgis';

export async function biggestCitiesNear(layer: FeatureLayerHandle, latitude: number, longitude: number) {
  const area = geometryEngine.geodesicBuffer({ type: 'point', x: longitude, y: latitude }, 200, 'kilometers');
  if (!area) return [];
  const features = await layer.queryFeatures({
    geometry: area,
    spatialRelationship: 'intersects',
    whereClause: 'POP > 100000',
    orderByFields: ['POP DESC'],
    maxFeatures: 10,
    outFields: ['CITY_NAME', 'POP'],
    returnGeometry: false,
  });
  return features.map((f) => `${String(f.attributes.CITY_NAME)}: ${String(f.attributes.POP)}`);
}
```

A layer built from `portalItem` loads its table on the first query, so the first call can be slower.

## Statistics

```ts
import type { FeatureLayerHandle } from 'expo-arcgis';

export async function populationByCountry(layer: FeatureLayerHandle) {
  const records = await layer.queryStatistics({
    statistics: [
      { field: 'POP', type: 'sum', outName: 'total' },
      { field: 'POP', type: 'max', outName: 'largest' },
    ],
    whereClause: 'POP > 0',
    groupBy: ['CNTRY_NAME'],
    orderBy: [{ field: 'CNTRY_NAME' }],
  });
  return records.map((r) => ({ country: r.group.CNTRY_NAME, total: r.statistics.total }));
}
```

`type` is `'count' | 'sum' | 'min' | 'max' | 'average' | 'standardDeviation' | 'variance'`.

## Selection and related features

- `selectFeatures(objectIds)` highlights features above the layer, replacing the current
  selection; `clearSelection()` clears it. The highlight uses the view's default selection color,
  which expo-arcgis does not expose as a prop. In a scene, prefer this to drawing a marker graphic at
  the feature, which can be hidden behind it.
- `queryRelatedFeatures(objectId)` returns the features related through each relationship.
- `queryAttachments(objectId)` / `fetchAttachment(objectId, attachmentId)` read attachments (see
  [editing.md](editing.md)).
