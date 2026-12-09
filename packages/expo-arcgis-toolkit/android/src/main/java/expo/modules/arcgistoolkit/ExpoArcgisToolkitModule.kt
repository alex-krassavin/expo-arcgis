package expo.modules.arcgistoolkit

import expo.modules.arcgis.FeatureRef
import expo.modules.arcgis.GeoViewRef
import expo.modules.arcgis.GraphicsOverlayRef
import expo.modules.arcgis.PopupRef
import expo.modules.kotlin.functions.Coroutine
import expo.modules.kotlin.functions.Queues
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import expo.modules.kotlin.sharedobjects.SharedObject

/**
 * ArcGIS Maps SDK Toolkit components for expo-arcgis.
 *
 * Compass, Scalebar and FloorFilter are accessories: shared objects the JS components hand to the
 * nearest `<MapView>` / `<SceneView>`, which composes them over itself (expo-arcgis's
 * `GeoViewAccessory`). BasemapGallery, FeatureFormView, Legend, OfflineMapAreas, PopupView and
 * UtilityNetworkTrace are views of their own. Authenticator is a view that shows nothing itself: it
 * prompts in dialogs.
 */
class ExpoArcgisToolkitModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("ExpoArcgisToolkit")

    Class(CompassAccessory::class) {
      Constructor { CompassAccessory(appContext) }
      AsyncFunction("update") { accessory: CompassAccessory, props: Map<String, Any?> ->
        accessory.update(props)
      }.runOnQueue(Queues.MAIN)
    }

    Class(ScalebarAccessory::class) {
      Constructor { ScalebarAccessory(appContext) }
      AsyncFunction("update") { accessory: ScalebarAccessory, props: Map<String, Any?> ->
        accessory.update(props)
      }.runOnQueue(Queues.MAIN)
    }

    Class(FloorFilterAccessory::class) {
      Constructor { FloorFilterAccessory(appContext) }
      AsyncFunction("update") { accessory: FloorFilterAccessory, props: Map<String, Any?> ->
        accessory.update(props)
      }.runOnQueue(Queues.MAIN)
    }

    // The augmented reality views' containers: expo-arcgis's SceneViewContainer, which a
    // <SceneView> hands its SceneView's parameters to.
    Class(FlyoverContainer::class) {
      Constructor { FlyoverContainer(appContext) }
      AsyncFunction("update") { container: FlyoverContainer, props: Map<String, Any?> ->
        container.update(props)
      }.runOnQueue(Queues.MAIN)
    }

    Class(TableTopContainer::class) {
      Constructor { TableTopContainer(appContext) }
      AsyncFunction("update") { container: TableTopContainer, props: Map<String, Any?> ->
        container.update(props)
      }.runOnQueue(Queues.MAIN)
    }

    Class(WorldScaleContainer::class) {
      Constructor { WorldScaleContainer(appContext) }
      AsyncFunction("update") { container: WorldScaleContainer, props: Map<String, Any?> ->
        container.update(props)
      }.runOnQueue(Queues.MAIN)
    }

    View(AuthenticatorView::class) {
      Prop("oAuthUserConfigurations") { view: AuthenticatorView, items: List<Map<String, Any?>>? ->
        view.setOAuthUserConfigurations(items)
      }
      Prop("iapConfigurations") { view: AuthenticatorView, items: List<Map<String, Any?>>? ->
        view.setIapConfigurations(items)
      }
      Prop("setAsArcGISAuthenticationChallengeHandler") { view: AuthenticatorView, value: Boolean? ->
        view.setAsArcGISHandler(value)
      }
      Prop("setAsNetworkAuthenticationChallengeHandler") { view: AuthenticatorView, value: Boolean? ->
        view.setAsNetworkHandler(value)
      }
      OnViewDidUpdateProps { view: AuthenticatorView -> view.update() }
      AsyncFunction("signOut") Coroutine { view: AuthenticatorView -> view.signOut() }
      AsyncFunction("dismissAll") { view: AuthenticatorView -> view.dismissAll() }
        .runOnQueue(Queues.MAIN)
      OnViewDestroys { view: AuthenticatorView -> view.destroy() }
    }

    View(BasemapGalleryView::class) {
      Prop("geoModel") { view: BasemapGalleryView, ref: SharedObject? ->
        view.setGeoModel(ref)
      }
      OnViewDestroys { view: BasemapGalleryView -> view.destroy() }
    }

    View(FeatureFormPanelView::class) {
      Events("onDismiss", "onEditingEvent")
      // The feature to edit: expo-arcgis's FeatureRef, from a view's identify.
      Prop("feature") { view: FeatureFormPanelView, ref: FeatureRef? -> view.setFeature(ref) }
      Prop("showCloseIcon") { view: FeatureFormPanelView, value: Boolean? -> view.setShowCloseIcon(value) }
      Prop("showFormActions") { view: FeatureFormPanelView, value: Boolean? -> view.setShowFormActions(value) }
      Prop("validationErrorVisibility") { view: FeatureFormPanelView, value: String? ->
        view.setValidationErrorVisibility(value)
      }
      Prop("isNavigationEnabled") { view: FeatureFormPanelView, value: Boolean? -> view.setNavigationEnabled(value) }
      OnViewDestroys { view: FeatureFormPanelView -> view.destroy() }
    }

    View(OfflineMapAreasPanelView::class) {
      Events("onSelectionChange")
      // The nearest <Map>'s native object: the web map to take offline.
      Prop("geoModel") { view: OfflineMapAreasPanelView, ref: SharedObject? -> view.setGeoModel(ref) }
      AsyncFunction("getSelectedMap") { view: OfflineMapAreasPanelView -> view.getSelectedMap() }
        .runOnQueue(Queues.MAIN)
      AsyncFunction("goOnline") { view: OfflineMapAreasPanelView -> view.goOnline() }
        .runOnQueue(Queues.MAIN)
      OnViewDestroys { view: OfflineMapAreasPanelView -> view.destroy() }
    }

    View(PopupPanelView::class) {
      Events("onDismiss", "onPopupChange")
      // The popup to show: expo-arcgis's PopupRef, from a view's identifyPopups.
      Prop("popup") { view: PopupPanelView, ref: PopupRef? -> view.setPopup(ref) }
      Prop("showCloseIcon") { view: PopupPanelView, value: Boolean? -> view.setShowCloseIcon(value) }
      OnViewDestroys { view: PopupPanelView -> view.destroy() }
    }

    View(UtilityNetworkTraceView::class) {
      // The view the trace is for: expo-arcgis's GeoViewRef of a <MapView>.
      Prop("geoView") { view: UtilityNetworkTraceView, ref: GeoViewRef? -> view.setGeoView(ref) }
      // The overlay the app declared for the trace (a <GraphicsOverlay> in the map view).
      Prop("graphicsOverlay") { view: UtilityNetworkTraceView, ref: GraphicsOverlayRef? ->
        view.setGraphicsOverlay(ref)
      }
      Prop("mapPoint") { view: UtilityNetworkTraceView, value: Map<String, Any?>? -> view.setMapPoint(value) }
      OnViewDestroys { view: UtilityNetworkTraceView -> view.destroy() }
    }

    View(LegendView::class) {
      // The view the legend is for: expo-arcgis's GeoViewRef of a <MapView> / <SceneView>.
      Prop("geoView") { view: LegendView, ref: GeoViewRef? -> view.setGeoView(ref) }
      Prop("reverseLayerOrder") { view: LegendView, value: Boolean? -> view.setReverseLayerOrder(value) }
      Prop("respectScaleRange") { view: LegendView, value: Boolean? -> view.setRespectScaleRange(value) }
      Prop("title") { view: LegendView, value: String? -> view.setTitle(value) }
      Prop("typography") { view: LegendView, value: Map<String, Any?>? -> view.setTypography(value) }
      OnViewDestroys { view: LegendView -> view.destroy() }
    }

    // The Kotlin Toolkit's bookmarks list (ArcGIS 300.2). It isn't presented, so it has no
    // onIsPresentedChange.
    View(BookmarksView::class) {
      Events("onSelectionChange")
      // The view the bookmarks belong to: expo-arcgis's GeoViewRef of a <MapView> / <SceneView>.
      Prop("geoView") { view: BookmarksView, ref: GeoViewRef? -> view.setGeoView(ref) }
      Prop("bookmarks") { view: BookmarksView, items: List<Map<String, Any?>>? -> view.setBookmarks(items) }
      OnViewDestroys { view: BookmarksView -> view.destroy() }
    }

    // The Kotlin Toolkit's building explorer (ArcGIS 300.2). It doesn't report its selection.
    View(BuildingExplorerView::class) {
      // The view the explorer is for: expo-arcgis's GeoViewRef of a <LocalSceneView>.
      Prop("geoView") { view: BuildingExplorerView, ref: GeoViewRef? -> view.setGeoView(ref) }
      OnViewDestroys { view: BuildingExplorerView -> view.destroy() }
    }
  }
}
