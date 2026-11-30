# Geocoding, routing and other services

## Contents

- [`geocoder`](#geocoder)
- [Find an address and show it](#find-an-address-and-show-it)
- [`router`](#router)
- [`serviceArea`](#servicearea)
- [`geoprocessor`](#geoprocessor)
- [`portal`](#portal)

All of these are namespaces imported from `expo-arcgis`, callable anywhere (no view or ref). They
run against Esri's World services by default, which need an API key
([setup.md](setup.md#api-key-and-license)). Results are plain objects; draw them with
`<Graphic>` in a `<GraphicsOverlay>`.

## `geocoder`

| Function | Returns |
|---|---|
| `geocode(searchText, params?)` | `Promise<GeocodeResult[]>` |
| `reverseGeocode(point: PointGeometry, params?)` | `Promise<GeocodeResult[]>` |
| `suggest(searchText, params?)` | `Promise<SuggestResult[]>`: `{ label, isCollection, suggestionId }` |
| `geocodeSuggestion(suggestionId, { locatorUrl? }?)` | `Promise<GeocodeResult[]>`, the exact suggested match |

`GeocodeResult` is `{ label, location: PointGeometry | null, score, attributes }` (score 0 to 100).

`GeocodeParameters`: `searchValues` (multi-field: `{ Address, City, Region, Postal, CountryCode }`),
`maxResults`, `resultAttributeNames` (`['*']` for all), `outputSpatialReference`, `countryCode`,
`categories` (`['Coffee shop']`), `preferredSearchLocation`, `locatorUrl` (another service, or a
local `.loc` file for offline geocoding). `ReverseGeocodeParameters`: `maxResults`, `maxDistance`
(meters), `locatorUrl`. `SuggestParameters`: `maxResults`, `categories`,
`preferredSearchLocation`, `locatorUrl`.

A `suggestionId` is valid only until the next `suggest` call.

## Find an address and show it

```tsx
import { Graphic, GraphicsOverlay, Map, MapView, geocoder, type GeocodeResult, type Viewpoint } from 'expo-arcgis';
import { useState } from 'react';
import { Button, Text, TextInput, View } from 'react-native';

const START: Viewpoint = { latitude: 34.05, longitude: -117.19, scale: 500_000 };

export function AddressSearch() {
  const [query, setQuery] = useState('380 New York St, Redlands, CA');
  const [match, setMatch] = useState<GeocodeResult | null>(null);
  const [viewpoint, setViewpoint] = useState<Viewpoint | undefined>(undefined);
  const [message, setMessage] = useState('');

  async function search() {
    try {
      const [best] = await geocoder.geocode(query, { maxResults: 1 });
      if (!best?.location) return setMessage('No match');
      setMatch(best);
      setMessage(`${best.label} (score ${Math.round(best.score)})`);
      setViewpoint({ latitude: best.location.y, longitude: best.location.x, scale: 10_000 });
    } catch (e) {
      setMessage(String(e)); // a missing API key fails here
    }
  }

  return (
    <View style={{ flex: 1 }}>
      <TextInput value={query} onChangeText={setQuery} onSubmitEditing={search} />
      <Button title="Find" onPress={search} />
      <Text>{message}</Text>
      <Map basemap="arcGISNavigation" initialViewpoint={START}>
        <MapView style={{ flex: 1 }} viewpoint={viewpoint}>
          <GraphicsOverlay>
            {match?.location && (
              <Graphic geometry={match.location} symbol={{ type: 'simple-marker', color: '#5856d6', size: 14 }} />
            )}
          </GraphicsOverlay>
        </MapView>
      </Map>
    </View>
  );
}
```

`location.y` is the latitude and `location.x` the longitude (WGS84 by default). For
autocomplete, call `suggest` as the user types and `geocodeSuggestion(s.suggestionId)` when they
pick one. For "what is here", call `reverseGeocode({ type: 'point', x: mapPoint.longitude, y:
mapPoint.latitude })` from `onTap`.

## `router`

| Function | Returns |
|---|---|
| `solveRoute(stops: RouteStop[], params?)` | `Promise<RouteResult>`: `{ routes, messages }` |
| `createRouteTracker(stops, params?)` | `Promise<RouteTrackerHandle>`, for turn-by-turn navigation |

`RouteStop` is `{ point: PointGeometry, name?, curbApproach? }`. `RouteParameters`: `travelMode`
(a name such as `'Driving Time'` or `'Walking Time'`), `returnRoutes`, `returnStops`,
`returnDirections`, `directionsLanguage`, `findBestSequence`, `barriers: PointGeometry[]`,
`routeServiceUrl`. Each `Route` has `geometry` (a polyline), `name`, `totalLength` (meters),
`travelTime` and `totalTime` (minutes) and `directions` (`{ text, length, duration, geometry }[]`).

```tsx
import { Graphic, GraphicsOverlay, Map, MapView, router, type Route } from 'expo-arcgis';
import { useState } from 'react';
import { Button, Text, View } from 'react-native';

export function Directions() {
  const [route, setRoute] = useState<Route | null>(null);

  async function solve() {
    const { routes } = await router.solveRoute(
      [
        { point: { type: 'point', x: -118.4965, y: 34.0195 }, name: 'Santa Monica' },
        { point: { type: 'point', x: -118.2437, y: 34.0522 }, name: 'Downtown LA' },
      ],
      { travelMode: 'Driving Time', returnDirections: true }
    );
    setRoute(routes[0] ?? null);
  }

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISNavigation" initialViewpoint={{ latitude: 34.04, longitude: -118.37, scale: 600_000 }}>
        <MapView style={{ flex: 1 }}>
          <GraphicsOverlay>
            {route?.geometry && (
              <Graphic geometry={route.geometry} symbol={{ type: 'simple-line', color: '#5856d6', width: 4 }} />
            )}
          </GraphicsOverlay>
        </MapView>
      </Map>
      <Button title="Route" onPress={solve} />
      {route && (
        <Text>
          {(route.totalLength / 1000).toFixed(1)} km, {Math.round(route.travelTime)} min, first step:{' '}
          {route.directions[0]?.text}
        </Text>
      )}
    </View>
  );
}
```

A `RouteTrackerHandle` has `trackLocation({ latitude, longitude, speed?, course? })`, resolving to
`{ distanceRemaining, timeRemaining, currentManeuverIndex, remainingDestinationCount,
destinationStatus, voiceText }`, and `switchToNextDestination()`. Feed it from
`<MapView onLocationChange>` (see [real-time-and-location.md](real-time-and-location.md)).

## `serviceArea`

`serviceArea.solve({ serviceUrl, facilities: PointGeometry[], cutoffs? })` resolves to
`{ polygons: { geometry, fromCutoff, toCutoff }[] }`. `serviceUrl` is required:

```ts
import { serviceArea } from 'expo-arcgis';

const WORLD_SERVICE_AREAS =
  'https://route-api.arcgis.com/arcgis/rest/services/World/ServiceAreas/NAServer/ServiceArea_World';

export async function driveTimes(longitude: number, latitude: number) {
  const { polygons } = await serviceArea.solve({
    serviceUrl: WORLD_SERVICE_AREAS,
    facilities: [{ type: 'point', x: longitude, y: latitude }],
    cutoffs: [5, 10, 15],
  });
  // Largest first, so smaller rings draw on top.
  return [...polygons].sort((a, b) => b.toCutoff - a.toCutoff);
}
```

## `geoprocessor`

`geoprocessor.execute(serviceUrl, inputs)` resolves to a `JobRef<GeoprocessingResult>`. Inputs
are keyed by parameter name and typed: `{ type: 'string' | 'double' | 'long' | 'boolean' | 'date',
value }`, `{ type: 'linearUnit', value, unit? }`, `{ type: 'features', geometries }`,
`{ type: 'multiValue', values }`, `{ type: 'dataFile', url }` or `{ type: 'dataFile', filePath }`.
Outputs come back in `outputs` keyed by name: scalars as values, features as `Feature[]`, rasters
as `{ type: 'raster', url?, filePath? }`.

```ts
import { geoprocessor, type Feature, type Geometry } from 'expo-arcgis';

const VIEWSHED_GP =
  'https://sampleserver6.arcgisonline.com/arcgis/rest/services/Elevation/ESRI_Elevation_World/GPServer/Viewshed';

export async function visibleArea(longitude: number, latitude: number): Promise<Geometry[]> {
  const job = await geoprocessor.execute(VIEWSHED_GP, {
    Input_Observation_Point: { type: 'features', geometries: [{ type: 'point', x: longitude, y: latitude }] },
    Viewshed_Distance: { type: 'linearUnit', value: 2, unit: 'miles' },
  });
  const progress = job.addListener('onProgress', ({ progress: p }) => console.log(`${p}%`));
  try {
    const { outputs } = await job.result();
    const features = (outputs.Viewshed_Result as Feature[] | undefined) ?? [];
    return features.map((f) => f.geometry).filter((g): g is Geometry => g != null);
  } finally {
    progress.remove();
  }
}
```

## `portal`

Anonymous by default (ArcGIS Online); add a credential first for a secured portal.

| Function | Returns |
|---|---|
| `portal.findItems({ query, max?, portalUrl? })` | `Promise<{ id, title, type, snippet, owner, thumbnailUrl }[]>` |
| `portal.fetchBasemaps({ portalUrl? }?)` | `Promise<{ name, itemId }[]>` |

```ts
import { portal } from 'expo-arcgis';

export async function esriWebMaps() {
  const items = await portal.findItems({ query: 'type:"Web Map" owner:esri', max: 20 });
  return items.map((item) => ({ id: item.id, title: item.title })); // show with <Map portalItem={{ itemId: id }}>
}
```
