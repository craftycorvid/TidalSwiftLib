//
//  Play.swift
//  TidalSwiftLib
//

import Foundation

/// What a track was played from, which Tidal lists in Recently played
nonisolated public enum PlaySource: Codable, Hashable, Sendable {
	case album(Int)
	case playlist(String)
	case mix(String)
	case artist(Int)
}

/// A finished play of a track, as a ``PlayTracker`` measured it.
/// It can be stored to report it later, e.g. after playing offline.
nonisolated public struct Play: Codable, Equatable, Identifiable, Sendable {
	/// A change during the play. A seek is a stop at the old position and a start at the new one.
	struct Action: Codable, Equatable, Sendable {
		enum Kind: String, Codable, Sendable {
			case start = "PLAYBACK_START"
			case stop = "PLAYBACK_STOP"
		}
		
		let kind: Kind
		let date: Date
		let position: TimeInterval
	}
	
	/// The ID the stream was requested with, if this is its first play
	public let id: UUID
	/// Stays the same when the play is sent again, so Tidal can tell that it's the same one
	let eventId: UUID
	public let trackId: Int
	/// Nil if the track was played on its own, e.g. from search results
	public let source: PlaySource?
	public let startDate: Date
	public let endDate: Date
	let startPosition: TimeInterval
	let endPosition: TimeInterval
	let actions: [Action]
	let audioQuality: AudioQuality
	let audioMode: AudioMode
}

/// What happened to the plays given to ``Session/report(_:appName:appVersion:)``
nonisolated public struct PlayReport: Sendable {
	/// Tidal has them, so they mustn't be reported again
	public internal(set) var accepted: [Play] = []
	/// Tidal couldn't read them and wouldn't the next time either
	public internal(set) var rejected: [Play] = []
	/// To be reported again later, e.g. because there was no connection
	public internal(set) var unsent: [Play] = []
}
