import Foundation

/// A concept from /api/v1/concepts/related (search hit).
nonisolated struct RelatedConcept: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    var name: String
    var auditStatus: String?
    var degree: Int?
}
nonisolated struct RelatedResponse: Codable, Sendable { var items: [RelatedConcept] }

/// A concept + its weighted neighbors from /api/v1/concepts/:id/neighbors.
nonisolated struct ConceptNode: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    var name: String
    var domainMix: [String]?
}
nonisolated struct NeighborConcept: Codable, Identifiable, Hashable, Sendable {
    var id: Int
    var name: String
    var domainMix: [String]?
    var edgeWeight: Double?
}
nonisolated struct NeighborsResponse: Codable, Sendable {
    var concept: ConceptNode
    var neighbors: [NeighborConcept]
}

/// Lightweight, Hashable navigation target for the explorer's NavigationStack
/// (the breadcrumb of traversed concepts).
nonisolated struct ConceptRef: Hashable, Identifiable, Sendable {
    var id: Int
    var name: String
}
