import Foundation
@testable import ObserveData
import SwiftData
import Testing

@MainActor
struct ObservationThumbnailTests {
    private func makeContext() throws -> ModelContext {
        let schema = Schema([PhotoObservation.self, Species.self, TaxonCommonName.self, ObservationThumbnail.self])
        let config = ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)
        return ModelContext(try ModelContainer(for: schema, configurations: [config]))
    }

    private let jpeg = Data(repeating: 0xAB, count: 1000)

    @Test func initStoresThumbnailInSeparateModel() throws {
        let context = try makeContext()
        let observation = PhotoObservation(name: "x", species: nil, thumbnailData: jpeg)
        context.insert(observation)
        try context.save()

        #expect(observation.thumbnailData == nil)
        #expect(observation.thumbnail?.data == jpeg)
        #expect(observation.thumbnail?.observationID == observation.id)
        #expect(observation.thumbnailBytes == jpeg)
        #expect(try context.fetchCount(FetchDescriptor<ObservationThumbnail>()) == 1)
    }

    @Test func initWithoutThumbnailCreatesNone() throws {
        let context = try makeContext()
        context.insert(PhotoObservation(name: "x", species: nil))
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ObservationThumbnail>()) == 0)
    }

    @Test func setThumbnailReusesExistingRecord() throws {
        let context = try makeContext()
        let observation = PhotoObservation(name: "x", species: nil, thumbnailData: jpeg)
        context.insert(observation)
        let replacement = Data(repeating: 0xCD, count: 500)
        observation.setThumbnail(replacement)
        try context.save()

        #expect(observation.thumbnail?.data == replacement)
        #expect(try context.fetchCount(FetchDescriptor<ObservationThumbnail>()) == 1)
    }

    @Test func migrateMovesLegacyBytes() throws {
        let context = try makeContext()
        let observation = PhotoObservation(name: "x", species: nil)
        context.insert(observation)
        observation.thumbnailData = jpeg // simulate a row written by an older app version
        try context.save()

        #expect(observation.hasLegacyThumbnail)
        #expect(observation.thumbnailBytes == jpeg)
        #expect(observation.migrateLegacyThumbnail())
        try context.save()

        #expect(observation.thumbnailData == nil)
        #expect(observation.thumbnail?.data == jpeg)
        #expect(!observation.migrateLegacyThumbnail())
    }

    @Test func migrateKeepsExistingThumbnail() throws {
        let context = try makeContext()
        let observation = PhotoObservation(name: "x", species: nil, thumbnailData: jpeg)
        context.insert(observation)
        observation.thumbnailData = Data(repeating: 0x01, count: 10)
        #expect(observation.migrateLegacyThumbnail())
        try context.save()

        #expect(observation.thumbnail?.data == jpeg)
        #expect(observation.thumbnailData == nil)
    }

    @Test func deletingObservationDeletesThumbnail() throws {
        let context = try makeContext()
        let observation = PhotoObservation(name: "x", species: nil, thumbnailData: jpeg)
        context.insert(observation)
        try context.save()
        context.delete(observation)
        try context.save()
        #expect(try context.fetchCount(FetchDescriptor<ObservationThumbnail>()) == 0)
    }
}
