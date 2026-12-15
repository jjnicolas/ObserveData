import Foundation
import SwiftData

/// The grid thumbnail of a `PhotoObservation`, kept in its own table.
///
/// Thumbnails used to live in `PhotoObservation.thumbnailData`. Despite
/// `.externalStorage`, Core Data keeps blobs under its size threshold inline in
/// the SQLite row, so the ~90 KB thumbnails sat inside almost every observation
/// row and every list fetch read them all (~78 MB for ~900 observations).
/// Keeping them here leaves observation rows small; a thumbnail is read only
/// when a grid cell needs it.
///
/// CloudKit rules apply: every property has a default or is optional, and the
/// relationship is optional.
@Model
public final class ObservationThumbnail {
    /// `id` of the owning observation. Duplicates the relationship so a
    /// thumbnail can be fetched by observation without loading the observation,
    /// and so orphans left by concurrent migrations on two devices can be
    /// matched back to their observation.
    public var observationID: UUID?

    /// Encoded JPEG thumbnail (see `ThumbnailGenerator`).
    @Attribute(.externalStorage)
    public var data: Data?

    /// Inverse of `PhotoObservation.thumbnail`.
    public var observation: PhotoObservation?

    public init(observationID: UUID?, data: Data?) {
        self.observationID = observationID
        self.data = data
    }
}
