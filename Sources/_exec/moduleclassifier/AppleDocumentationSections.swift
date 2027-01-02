import Foundation
import Forma
import FormaJSON

/// Fetches Apple's App Store Connect API documentation hierarchy and maps
/// OpenAPI paths to the documentation sections that contain them.
enum AppleDocumentationSections {
    static let baseURL = URL(string: "https://developer.apple.com/tutorials/data")!
    static let rootURL = "/documentation/appstoreconnectapi"

    @Codable
    struct Sections {
        var source: String
        var fetchedAt: String?
        var paths: [String: [String]]
    }

    @Decodable
    fileprivate struct Page {
        var metadata: Metadata?
        var topicSections: [TopicSection]?
        var references: [String: Reference]?

        @Decodable
        struct Metadata {
            var role: String?
            var title: String?
        }

        @Decodable
        struct TopicSection {
            var title: String
            var identifiers: [String]?
        }

        @Decodable
        struct Reference {
            var title: String?
            var url: String?
            var role: String?
        }
    }

    /// Crawls the documentation tree breadth-first and returns the path to section mapping.
    ///
    /// The crawl is deterministic: the frontier and each batch of fetched pages are
    /// processed in URL order, and endpoints listed under several pages are resolved
    /// after the crawl instead of keeping whichever page happened to finish first.
    static func fetch() async throws -> Sections {
        var seen: Set<String> = [rootURL]
        var frontier: [(url: String, sections: [String])] = [(rootURL, [])]
        var candidates: [String: Set<[String]>] = [:]

        while !frontier.isEmpty {
            var next: [(url: String, sections: [String])] = []
            for chunk in frontier.sorted(by: { $0.url < $1.url }).chunked(into: 4) {
                let pages = try await withThrowingTaskGroup(of: (String, [String], Page).self) { group in
                    for item in chunk {
                        group.addTask {
                            (item.url, item.sections, try await fetchPage(item.url))
                        }
                    }
                    var results: [(String, [String], Page)] = []
                    for try await result in group {
                        results.append(result)
                    }
                    return results
                }

                for (_, sections, page) in pages.sorted(by: { $0.0 < $1.0 }) {
                    let references = page.references ?? [:]
                    for topic in page.topicSections ?? [] {
                        // `Endpoints` is a catch-all listing; attribute its endpoints to the parent section.
                        let path = topic.title == "Endpoints" ? sections : sections + [topic.title]
                        for identifier in topic.identifiers ?? [] {
                            guard let reference = references[identifier],
                                let referenceURL = reference.url,
                                referenceURL.hasPrefix(rootURL + "/")
                            else {
                                continue
                            }
                            if let endpoint = endpointKey(from: referenceURL) {
                                candidates[endpoint, default: []].insert(path)
                            } else if reference.role == "collection" || reference.role == "collectionGroup",
                                !seen.contains(referenceURL)
                            {
                                seen.insert(referenceURL)
                                next.append((referenceURL, path))
                            }
                        }
                    }
                }
            }
            frontier = next
        }

        var mapping: [String: [String]] = [:]
        for (endpoint, sections) in candidates {
            mapping[endpoint] = preferredSection(among: sections)
        }

        return Sections(
            source: baseURL.absoluteString + rootURL,
            fetchedAt: ISO8601DateFormatter().string(from: Date()),
            paths: mapping,
        )
    }

    /// Picks the most specific section path, breaking ties lexicographically.
    static func preferredSection(among sections: Set<[String]>) -> [String] {
        sections.sorted { lhs, rhs in
            if lhs.count != rhs.count {
                return lhs.count > rhs.count
            }
            return lhs.joined(separator: "/") < rhs.joined(separator: "/")
        }.first ?? []
    }

    /// Converts an endpoint page URL into a lowercase OpenAPI path key with a
    /// leading slash and generalized parameters.
    ///
    /// Parameter segments such as `_id_` are replaced by `{id}`:
    /// `get-v1-apps-_id_-subscriptiongroups` becomes `/v1/apps/{id}/subscriptiongroups`.
    static func endpointKey(from url: String) -> String? {
        guard let slug = url.split(separator: "/").last else {
            return nil
        }
        let parts = slug.split(separator: "-")
        guard let method = parts.first,
            ["get", "post", "patch", "delete", "put"].contains(String(method)),
            let version = parts.dropFirst().first,
            version.first == "v",
            version.dropFirst().allSatisfy(\.isNumber)
        else {
            return nil
        }
        let path = parts.dropFirst().map { part in
            part
                .replacing(/_(?<key>[^_]+)_/) { "{\($0.output.key)}" }
                .lowercased()
        }
        return "/" + path.joined(separator: "/")
    }

    private static func fetchPage(_ url: String) async throws -> Page {
        var request = URLRequest(url: baseURL.appending(path: url + ".json"))
        request.timeoutInterval = 30
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
            throw SectionError.fetchFailed(url)
        }
        return try FormaJSON::JSONDecoder().decode(Page.self, from: data)
    }
}

enum SectionError: Error, CustomStringConvertible {
    case fetchFailed(String)

    var description: String {
        switch self {
        case .fetchFailed(let url):
            "failed to fetch documentation page: \(url)"
        }
    }
}

extension Array {
    func chunked(into size: Int) -> [[Element]] {
        stride(from: 0, to: count, by: size).map {
            Array(self[$0..<Swift.min($0 + size, count)])
        }
    }
}
