//
//  HomeFeed.swift
//  TidalSwiftLib
//

import Foundation

/// The pages Tidal's own apps have on their home page
public enum HomeFeed: String, CaseIterable {
	/// Recently played and recommendations for the account
	case forYou = "static"
	/// Chosen by Tidal's editors
	case staffPicks = "editorial"
	/// Music that artists uploaded themselves
	case uploads
}

/// A titled list on the home page
public struct HomeFeedModule: Equatable, Identifiable {
	/// Tidal's name for it, like `CONTINUE_LISTEN_TO` for recently played
	public let id: String
	public let title: String
	public let subtitle: String?
	/// What the items were chosen for, like the album of "Because you listened to"
	public let context: PageItem?
	/// Only the first ones, unless it's complete. ``Session/homeFeedItems(of:)`` loads them all.
	public let items: [PageItem]
	/// The path of the whole list
	let viewAll: String?
	
	/// Whether there are no more items
	public var isComplete: Bool {
		viewAll == nil
	}
}

extension HomeFeedModule: Decodable {
	private enum CodingKeys: String, CodingKey {
		case moduleId, title, subtitle, header, items, viewAll
	}
	
	/// Leaves out items that can't be read, as the rest of the home page is still usable without them
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		title = try container.decodeIfPresent(String.self, forKey: .title) ?? ""
		id = try container.decodeIfPresent(String.self, forKey: .moduleId) ?? title
		subtitle = try container.decodeIfPresent(String.self, forKey: .subtitle)
		context = (try? container.decodeIfPresent(PageEntry.self, forKey: .header))?.item
		items = try container.decodeIfPresent([Lenient].self, forKey: .items)?.compactMap(\.entry?.item) ?? []
		viewAll = try container.decodeIfPresent(String.self, forKey: .viewAll)
	}
	
	private struct Lenient: Decodable {
		let entry: PageEntry?
		
		init(from decoder: Decoder) throws {
			entry = try? PageEntry(from: decoder)
		}
	}
}

/// A part of the home page
struct HomeFeedPage: Decodable {
	struct Page: Decodable {
		/// Nil for the last part
		let cursor: String?
	}
	
	let items: [HomeFeedModule]
	let page: Page?
}
