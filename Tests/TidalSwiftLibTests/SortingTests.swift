//
//  SortingTests.swift
//  TidalSwiftLibTests
//

import Foundation
import Testing
@testable import TidalSwiftLib

@MainActor
struct SortingTests {
	struct Item: Equatable {
		let id: Int
		let title: String
		let number: Int
	}
	
	/// Many equal titles and numbers, in different cases
	static let items: [Item] = {
		let titles = ["beta", "Alpha", "ALPHA", "Émile", "zulu", "Zulu", "", "alpha 2", "Beta"]
		return (0..<500).map { Item(id: $0, title: titles[$0 * 7 % titles.count], number: $0 * 31 % 11) }
	}()
	
	@Test func sortsByTitleLikeComparingLowercasedTitles() {
		let expected = Self.items.sorted { $0.title.lowercased() < $1.title.lowercased() }
		#expect(Self.items.sorted(byTitle: \.title) == expected)
	}
	
	@Test func sortsByKeyAndThenByTitle() {
		let expected = Self.items.sorted { ($0.number, $0.title.lowercased()) < ($1.number, $1.title.lowercased()) }
		#expect(Self.items.sorted(by: \.number, thenByTitle: \.title) == expected)
	}
	
	@Test func sortsTracks() throws {
		let tracks = [
			try PlaylistImporterTests.track(id: 1, title: "beta", duration: 100),
			try PlaylistImporterTests.track(id: 2, title: "Alpha", duration: 200),
			try PlaylistImporterTests.track(id: 3, title: "Gamma", duration: 100),
			try PlaylistImporterTests.track(id: 4, title: "alpha", duration: 100)
		]
		#expect(tracks.sortedTracks(by: .dateAdded).map(\.id) == [1, 2, 3, 4])
		#expect(tracks.sortedTracks(by: .title).map(\.id) == [2, 4, 1, 3])
		#expect(tracks.sortedTracks(by: .duration).map(\.id) == [4, 1, 3, 2])
		// The same artist and album for all, so only the title counts
		#expect(tracks.sortedTracks(by: .artists).map(\.id) == [2, 4, 1, 3])
		#expect(tracks.sortedTracks(by: .album).map(\.id) == [2, 4, 1, 3])
	}
}
