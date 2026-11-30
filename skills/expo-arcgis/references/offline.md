# Offline

## Contents

- [Jobs](#jobs)
- [The `offline` namespace](#the-offline-namespace)
- [Take a web map offline and show it](#take-a-web-map-offline-and-show-it)
- [Geodatabases and tile packages](#geodatabases-and-tile-packages)

Services must be offline-enabled (sync for feature services, export tiles for tile services).
On Android 13+, request the notification permission at runtime to see a download's progress
notification (`PermissionsAndroid.request(PermissionsAndroid.PERMISSIONS.POST_NOTIFICATIONS)` from
`react-native`). The Toolkit's `<OfflineMapAreas>` is a ready-made UI for map areas.

## Jobs

Downloads and syncs return `Promise<JobRef<R>>`. The call resolves once the job is created; the
job runs when you await `result()`.

| `JobRef<R>` | |
|---|---|
| `result()` | `Promise<R>`: runs the job to completion; rejects on failure and on cancel alike (set your own flag before calling `cancel()` to tell them apart) |
| `addListener('onProgress', ({ progress }) => ...)` | progress 0 to 100; returns a subscription with `remove()` |
| `cancel()` | `Promise<void>` |

## The `offline` namespace

| Function | Job result |
|---|---|
| `generateOfflineMap(portalItemId, areaOfInterest, downloadName, overrides?)` | `{ path }`: a mobile map package directory |
| `preplannedMapAreas(portalItemId)` | (not a job) `Promise<{ title, index }[]>` |
| `downloadPreplannedOfflineMap(portalItemId, areaIndex, downloadName)` | `{ path }` |
| `syncOfflineMap(mobileMapPackagePath)` | `{ synced }` |
| `generateGeodatabase(featureServiceUrl, extent, downloadName)` | `{ path, tableCount }` |
| `syncGeodatabase(geodatabasePath, featureServiceUrl)` | `{ synced }` |
| `exportTileCache(tileServiceUrl, areaOfInterest, downloadName)` | `{ path }` (`.tpkx`) |
| `exportVectorTiles(vectorTileServiceUrl, areaOfInterest, downloadName)` | `{ path }` (`.vtpk`) |
| `estimateTileCacheSize({ serviceUrl, area, minScale?, maxScale? })` | (not a job) `Promise<{ fileSizeBytes, tileCount }>` |
| `openGeodatabase(path)` | (not a job) `Promise<GeodatabaseHandle>`, see [editing.md](editing.md) |

`downloadName` is a folder name in the app's documents directory, and **an existing folder of that
name is deleted before the download starts**. Use a distinct name for each download you keep, and
never the name of the package currently on screen.

`areaOfInterest` / `extent` / `area` is an `envelope` or `polygon` geometry. `overrides`
(`OfflineMapParameterOverrides`) narrows the download: `minScale` / `maxScale` trim the tile
levels, and `referenceBasemapFilename` with `referenceBasemapDirectory` use a basemap file already
on the device instead of downloading one.

Show a downloaded package with `<Map mobileMapPackagePath={path}>`, a mobile scene package with
`<Scene mobileScenePackagePath={path}>`.

## Take a web map offline and show it

```tsx
import { Map, MapView, offline, type Geometry, type JobRef, type OfflineMapResult } from 'expo-arcgis';
import { useState } from 'react';
import { Button, Text, View } from 'react-native';

const WEB_MAP = 'acc027394bc84c2fb04d1ed317aac674'; // an offline-enabled Esri sample web map
const AREA: Geometry = { type: 'envelope', xMin: -88.1526, yMin: 41.7694, xMax: -88.1387, yMax: 41.7799 };

export function OfflineMap() {
  const [path, setPath] = useState<string | null>(null);
  const [job, setJob] = useState<JobRef<OfflineMapResult> | null>(null);
  const [status, setStatus] = useState('');

  async function download() {
    const created = await offline.generateOfflineMap(WEB_MAP, AREA, 'naperville', { maxScale: 5_000 });
    setJob(created);
    const sub = created.addListener('onProgress', ({ progress }) => setStatus(`${progress}%`));
    try {
      const result = await created.result();
      setPath(result.path);
      setStatus('Offline');
    } catch (e) {
      setStatus(`Failed or cancelled: ${String(e)}`);
    } finally {
      sub.remove();
      setJob(null);
    }
  }

  return (
    <View style={{ flex: 1 }}>
      {path ? (
        <Map key="offline" mobileMapPackagePath={path}>
          <MapView style={{ flex: 1 }} />
        </Map>
      ) : (
        <Map key="online" portalItem={{ itemId: WEB_MAP }}>
          <MapView style={{ flex: 1 }} />
        </Map>
      )}
      <Text>{status}</Text>
      {!path && !job && <Button title="Take offline" onPress={download} />}
      {job && <Button title="Cancel" onPress={() => job.cancel()} />}
    </View>
  );
}
```

Keep the returned `path` (for example in AsyncStorage) to reopen the package on the next launch,
and call `offline.syncOfflineMap(path)` to push local edits and pull updates.

## Geodatabases and tile packages

```ts
import { offline, type Geometry } from 'expo-arcgis';

export async function downloadData(featureServiceUrl: string, tileServiceUrl: string, area: Geometry) {
  const estimate = await offline.estimateTileCacheSize({ serviceUrl: tileServiceUrl, area });
  console.log(`${(estimate.fileSizeBytes / 1e6).toFixed(1)} MB, ${estimate.tileCount} tiles`);

  const tiles = await (await offline.exportTileCache(tileServiceUrl, area, 'basemap')).result();
  const gdb = await (await offline.generateGeodatabase(featureServiceUrl, area, 'data')).result();
  return { tilePackage: tiles.path, geodatabase: gdb.path, tables: gdb.tableCount };
}
```

Open the geodatabase with `offline.openGeodatabase(gdb.path)` to display and edit its tables
(`<FeatureLayer layer={handle.getFeatureLayer(name)} />`), then sync it back with
`offline.syncGeodatabase(gdb.path, featureServiceUrl)`.
