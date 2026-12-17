import { useState } from 'react';
import { Graphic, GraphicsOverlay, LocalSceneView, Scene, type Point } from 'expo-arcgis';

import { SampleScreen } from '../../src/SampleScreen';

// A public local web scene with a building scene layer (Esri's Building E, used by the Toolkit's
// building explorer example).
const LOCAL_WEB_SCENE_ID = 'b7c387d599a84a50aafaece5ca139d44';

/**
 * Shows a local web scene in a `<LocalSceneView>`: a building model on a local, flat surface. Tap
 * the ground to read where you tapped; a graphic marks the spot (a local scene view draws point
 * graphics since ArcGIS 300.2). The tap's point has no height, so the graphic sits on the ground.
 */
export default function LocalScene() {
  const [status, setStatus] = useState('Loading the scene…');
  const [tapped, setTapped] = useState<Point | null>(null);
  return (
    <SampleScreen status={status}>
      <Scene portalItem={{ itemId: LOCAL_WEB_SCENE_ID }}>
        <LocalSceneView
          style={{ flex: 1 }}
          onSceneLoaded={() => setStatus('Loaded. Tap the ground around the building.')}
          onSceneLoadError={({ nativeEvent }) => setStatus(`Failed: ${nativeEvent.message}`)}
          onTap={({ nativeEvent }) => {
            const { latitude, longitude } = nativeEvent.mapPoint;
            setTapped({ x: longitude, y: latitude });
            setStatus(`Tapped ${latitude.toFixed(5)}, ${longitude.toFixed(5)}`);
          }}
        >
          <GraphicsOverlay>
            {tapped ? (
              <Graphic
                geometry={{ type: 'point', ...tapped }}
                symbol={{ type: 'simple-marker', style: 'circle', color: '#e63946', size: 14 }}
              />
            ) : null}
          </GraphicsOverlay>
        </LocalSceneView>
      </Scene>
    </SampleScreen>
  );
}
