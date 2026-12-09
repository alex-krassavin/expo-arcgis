package expo.modules.arcgistoolkit

import android.content.Context
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.arcgismaps.toolkit.buildingexplorer.BuildingExplorer
import com.arcgismaps.toolkit.buildingexplorer.BuildingExplorerState
import expo.modules.arcgis.ComposeHostView
import expo.modules.arcgis.GeoViewRef
import expo.modules.arcgis.geoViewComposeHost
import expo.modules.kotlin.AppContext

/**
 * The Toolkit's `BuildingExplorer` (ArcGIS 300.2 on Android) for a `<LocalSceneView>`: it browses
 * the levels, phases and categories of the scene's building scene layers, and its "zoom to
 * building" moves the view. The Kotlin Toolkit doesn't report its selection.
 */
class BuildingExplorerView(context: Context, appContext: AppContext) : ComposeHostView(context, appContext) {
  private var geoViewRef by mutableStateOf<GeoViewRef?>(null)

  private val composeView = geoViewComposeHost(context) { Content() }.also { addView(it) }

  /** Receives the view the explorer is for (expo-arcgis's GeoViewRef). */
  fun setGeoView(ref: GeoViewRef?) {
    geoViewRef = ref
  }

  @Composable
  private fun Content() {
    val view = geoViewRef?.state ?: return
    val scene = view.scene ?: return
    val scope = rememberCoroutineScope()
    // A new scene, a new explorer: its state sets itself up from the scene it is made with.
    val state = remember(scene, view.localSceneViewProxy) {
      BuildingExplorerState(scene, scope, view.localSceneViewProxy)
    }
    BuildingExplorer(state = state, modifier = Modifier.fillMaxSize())
  }

  /** Releases the composition once React unmounts the view (OnViewDestroys). */
  fun destroy() {
    composeView.disposeComposition()
    removeView(composeView)
  }
}
