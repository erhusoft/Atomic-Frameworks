import Foundation

/// When each node appeared, and how to step through it.
public struct ForceGraphTimeline: Equatable, Sendable {
    public struct Bucket: Equatable, Sendable {
        public let label: String
        public let end: Double
        public let added: Int
    }

    public let keys: [String: Double]
    public let isDate: Bool
    public let range: ClosedRange<Double>

    init(keys: [String: Double], isDate: Bool) {
        self.keys = keys
        self.isDate = isDate
        let values = keys.values
        range = (values.min() ?? 0)...(values.max() ?? 0)
    }

    public var span: Double { max(range.upperBound - range.lowerBound, 1e-9) }

    public func visibleIDs(at time: Double) -> Set<String> {
        Set(keys.filter { $0.value <= time }.map(\.key))
    }

    public func newIDs(at time: Double, window: Double) -> Set<String> {
        Set(keys.filter { $0.value <= time && $0.value > time - window }.map(\.key))
    }

    public func buckets(maximum: Int = 24) -> [Bucket] {
        guard !keys.isEmpty else { return [] }
        if isDate && span < 86_400 * 2 {
            // Within a day or two: equal time steps labeled with the time of day.
            let formatter = DateFormatter()
            formatter.dateFormat = span < 86_400 ? "HH:mm" : "d MMM HH:mm"
            return equalSteps(maximum: maximum) { _, end in formatter.string(from: Date(timeIntervalSince1970: end)) }
        }
        if isDate {
            let calendar = Calendar(identifier: .gregorian)
            let daily = span < 86_400 * 62
            let formatter = DateFormatter()
            formatter.dateFormat = daily ? "d MMM yyyy" : "MMM yyyy"
            var groups: [Date: (end: Double, count: Int)] = [:]
            for value in keys.values {
                let date = Date(timeIntervalSince1970: value)
                let start = daily ? calendar.startOfDay(for: date)
                    : calendar.date(from: calendar.dateComponents([.year, .month], from: date)) ?? date
                let current = groups[start] ?? (value, 0)
                groups[start] = (max(current.end, value), current.count + 1)
            }
            return groups.sorted { $0.key < $1.key }.map {
                Bucket(label: formatter.string(from: $0.key), end: $0.value.end, added: $0.value.count)
            }
        }
        return equalSteps(maximum: maximum) { index, _ in "Step \(index + 1)" }
    }

    private func equalSteps(maximum: Int, label: (Int, Double) -> String) -> [Bucket] {
        let steps = max(1, min(maximum, keys.count))
        let width = span / Double(steps)
        var counts = [Int](repeating: 0, count: steps)
        for value in keys.values {
            counts[min(steps - 1, Int((value - range.lowerBound) / max(width, 1e-9)))] += 1
        }
        return counts.enumerated().map { index, count in
            let end = index == steps - 1 ? range.upperBound : range.lowerBound + width * Double(index + 1)
            return Bucket(label: label(index, end), end: end, added: count)
        }
    }

    public func label(for time: Double) -> String {
        guard isDate else { return "Step \(Int((time - range.lowerBound).rounded()) + 1)" }
        let formatter = DateFormatter()
        formatter.dateStyle = .medium
        formatter.timeStyle = span < 86_400 * 3 ? .short : .none
        return formatter.string(from: Date(timeIntervalSince1970: time))
    }
}

/// Reads when each mapped source file was last modified, so the history mode can replay how the code grew.
enum MapTimeline {
    static func keys(for map: ProjectMap, mapURL: URL?) -> (keys: [String: Double], isDate: Bool) {
        let files = map.nodes.filter { $0.kind == .file && !$0.path.isEmpty }
        if let root = sourceRoot(for: files.map(\.path), map: map, mapURL: mapURL) {
            var dateByPath: [String: Double] = [:]
            for file in files {
                let url = root.appendingPathComponent(file.path)
                if let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate {
                    dateByPath[file.path] = date.timeIntervalSince1970
                }
            }
            if let earliest = dateByPath.values.min() {
                var keys: [String: Double] = [:]
                for node in map.nodes { keys[node.id] = dateByPath[node.path] ?? earliest }
                return (keys, true)
            }
        }
        var keys: [String: Double] = [:]
        for (index, node) in map.nodes.enumerated() { keys[node.id] = Double(index) }
        return (keys, false)
    }

    private static func sourceRoot(for paths: [String], map: ProjectMap, mapURL: URL?) -> URL? {
        let probes = Array(paths.prefix(6))
        guard !probes.isEmpty else { return nil }
        var candidates: [URL] = []
        if let source = map.sourceDirectory {
            let url = URL(fileURLWithPath: source, isDirectory: true)
            candidates += [url, url.deletingLastPathComponent(), url.deletingLastPathComponent().deletingLastPathComponent()]
        }
        if let directory = mapURL?.deletingLastPathComponent() {
            candidates.append(directory)
            let children = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: [.isDirectoryKey],
                                                                         options: [.skipsHiddenFiles])) ?? []
            candidates += children.filter { (try? $0.resourceValues(forKeys: [.isDirectoryKey]))?.isDirectory == true }
        }
        var best: (url: URL, hits: Int)?
        for candidate in candidates {
            let hits = probes.filter { FileManager.default.fileExists(atPath: candidate.appendingPathComponent($0).path) }.count
            if hits > (best?.hits ?? 0) { best = (candidate, hits) }
        }
        return best?.url
    }
}
