import Foundation

struct BarbellRecord: Codable, Identifiable, Hashable {
    let id: UUID
    let createdAt: Date
    let videoName: String
    let analysis: BarbellAnalysis
    let diameterCM: Double?
    let settings: BarbellCaptureSettings?

    var videoURL: URL { BarbellRecords.directory(for: id).appendingPathComponent(videoName) }
}

enum BarbellRecords {
    private static var root: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(AppIdentifier.recordsFolder, isDirectory: true)
    }

    static func directory(for id: UUID) -> URL {
        root.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    static func load() -> [BarbellRecord] {
        let manager = FileManager.default
        guard let directories = try? manager.contentsOfDirectory(at: root, includingPropertiesForKeys: nil) else {
            return []
        }
        return directories.compactMap { folder in
            guard let data = try? Data(contentsOf: folder.appendingPathComponent(AppIdentifier.recordFile)),
                  let record = try? JSONDecoder().decode(BarbellRecord.self, from: data),
                  record.id.uuidString == folder.lastPathComponent,
                  manager.fileExists(atPath: record.videoURL.path) else { return nil }
            return record
        }
        .sorted { $0.createdAt > $1.createdAt }
    }

    static func save(
        url: URL, analysis: BarbellAnalysis, diameterCM: Double?, settings: BarbellCaptureSettings? = nil, previous: BarbellRecord? = nil
    ) throws -> BarbellRecord {
        let id = previous?.id ?? UUID()
        let folder = directory(for: id)
        let manager = FileManager.default

        let ext = url.pathExtension.isEmpty ? AppIdentifier.movieExtension : url.pathExtension
        let record = BarbellRecord(
            id: id, createdAt: previous?.createdAt ?? Date(),
            videoName: previous?.videoName ?? AppIdentifier.videoFile(extension: ext),
            analysis: analysis, diameterCM: diameterCM, settings: settings ?? previous?.settings
        )

        let isNew = previous == nil
        do {
            try manager.createDirectory(at: folder, withIntermediateDirectories: true)
            if isNew {
                try manager.copyItem(at: url, to: record.videoURL)
            }
            let payload = try JSONEncoder().encode(record)
            try payload.write(to: folder.appendingPathComponent(AppIdentifier.recordFile), options: .atomic)
            return record
        } catch {
            if isNew {
                try? manager.removeItem(at: folder)
            }
            throw error
        }
    }
}
