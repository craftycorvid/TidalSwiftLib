//
//  Track.swift
//  TidalSwiftLib
//
//  Created by Melvin Gundlach on 01.08.20.
//  Copyright © 2020 Melvin Gundlach. All rights reserved.
//

#if canImport(AVFoundation)
import AVFoundation
#endif
import Foundation

struct Tracks: @MainActor PagedList {
	let limit: Int
	let offset: Int
	let totalNumberOfItems: Int
	let items: [Track]
}

public struct TrackMixes: Codable {
	public let trackMix: String?
	
	enum CodingKeys: String, CodingKey {
		case trackMix = "TRACK_MIX"
	}
}

public struct Track: Codable, Equatable, Identifiable, Hashable {
	public let id: Int
	public let title: String
	public let duration: Int
	public let replayGain: Float
	public let peak: Float?
	public let allowStreaming: Bool
	public let streamReady: Bool
	public let streamStartDate: Date?
	public let premiumStreamingOnly: Bool?
	public let trackNumber: Int
	public let volumeNumber: Int
	public let version: String?
	public let popularity: Int
	public let copyright: String?
	public let description: String?
	public let url: URL
	public let isrc: String?
	public let editable: Bool
	public let explicit: Bool
	public let audioQuality: AudioQuality?
	public let audioModes: [AudioMode]?
	public let mediaMetadata: MediaMetadata?
	public let artist: Artist?
	public let artists: [Artist]
	public let album: Album
	public let mixes: TrackMixes?
	public let dateAdded: Date?
	public let index: Int?
	public let itemUuid: UUID?
	
	public func isInFavorites(session: Session) async -> Bool? {
		await session.favorites?.doFavoritesContainTrack(trackId: id)
	}
	
	public func getCoverUrl(session: Session, resolution: Int) -> URL? {
		album.getCoverUrl(session: session, resolution: resolution)
	}
	
	public func getCredits(session: Session) async -> [Credit]? {
		await session.trackCredits(trackId: id)
	}
	
	public func getLyrics(session: Session) async -> Lyrics? {
		await session.lyrics(trackId: id)
	}
	
	public var hasHiRes: Bool {
		mediaMetadata?.tags.contains("HIRES_LOSSLESS") ?? false
	}
	
	public var hasDolbyAtmos: Bool {
		audioModes?.contains(.dolbyAtmos) ?? false
	}
	
	public var hasStereo: Bool {
		guard let audioModes else { return true }
		return audioModes.contains(.stereo) || audioModes.contains(.mono)
	}
	
	/// Sony 360 Reality Audio can't be played, so a track needs at least one other mode
	public var isPlayable: Bool {
		streamReady && (audioModes?.contains { $0 != .sony360RealityAudio } ?? true)
	}
	
	/// Dolby Atmos is used when preferred or when the track has no stereo version.
	///
	/// Dolby Atmos needs the device login, Max, Low 320 and Low 96 the PKCE login. With both, High uses the device login.
	/// Without the PKCE login, the device login delivers High instead: it only gets the Low qualities encrypted, and Max as High anyway.
	public func audioStream(session: Session, audioQuality: AudioQuality, preferDolbyAtmos: Bool) async -> AudioStream? {
		let logins = session.loginKinds
		let playbackSessionId = UUID()
		if hasDolbyAtmos && (preferDolbyAtmos || !hasStereo) && logins.contains(.device) {
			if let url = await session.dolbyAtmosUrl(trackId: id, playbackSessionId: playbackSessionId) {
				var stream = AudioStream(url: url, pathExtension: "m4a", isDolbyAtmos: true)
				stream.playbackSessionId = playbackSessionId
				return stream
			}
		}
		// Tidal sends both logins stereo even for Atmos-only tracks
		if logins.contains(.pkce) && (audioQuality != .high || !logins.contains(.device)) {
			if let stream = await session.dashStream(trackId: id, audioQuality: audioQuality, playbackSessionId: playbackSessionId) {
				return stream
			}
		}
		guard let (url, deliveredQuality, sampleRate, bitDepth) = await session.audioUrl(trackId: id, audioQuality: .high, playbackSessionId: playbackSessionId) else {
			return nil
		}
		var stream = AudioStream(url: url, pathExtension: session.pathExtension(for: .high), isDolbyAtmos: false)
		stream.audioQuality = deliveredQuality
		stream.sampleRate = sampleRate
		stream.bitDepth = bitDepth
		stream.playbackSessionId = playbackSessionId
		return stream
	}
	
	public func radio(session: Session) async -> [Track]? {
		await session.trackRadio(trackId: id)
	}
	
	public static func == (lhs: Track, rhs: Track) -> Bool {
		lhs.id == rhs.id
	}
	
	public func hash(into hasher: inout Hasher) {
		hasher.combine(id)
	}
}

