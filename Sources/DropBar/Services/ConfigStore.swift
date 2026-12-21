import Foundation

struct ConfigStore: Sendable {
    private let directory = URL.applicationSupportDirectory
        .appending(path: "DropBar/Configs", directoryHint: .isDirectory)

    func load() -> [StoredConfig] {
        storedFiles()
            .compactMap { url in
                guard let id = UUID(uuidString: url.deletingPathExtension().lastPathComponent),
                      let data = try? Data(contentsOf: url),
                      let config = try? JSONDecoder().decode(SxcuConfig.self, from: data)
                else { return nil }
                return StoredConfig(id: id, config: config)
            }
            .sorted {
                $0.config.displayName.localizedStandardCompare($1.config.displayName) == .orderedAscending
            }
    }

    func importConfig(from source: URL) throws -> Bool {
        let data = try Data(contentsOf: source)
        // Validate before saving anything.
        _ = try JSONDecoder().decode(SxcuConfig.self, from: data)

        // Skip files that were already imported.
        if storedFiles().contains(where: { (try? Data(contentsOf: $0)) == data }) { return false }

        let fileManager = FileManager.default
        try fileManager.createDirectory(
            at: directory,
            withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700]
        )
        let destination = fileURL(for: UUID())
        try data.write(to: destination, options: .atomic)
        // Configs contain API tokens: readable by the current user only.
        try fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: destination.path)

        return true
    }

    func remove(id: UUID) throws {
        try FileManager.default.removeItem(at: fileURL(for: id))
    }

    private func fileURL(for id: UUID) -> URL {
        directory.appending(path: "\(id.uuidString).sxcu")
    }

    private func storedFiles() -> [URL] {
        let files = try? FileManager.default.contentsOfDirectory(
            at: directory,
            includingPropertiesForKeys: nil
        )
        return files?.filter { $0.pathExtension == "sxcu" } ?? []
    }
}