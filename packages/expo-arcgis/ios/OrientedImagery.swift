import ArcGIS
import ExpoModulesCore
import UIKit

// Oriented imagery — the image search, sequence and footprint API added in ArcGIS Maps SDK 300.2.

/// An oriented image by reference: `ref` on each image an `<OrientedImageryLayer>` hands out. It
/// converts between the image's pixels and the places they show.
public final class OrientedImageRef: SharedObject {
  /// The native image, for packages built on expo-arcgis.
  public let image: OrientedImage

  init(image: OrientedImage) {
    self.image = image
    super.init()
  }

  /// The URL of the image file: nil until the image has loaded.
  var dataUrl: String? { image.dataURL?.absoluteString }

  /// Loads the image, which fetches its file: its `dataUrl` is set once this resolves.
  func load() async throws {
    try await image.load()
  }

  /// The place a pixel shows, in WGS84.
  func imageToLocation(_ coordinate: [String: Any]) async throws -> [String: Any] {
    let pixel = CGPoint(x: number(coordinate["x"]), y: number(coordinate["y"]))
    let location = try await image.location(fromImageCoordinate: pixel)
    let wgs84 = GeometryEngine.project(location, into: .wgs84) ?? location
    var dict = dictFromGeometry(wgs84)
    dict.removeValue(forKey: "type")
    return dict
  }

  /// The pixel that shows a location.
  func locationToImage(_ location: [String: Any]) async throws -> [String: Any] {
    guard let point = geometryFromDict(location.merging(["type": "point"]) { _, type in type }) as? Point else {
      throw Exception(name: "InvalidLocation", description: "locationToImage needs a point.")
    }
    let pixel = try await image.imageCoordinate(fromLocation: point)
    return ["x": Double(pixel.x), "y": Double(pixel.y)]
  }
}

/// The image search, sequence and footprints of an oriented imagery layer, for its `LayerRef`.
final class OrientedImagery {
  private let layer: OrientedImageryLayer

  init(layer: OrientedImageryLayer) {
    self.layer = layer
  }

  func searchImages(_ location: [String: Any], _ parameters: [String: Any]?) async throws -> [[String: Any]] {
    guard let point = geometryFromDict(location.merging(["type": "point"]) { _, type in type }) as? Point else {
      throw Exception(name: "InvalidLocation", description: "searchImages needs a point.")
    }
    let search = OrientedImageSearchParameters()
    if let maxResults = parameters?["maxResults"] as? NSNumber { search.maxResults = maxResults.intValue }
    if let applyHeightFilter = parameters?["applyHeightFilter"] as? Bool { search.appliesHeightFilter = applyHeightFilter }
    try await layer.load()
    return try await layer.searchImages(inputLocation: point, parameters: search).map(serialize)
  }

  func getImageForFeature(_ feature: FeatureRef) async throws -> [String: Any] {
    try await layer.load()
    return serialize(try await layer.image(for: feature.feature))
  }

  func getAdjacentImage(_ image: OrientedImageRef, _ step: String) async throws -> [String: Any] {
    let direction: OrientedImageryLayer.SequenceStep = step == "previous" ? .previous : .next
    return serialize(try await layer.imageAdjacent(to: image.image, step: direction))
  }

  func supportsSequentialNavigation() async throws -> Bool {
    try await layer.load()
    return layer.supportsSequentialNavigation
  }

  /// Replaces the layer's footprints, one per image with its options at the same index; each is
  /// worked out before any is shown.
  func setVisibleFootprints(_ images: [OrientedImageRef], _ footprints: [[String: Any]]) async throws {
    var built: [OrientedImageFootprint] = []
    for (image, dict) in zip(images, footprints) {
      // A footprint is worked out from the loaded image: an image straight from a search has none.
      try await image.load()
      let footprint = OrientedImageFootprint(image: image.image)
      if let fill = (dict["fillColor"] as? String).flatMap(UIColor.init(hex:)) { footprint.fillColor = fill }
      if let outline = (dict["outlineColor"] as? String).flatMap(UIColor.init(hex:)) { footprint.outlineColor = outline }
      if let view = dict["view"] as? [String: Any] {
        try await footprint.update(
          yaw: number(view["yaw"]),
          pitch: number(view["pitch"]),
          horizontalFOV: number(view["horizontalFieldOfView"]),
          verticalFOV: number(view["verticalFieldOfView"])
        )
      } else if let corners = dict["imageCoordinates"] as? [[String: Any]] {
        try await footprint.update(imageCoordinates: corners.map { CGPoint(x: number($0["x"]), y: number($0["y"])) })
      }
      built.append(footprint)
    }
    layer.removeAllVisibleFootprints()
    layer.addVisibleFootprints(built)
  }

  private func serialize(_ image: OrientedImage) -> [String: Any] {
    let ref = OrientedImageRef(image: image)
    return [
      "type": image.kind.map(jsName) as Any,
      "dataUrl": ref.dataUrl as Any,
      "geometry": image.geometry.map { dictFromGeometry(GeometryEngine.project($0, into: .wgs84) ?? $0) } as Any,
      "attributes": serializeAttributes(image.attributes),
      "ref": ref,
    ]
  }
}

private func number(_ value: Any?) -> Double {
  (value as? NSNumber)?.doubleValue ?? 0
}

/// `OrientedImage.Kind` as the JS `OrientedImageType`.
private func jsName(_ kind: OrientedImage.Kind) -> String {
  switch kind {
  case .aerial360Video: return "aerial-360-video"
  case .aerialFrameVideo: return "aerial-frame-video"
  case .horizontal: return "horizontal"
  case .image360: return "image-360"
  case .inspection: return "inspection"
  case .nadir: return "nadir"
  case .oblique: return "oblique"
  case .terrestrial360Video: return "terrestrial-360-video"
  case .terrestrialFrameVideo: return "terrestrial-frame-video"
  @unknown default: return "nadir"
  }
}
