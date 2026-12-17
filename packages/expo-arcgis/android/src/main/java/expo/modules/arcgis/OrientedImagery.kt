package expo.modules.arcgis

import com.arcgismaps.geometry.GeometryEngine
import com.arcgismaps.geometry.Point
import com.arcgismaps.geometry.SpatialReference
import com.arcgismaps.mapping.layers.OrientedImageryLayer
import com.arcgismaps.mapping.layers.orientedimagery.OrientedImage
import com.arcgismaps.mapping.layers.orientedimagery.OrientedImageFootprint
import com.arcgismaps.mapping.layers.orientedimagery.OrientedImageSearchParameters
import com.arcgismaps.mapping.layers.orientedimagery.OrientedImageType
import com.arcgismaps.mapping.layers.orientedimagery.SequenceStep
import com.arcgismaps.mapping.view.DoubleXY
import expo.modules.kotlin.AppContext
import expo.modules.kotlin.sharedobjects.SharedObject

// Oriented imagery — the image search, sequence and footprint API added in ArcGIS Maps SDK 300.2.

/**
 * An oriented image by reference: `ref` on each image an `<OrientedImageryLayer>` hands out. It
 * converts between the image's pixels and the places they show.
 */
class OrientedImageRef(context: AppContext, val image: OrientedImage) : SharedObject(context) {
  /** The URI of the image file, null until the image has loaded. A local file path gets `file://`. */
  val dataUrl: String?
    get() = image.dataUri?.let { if (it.startsWith("/")) "file://$it" else it }

  /** Loads the image, which fetches its file: its [dataUrl] is set once this returns. */
  suspend fun load() {
    image.load().getOrThrow()
  }

  /** The place a pixel shows, in WGS84. */
  suspend fun imageToLocation(coordinate: Map<String, Any?>): Map<String, Any?> {
    val pixel = DoubleXY(
      (coordinate["x"] as? Number)?.toDouble() ?: 0.0,
      (coordinate["y"] as? Number)?.toDouble() ?: 0.0,
    )
    val location = image.imageToLocation(pixel).getOrThrow()
    val wgs84 = GeometryEngine.projectOrNull(location, SpatialReference.wgs84()) as? Point ?: location
    return dictFromGeometry(wgs84) - "type"
  }

  /** The pixel that shows a location. */
  suspend fun locationToImage(location: Map<String, Any?>): Map<String, Any?> {
    val point = geometryFromDict(location + ("type" to "point")) as Point
    val pixel = image.locationToImage(point).getOrThrow()
    return mapOf("x" to pixel.x, "y" to pixel.y)
  }
}

/** The image search, sequence and footprints of an oriented imagery layer, for its [LayerRef]. */
internal class OrientedImagery(private val context: AppContext, private val layer: OrientedImageryLayer) {
  suspend fun searchImages(location: Map<String, Any?>, parameters: Map<String, Any?>?): List<Map<String, Any?>> {
    val point = geometryFromDict(location + ("type" to "point")) as Point
    val search = OrientedImageSearchParameters().apply {
      (parameters?.get("maxResults") as? Number)?.let { maxResults = it.toInt() }
      (parameters?.get("applyHeightFilter") as? Boolean)?.let { applyHeightFilter = it }
    }
    layer.load().getOrThrow()
    return layer.searchImages(point, search).getOrThrow().map { serialize(it) }
  }

  suspend fun getImageForFeature(feature: FeatureRef): Map<String, Any?> {
    layer.load().getOrThrow()
    return serialize(layer.fetchImageForFeature(feature.feature).getOrThrow())
  }

  suspend fun getAdjacentImage(image: OrientedImageRef, step: String): Map<String, Any?> {
    val direction = if (step == "previous") SequenceStep.Previous else SequenceStep.Next
    return serialize(layer.fetchAdjacentImage(image.image, direction).getOrThrow())
  }

  suspend fun supportsSequentialNavigation(): Boolean {
    layer.load().getOrThrow()
    return layer.supportsSequentialNavigation
  }

  /**
   * Replaces the layer's footprints, one per image with its options at the same index; each is
   * worked out before any is shown.
   */
  suspend fun setVisibleFootprints(images: List<OrientedImageRef>, footprints: List<Map<String, Any?>>) {
    val built = images.zip(footprints).map { (image, dict) ->
      // A footprint is worked out from the loaded image: an image straight from a search has none.
      image.load()
      val footprint = OrientedImageFootprint(image.image)
      colorOf(dict["fillColor"])?.let { footprint.fillColor = it }
      colorOf(dict["outlineColor"])?.let { footprint.outlineColor = it }
      val view = dict["view"] as? Map<*, *>
      val corners = dict["imageCoordinates"] as? List<*>
      if (view != null) {
        footprint.updateFootprint(
          view.number("yaw"),
          view.number("pitch"),
          view.number("horizontalFieldOfView"),
          view.number("verticalFieldOfView"),
        ).getOrThrow()
      } else if (corners != null) {
        val pixels = corners.mapNotNull { corner ->
          (corner as? Map<*, *>)?.let { DoubleXY(it.number("x"), it.number("y")) }
        }
        footprint.updateFootprint(pixels).getOrThrow()
      }
      footprint
    }
    layer.visibleFootprints.clear()
    layer.visibleFootprints.addAll(built)
  }

  private fun serialize(image: OrientedImage): Map<String, Any?> {
    val ref = OrientedImageRef(context, image)
    return mapOf(
      "type" to image.type.jsName(),
      "dataUrl" to ref.dataUrl,
      "geometry" to image.geometry?.let { geometry ->
        dictFromGeometry(GeometryEngine.projectOrNull(geometry, SpatialReference.wgs84()) ?: geometry)
      },
      "attributes" to serializeAttributes(image.attributes),
      "ref" to ref,
    )
  }
}

private fun Map<*, *>.number(key: String): Double = (this[key] as? Number)?.toDouble() ?: 0.0

/** [OrientedImageType] as the JS `OrientedImageType`; null for `Unknown`, as Swift's nil kind. */
private fun OrientedImageType?.jsName(): String? = when (this) {
  OrientedImageType.Aerial360Video -> "aerial-360-video"
  OrientedImageType.AerialFrameVideo -> "aerial-frame-video"
  OrientedImageType.Horizontal -> "horizontal"
  OrientedImageType.Image360 -> "image-360"
  OrientedImageType.Inspection -> "inspection"
  OrientedImageType.Nadir -> "nadir"
  OrientedImageType.Oblique -> "oblique"
  OrientedImageType.Terrestrial360Video -> "terrestrial-360-video"
  OrientedImageType.TerrestrialFrameVideo -> "terrestrial-frame-video"
  else -> null
}
