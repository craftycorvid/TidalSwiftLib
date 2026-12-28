//
//  FeedActivity.swift
//  TidalSwiftLib
//

import Foundation

/// A new release in the feed
nonisolated public struct FeedActivity: Equatable, Identifiable, Sendable {
	public var id: Int { album.id }
	public let album: Album
	/// The day of the release
	public let date: Date
	/// Whether it was already shown in one of Tidal's own apps. Loading the feed here doesn't mark it.
	public let isSeen: Bool
}

/// Tidal's answer with the feed (api.tidal.com/v2/feed/activities)
nonisolated struct FeedResponse: Decodable, Sendable {
	struct Entry: Decodable, Sendable {
		/// Nil if it's of a kind the library doesn't use
		let activity: FeedActivity?
		
		private enum CodingKeys: String, CodingKey {
			case followableActivity, seen
		}
		
		private enum ActivityKeys: String, CodingKey {
			case activityType, album, occurredAt
		}
		
		init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			guard let details = try? container.nestedContainer(keyedBy: ActivityKeys.self, forKey: .followableActivity),
				  try details.decodeIfPresent(String.self, forKey: .activityType) == "NEW_ALBUM_RELEASE" else {
				activity = nil
				return
			}
			activity = FeedActivity(
				album: try details.decode(Album.self, forKey: .album),
				date: try details.decode(Date.self, forKey: .occurredAt),
				isSeen: try container.decodeIfPresent(Bool.self, forKey: .seen) ?? true
			)
		}
	}
	
	let activities: [Entry]
}
