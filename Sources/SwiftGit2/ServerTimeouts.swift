import Foundation
import Clibgit2
import CSwiftGit2Options

/// libgit2's process-wide limits for talking to a remote, in milliseconds; `0` is the system
/// default. libgit2 sets no limit of its own, so a stalled connection (a captive portal, a
/// dropped link) can keep a fetch, push or `git_remote_connect` waiting for a very long time.
/// A call that runs past a limit fails with `GIT_TIMEOUT` (see `NSError.isLibGit2Timeout`).
///
/// - `connect`: how long to try to open a connection. The system can cap this (typically at
///   75 seconds).
/// - `read`: how long one read from, or write to, the remote may wait. It is per operation,
///   not for the whole transfer, so a large push that keeps moving is not cut off.
///
/// Added for anglesite/SwiftGit2 (Anglesite-app#2406).
public struct ServerTimeouts: Equatable, Sendable {
	public var connect: Int
	public var read: Int

	public init(connect: Int, read: Int) {
		self.connect = connect
		self.read = read
	}

	/// libgit2's defaults: no limit beyond the system's.
	public static let systemDefault = ServerTimeouts(connect: 0, read: 0)
}

/// Sets libgit2's server timeouts for every later remote operation in this process. Values
/// below 0 are rejected. Added for anglesite/SwiftGit2 (Anglesite-app#2406).
public func SwiftGit2SetServerTimeouts(_ timeouts: ServerTimeouts) -> Result<(), NSError> {
	LibGit2Bootstrap.ensureInitialized
	guard let connect = Int32(exactly: timeouts.connect), let read = Int32(exactly: timeouts.read),
	      connect >= 0, read >= 0 else {
		return .failure(NSError(
			domain: libGit2ErrorDomain, code: Int(GIT_EINVALID.rawValue),
			userInfo: [NSLocalizedDescriptionKey: "Server timeouts must be 0 or more milliseconds."]))
	}
	var status = swiftgit2_set_server_connect_timeout(connect)
	guard status == GIT_OK.rawValue else {
		return .failure(NSError(gitError: status, pointOfFailure: "git_libgit2_opts(GIT_OPT_SET_SERVER_CONNECT_TIMEOUT)"))
	}
	status = swiftgit2_set_server_timeout(read)
	guard status == GIT_OK.rawValue else {
		return .failure(NSError(gitError: status, pointOfFailure: "git_libgit2_opts(GIT_OPT_SET_SERVER_TIMEOUT)"))
	}
	return .success(())
}

/// libgit2's current server timeouts. Added for anglesite/SwiftGit2 (Anglesite-app#2406).
public func SwiftGit2ServerTimeouts() -> Result<ServerTimeouts, NSError> {
	LibGit2Bootstrap.ensureInitialized
	var connect: Int32 = 0
	var read: Int32 = 0
	var status = swiftgit2_get_server_connect_timeout(&connect)
	guard status == GIT_OK.rawValue else {
		return .failure(NSError(gitError: status, pointOfFailure: "git_libgit2_opts(GIT_OPT_GET_SERVER_CONNECT_TIMEOUT)"))
	}
	status = swiftgit2_get_server_timeout(&read)
	guard status == GIT_OK.rawValue else {
		return .failure(NSError(gitError: status, pointOfFailure: "git_libgit2_opts(GIT_OPT_GET_SERVER_TIMEOUT)"))
	}
	return .success(ServerTimeouts(connect: Int(connect), read: Int(read)))
}
