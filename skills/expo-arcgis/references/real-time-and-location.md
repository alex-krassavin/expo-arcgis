# Real-time data and device location

## Contents

- [`<DynamicEntityLayer>`](#dynamicentitylayer)
- [Your own feed](#your-own-feed)
- [Device location](#device-location)
- [Navigation with a route tracker](#navigation-with-a-route-tracker)

## `<DynamicEntityLayer>`

Moving entities (vehicles, aircraft, sensors) from an ArcGIS stream service, or from your own
feed. It is a layer: put it in the `<Map>` or `<Scene>`.

| Prop (`DynamicEntityLayerProps`) | Notes |
|---|---|
| `streamServiceUrl` | `.../StreamServer` |
| `customSource` | `{ entityIdField, fields: { name, type? }[] }`, fed through the ref's `pushObservation` |
| `trackDisplay` | `{ maximumObservations?, showsPreviousObservations? }` |
| `filter` | `{ whereClause?, geometry? }`, applied by the stream service |
| `purgeOptions` | `{ maximumObservations?, maximumDuration? }` (seconds) |
| `sceneProperties` | 3D placement |
| `onConnectionStatusChange` | `(status: 'disconnected' \| 'connecting' \| 'connected' \| 'failed') => void` |
| `onDynamicEntityChange` | `({ nativeEvent }) => void`, `nativeEvent: { changeType: 'received' \| 'purged', entityId, attributes, geometry? }`, once per entity arrival or purge |

Plus `opacity`, `visible`, `minScale`, `maxScale`. The ref is a `DynamicEntityLayerHandle`:
`queryDynamicEntities()` (`Promise<{ count, entities: { attributes, geometry }[] }>`),
`queryObservations(entityId: string, max?)` (an entity's recent track, newest first) and
`pushObservation(attributes, geometry)`.

```tsx
import { DynamicEntityLayer, Map, MapView, type DynamicEntityLayerHandle } from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Button, Text, View } from 'react-native';

const STREAM = 'https://realtimegis2016.esri.com:6443/arcgis/rest/services/SandyRTGIS/StreamServer';

export function LiveVehicles() {
  const layer = useRef<DynamicEntityLayerHandle>(null);
  const [status, setStatus] = useState('connecting');
  const [last, setLast] = useState<number | null>(null);

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISDarkGray" initialViewpoint={{ latitude: 40.7, longitude: -74, scale: 4_000_000 }}>
        <DynamicEntityLayer
          ref={layer}
          streamServiceUrl={STREAM}
          trackDisplay={{ maximumObservations: 5, showsPreviousObservations: true }}
          purgeOptions={{ maximumDuration: 600 }}
          onConnectionStatusChange={setStatus}
          onDynamicEntityChange={({ nativeEvent }) => setLast(nativeEvent.entityId)}
        />
        <MapView style={{ flex: 1 }} />
      </Map>
      <Text>
        {status}, last update from #{last ?? '-'}
      </Text>
      <Button
        title="Count"
        onPress={async () => setStatus(`${(await layer.current?.queryDynamicEntities())?.count ?? 0} entities`)}
      />
    </View>
  );
}
```

`onDynamicEntityChange` can fire often on a busy stream: keep its handler cheap (a ref counter, a
throttled state update).

## Your own feed

```tsx
import { DynamicEntityLayer, Map, MapView, type DynamicEntityLayerHandle } from 'expo-arcgis';
import { useEffect, useRef } from 'react';

export function OwnFeed({ socketUrl }: { socketUrl: string }) {
  const layer = useRef<DynamicEntityLayerHandle>(null);
  useEffect(() => {
    const socket = new WebSocket(socketUrl);
    socket.onmessage = (event) => {
      const { id, name, lon, lat } = JSON.parse(String(event.data));
      layer.current?.pushObservation({ id, name }, { type: 'point', x: lon, y: lat });
    };
    return () => socket.close();
  }, [socketUrl]);

  return (
    <Map basemap="arcGISStreets">
      <DynamicEntityLayer
        ref={layer}
        customSource={{
          entityIdField: 'id',
          fields: [
            { name: 'id', type: 'int32' },
            { name: 'name', type: 'text' },
          ],
        }}
        trackDisplay={{ maximumObservations: 10, showsPreviousObservations: true }}
      />
      <MapView style={{ flex: 1 }} />
    </Map>
  );
}
```

## Device location

`<MapView locationDisplay>` turns the location display on; removing the prop turns it off.

| `LocationDisplay` | Notes |
|---|---|
| `source` | `'system'` (device GPS, the default) or `{ type: 'simulated', route: Geometry, speed? }` (drives along a polyline, for testing) |
| `autoPanMode` | `'off'`, `'recenter'` (default), `'navigation'`, `'compassNavigation'` |
| `showLocation` | default `true` |
| `wanderExtentFactor` | how far the symbol may move before the view re-pans |

`onLocationChange` gets `{ nativeEvent: { position: { latitude, longitude, z? }, horizontalAccuracy,
verticalAccuracy, course, speed, timestamp } }`.

For the `'system'` source, declare the permission with the config plugin's
`locationWhenInUseUsageDescription` (see [setup.md](setup.md#config-plugin-options)) and request it
at runtime (for example with expo-location) before setting the prop. The simulated source needs
no permission.

```tsx
import { Map, MapView, type LocationDisplay } from 'expo-arcgis';
import { useState } from 'react';
import { Text, View } from 'react-native';

const TEST_DRIVE: LocationDisplay = {
  source: {
    type: 'simulated',
    route: { type: 'polyline', points: [{ x: -118.805, y: 34.0 }, { x: -118.795, y: 34.01 }, { x: -118.79, y: 34.012 }] },
  },
  autoPanMode: 'navigation',
};

export function FollowMe({ useGps }: { useGps: boolean }) {
  const [fix, setFix] = useState('');
  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISTopographic" initialViewpoint={{ latitude: 34.006, longitude: -118.8, scale: 40_000 }}>
        <MapView
          style={{ flex: 1 }}
          locationDisplay={useGps ? { source: 'system', autoPanMode: 'recenter' } : TEST_DRIVE}
          onLocationChange={({ nativeEvent }) =>
            setFix(`${nativeEvent.position.latitude.toFixed(5)}, ${nativeEvent.position.longitude.toFixed(5)}`)
          }
        />
      </Map>
      <Text>{fix}</Text>
    </View>
  );
}
```

## Navigation with a route tracker

`router.createRouteTracker(stops, params?)` solves a route and returns a `RouteTrackerHandle`.
Feed it each fix from `onLocationChange`:

```tsx
import { Map, MapView, router, type RouteTrackerHandle } from 'expo-arcgis';
import { useEffect, useRef, useState } from 'react';
import { Text, View } from 'react-native';

export function Navigate() {
  const tracker = useRef<RouteTrackerHandle | null>(null);
  const [guidance, setGuidance] = useState('Solving route...');

  useEffect(() => {
    router
      .createRouteTracker([
        { point: { type: 'point', x: -118.4965, y: 34.0195 }, name: 'Start' },
        { point: { type: 'point', x: -118.2437, y: 34.0522 }, name: 'Destination' },
      ])
      .then((t) => (tracker.current = t));
  }, []);

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISNavigation">
        <MapView
          style={{ flex: 1 }}
          locationDisplay={{ source: 'system', autoPanMode: 'navigation' }}
          onLocationChange={async ({ nativeEvent }) => {
            const status = await tracker.current?.trackLocation({
              latitude: nativeEvent.position.latitude,
              longitude: nativeEvent.position.longitude,
              speed: nativeEvent.speed,
              course: nativeEvent.course,
            });
            if (status) setGuidance(`${status.voiceText || status.destinationStatus}, ${Math.round(status.timeRemaining)} min left`);
            if (status?.destinationStatus === 'reached' && status.remainingDestinationCount > 0) {
              await tracker.current?.switchToNextDestination();
            }
          }}
        />
      </Map>
      <Text>{guidance}</Text>
    </View>
  );
}
```
