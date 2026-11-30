# Offline: OfflineMapAreas, jobManager

## Contents

- OfflineMapAreas
- jobManager (iOS)
- Examples

## OfflineMapAreas

The Toolkit's offline map areas, on both platforms. It lists the preplanned map areas of the
nearest `<Map>`'s web map, and lets the user draw areas on demand. It downloads them, keeps them on
the device, and opens one as an offline map, which the app shows in a `<MapView map>`.

Requirements:
- The `<Map>` is a web map (`<Map portalItem={{ itemId }}>`) enabled for offline use. A
  `<Map basemap>` has nothing to take offline.
- It is a panel for the model: place it anywhere inside the `<Map>`, and give it a size.
- The toolkit's config plugin, which adds what it needs by default (don't pass
  `offlineMapAreas: false`):
  - iOS: the background download permissions in Info.plist. Without them it shows nothing.
  - Android: the download permissions. On Android 13+, request `POST_NOTIFICATIONS` at runtime
    for the download progress notifications ([config-plugin.md](config-plugin.md) has the code).

| Prop or ref function | Type | What it does |
|---|---|---|
| `onSelectionChange` | `(offlineMap: MapRef \| null) => void` | Called with the downloaded area the user opened, as a map. Show it with `<MapView map={offlineMap}>`. Called with `null` once the web map is online again. |
| ref: `goOnline()` | `() => Promise<void>` | Goes back to the web map online. Use `useRef<OfflineMapAreasHandle>(null)`. |

`<MapView map>` takes a `MapRef`: with it, the view shows that map instead of the `<Map>`'s web map.
With `null`, it shows the web map again.

## jobManager (iOS)

The Swift Toolkit's shared job manager, for expo-arcgis's long jobs (the `JobRef`s that
`offline.generateOfflineMap`, `offline.downloadPreplannedOfflineMap` and the like return). It isn't
a component: it is an object of functions.

- It keeps the jobs added to it across app launches.
- It gives them background time when the app moves to the background.
- It can check their status in the background on a schedule.

Setup: the toolkit's config plugin with `jobManager: true`. Without it, its functions throw on iOS.
On Android it has no Toolkit counterpart: its functions do nothing, `jobs()` returns `[]`, and it
warns once in development.

| Function | What it does |
|---|---|
| `jobManager.jobs(): Promise<JobRef<unknown>[]>` | The jobs it manages, those kept from earlier launches included. |
| `jobManager.add(job)` | Manages the job until it is removed, and saves the jobs. |
| `jobManager.remove(job)` | Stops managing the job (once it has finished), and saves the jobs. |
| `jobManager.resumeAllPausedJobs()` | Resumes the jobs that paused when the app was suspended or terminated. |
| `jobManager.saveState()` | Saves the jobs now (it also does when the app goes to the background or ends). |
| `jobManager.setBackgroundStatusCheckInterval(seconds \| null)` | Checks the jobs' status in the background about every `seconds`; `null` (the default) stops it. iOS decides when it actually runs. |

After a relaunch, call `jobs()`, then `resumeAllPausedJobs()`, and follow each job with
`job.result()`.

## Examples

Offline map areas below the map, with a way back online:

```tsx
import { useRef, useState } from 'react';
import { Button, View } from 'react-native';
import { Map, MapView, type MapRef } from 'expo-arcgis';
import { OfflineMapAreas, type OfflineMapAreasHandle } from 'expo-arcgis-toolkit';

export default function OfflineAreas() {
  const areas = useRef<OfflineMapAreasHandle>(null);
  const [offlineMap, setOfflineMap] = useState<MapRef | null>(null);
  return (
    <View style={{ flex: 1 }}>
      <Map portalItem={{ itemId: '<offline-enabled web map id>' }}>
        <MapView map={offlineMap} style={{ flex: 1 }} />
        {offlineMap && <Button title="Go online" onPress={() => areas.current?.goOnline()} />}
        <OfflineMapAreas ref={areas} onSelectionChange={setOfflineMap} style={{ height: 320 }} />
      </Map>
    </View>
  );
}
```

A preplanned area downloaded as a managed job, picked up again after a relaunch (iOS):

```tsx
import { useEffect } from 'react';
import { offline, type JobRef } from 'expo-arcgis';
import { jobManager } from 'expo-arcgis-toolkit';

async function follow(job: JobRef<unknown>) {
  try {
    await job.result();
  } finally {
    await jobManager.remove(job);
  }
}

export async function downloadArea(webMapId: string, areaIndex: number) {
  const job = await offline.downloadPreplannedOfflineMap(webMapId, areaIndex, `area-${Date.now()}`);
  await jobManager.add(job);
  await follow(job);
}

export function useManagedJobs() {
  useEffect(() => {
    void (async () => {
      const jobs = await jobManager.jobs();
      await jobManager.resumeAllPausedJobs();
      jobs.forEach((job) => void follow(job));
    })();
  }, []);
}
```
