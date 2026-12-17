# Layers

## Contents

- [How layers work](#how-layers-work)
- [Common props](#common-props)
- [`<FeatureLayer>`](#featurelayer)
- [Other layer components](#other-layer-components)
- [Group, in-memory and local-file layers](#group-in-memory-and-local-file-layers)
- [Examples](#examples)

## How layers work

Every layer is a component that adds itself to the nearest `<Map>` or `<Scene>` (or
`<GroupLayer>`) when it mounts and removes itself when it unmounts. Declare layers anywhere in the
model's subtree; they are appended to the operational layers as they mount, so a layer mounted
later draws on top. Layers render nothing themselves.

Prop changes are deep-compared and applied to the native layer, except the construction-only props
noted below, which need a remount (a new `key`).

## Common props

Every layer takes `LayerProps`:

| Prop | Type | Notes |
|---|---|---|
| `opacity` | `number` | 0 to 1. |
| `visible` | `boolean` | Hide without removing. |
| `minScale` | `number` | Hidden when zoomed out beyond this scale; `0` means no limit. |
| `maxScale` | `number` | Hidden when zoomed in beyond this scale; `0` means no limit. |

## `<FeatureLayer>`

Features from a feature service, a portal item, a shapefile, or a table handed out by a
geodatabase. Its ref is a `FeatureLayerHandle` (queries in
[query-and-identify.md](query-and-identify.md), edits in [editing.md](editing.md)).

| Prop (`FeatureLayerProps`) | Type | Notes |
|---|---|---|
| `url` | `string` | Feature service layer URL (`.../FeatureServer/0` or `.../MapServer/0`). |
| `portalItem` | `PortalItem` | Item with its authored renderer and popups. Wins over `url`. Construction-only. |
| `layerId` | `number` | Sublayer of a feature service item, with `portalItem`. |
| `source` | `{ type: 'service', url } \| { type: 'shapefile', path }` | Explicit table source. |
| `layer` | `FeatureLayerHandle` | A table from `ServiceGeodatabaseHandle.getFeatureLayer` or `GeodatabaseHandle.getFeatureLayer`. Construction-only. |
| `renderer` | `Renderer` | Overrides the symbology. See [geometry-and-symbols.md](geometry-and-symbols.md). |
| `dictionaryRenderer` | `{ styleName?, portalItemUrl? }` | Military / emergency dictionary styles (`'mil2525d'`...). Use instead of `renderer`. |
| `labelsEnabled` | `boolean` | Draws the layer's labels. |
| `labels` | `LabelDefinition[]` | Label rules. |
| `featureReduction` | `{ type: 'cluster', renderer?, radius?, minSymbolSize?, maxSymbolSize?, enabled? }` | Clustering. |
| `displayFilter` | `{ whereClause, name? } \| null` | Client-side filter, no new query. |
| `displayFilterEnabled` | `boolean` | Turns the display filter off without losing it (ArcGIS 300.2). Default `true`. |
| `scaleDisplayFilter` | `{ minScale?, maxScale?, whereClause }[] \| null` | A where clause per scale range. |
| `refreshInterval` | `number` | Seconds between automatic refreshes; `0` disables. |
| `sceneProperties` | `SceneProperties` | 3D placement; ignored in a `<MapView>`. |

## Other layer components

All take `LayerProps` plus:

| Component | Props | Ref |
|---|---|---|
| `<TileLayer>` | `url` (tiled map service) | none |
| `<MapImageLayer>` | `url` (dynamic `.../MapServer`) | none |
| `<VectorTileLayer>` | `url` (vector tile service, style or TileJSON); `styleLayers?: Record<id, { visible?, filterExpression? }>` edits the style's layers in one batch (a dropped id goes back to the style's look); `identify` reports its hits in `vectorTileFeatures` | `VectorTileLayerHandle`: `getStyleLayers()` |
| `<WebTiledLayer>` | `urlTemplate` (`{level}`, `{row}`, `{col}`) | |
| `<OpenStreetMapLayer>` | none | |
| `<WmsLayer>` | `url`, `layerNames: string[]` | |
| `<WmtsLayer>` | `url`, `layerId` | |
| `<WfsLayer>` | `url`, `tableName` | |
| `<OgcFeatureLayer>` | `url`, `collectionId` | |
| `<RasterLayer>` | `source: { type: 'imageService', url } \| { type: 'file', path }`, `rasterFunction?` (JSON string, construction-only) | `RasterLayerHandle`: `getPyramidInfo`, `buildPyramids`, `deletePyramids`, `closeRaster` |
| `<KmlLayer>` | `url` (remote `.kml`/`.kmz` or local file) | `KmlLayerHandle`: `getNodes`, `playTour` / `pauseTour` / `resetTour` (iOS only) |
| `<AnnotationLayer>` | `url` | |
| `<DimensionLayer>` | `url` | |
| `<OrientedImageryLayer>` | `url` | `OrientedImageryLayerHandle`: `searchImages(point, { maxResults?, applyHeightFilter? })`, `getImageForFeature(featureRef)`, `getAdjacentImage(imageRef, 'next' \| 'previous')`, `supportsSequentialNavigation()`, `setVisibleFootprints([{ image, fillColor?, outlineColor?, view?, imageCoordinates? }])`. Each `OrientedImage` has `type`, `dataUrl`, `geometry`, `attributes` and `ref` (`load()`, `dataUrl`, `imageToLocation`, `locationToImage`). Images come unloaded: `await image.ref.load()`, then `image.ref.dataUrl` is the photo. |
| `<SubtypeFeatureLayer>` | `url` | |
| `<DynamicEntityLayer>` | stream service or custom feed | see [real-time-and-location.md](real-time-and-location.md) |
| `<SceneLayer>`, `<IntegratedMeshLayer>`, `<PointCloudLayer>`, `<Ogc3DTilesLayer>`, `<BuildingSceneLayer>`, `<GaussianSplatLayer>` | 3D layers | see [3d-and-analysis.md](3d-and-analysis.md) |

## Group, in-memory and local-file layers

- `<GroupLayer>` takes `LayerProps` and children. Layers inside join the group, which shows,
  hides and fades as one. Groups nest. It takes no ref.
- `<FeatureCollectionLayer fields features renderer?>` builds an in-memory layer from a schema
  (`{ name, type: 'text' | 'int16' | 'integer' | 'long' | 'double' | 'date', alias?, length? }`)
  and features (`{ attributes?, geometry? }`). `fields` and `features` are construction-only;
  `renderer`, `opacity` and `visible` update.
- `<GeoPackageLayer path tableName?>` opens a local `.gpkg` and shows one table (the first when
  `tableName` is omitted). Both props are construction-only.
- A shapefile is a `<FeatureLayer source={{ type: 'shapefile', path }} />`.

## Examples

```tsx
import { FeatureLayer, GroupLayer, Map, MapImageLayer, MapView, WmsLayer, type Renderer } from 'expo-arcgis';

const CITIES = 'https://sampleserver6.arcgisonline.com/arcgis/rest/services/SampleWorldCities/MapServer/0';
const USA = 'https://sampleserver6.arcgisonline.com/arcgis/rest/services/USA/MapServer';

const BY_POPULATION: Renderer = {
  type: 'class-breaks',
  field: 'POP',
  classBreaks: [
    { min: 0, max: 1_000_000, symbol: { type: 'simple-marker', color: '#2c7fb8', size: 6 }, label: '< 1M' },
    { min: 1_000_000, max: 50_000_000, symbol: { type: 'simple-marker', color: '#f03b20', size: 14 }, label: '1M+' },
  ],
};

export function Layers({ showWms, onlyMegacities }: { showWms: boolean; onlyMegacities: boolean }) {
  return (
    <Map basemap="arcGISLightGray" initialViewpoint={{ latitude: 39, longitude: -98, scale: 50_000_000 }}>
      <GroupLayer opacity={0.85}>
        <MapImageLayer url={USA} />
      </GroupLayer>
      <FeatureLayer
        url={CITIES}
        renderer={BY_POPULATION}
        displayFilter={onlyMegacities ? { whereClause: 'POP > 5000000' } : null}
        labelsEnabled
        labels={[{ expression: '[CITY_NAME]', symbol: { type: 'text', text: '', color: '#111111', size: 10 } }]}
      />
      {showWms && <WmsLayer url="https://ows.terrestris.de/osm/service" layerNames={['OSM-WMS']} opacity={0.6} />}
      <MapView style={{ flex: 1 }} />
    </Map>
  );
}
```

```tsx
import { FeatureCollectionLayer, FeatureLayer, KmlLayer, Map, MapView, type KmlLayerHandle } from 'expo-arcgis';
import { useRef } from 'react';

export function MoreLayers({ shapefilePath }: { shapefilePath: string }) {
  const kml = useRef<KmlLayerHandle>(null);
  return (
    <Map basemap="arcGISTopographic">
      <FeatureLayer source={{ type: 'shapefile', path: shapefilePath }} />
      <FeatureLayer portalItem={{ itemId: 'YOUR_FEATURE_LAYER_ITEM_ID' }} />
      <FeatureCollectionLayer
        fields={[
          { name: 'name', type: 'text' },
          { name: 'magnitude', type: 'double' },
        ]}
        features={[{ attributes: { name: 'A', magnitude: 4.1 }, geometry: { type: 'point', x: -118.2, y: 34.05 } }]}
        renderer={{ type: 'simple', symbol: { type: 'simple-marker', color: '#e63946', size: 12 } }}
      />
      <KmlLayer ref={kml} url="https://earthquake.usgs.gov/earthquakes/feed/v1.0/summary/2.5_week.kml" />
      <MapView
        style={{ flex: 1 }}
        onMapLoaded={async () => {
          const nodes = (await kml.current?.getNodes()) ?? [];
          console.log(nodes.map((n) => `${n.type}: ${n.name}`));
        }}
      />
    </Map>
  );
}
```

A raster function is a JSON string, applied when the layer is created:

```tsx
import { Map, MapView, RasterLayer } from 'expo-arcgis';

const ELEVATION = 'https://elevation3d.arcgis.com/arcgis/rest/services/WorldElevation3D/Terrain3D/ImageServer';
const HILLSHADE = JSON.stringify({
  rasterFunction: 'Hillshade',
  rasterFunctionArguments: { Azimuth: 315, Altitude: 45, ZFactor: 1 },
  outputPixelType: 'U8',
});

export function Hillshade() {
  return (
    <Map basemap="arcGISDarkGray" initialViewpoint={{ latitude: 46.8, longitude: 8.2, scale: 1_500_000 }}>
      <RasterLayer source={{ type: 'imageService', url: ELEVATION }} rasterFunction={HILLSHADE} />
      <MapView style={{ flex: 1 }} />
    </Map>
  );
}
```
