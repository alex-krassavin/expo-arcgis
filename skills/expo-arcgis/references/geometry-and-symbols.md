# Geometry, symbols and renderers

## Contents

- [Geometries](#geometries)
- [Graphics](#graphics)
- [Symbols](#symbols)
- [Renderers and visual variables](#renderers-and-visual-variables)
- [Labels and clustering](#labels-and-clustering)
- [`geometryEngine`](#geometryengine)
- [`coordinateFormatter`](#coordinateformatter)

## Geometries

`Geometry` is a plain object discriminated by `type`. `x` is longitude and `y` latitude in the
default spatial reference, WGS84 (`spatialReference: 4326`); pass another WKID number (`3857` is
Web Mercator) for projected coordinates.

| `type` | Shape |
|---|---|
| `'point'` | `{ x, y, z?, spatialReference? }` |
| `'multipoint'` | `{ points: Point[], spatialReference? }` |
| `'polyline'` | `{ points?: Point[] }` for one path, or `{ parts?: Point[][] }` for several |
| `'polygon'` | `{ points?: Point[] }` for one ring (auto-closed), or `{ parts?: Point[][] }` |
| `'envelope'` | `{ xMin, yMin, xMax, yMax, spatialReference? }` |

`Point` (no `type`) is the vertex shape used inside `points` / `parts`. `PointGeometry` is
`{ type: 'point' } & Point`, required where an API wants a point (geocoding, routing, analysis).
Results from the SDK (buffers, unions, query results) come back with `parts`.

`Viewpoint`, `Camera.position`... use their own shapes: see
[maps-and-views.md](maps-and-views.md) and [3d-and-analysis.md](3d-and-analysis.md).

## Graphics

`<GraphicsOverlay>` (inside the view) holds `<Graphic geometry symbol?>` children. An overlay's
`renderer` symbolizes graphics without their own `symbol`; pass it a stable (hoisted or memoized)
object, because the overlay compares it by identity. `sceneProperties` places the overlay's
graphics in 3D. A view can hold several overlays; each one's ref is a `GraphicsOverlayRef`
(Toolkit components such as `<Search resultsOverlay>` draw into it).

A `<Graphic>`'s ref is a `GraphicRef`, used by callouts, GeoElement analyses and the orbit camera.
Changing `geometry` or `symbol` updates the same native graphic (the ref stays valid), so animate a
moving object by updating its `geometry` from state.

## Symbols

`Symbol` is a union discriminated by `type`. Colors are hex strings, `'#RRGGBB'` or
`'#RRGGBBAA'` (alpha last). Sizes and widths are in points.

| `type` | Fields | For |
|---|---|---|
| `'simple-marker'` | `style?: 'circle' \| 'cross' \| 'diamond' \| 'square' \| 'triangle' \| 'x'`, `color?`, `size?`, `outline?: Stroke` | points |
| `'simple-line'` | `style?: 'solid' \| 'dash' \| 'dot' \| 'dash-dot' \| 'dash-dot-dot' \| 'none'`, `color?`, `width?` | polylines, outlines |
| `'simple-fill'` | `style?: 'solid' \| 'none' \| 'horizontal' \| 'vertical' \| 'cross' \| 'diagonal-cross' \| 'forward-diagonal' \| 'backward-diagonal'`, `color?`, `outline?` | polygons |
| `'picture-marker'` | `url`, `width?`, `height?` | points |
| `'picture-fill'` | `url`, `width?`, `height?`, `outline?` | polygons |
| `'text'` | `text`, `color?`, `size?`, `haloColor?`, `haloWidth?`, `fontFamily?`, `horizontalAlignment?`, `verticalAlignment?` | points, labels |
| `'composite'` | `symbols: Symbol[]` (first is the bottom) | stacking |
| `'multilayer-point'` | `symbolLayers: ({ type: 'picture-marker', url, size?, width?, height?, offsetX?, offsetY? } \| { type: 'vector-marker', geometry, size?, fillColor?, outlineColor?, outlineWidth? })[]` | rich point icons |
| `'simple-marker-scene'` | `style?: 'cone' \| 'cube' \| 'cylinder' \| 'diamond' \| 'sphere' \| 'tetrahedron'`, `color?`, `width?`, `height?`, `depth?`, `anchor?` | 3D only |
| `'model-scene'` | `url`, `scale?`, `sizeUnits?: 'dips' \| 'meters'`, `heading?`, `pitch?`, `roll?`, `anchor?` | 3D only |
| `'distance-composite-scene'` | `ranges: { symbol, minDistance?, maxDistance? }[]` | 3D only |

`Stroke` is `{ style?, color?, width? }`.

```tsx
import { Graphic, GraphicsOverlay, Map, MapView, type Symbol } from 'expo-arcgis';

const RING: Symbol = {
  type: 'composite',
  symbols: [
    { type: 'simple-marker', color: '#ffffff', size: 18 },
    { type: 'simple-marker', color: '#e63946', size: 10 },
  ],
};

export function Shapes() {
  return (
    <Map basemap="arcGISTopographic" initialViewpoint={{ latitude: 34.0, longitude: -118.81, scale: 60_000 }}>
      <MapView style={{ flex: 1 }}>
        <GraphicsOverlay>
          <Graphic geometry={{ type: 'point', x: -118.806, y: 34.0 }} symbol={RING} />
          <Graphic
            geometry={{ type: 'polyline', points: [{ x: -118.821, y: 34.013 }, { x: -118.799, y: 34.004 }] }}
            symbol={{ type: 'simple-line', style: 'dash', color: '#0000ff', width: 3 }}
          />
          <Graphic
            geometry={{
              type: 'polygon',
              points: [{ x: -118.818, y: 34.002 }, { x: -118.808, y: 34.003 }, { x: -118.805, y: 33.996 }],
            }}
            symbol={{ type: 'simple-fill', color: '#ffa50080', outline: { color: '#0000ff', width: 2 } }}
          />
          <Graphic
            geometry={{ type: 'point', x: -118.81, y: 33.99 }}
            symbol={{ type: 'text', text: 'Trailhead', color: '#111111', size: 14, haloColor: '#ffffff', haloWidth: 2 }}
          />
        </GraphicsOverlay>
      </MapView>
    </Map>
  );
}
```

## Renderers and visual variables

`Renderer` is used by `<FeatureLayer renderer>`, `<FeatureCollectionLayer renderer>`,
`<GraphicsOverlay renderer>` and cluster renderers.

| `type` | Fields |
|---|---|
| `'simple'` | `symbol`, `visualVariables?` |
| `'unique-value'` | `fields: string[]`, `uniqueValues: { values, symbol, label? }[]`, `defaultSymbol?`, `defaultLabel?`, `visualVariables?` |
| `'class-breaks'` | `field`, `classBreaks: { min, max, symbol, label? }[]` (`min < value <= max`), `defaultSymbol?`, `defaultLabel?`, `visualVariables?` |

Visual variables read one `field` or Arcade `valueExpression` each:

| `type` | Fields |
|---|---|
| `'size'` | `minDataValue?`, `maxDataValue?`, `minSize?`, `maxSize?`, or `stops?: { value, size }[]` |
| `'color'` | `stops: { value, color }[]` |
| `'rotation'` | `rotationType?: 'geographic' \| 'arithmetic'` |
| `'opacity'` | `stops: { value, opacity }[]` |

```ts
import type { Renderer } from 'expo-arcgis';

export const BY_TYPE: Renderer = {
  type: 'unique-value',
  fields: ['TYPE'],
  uniqueValues: [
    { values: ['school'], symbol: { type: 'simple-marker', color: '#1d4ed8', size: 10 }, label: 'School' },
    { values: ['hospital'], symbol: { type: 'simple-marker', style: 'cross', color: '#dc2626', size: 12 }, label: 'Hospital' },
  ],
  defaultSymbol: { type: 'simple-marker', color: '#9ca3af', size: 6 },
};

export const SIZED_BY_POPULATION: Renderer = {
  type: 'simple',
  symbol: { type: 'simple-marker', color: '#f97316' },
  visualVariables: [
    { type: 'size', field: 'POP', minDataValue: 100_000, maxDataValue: 10_000_000, minSize: 4, maxSize: 30 },
    { type: 'color', field: 'POP', stops: [{ value: 100_000, color: '#fde68a' }, { value: 10_000_000, color: '#b91c1c' }] },
  ],
};
```

Point clouds have their own renderer and filter types: see
[3d-and-analysis.md](3d-and-analysis.md).

## Labels and clustering

`<FeatureLayer labelsEnabled labels={LabelDefinition[]}>`. A `LabelDefinition` is
`{ expression, useArcade?, symbol?: TextSymbol, whereClause? }`. The expression is a simple field
expression (`'[NAME]'`) unless `useArcade` is set (`'$feature.NAME'`). The label text comes from the
expression, but `TextSymbol` still requires `text`: pass `''`.

`<FeatureLayer featureReduction={{ type: 'cluster', radius: 60 }}>` clusters dense points;
`renderer`, `minSymbolSize`, `maxSymbolSize` and `enabled` are optional.

```ts
import type { FeatureReduction, LabelDefinition } from 'expo-arcgis';

export const LABELS: LabelDefinition[] = [
  {
    expression: '$feature.CITY_NAME',
    useArcade: true,
    whereClause: 'POP > 1000000',
    symbol: { type: 'text', text: '', color: '#ffffff', size: 11, haloColor: '#000000', haloWidth: 1.5 },
  },
];

export const CLUSTERS: FeatureReduction = { type: 'cluster', radius: 60, maxSymbolSize: 40 };
```

## `geometryEngine`

Synchronous spatial operations on `Geometry` values. Every result is a plain `Geometry` you can
pass straight to `<Graphic geometry>`, a query's `geometry` or another operation (check for
`null` first). Planar functions (`buffer`, `area`,
`length`, `distance`) work in the geometry's own units, which are degrees for WGS84: use the
`geodesic*` functions for meters on WGS84 data.

| Function | Returns |
|---|---|
| `geodesicBuffer(geometry, distance, unit?, curveType?, maxDeviation?)` | `Geometry \| null` |
| `buffer(geometry, distance)` | `Geometry \| null` (planar, two arguments only) |
| `geodesicArea(geometry, unit?, curveType?)` / `area(geometry)` | `number` (planar area is negative for a clockwise ring) |
| `geodesicLength(geometry, unit?, curveType?)` / `length(geometry)` | `number` |
| `geodesicDistance(a: PointGeometry, b: PointGeometry, unit?, curveType?)` | `{ distance, azimuth1, azimuth2 } \| null` |
| `distance(a, b)` | `number \| null` (planar) |
| `project(geometry, wkid)` | `Geometry \| null` |
| `union(geometries[])`, `intersect(a, b)`, `difference(a, b)`, `symmetricDifference(a, b)` | `Geometry \| null` |
| `clip(geometry, envelope)`, `convexHull(g)`, `boundary(g)`, `simplify(g)`, `labelPoint(polygon)` | `Geometry \| null` |
| `cut(geometry, cutter)`, `intersections(a, b)`, `autoComplete(polygons, boundaries)` | `Geometry[]` |
| `densify(g, maxSegmentLength)`, `generalize(g, maxDeviation, removeDegenerateParts?)`, `offset(g, distance, offsetType?, bevelRatio?, flattenError?)` | `Geometry \| null` |
| `reshape(g, reshaper)`, `extend(polyline, extender)`, `normalizeCentralMeridian(g)`, `combineExtents(a, b)` | `Geometry \| null` |
| `move(g, dx, dy)`, `rotate(g, angle, origin?)`, `scale(g, fx, fy, origin?)` | `Geometry \| null` |
| `contains`, `crosses`, `disjoint`, `equals`, `intersects`, `overlaps`, `touches`, `within` (`a, b`); `relate(a, b, de9im)`; `isSimple(g)` | `boolean` |
| `nearestCoordinate(g, point)`, `nearestVertex(g, point)` | `{ coordinate, distance } \| null` |
| `ellipseGeodesic(params)`, `sectorGeodesic(params)` | `Geometry \| null` |
| `withZ(g, z)`, `withM(g, m)`, `withZAndM(g, z, m)` | `Geometry \| null` |

Units: `LinearUnit` is `'meters' | 'kilometers' | 'feet' | 'miles' | 'nauticalMiles' | 'yards'`;
`AreaUnit` is `'squareMeters' | 'squareKilometers' | 'squareFeet' | 'squareMiles' | 'acres' | 'hectares'`;
`GeodeticCurveType` is `'geodesic' | 'loxodrome' | 'greatElliptic' | 'normalSection' | 'shapePreserving'`.

```ts
import { geometryEngine, type PointGeometry } from 'expo-arcgis';

const office: PointGeometry = { type: 'point', x: -117.195, y: 34.056 };
const store: PointGeometry = { type: 'point', x: -117.18, y: 34.06 };

export function analyze() {
  const zone = geometryEngine.geodesicBuffer(office, 500, 'meters');
  const km2 = zone ? Math.abs(geometryEngine.geodesicArea(zone, 'squareKilometers')) : 0;
  const trip = geometryEngine.geodesicDistance(office, store, 'kilometers');
  const inside = zone ? geometryEngine.contains(zone, store) : false;
  const webMercator = geometryEngine.project(office, 3857);
  const ellipse = geometryEngine.ellipseGeodesic({
    center: office,
    semiAxis1Length: 2,
    semiAxis2Length: 1,
    axisDirection: 45,
    linearUnit: 'kilometers',
  });
  return { zone, km2, distanceKm: trip?.distance, inside, webMercator, ellipse };
}
```

## `coordinateFormatter`

Converts `PointGeometry` to and from notation strings. Every function is synchronous; `to*`
return `string | null`, `from*` return `PointGeometry | null` in `spatialReference` (default
`4326`).

| Function | Notes |
|---|---|
| `toLatitudeLongitude(point, format?, decimalPlaces = 6)` | `format`: `'decimalDegrees' \| 'degreesDecimalMinutes' \| 'degreesMinutesSeconds'` |
| `fromLatitudeLongitude(text, spatialReference = 4326)` | |
| `toMgrs(point, mode?, precision = 5, addSpaces = true)` / `fromMgrs(text, spatialReference?, mode?)` | |
| `toUsng(point, precision = 5, addSpaces = true)` / `fromUsng(text, spatialReference?)` | |
| `toUtm(point, mode?, addSpaces = true)` / `fromUtm(text, spatialReference?, mode?)` | `mode`: `'latitudeBandIndicators' \| 'northSouthIndicators'` |

```ts
import { coordinateFormatter } from 'expo-arcgis';

export function formats(latitude: number, longitude: number) {
  const point = { type: 'point' as const, x: longitude, y: latitude };
  return {
    dms: coordinateFormatter.toLatitudeLongitude(point, 'degreesMinutesSeconds', 1),
    mgrs: coordinateFormatter.toMgrs(point),
    utm: coordinateFormatter.toUtm(point, 'northSouthIndicators'),
    parsed: coordinateFormatter.fromLatitudeLongitude('34.056N 117.195W'),
  };
}
```
