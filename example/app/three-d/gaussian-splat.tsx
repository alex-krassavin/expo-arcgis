import { useState } from 'react';
import { GaussianSplatLayer, LocalSceneView, Scene, type Camera } from 'expo-arcgis';
import { Button } from '../../components/ui/button';

import { SampleScreen } from '../../src/SampleScreen';

// Esri's public Gaussian splats of Trakai Island Castle, Lithuania, from its "3D products" tutorial.
const SPLATS_ITEM_ID = 'f27aca1bb8754a93be6d513dc5188035';

const CAMERA: Camera = {
  position: { x: 24.93316, y: 54.65013, z: 416 },
  heading: 7,
  pitch: 56,
  roll: 0,
};

const BUDGETS = [0.5, 1, 2];

/**
 * A Gaussian splat layer (ArcGIS 300.2 on mobile): photo-real 3D from drone captures. It draws in a
 * `<LocalSceneView>` only. The splat budget, shared by every splat layer, trades detail for speed.
 */
export default function GaussianSplatSample() {
  const [budget, setBudget] = useState(GaussianSplatLayer.splatBudgetFactor);
  return (
    <SampleScreen
      status={`Splat budget ×${budget}: a higher budget draws more splats, a lower one draws faster.`}
      controls={BUDGETS.map((factor) => (
        <Button
          key={factor}
          title={`×${factor}`}
          variant={budget === factor ? 'default' : 'outline'}
          onPress={() => {
            GaussianSplatLayer.splatBudgetFactor = factor;
            setBudget(factor);
          }}
        />
      ))}
    >
      <Scene viewingMode="local" basemap="arcGISImagery">
        <GaussianSplatLayer portalItem={{ itemId: SPLATS_ITEM_ID }} />
        <LocalSceneView style={{ flex: 1 }} camera={CAMERA} />
      </Scene>
    </SampleScreen>
  );
}