extension Track {
	/// The lists of Tidal's v2 API leave out the `url`, so it's filled in
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		id = try container.decode(Int.self, forKey: .id)
		title = try container.decode(String.self, forKey: .title)
		duration = try container.decode(Int.self, forKey: .duration)
		replayGain = try container.decode(Float.self, forKey: .replayGain)
		peak = try container.decodeIfPresent(Float.self, forKey: .peak)
		allowStreaming = try container.decode(Bool.self, forKey: .allowStreaming)
		streamReady = try container.decode(Bool.self, forKey: .streamReady)
		streamStartDate = try container.decodeIfPresent(Date.self, forKey: .streamStartDate)
		premiumStreamingOnly = try container.decodeIfPresent(Bool.self, forKey: .premiumStreamingOnly)
		trackNumber = try container.decode(Int.self, forKey: .trackNumber)
		volumeNumber = try container.decode(Int.self, forKey: .volumeNumber)
		version = try container.decodeIfPresent(String.self, forKey: .version)
		popularity = try container.decode(Int.self, forKey: .popularity)
		copyright = try container.decodeIfPresent(String.self, forKey: .copyright)
		description = try container.decodeIfPresent(String.self, forKey: .description)
		url = try container.decodeIfPresent(URL.self, forKey: .url) ?? URL(string: "http://www.tidal.com/track/\(id)")!
		isrc = try container.decodeIfPresent(String.self, forKey: .isrc)
		editable = try container.decode(Bool.self, forKey: .editable)
		explicit = try container.decode(Bool.self, forKey: .explicit)
		audioQuality = try container.decodeIfPresent(AudioQuality.self, forKey: .audioQuality)
		audioModes = try container.decodeIfPresent([AudioMode].self, forKey: .audioModes)
		mediaMetadata = try container.decodeIfPresent(MediaMetadata.self, forKey: .mediaMetadata)
		artist = try container.decodeIfPresent(Artist.self, forKey: .artist)
		artists = try container.decode([Artist].self, forKey: .artists)
		album = try container.decode(Album.self, forKey: .album)
		mixes = try container.decodeIfPresent(TrackMixes.self, forKey: .mixes)
		dateAdded = try container.decodeIfPresent(Date.self, forKey: .dateAdded)
		index = try container.decodeIfPresent(Int.self, forKey: .index)
		itemUuid = try container.decodeIfPresent(UUID.self, forKey: .itemUuid)
	}
}

public struct AudioStream {
	/// For DASH streams a URL with a custom scheme, which only ``makeAsset(options:)`` can play.
	/// Use ``download(to:)`` to store a stream.
	public let url: URL
	public let pathExtension: String
	public let isDolbyAtmos: Bool
	/// The quality Tidal delivers, which can be lower than the requested one. Nil if Tidal doesn't tell.
	public internal(set) var audioQuality: AudioQuality?
	/// In Hz, e.g. 44100. Nil if Tidal doesn't tell, as for Dolby Atmos.
	public internal(set) var sampleRate: Int?
	/// Bits per sample, 16 or 24. Nil if Tidal doesn't tell, as for AAC and Dolby Atmos.
	public internal(set) var bitDepth: Int?
	/// What the stream was requested with, so Tidal can match a reported play to it. Nil for stored streams.
	public internal(set) var playbackSessionId: UUID?
	/// Segments the stream consists of, if it isn't a single file
	let dashManifest: DASHManifest?
	private let trackId: Int?
	
	public init(url: URL, pathExtension: String, isDolbyAtmos: Bool, audioQuality: AudioQuality? = nil) {
		self.url = url
		self.pathExtension = pathExtension
		self.isDolbyAtmos = isDolbyAtmos
		self.audioQuality = audioQuality
		self.dashManifest = nil
		self.trackId = nil
	}
	
	init(trackId: Int, manifest: DASHManifest, isDolbyAtmos: Bool) {
		self.url = DASHStreamURL.url(trackId: trackId)
		self.pathExtension = manifest.isFLAC ? "flac" : "m4a"
		self.isDolbyAtmos = isDolbyAtmos
		self.dashManifest = manifest
		self.trackId = trackId
	}
	
	/// Whether the stream is split into segments, which AVPlayer only plays through ``makeAsset(options:)``
	public var isSegmented: Bool {
		dashManifest != nil
	}
	
#if canImport(AVFoundation)
	/// An asset AVPlayer can play, which a plain `AVURLAsset(url:)` isn't for DASH streams
	public func makeAsset(options: [String: Any]? = nil) -> AVURLAsset {
		if let dashManifest, let trackId {
			return DASHAsset(manifest: dashManifest, trackId: trackId, options: options)
		}
		return AVURLAsset(url: url, options: options)
	}
#endif
	
	/// Stores the stream in a single file, replacing an existing one
	public func download(to path: URL) async throws {
		if let dashManifest {
			try await DASHDownloader.download(dashManifest, to: path)
		} else {
			try await Network.download(url, path: path, overwrite: true)
		}
	}
}

struct TrackPlaybackInfo: Decodable {
	let audioMode: AudioMode
	let audioQuality: AudioQuality?
	/// Only for FLAC, like the bit depth
	let sampleRate: Int?
	let bitDepth: Int?
	let manifestMimeType: String
	let manifest: String
}

struct TrackManifest: Decodable {
	let codecs: String
	let encryptionType: String
	let urls: [URL]
}

public enum TrackSorting: Int, Codable {
	case dateAdded // to Favorites
	case title
	case artists
	case album
	case duration
	case popularity
	case albumReleaseDate
}

extension Array where Element == Track {
	public func sortedTracks(by sorting: TrackSorting) -> [Track] {
		switch sorting {
		case .dateAdded:
			return self
		case .title:
			return self.sorted { $0.title.lowercased() < $1.title.lowercased() }
		case .artists:
			return self.sorted {
				($0.artists.formArtistString().lowercased(), $0.title.lowercased()) <
					($1.artists.formArtistString().lowercased(), $1.title.lowercased())
			}
		case .album:
			return self.sorted {
				($0.album.title.lowercased(), $0.title.lowercased()) <
					($1.album.title.lowercased(), $1.title.lowercased())
			}
		case .duration:
			return self.sorted {
				($0.duration, $0.title.lowercased()) <
					($1.duration, $1.title.lowercased())
			}
		case .popularity:
			return self.sorted {
				($0.popularity, $0.title.lowercased()) <
					($1.popularity, $1.title.lowercased())
			}
		case .albumReleaseDate:
			return self.sorted {
				($0.album.releaseDate ?? Date.distantPast, $0.title.lowercased()) <
					($1.album.releaseDate ?? Date.distantPast, $1.title.lowercased())
			}
		}
	}
}
