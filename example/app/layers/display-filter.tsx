import { useState } from 'react';
import { FeatureLayer, Map, MapView } from 'expo-arcgis';
import { Button } from '../../components/ui/button';

import { SampleScreen } from '../../src/SampleScreen';

const WORLD_CITIES =
  'https://sampleserver6.arcgisonline.com/arcgis/rest/services/SampleWorldCities/MapServer/0';

/**
 * A display filter hides features on the client without re-querying the service — here only
 * cities with a population over five million are drawn. `displayFilterEnabled` (ArcGIS 300.2)
 * switches it off and on without losing it.
 */
export default function DisplayFilter() {
  const [enabled, setEnabled] = useState(true);
  return (
    <SampleScreen
      status={enabled ? 'Display filter on: cities of over five million.' : 'Display filter off: every city.'}
      controls={
        <Button
          title={enabled ? 'Show every city' : 'Megacities only'}
          onPress={() => setEnabled((on) => !on)}
        />
      }
    >
      <Map basemap="arcGISDarkGray" initialViewpoint={{ latitude: 12, longitude: 0, scale: 140_000_000 }}>
        <FeatureLayer
          url={WORLD_CITIES}
          displayFilter={{ whereClause: 'POP > 5000000', name: 'Megacities' }}
          displayFilterEnabled={enabled}
        />
        <MapView style={{ flex: 1 }} />
      </Map>
    </SampleScreen>
  );
}
