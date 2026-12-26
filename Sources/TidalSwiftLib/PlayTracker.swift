//
//  PlayTracker.swift
//  TidalSwiftLib
//

import Foundation

/// Measures how a track is played, to report it with ``Session/report(_:appName:appVersion:)``.
///
/// Tell it whenever the player starts, stops or seeks. It goes by the clock, so only time the track really played counts.
///
/// ```swift
/// var tracker = PlayTracker(track: track, stream: stream, source: .album(album.id))
/// tracker.resume()
/// // When the player pauses, buffers or seeks: tracker.pause(), tracker.resume(), tracker.seek(to: 90)
/// if let play = tracker.finish() {
/// 	let report = await session.report([play], appName: "My Player", appVersion: "1.0")
/// }
/// ```
public struct PlayTracker {
	/// Tidal counts a play after 30 seconds
	static let minimumListeningTime: TimeInterval = 30
	
	/// The date for Tidal, and a clock to measure with, which stands still while the computer sleeps
	struct Moment {
		let date: Date
		let uptime: TimeInterval
		
		static var now: Moment {
			Moment(date: Date(), uptime: ProcessInfo.processInfo.systemUptime)
		}
	}
	
	private let trackId: Int
	private let duration: TimeInterval
	private let source: PlaySource?
	private let audioQuality: AudioQuality
	private let audioMode: AudioMode
	
	private var playId: UUID
	private var start: (date: Date, position: TimeInterval)?
	private var actions: [Play.Action] = []
	private var position: TimeInterval = 0
	private var listeningTime: TimeInterval = 0
	/// When the position was last updated. Nil while the player isn't playing.
	private var playingSince: TimeInterval?
	
	/// - Parameter stream: What the player plays, from Tidal or stored before
	/// - Parameter source: What the track is played from, or nil if it's played on its own
	public init(track: Track, stream: AudioStream, source: PlaySource?) {
		trackId = track.id
		duration = TimeInterval(track.duration)
		self.source = source
		audioQuality = stream.audioQuality ?? .high
		audioMode = stream.isDolbyAtmos ? .dolbyAtmos : .stereo
		playId = stream.playbackSessionId ?? UUID()
	}
	
	/// The player started playing, also after buffering
	public mutating func resume() {
		resume(at: .now)
	}
	
	/// The player paused or has to buffer
	public mutating func pause() {
		pause(at: .now)
	}
	
	/// The player moved to another position, in seconds
	public mutating func seek(to position: TimeInterval) {
		seek(to: position, at: .now)
	}
	
	/// The track ended or something else is played. The tracker then starts over, for when the track is repeated.
	/// - Returns: Nil if the track was played for too short to count
	public mutating func finish() -> Play? {
		finish(at: .now)
	}
	
	mutating func resume(at moment: Moment) {
		guard playingSince == nil else { return }
		playingSince = moment.uptime
		if start == nil {
			start = (moment.date, position)
		} else {
			add(.start, at: moment)
		}
	}
	
	mutating func pause(at moment: Moment) {
		guard playingSince != nil else { return }
		advance(to: moment)
		playingSince = nil
		add(.stop, at: moment)
	}
	
	mutating func seek(to position: TimeInterval, at moment: Moment) {
		let wasPlaying = playingSince != nil
		pause(at: moment)
		self.position = limited(position)
		if wasPlaying {
			resume(at: moment)
		}
	}
	
	mutating func finish(at moment: Moment) -> Play? {
		advance(to: moment)
		defer {
			playId = UUID()
			start = nil
			actions = []
			position = 0
			listeningTime = 0
			playingSince = nil
		}
		// Tracks shorter than that count when they are played to the end, their duration being rounded
		let neededTime = duration > 0 ? min(Self.minimumListeningTime, duration - 1) : Self.minimumListeningTime
		guard let start, listeningTime >= neededTime else { return nil }
		return Play(
			id: playId,
			eventId: UUID(),
			trackId: trackId,
			source: source,
			startDate: start.date,
			endDate: moment.date,
			startPosition: start.position,
			endPosition: position,
			actions: actions,
			audioQuality: audioQuality,
			audioMode: audioMode
		)
	}
	
	private mutating func advance(to moment: Moment) {
		guard let playingSince else { return }
		let elapsed = max(moment.uptime - playingSince, 0)
		listeningTime += elapsed
		position = limited(position + elapsed)
		self.playingSince = moment.uptime
	}
	
	private func limited(_ position: TimeInterval) -> TimeInterval {
		duration > 0 ? min(max(position, 0), duration) : max(position, 0)
	}
	
	private mutating func add(_ kind: Play.Action.Kind, at moment: Moment) {
		actions.append(Play.Action(kind: kind, date: moment.date, position: position))
	}
}
