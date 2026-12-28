//
//  Search.swift
//  TidalSwiftLib
//
//  Created by Melvin Gundlach on 01.08.20.
//  Copyright © 2020 Melvin Gundlach. All rights reserved.
//

import Foundation

nonisolated public struct TopHit: Codable, Equatable, Sendable {
	public let value: TopHitValue
	public let type: String
}

nonisolated public struct TopHitValue: Codable, Equatable, Sendable {
	public let id: Int?
	public let uuid: String?
	public let popularity: Int
}

nonisolated struct SearchResult: Decodable {
	let artists: Artists
	let albums: Albums
	let playlists: Playlists
	let tracks: Tracks
	let videos: Videos
	let topHit: TopHit?
}

nonisolated public struct SearchResponse: Codable, Equatable, Sendable {
	public let artists: [Artist]
	public let albums: [Album]
	public let playlists: [Playlist]
	public let tracks: [Track]
	public let videos: [Video]
	public let topHit: TopHit?
}
