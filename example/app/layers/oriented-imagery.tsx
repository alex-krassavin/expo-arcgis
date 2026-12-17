import { useRef, useState } from 'react';
import { Image } from 'react-native';
import { Map, MapView, OrientedImageryLayer, type OrientedImageryLayerHandle } from 'expo-arcgis';

import { SampleScreen } from '../../src/SampleScreen';

// Esri's public oblique photos of Oakwood Cemetery, Austin (from its .NET Toolkit's sample).
const OAKWOOD_IMAGERY =
  'https://services.arcgis.com/2Pv4ow3pE6NFC9SW/ArcGIS/rest/services/Oakwood_camori_corrected/FeatureServer/0';

/**
 * Oriented imagery (ArcGIS 300.2): tap the map for the photo that shows that place best. The layer
 * draws the photo's footprint, the ground it covers, and the photo shows below the map. Images come
 * unloaded from a search: `ref.load()` fetches the file, then `ref.dataUrl` is set.
 */
export default function OrientedImagerySample() {
  const layer = useRef<OrientedImageryLayerHandle>(null);
  const [photo, setPhoto] = useState<string | null>(null);
  const [status, setStatus] = useState('Tap the cemetery for the photo that shows it best.');
  return (
    <SampleScreen
      status={status}
      controls={
        photo ? (
          <Image
            source={{ uri: photo }}
            style={{ width: 300, height: 200, borderRadius: 12, backgroundColor: 'black' }}
            resizeMode="contain"
          />
        ) : undefined
      }
    >
      <Map basemap="arcGISImagery" initialViewpoint={{ latitude: 30.2772, longitude: -97.7275, scale: 4_000 }}>
        <OrientedImageryLayer ref={layer} url={OAKWOOD_IMAGERY} />
        <MapView
          style={{ flex: 1 }}
          onTap={async ({ nativeEvent }) => {
            const { latitude, longitude } = nativeEvent.mapPoint;
            setStatus('Searching…');
            try {
              const [best] =
                (await layer.current?.searchImages({ x: longitude, y: latitude }, { maxResults: 1 })) ?? [];
              await best?.ref.load();
              setPhoto(best?.ref.dataUrl ?? null);
              setStatus(best ? `${best.attributes.Name ?? 'Photo'} · ${best.type ?? ''}` : 'No photo shows it');
              await layer.current?.setVisibleFootprints(
                best ? [{ image: best.ref, fillColor: '#2563eb40', outlineColor: '#2563eb' }] : []
              );
            } catch (error) {
              setStatus(`Failed: ${(error as Error).message}`);
            }
          }}
        />
      </Map>
    </SampleScreen>
  );
}
