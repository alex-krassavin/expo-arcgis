import { useRef, useState } from 'react';
import { Image, StyleSheet, Text, View } from 'react-native';
import {
  Map,
  MapView,
  OrientedImageryLayer,
  type OrientedImage,
  type OrientedImageryLayerHandle,
} from 'expo-arcgis';

// Esri's public oblique photos of Oakwood Cemetery, Austin (from its .NET Toolkit's sample).
const OAKWOOD_IMAGERY =
  'https://services.arcgis.com/2Pv4ow3pE6NFC9SW/ArcGIS/rest/services/Oakwood_camori_corrected/FeatureServer/0';

/**
 * Oriented imagery (ArcGIS 300.2): tap the map for the photo that shows that place best. The layer
 * draws the photo's footprint, the ground it covers, and the photo shows below the map.
 */
export default function OrientedImagerySample() {
  const layer = useRef<OrientedImageryLayerHandle>(null);
  const [image, setImage] = useState<OrientedImage | null>(null);
  const [status, setStatus] = useState('Tap the cemetery');
  return (
    <View style={{ flex: 1 }}>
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
              setImage(best ?? null);
              setStatus(best ? `${best.attributes.Name ?? 'Photo'} · ${best.type ?? ''}` : 'No photo shows it');
              await layer.current?.setVisibleFootprints(
                best ? [{ image: best.ref, fillColor: '#2563eb40', outlineColor: '#2563eb' }] : []
              );
            } catch (error) {
              setStatus(`Failed: ${(error as Error).message}`);
            }
          }}
        >
          <View style={styles.banner} pointerEvents="none">
            <Text style={styles.text}>{status}</Text>
          </View>
        </MapView>
      </Map>
      {image?.dataUrl ? (
        <Image source={{ uri: image.dataUrl }} style={styles.photo} resizeMode="contain" />
      ) : null}
    </View>
  );
}

const styles = StyleSheet.create({
  banner: {
    position: 'absolute',
    top: 12,
    left: 12,
    right: 12,
    padding: 10,
    borderRadius: 10,
    backgroundColor: 'rgba(255, 255, 255, 0.92)',
  },
  text: { fontSize: 15, fontWeight: '600', color: '#1f2937' },
  photo: { height: 240, backgroundColor: 'black' },
});
