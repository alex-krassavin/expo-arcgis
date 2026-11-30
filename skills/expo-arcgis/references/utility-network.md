# Utility network

`<UtilityNetwork>` loads a utility network from a feature service, attaches it to the nearest
`<Map>`, and exposes traces and topology through its ref. Most utility networks are secured: store
a login with `setTokenCredential` (or another credential, see
[authentication.md](authentication.md)) before mounting it.

| Prop (`UtilityNetworkProps`) | Notes |
|---|---|
| `serviceGeodatabaseUrl` | The network's `.../FeatureServer` URL |
| `onLoad` | `(name: string) => void`, once loaded |
| `onLoadError` | `(message: string) => void` |

`UtilityNetworkHandle` (ref):

| Method | Returns |
|---|---|
| `traceFromQuery(tableName, whereClause, traceType)` | `Promise<UtilityTraceResult>`; queries a starting feature, traces, and selects the result on the map |
| `trace(traceType, startingLocations: { networkSource, assetGroup, assetType, globalId }[])` | `Promise<UtilityTraceResult>` |
| `queryNamedTraceConfigurations()` | `Promise<{ name, globalId }[]>` |
| `traceWithConfiguration(configGlobalId, tableName, whereClause)` | `Promise<UtilityTraceResult>` |
| `associations(tableName, whereClause)` | `Promise<{ count, kinds }>` |
| `describeNetwork()` | `{ networkSources: string[] }` (synchronous) |
| `getTerminalConfigurations()` | `{ name, terminals: { name, isUpstream }[] }[]` (synchronous) |
| `getState()` | `Promise<{ hasDirtyAreas, hasErrors, networkTopologyEnabled }>` |
| `validateNetworkTopology(extent)` | `JobRef<{ validated }>`: call `.result()` to run it |

`traceType` is `'connected' | 'subnetwork' | 'upstream' | 'downstream' | 'isolation' | 'loops' |
'shortestPath'`. A `UtilityTraceResult` has `elementCount`, `elements` (`{ objectId, globalId,
networkSource, assetGroup, assetType }[]`), `functionResults` (`{ name, type,
networkAttributeName, result }[]`) and `geometryResult` (`{ polyline, polygon, multipoint }`, each
`Geometry | null`, when the trace configuration returns geometry; draw them with `<Graphic>`).

```tsx
import {
  Graphic,
  GraphicsOverlay,
  Map,
  MapView,
  UtilityNetwork,
  setTokenCredential,
  type Geometry,
  type UtilityNetworkHandle,
} from 'expo-arcgis';
import { useRef, useState } from 'react';
import { Button, Text, View } from 'react-native';

const NAPERVILLE =
  'https://sampleserver7.arcgisonline.com/server/rest/services/UtilityNetwork/NapervilleElectric/FeatureServer';

export function Downstream({ username, password }: { username: string; password: string }) {
  const network = useRef<UtilityNetworkHandle>(null);
  const [ready, setReady] = useState(false);
  const [mounted, setMounted] = useState(false);
  const [path, setPath] = useState<Geometry | null>(null);
  const [status, setStatus] = useState('');

  async function trace() {
    const result = await network.current?.traceFromQuery('Electric Distribution Device', '1=1', 'downstream');
    setStatus(`${result?.elementCount ?? 0} elements`);
    setPath(result?.geometryResult?.polyline ?? null);
  }

  return (
    <View style={{ flex: 1 }}>
      <Map basemap="arcGISStreets" initialViewpoint={{ latitude: 41.7745, longitude: -88.145, scale: 12_000 }}>
        {mounted && (
          <UtilityNetwork
            ref={network}
            serviceGeodatabaseUrl={NAPERVILLE}
            onLoad={(name) => {
              setReady(true);
              setStatus(`Loaded ${name}`);
            }}
            onLoadError={setStatus}
          />
        )}
        <MapView style={{ flex: 1 }}>
          <GraphicsOverlay>
            {path && <Graphic geometry={path} symbol={{ type: 'simple-line', color: '#e63946', width: 4 }} />}
          </GraphicsOverlay>
        </MapView>
      </Map>
      <Text>{status}</Text>
      {!mounted && (
        <Button
          title="Load network"
          onPress={() => {
            setTokenCredential(username, password);
            setMounted(true);
          }}
        />
      )}
      {ready && <Button title="Trace downstream" onPress={trace} />}
    </View>
  );
}
```

The Toolkit's `<UtilityNetworkTrace>` (expo-arcgis-toolkit) is a ready-made trace UI.
