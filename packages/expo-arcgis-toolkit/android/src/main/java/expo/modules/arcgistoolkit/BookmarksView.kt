package expo.modules.arcgistoolkit

import android.content.Context
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.runtime.Composable
import androidx.compose.runtime.collectAsState
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import com.arcgismaps.geometry.GeometryEngine
import com.arcgismaps.geometry.Point
import com.arcgismaps.geometry.SpatialReference
import com.arcgismaps.mapping.Bookmark
import com.arcgismaps.mapping.GeoModel
import com.arcgismaps.mapping.Viewpoint
import com.arcgismaps.toolkit.bookmarks.BookmarksListView
import com.arcgismaps.toolkit.geoviewcompose.GeoViewProxy
import expo.modules.arcgis.ComposeHostView
import expo.modules.arcgis.GeoViewRef
import expo.modules.arcgis.GeoViewState
import expo.modules.arcgis.geoViewComposeHost
import expo.modules.kotlin.AppContext
import expo.modules.kotlin.viewevent.EventDispatcher
import kotlin.time.Duration.Companion.seconds
import kotlinx.coroutines.launch

/**
 * The Toolkit's bookmarks list (ArcGIS 300.2) for a `<MapView>`, `<SceneView>` or
 * `<LocalSceneView>`: the bookmarks of its map or scene, or the ones given. Picking one moves the
 * view to it, as the Swift Toolkit's `Bookmarks` does.
 */
class BookmarksView(context: Context, appContext: AppContext) : ComposeHostView(context, appContext) {
  private val onSelectionChange by EventDispatcher<Map<String, Any?>>()

  private var geoViewRef by mutableStateOf<GeoViewRef?>(null)
  /** The bookmarks from JS; null lists the map's or scene's own. */
  private var givenBookmarks by mutableStateOf<List<Bookmark>?>(null)

  private val composeView = geoViewComposeHost(context) { Content() }.also { addView(it) }

  /** Receives the view the bookmarks belong to (expo-arcgis's GeoViewRef). */
  fun setGeoView(ref: GeoViewRef?) {
    geoViewRef = ref
  }

  /** Receives the bookmarks to list instead of the map's or scene's own; null lists those. */
  fun setBookmarks(items: List<Map<String, Any?>>?) {
    givenBookmarks = items?.mapNotNull(::bookmarkFrom)
  }

  @Composable
  private fun Content() {
    val view = geoViewRef?.state ?: return
    val geoModel = view.map ?: view.scene
    val bookmarks = givenBookmarks ?: geoModel?.let { rememberBookmarks(it) } ?: return
    val scope = rememberCoroutineScope()
    BookmarksListView(
      bookmarks = bookmarks,
      modifier = Modifier.fillMaxSize(),
      onBookmarkSelected = { bookmark ->
        bookmark.viewpoint?.let { viewpoint ->
          scope.launch { proxyOf(view)?.setViewpointAnimated(viewpoint, 1.seconds) }
        }
        onSelectionChange(mapOf("bookmark" to bookmarkPayload(bookmark)))
      },
    )
  }

  /** Releases the composition once React unmounts the view (OnViewDestroys). */
  fun destroy() {
    composeView.disposeComposition()
    removeView(composeView)
  }
}

/** The geo model's bookmarks, read again once it loads: a web map's come with it. */
@Composable
private fun rememberBookmarks(geoModel: GeoModel): List<Bookmark> {
  val loadStatus by geoModel.loadStatus.collectAsState()
  return remember(geoModel, loadStatus) { geoModel.bookmarks.toList() }
}

/** The proxy that moves the view: the map view's, the scene view's or the local scene view's. */
private fun proxyOf(view: GeoViewState): GeoViewProxy? =
  if (view.map != null) view.mapViewProxy else view.sceneViewProxy ?: view.localSceneViewProxy

/** A bookmark from JS: `{ name, viewpoint: { latitude, longitude, scale } }`. */
private fun bookmarkFrom(item: Map<String, Any?>): Bookmark? {
  val name = item["name"] as? String ?: return null
  val viewpoint = item["viewpoint"] as? Map<*, *>
  val latitude = (viewpoint?.get("latitude") as? Number)?.toDouble()
  val longitude = (viewpoint?.get("longitude") as? Number)?.toDouble()
  val scale = (viewpoint?.get("scale") as? Number)?.toDouble()
  if (latitude == null || longitude == null || scale == null) return Bookmark(name)
  return Bookmark(name, Viewpoint(latitude, longitude, scale))
}

/** A bookmark for JS: its name, and where it goes (WGS84 center and scale) when it has a viewpoint. */
private fun bookmarkPayload(bookmark: Bookmark): Map<String, Any?> {
  val viewpoint = bookmark.viewpoint ?: return mapOf("name" to bookmark.name)
  val center = viewpoint.targetGeometry.extent.center
  val wgs84 = GeometryEngine.projectOrNull(center, SpatialReference.wgs84()) as? Point ?: center
  return mapOf(
    "name" to bookmark.name,
    "viewpoint" to mapOf("latitude" to wgs84.y, "longitude" to wgs84.x, "scale" to viewpoint.targetScale),
  )
}
