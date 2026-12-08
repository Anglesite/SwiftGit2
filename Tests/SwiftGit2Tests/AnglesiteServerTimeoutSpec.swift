//
//  AnglesiteServerTimeoutSpec.swift
//  SwiftGit2Tests
//
//  Coverage for `SwiftGit2SetServerTimeouts` (Anglesite-app#2406): the limits round-trip
//  through libgit2, and a remote that accepts a connection but never answers fails with
//  `GIT_TIMEOUT` instead of waiting without end.
//
//  .serialized: the timeouts are process-wide libgit2 state; each test puts the defaults back.

import Foundation
import Testing
import Clibgit2
import SwiftGit2

@Suite("Anglesite server timeouts", .serialized) final class AnglesiteServerTimeoutSpec {

	deinit {
		_ = SwiftGit2SetServerTimeouts(.systemDefault)
	}

	@Test("the limits round-trip through libgit2")
	func roundTrip() throws {
		let limits = ServerTimeouts(connect: 1_500, read: 2_500)
		try SwiftGit2SetServerTimeouts(limits).get()
		#expect(try SwiftGit2ServerTimeouts().get() == limits)
		try SwiftGit2SetServerTimeouts(.systemDefault).get()
		#expect(try SwiftGit2ServerTimeouts().get() == .systemDefault)
	}

	@Test("a negative limit is refused and changes nothing")
	func negative() throws {
		try SwiftGit2SetServerTimeouts(ServerTimeouts(connect: 1_000, read: 1_000)).get()
		guard case .failure = SwiftGit2SetServerTimeouts(ServerTimeouts(connect: -1, read: 5)) else {
			Issue.record("expected a failure"); return
		}
		#expect(try SwiftGit2ServerTimeouts().get() == ServerTimeouts(connect: 1_000, read: 1_000))
	}

	@Test("a remote that never answers fails with GIT_TIMEOUT")
	func silentRemote() throws {
		let listener = try SilentListener()
		defer { listener.close() }
		try SwiftGit2SetServerTimeouts(ServerTimeouts(connect: 2_000, read: 300)).get()
		defer { _ = SwiftGit2SetServerTimeouts(.systemDefault) }

		var remote: OpaquePointer?
		let url = "http://127.0.0.1:\(listener.port)/site.git"
		#expect(git_remote_create_detached(&remote, url) == GIT_OK.rawValue)
		defer { git_remote_free(remote) }

		let start = Date()
		let status = git_remote_connect(remote, GIT_DIRECTION_FETCH, nil, nil, nil)
		#expect(status == GIT_TIMEOUT.rawValue)
		#expect(Date().timeIntervalSince(start) < 10, "the read limit, not the system, ended the wait")
	}
}

/// A TCP socket on 127.0.0.1 that listens but never accepts or answers: the kernel completes
/// the handshake from the backlog, so a client connects and then waits on its first read.
private final class SilentListener {
	let descriptor: Int32
	let port: UInt16

	init() throws {
		descriptor = socket(AF_INET, SOCK_STREAM, 0)
		guard descriptor >= 0 else { throw POSIXError(.EIO) }
		var address = sockaddr_in()
		address.sin_family = sa_family_t(AF_INET)
		address.sin_addr.s_addr = inet_addr("127.0.0.1")
		address.sin_port = 0
		let bound = withUnsafePointer(to: &address) {
			$0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
				bind(descriptor, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
			}
		}
		guard bound == 0, listen(descriptor, 4) == 0 else { Darwin.close(descriptor); throw POSIXError(.EADDRINUSE) }
		var length = socklen_t(MemoryLayout<sockaddr_in>.size)
		let named = withUnsafeMutablePointer(to: &address) {
			$0.withMemoryRebound(to: sockaddr.self, capacity: 1) { getsockname(descriptor, $0, &length) }
		}
		guard named == 0 else { Darwin.close(descriptor); throw POSIXError(.EIO) }
		port = UInt16(bigEndian: address.sin_port)
	}

	func close() { Darwin.close(descriptor) }
}
