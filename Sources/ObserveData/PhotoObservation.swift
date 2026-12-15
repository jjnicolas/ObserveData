import CoreLocation
import GridNavigation
import OSLog
import SwiftData

@Model
public final class PhotoObservation: GridNavigable, Identifiable {
    public var id: UUID = UUID()
    public var timestamp: Date = Date()
    public var name: String = ""
    @Relationship public var species: Species?
    public var latitude: Double?
    public var longitude: Double?
    public var elevation: Double? // Elevation in meters from photo EXIF or device

    /// Human-readable place name resolved from `latitude`/`longitude` via reverse
    /// geocoding (e.g. "San Diego Zoo Safari Park"). Lazily populated the first
    /// time the detail view opens for an observation with coordinates; cleared
    /// when coordinates change so it gets re-resolved. `nil` means "not yet
    /// resolved" — never an empty string.
    public var locationName: String?

    /// Seconds east of UTC for the photo's original capture timezone, when known.
    /// `timestamp` is always an absolute UTC instant; this offset is used purely
    /// for display so the photo shows at the same wall-clock time as in Photos.app
    /// regardless of where the user currently is. `nil` for older rows imported
    /// before the field existed — display falls back to the device's current zone.
    public var timezoneOffsetSeconds: Int?

    // Full resolution photo data
    @Attribute(.externalStorage)
    public var photoData: Data?

    /// Legacy thumbnail storage — read-only for new code.
    ///
    /// Thumbnails now live in `thumbnail` (`ObservationThumbnail`). This column is
    /// kept so older app versions and unmigrated rows still work; the app's
    /// migration moves any data found here into `thumbnail` and sets this to nil,
    /// which is what keeps observation rows small. Write thumbnails with
    /// `setThumbnail(_:)`, read them with `thumbnailBytes`.
    @Attribute(.externalStorage)
    public var thumbnailData: Data?

    /// The grid thumbnail, stored in its own table. Deleted with the observation.
    @Relationship(deleteRule: .cascade, inverse: \ObservationThumbnail.observation)
    public var thumbnail: ObservationThumbnail?

    public init(
        id: UUID? = nil,
        timestamp: Date = .now,
        name: String = "",
        species: Species? = Species(),
        photoData: Data? = Data(),
        thumbnailData: Data? = Data(),
        location: CLLocationCoordinate2D? = CLLocationCoordinate2D(latitude: 0, longitude: 0),
        elevation: Double? = nil,
        timezoneOffsetSeconds: Int? = nil,
        locationName: String? = nil
    ) {
        self.id = id ?? UUID()
        self.timestamp = timestamp
        self.name = name
        self.species = species
        self.photoData = photoData
        self.thumbnailData = nil
        if let thumbnailData, !thumbnailData.isEmpty {
            self.thumbnail = ObservationThumbnail(observationID: self.id, data: thumbnailData)
        }
        self.latitude = location?.latitude
        self.longitude = location?.longitude
        self.elevation = elevation
        self.timezoneOffsetSeconds = timezoneOffsetSeconds
        self.locationName = locationName
    }

    /// The thumbnail bytes: from `thumbnail`, or from the legacy column for rows
    /// not migrated yet. Reading it loads the data; prefer a background context
    /// for many observations.
    public var thumbnailBytes: Data? {
        if let data = thumbnail?.data, !data.isEmpty { return data }
        if let data = thumbnailData, !data.isEmpty { return data }
        return nil
    }

    /// True when this row still carries a thumbnail in the legacy column.
    public var hasLegacyThumbnail: Bool {
        thumbnailData != nil
    }

    /// Stores `data` as this observation's thumbnail and clears the legacy column.
    ///
    /// Reuses the existing `ObservationThumbnail` when there is one, so a crop or
    /// rotate doesn't create a second record to sync. `nil` or empty data removes
    /// the thumbnail's bytes.
    public func setThumbnail(_ data: Data?) {
        let bytes = (data?.isEmpty == false) ? data : nil
        if let thumbnail {
            thumbnail.data = bytes
            if thumbnail.observationID != id { thumbnail.observationID = id }
        } else if let bytes {
            thumbnail = ObservationThumbnail(observationID: id, data: bytes)
        }
        if thumbnailData != nil { thumbnailData = nil }
    }

    /// Moves a legacy thumbnail into `thumbnail` and clears the legacy column.
    ///
    /// When a `thumbnail` already exists (e.g. created by another device's
    /// migration and synced here), it wins and the legacy bytes are dropped.
    /// Returns true when the row changed.
    @discardableResult
    public func migrateLegacyThumbnail() -> Bool {
        guard let legacy = thumbnailData else { return false }
        if thumbnail == nil, !legacy.isEmpty {
            thumbnail = ObservationThumbnail(observationID: id, data: legacy)
        }
        thumbnailData = nil
        return true
    }

    /// TimeZone reconstructed from the stored offset, or nil when unknown
    /// (display sites should fall back to `.current` in that case).
    public var captureTimeZone: TimeZone? {
        guard let timezoneOffsetSeconds else { return nil }
        return TimeZone(secondsFromGMT: timezoneOffsetSeconds)
    }
}
