import ArcGIS
import ExpoModulesCore
import Foundation

public class ExpoArcgisModule: Module {
  public func definition() -> ModuleDefinition {
    Name("ExpoArcgis")

    OnCreate {
      // Pick up an API key injected at build time by the config plugin (Info.plist).
      if let key = readApiKeyFromInfoPlist() {
        ArcGISEnvironment.apiKey = APIKey(key)
      }
      // Reactive auth: the SDK asks this handler for credentials when a secured resource is hit.
      ArcGISEnvironment.authenticationManager.arcGISAuthenticationChallengeHandler = AuthChallengeHandler.shared
    }

    Function("setApiKey") { (apiKey: String) in
      ArcGISEnvironment.apiKey = APIKey(apiKey)
    }

    // Apply a deployment license string to remove the "Licensed for Developer Use Only" watermark.
    // Returns the license status: "valid" / "invalid" / "expired" / "loginRequired".
    Function("setLicense") { (licenseKey: String) -> String in
      guard let key = LicenseKey(licenseKey) else { return "invalid" }
      let result = try ArcGISEnvironment.setLicense(with: key)
      switch result.licenseStatus {
      case .valid: return "valid"
      case .invalid: return "invalid"
      case .expired: return "expired"
      case .loginRequired: return "loginRequired"
      @unknown default: return "unknown"
      }
    }

    // Token auth for secured services (e.g. utility-network feature services) — store the login;
    // the challenge handler mints a TokenCredential for the exact challenged resource on demand.
    // `tokenExpirationMinutes` is optional; the server's default expiry is used when omitted.
    Function("setTokenCredential") { (username: String, password: String, tokenExpirationMinutes: Int?) in
      AuthChallengeHandler.shared.setCredentials(
        username: username, password: password, tokenExpirationMinutes: tokenExpirationMinutes
      )
    }

    // Network-layer server-trust override — for on-prem ArcGIS Enterprise with self-signed certs.
    // NEVER enable in production: disabling TLS validation exposes connections to MITM attacks.
    Function("setAllowUntrustedHosts") { (allow: Bool) in
      ArcGISEnvironment.authenticationManager.networkAuthenticationChallengeHandler =
        allow ? NetworkTrustHandler.shared : nil
    }

    // Revokes any OAuth user credentials on the server, then clears all cached credentials, the
    // network ones included.
    AsyncFunction("signOut") {
      let store = ArcGISEnvironment.authenticationManager.arcGISCredentialStore
      for credential in store.credentials {
        if let oauthCred = credential as? OAuthUserCredential {
          try? await oauthCred.revokeToken()
        }
      }
      AuthChallengeHandler.shared.setCredentials(username: nil, password: nil)
      store.removeAll()
      await ArcGISEnvironment.authenticationManager.networkCredentialStore.removeAll()
    }

    // OAuth user sign-in. On iOS the SDK presents the auth browser (ASWebAuthenticationSession)
    // itself; we just await the credential and cache it. (Android drives the browser from JS.)
    AsyncFunction("signInWithOAuth") { (portalUrl: String, clientId: String, redirectUrl: String) in
      guard let portal = URL(string: portalUrl), let redirect = URL(string: redirectUrl) else { return }
      let configuration = OAuthUserConfiguration(portalURL: portal, clientID: clientId, redirectURL: redirect)
      let credential = try await OAuthUserCredential.credential(for: configuration)
      ArcGISEnvironment.authenticationManager.arcGISCredentialStore.add(credential)
    }

    // App authentication (client id + secret, no user login) — caches an app token credential.
    AsyncFunction("setAppCredential") { (portalUrl: String, clientId: String, clientSecret: String) in
      guard let portal = URL(string: portalUrl) else { return }
      let credential = try await OAuthApplicationCredential.credential(
        for: portal, clientID: clientId, clientSecret: clientSecret
      )
      ArcGISEnvironment.authenticationManager.arcGISCredentialStore.add(credential)
    }

    // Declarative map model — a SharedObject the JS <Map> constructs and reconciles.
    Class(MapRef.self) {
      Constructor { (props: [String: Any]?) -> MapRef in
        let ref = MapRef(portalItem: props?["portalItem"] as? [String: Any])
        if let props {
          ref.applyProps(props)
        }
        return ref
      }

      Function("applyProps") { (ref: MapRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }

      Function("addLayer") { (ref: MapRef, layer: LayerRef) in
        ref.addLayer(layer)
      }

      Function("removeLayer") { (ref: MapRef, layer: LayerRef) in
        ref.removeLayer(layer)
      }
    }

    // Declarative 3D scene model — a SharedObject the JS <Scene> constructs and reconciles.
    Class(SceneRef.self) {
      Constructor { (props: [String: Any]?) -> SceneRef in
        let ref = SceneRef(
          portalItem: props?["portalItem"] as? [String: Any],
          viewingMode: props?["viewingMode"] as? String)
        if let props {
          ref.applyProps(props)
        }
        return ref
      }
      Function("applyProps") { (ref: SceneRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
      Function("addLayer") { (ref: SceneRef, layer: LayerRef) in
        ref.addLayer(layer)
      }
      Function("removeLayer") { (ref: SceneRef, layer: LayerRef) in
        ref.removeLayer(layer)
      }
    }

    // Operational layers — SharedObjects the JS <FeatureLayer>/<TileLayer> construct.
    // FeatureLayerRef is registered on the ExpoArcgisGeometry module to keep this module's
    // definition() under the Android JVM 64 KB method-size limit (SharedObjects cross modules).

    Class(TiledLayerRef.self) {
      Constructor { (props: [String: Any]) -> TiledLayerRef in
        let ref = TiledLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: TiledLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(MapImageLayerRef.self) {
      Constructor { (props: [String: Any]) -> MapImageLayerRef in
        let ref = MapImageLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: MapImageLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(SceneLayerRef.self) {
      Constructor { (props: [String: Any]) -> SceneLayerRef in
        let ref = SceneLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: SceneLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(VectorTiledLayerRef.self) {
      Constructor { (props: [String: Any]) -> VectorTiledLayerRef in
        let ref = VectorTiledLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      AsyncFunction("getStyleLayers") { (ref: VectorTiledLayerRef) in try await ref.getStyleLayers() }
      Function("applyProps") { (ref: VectorTiledLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(IntegratedMeshLayerRef.self) {
      Constructor { (props: [String: Any]) -> IntegratedMeshLayerRef in
        let ref = IntegratedMeshLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: IntegratedMeshLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(PointCloudLayerRef.self) {
      Constructor { (props: [String: Any]) -> PointCloudLayerRef in
        let ref = PointCloudLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: PointCloudLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
      AsyncFunction("getAttributes") { (ref: PointCloudLayerRef) in try await ref.getAttributes() }
    }

    Class(Ogc3DTilesLayerRef.self) {
      Constructor { (props: [String: Any]) -> Ogc3DTilesLayerRef in
        let ref = Ogc3DTilesLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: Ogc3DTilesLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(WebTiledLayerRef.self) {
      Constructor { (props: [String: Any]) -> WebTiledLayerRef in
        let ref = WebTiledLayerRef(urlTemplate: props["urlTemplate"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: WebTiledLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(OpenStreetMapLayerRef.self) {
      Constructor { () -> OpenStreetMapLayerRef in OpenStreetMapLayerRef() }
      Function("applyProps") { (ref: OpenStreetMapLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(WmsLayerRef.self) {
      Constructor { (props: [String: Any]) -> WmsLayerRef in
        let ref = WmsLayerRef(
          url: props["url"] as? String ?? "",
          layerNames: props["layerNames"] as? [String] ?? []
        )
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: WmsLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(WmtsLayerRef.self) {
      Constructor { (props: [String: Any]) -> WmtsLayerRef in
        let ref = WmtsLayerRef(
          url: props["url"] as? String ?? "",
          layerID: props["layerId"] as? String ?? ""
        )
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: WmtsLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    Class(RasterLayerRef.self) {
      Constructor { (props: [String: Any]) -> RasterLayerRef in
        let ref = RasterLayerRef(
          source: props["source"] as? [String: Any] ?? [:],
          rasterFunction: props["rasterFunction"] as? String
        )
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: RasterLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
      AsyncFunction("getPyramidInfo") { (ref: RasterLayerRef) in try await ref.getPyramidInfo() }
      AsyncFunction("buildPyramids") { (ref: RasterLayerRef, params: [String: Any]?) in
        try await ref.buildPyramids(params)
      }
      AsyncFunction("deletePyramids") { (ref: RasterLayerRef) in try await ref.deletePyramids() }
      Function("closeRaster") { (ref: RasterLayerRef) in ref.closeRaster() }
    }

    Class(KmlLayerRef.self) {
      Constructor { (props: [String: Any]) -> KmlLayerRef in
        let ref = KmlLayerRef(url: props["url"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: KmlLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
      AsyncFunction("getNodes") { (ref: KmlLayerRef) in try await ref.getNodes() }
      Function("playTour") { (ref: KmlLayerRef) in ref.playTour() }
      Function("pauseTour") { (ref: KmlLayerRef) in ref.pauseTour() }
      Function("resetTour") { (ref: KmlLayerRef) in ref.resetTour() }
    }

    // WFS (Web Feature Service) + OGC API - Features — feature layers over async-populating tables.
    Class(WfsLayerRef.self) {
      Constructor { (props: [String: Any]) -> WfsLayerRef in
        let ref = WfsLayerRef(url: props["url"] as? String ?? "", tableName: props["tableName"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: WfsLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }
    Class(OgcFeatureLayerRef.self) {
      Constructor { (props: [String: Any]) -> OgcFeatureLayerRef in
        let ref = OgcFeatureLayerRef(url: props["url"] as? String ?? "", collectionID: props["collectionId"] as? String ?? "")
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: OgcFeatureLayerRef, changed: [String: Any]) in ref.applyProps(changed) }
    }

    // Real-time DynamicEntityLayer (stream service) — emits onConnectionStatusChange.
    Class(DynamicEntityLayerRef.self) {
      Constructor { (props: [String: Any]) -> DynamicEntityLayerRef in
        let ref = DynamicEntityLayerRef(props: props)
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: DynamicEntityLayerRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
      AsyncFunction("queryDynamicEntities") { (ref: DynamicEntityLayerRef) in
        try await ref.queryDynamicEntities()
      }
      AsyncFunction("queryObservations") { (ref: DynamicEntityLayerRef, entityId: String, max: Int) in
        try await ref.queryObservations(entityId, max)
      }
      Function("pushObservation") { (ref: DynamicEntityLayerRef, attributes: [String: Any], geometry: [String: Any]) in
        ref.pushObservation(attributes, geometry)
      }
    }

    // Graphics overlay (owned by a MapView) and the graphics drawn on it.
    Class(GraphicsOverlayRef.self) {
      Constructor { () -> GraphicsOverlayRef in GraphicsOverlayRef() }
      Function("addGraphic") { (ref: GraphicsOverlayRef, graphic: GraphicRef) in
        ref.addGraphic(graphic)
      }
      Function("removeGraphic") { (ref: GraphicsOverlayRef, graphic: GraphicRef) in
        ref.removeGraphic(graphic)
      }
      Function("setRenderer") { (ref: GraphicsOverlayRef, renderer: [String: Any]?) in
        ref.setRenderer(renderer)
      }
      Function("setSceneProperties") { (ref: GraphicsOverlayRef, props: [String: Any]?) in
        ref.setSceneProperties(props)
      }
    }

    Class(GraphicRef.self) {
      Constructor { (props: [String: Any]) -> GraphicRef in
        let ref = GraphicRef()
        ref.applyProps(props)
        return ref
      }
      Function("applyProps") { (ref: GraphicRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    // Analysis overlay (owned by a SceneView) and the exploratory visual analyses drawn on it.
    Class(AnalysisOverlayRef.self) {
      Constructor { () -> AnalysisOverlayRef in AnalysisOverlayRef() }
      Function("addAnalysis") { (ref: AnalysisOverlayRef, analysis: AnalysisRef) in
        ref.addAnalysis(analysis)
      }
      Function("removeAnalysis") { (ref: AnalysisOverlayRef, analysis: AnalysisRef) in
        ref.removeAnalysis(analysis)
      }
      Function("setVisible") { (ref: AnalysisOverlayRef, visible: Bool) in ref.setVisible(visible) }
    }

    Class(ViewshedRef.self) {
      Constructor { (props: [String: Any]) -> ViewshedRef in ViewshedRef(props: props) }
      Function("applyProps") { (ref: ViewshedRef, changed: [String: Any]) in ref.applyProps(changed) }
    }

    // GeoElement-anchored viewshed — observer tracks a Graphic as it moves.
    Class(GeoElementViewshedRef.self) {
      Constructor { (graphic: GraphicRef, props: [String: Any]) -> GeoElementViewshedRef in
        GeoElementViewshedRef(graphic: graphic, props: props)
      }
      Function("applyProps") { (ref: GeoElementViewshedRef, changed: [String: Any]) in
        ref.applyProps(changed)
      }
    }

    // Line of sight — emits onTargetVisibilityChange (SharedObject.emit + JS addListener).
    Class(LineOfSightRef.self) {
      Constructor { (props: [String: Any]) -> LineOfSightRef in LineOfSightRef(props: props) }
      Function("applyProps") { (ref: LineOfSightRef, changed: [String: Any]) in ref.applyProps(changed) }
    }

    // GeoElement-anchored line of sight — observer and target each track a Graphic as it moves.
    // FLAG: added to the main module — integrator may need to relocate for the 64 KB budget.
    Class(GeoElementLineOfSightRef.self) {
      Constructor { (observer: GraphicRef, target: GraphicRef) -> GeoElementLineOfSightRef in
        GeoElementLineOfSightRef(observer: observer, target: target)
      }
    }

    Class(DistanceMeasurementRef.self) {
      Constructor { (props: [String: Any]) -> DistanceMeasurementRef in DistanceMeasurementRef(props: props) }
      Function("applyProps") { (ref: DistanceMeasurementRef, changed: [String: Any]) in ref.applyProps(changed) }
    }

    // Utility network — loaded from a feature service, attached to a <Map>; runs traces.
    // UtilityNetworkRef is registered in ExpoArcgisExtras (the main module's definition() hit the
    // Android 64 KB method-size limit). SharedObjects are global, so it still attaches to a <Map> here.

    // Interactive GeometryEditor — bound to a <MapView> for sketching; emits onGeometryChange
    // (no `Events(...)` element on Swift `Class`; SharedObject.emit + JS addListener suffice).
    Class(GeometryEditorRef.self) {
      Constructor { () -> GeometryEditorRef in GeometryEditorRef() }
      Function("start") { (ref: GeometryEditorRef, type: String) in ref.start(type) }
      Function("setTool") { (ref: GeometryEditorRef, name: String) in ref.setTool(name) }
      Function("stop") { (ref: GeometryEditorRef) in ref.stop() }
      Function("clearGeometry") { (ref: GeometryEditorRef) in ref.clearGeometry() }
      Function("undo") { (ref: GeometryEditorRef) in ref.undo() }
      Function("redo") { (ref: GeometryEditorRef) in ref.redo() }
      Function("deleteSelectedElement") { (ref: GeometryEditorRef) in ref.deleteSelectedElement() }
    }

    // 2D map host — receives the map + graphics overlay SharedObjects as props.
    View(ExpoArcgisMapView.self) {
      Events("onMapLoaded", "onMapLoadError", "onTap", "onLocationChange")

      Prop("map") { (view: ExpoArcgisMapView, ref: MapRef?) in
        view.setMap(ref)
      }

      Prop("graphicsOverlays") { (view: ExpoArcgisMapView, refs: [GraphicsOverlayRef]) in
        view.setGraphicsOverlays(refs)
      }

      Prop("imageOverlays") { (view: ExpoArcgisMapView, refs: [ImageOverlayRef]) in
        view.setImageOverlays(refs)
      }

      // UI that packages built on expo-arcgis draw over the map (expo-arcgis-toolkit): their own
      // shared objects, adopting GeoViewAccessory.
      Prop("accessories") { (view: ExpoArcgisMapView, refs: [SharedObject]) in
        view.setAccessories(refs)
      }

      // The view's GeoViewRef: JS creates it with the view and hands it to the views of packages
      // built on expo-arcgis (expo-arcgis-toolkit's panels), which bind to this view through it.
      Prop("geoView") { (view: ExpoArcgisMapView, ref: GeoViewRef?) in
        view.setGeoViewRef(ref)
      }

      Prop("viewpoint") { (view: ExpoArcgisMapView, viewpoint: [String: Any]?) in
        view.setViewpoint(viewpoint)
      }

      Prop("locationDisplay") { (view: ExpoArcgisMapView, config: [String: Any]?) in
        view.setLocationDisplay(config)
      }

      Prop("geometryEditor") { (view: ExpoArcgisMapView, ref: GeometryEditorRef?) in
        view.setGeometryEditor(ref)
      }

      Prop("contentInsets") { (view: ExpoArcgisMapView, insets: [String: Any]?) in
        view.setContentInsets(insets)
      }
      Prop("insetsViewpointAdjustment") { (view: ExpoArcgisMapView, value: String?) in
        view.setInsetsViewpointAdjustment(value)
      }
      Prop("grid") { (view: ExpoArcgisMapView, grid: [String: Any]?) in
        view.setGrid(grid)
      }

      Prop("timeExtent") { (view: ExpoArcgisMapView, value: [String: Any]?) in
        view.setTimeExtent(value)
      }

      AsyncFunction("identify") { (view: ExpoArcgisMapView, screenPoint: [String: Any], options: [String: Any]?) in
        try await view.identify(screenPoint, options)
      }

      AsyncFunction("identifyPopups") { (view: ExpoArcgisMapView, screenPoint: [String: Any], options: [String: Any]?) in
        try await view.identifyPopups(screenPoint, options)
      }

      AsyncFunction("retryLoad") { (view: ExpoArcgisMapView) in
        try await view.retryLoad()
      }

      AsyncFunction("getBookmarkNames") { (view: ExpoArcgisMapView) in
        try await view.getBookmarkNames()
      }

      AsyncFunction("getCenter") { (view: ExpoArcgisMapView) in
        view.getCenter()
      }
      AsyncFunction("setBookmark") { (view: ExpoArcgisMapView, name: String) in
        try await view.setBookmark(name)
      }
    }

    // 3D scene host — named so JS resolves it via requireNativeView('ExpoArcgis', 'ExpoArcgisSceneView').
    // Swift names views with `ViewName(...)` (Kotlin uses `Name(...)` inside the View block).
    View(ExpoArcgisSceneView.self) {
      ViewName("ExpoArcgisSceneView")
      Events("onSceneLoaded", "onSceneLoadError", "onTap")

      Prop("accessories") { (view: ExpoArcgisSceneView, refs: [SharedObject]) in
        view.setAccessories(refs)
      }

      // The view's GeoViewRef: JS creates it with the view and hands it to the views of packages
      // built on expo-arcgis (expo-arcgis-toolkit's panels), which bind to this view through it.
      Prop("geoView") { (view: ExpoArcgisSceneView, ref: GeoViewRef?) in
        view.setGeoViewRef(ref)
      }

      // A package's view that shows the scene instead (expo-arcgis-toolkit's AR views).
      Prop("container") { (view: ExpoArcgisSceneView, ref: SharedObject?) in
        view.setContainer(ref)
      }

      Prop("scene") { (view: ExpoArcgisSceneView, ref: SceneRef?) in
        view.setScene(ref)
      }

      Prop("graphicsOverlays") { (view: ExpoArcgisSceneView, refs: [GraphicsOverlayRef]) in
        view.setGraphicsOverlays(refs)
      }

      Prop("analysisOverlays") { (view: ExpoArcgisSceneView, refs: [AnalysisOverlayRef]) in
        view.setAnalysisOverlays(refs)
      }

      Prop("camera") { (view: ExpoArcgisSceneView, camera: [String: Any]?) in
        view.setCamera(camera)
      }

      Prop("cameraController") { (view: ExpoArcgisSceneView, value: [String: Any]?) in
        view.setCameraController(value)
      }

      Prop("grid") { (view: ExpoArcgisSceneView, grid: [String: Any]?) in
        view.setGrid(grid)
      }

      Prop("orbitGraphic") { (view: ExpoArcgisSceneView, ref: GraphicRef?) in
        view.setOrbitGraphic(ref)
      }

      Prop("sunLighting") { (view: ExpoArcgisSceneView, value: String?) in
        view.setSunLighting(value)
      }

      Prop("atmosphereEffect") { (view: ExpoArcgisSceneView, value: String?) in
        view.setAtmosphereEffect(value)
      }

      Prop("sunTime") { (view: ExpoArcgisSceneView, value: Double?) in
        view.setSunTime(value)
      }

      Prop("timeExtent") { (view: ExpoArcgisSceneView, value: [String: Any]?) in
        view.setTimeExtent(value)
      }

      AsyncFunction("retryLoad") { (view: ExpoArcgisSceneView) in
        try await view.retryLoad()
      }

      AsyncFunction("getElevation") { (view: ExpoArcgisSceneView, point: [String: Any]) in
        try await view.getElevation(point)
      }

      AsyncFunction("getCamera") { (view: ExpoArcgisSceneView) in
        view.getCamera()
      }

      AsyncFunction("screenPoint") { (view: ExpoArcgisSceneView, location: [String: Any]) in
        view.screenPoint(location)
      }

      AsyncFunction("identify") { (view: ExpoArcgisSceneView, screenPoint: [String: Any], options: [String: Any]?) in
        try await view.identify(screenPoint, options)
      }

      AsyncFunction("identifyPopups") { (view: ExpoArcgisSceneView, screenPoint: [String: Any], options: [String: Any]?) in
        try await view.identifyPopups(screenPoint, options)
      }
    }

    // `<Callout>`: React content a <MapView> / <SceneView> shows in the SDK's callout. The geo view
    // takes this view out of the children it draws over the map and hands it to the callout.
    View(ExpoArcgisCalloutView.self) {
      ViewName("ExpoArcgisCalloutView")

      Prop("location") { (view: ExpoArcgisCalloutView, value: [String: Any]?) in
        view.setLocation(value)
      }

      // A <Graphic> (GraphicRef) or an identified feature (FeatureRef).
      Prop("geoElement") { (view: ExpoArcgisCalloutView, ref: SharedObject?) in
        view.setGeoElement(ref)
      }

      Prop("tapLocation") { (view: ExpoArcgisCalloutView, value: [String: Any]?) in
        view.setTapLocation(value)
      }

      Prop("offset") { (view: ExpoArcgisCalloutView, value: [String: Any]?) in
        view.setOffset(value)
      }

      Prop("rotateOffsetWithGeoView") { (view: ExpoArcgisCalloutView, value: Bool?) in
        view.setRotateOffsetWithGeoView(value)
      }
    }

    // Local 3D scene host (the SDK's LocalSceneView) — for a scene whose viewing mode is local.
    View(ExpoArcgisLocalSceneView.self) {
      ViewName("ExpoArcgisLocalSceneView")
      Events("onSceneLoaded", "onSceneLoadError", "onTap")

      Prop("scene") { (view: ExpoArcgisLocalSceneView, ref: SceneRef?) in
        view.setScene(ref)
      }

      Prop("camera") { (view: ExpoArcgisLocalSceneView, camera: [String: Any]?) in
        view.setCamera(camera)
      }

      // ArcGIS 300.2: a local scene view draws graphics overlays (point graphics, dynamic mode).
      Prop("graphicsOverlays") { (view: ExpoArcgisLocalSceneView, refs: [GraphicsOverlayRef]) in
        view.setGraphicsOverlays(refs)
      }

      Prop("accessories") { (view: ExpoArcgisLocalSceneView, refs: [SharedObject]) in
        view.setAccessories(refs)
      }

      Prop("geoView") { (view: ExpoArcgisLocalSceneView, ref: GeoViewRef?) in
        view.setGeoViewRef(ref)
      }

      AsyncFunction("retryLoad") { (view: ExpoArcgisLocalSceneView) in
        try await view.retryLoad()
      }

      AsyncFunction("getCamera") { (view: ExpoArcgisLocalSceneView) in
        view.getCamera()
      }
    }
  }
}

private func readApiKeyFromInfoPlist() -> String? {
  guard let key = Bundle.main.object(forInfoDictionaryKey: "ArcGISAPIKey") as? String,
        !key.isEmpty else {
    return nil
  }
  return key
}
