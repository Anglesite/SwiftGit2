//
//  AnglesiteLibgit2V2Spec.swift
//  SwiftGit2Tests
//
//  Coverage for the move to libgit2 2.0 (Anglesite-app#2624): the build settings it renamed,
//  the checkout progress callback, which now returns a value and also runs during planning, and
//  two new defaults this package turns back: SHA-256 repositories open, and status writes the index.

import Foundation
import Testing
import Clibgit2
import SwiftGit2

@Suite("Anglesite libgit2 2.0", .serialized) final class AnglesiteLibgit2V2Spec {

	/// With a missing `GIT_HTTP` or `GIT_HTTPS_SECURETRANSPORT` the package still builds, and
	/// `git_libgit2_features` can still report HTTPS. Only a connection attempt shows the gap, so
	/// this makes one to a port where nothing listens. It needs no network.
	@Test("an https remote reaches the network, not a missing transport")
	func httpsTransportIsBuiltIn() {
		_ = SwiftGit2Init()
		defer { _ = SwiftGit2Shutdown() }

		let features = UInt32(bitPattern: git_libgit2_features())
		#expect(features & GIT_FEATURE_HTTP.rawValue != 0)
		#expect(features & GIT_FEATURE_HTTPS.rawValue != 0)

		var remote: OpaquePointer?
		#expect(git_remote_create_detached(&remote, "https://127.0.0.1:1/site.git") == GIT_OK.rawValue)
		defer { git_remote_free(remote) }

		#expect(git_remote_connect(remote, GIT_DIRECTION_FETCH, nil, nil, nil) != GIT_OK.rawValue)
		let message = git_error_last().map { String(cString: $0.pointee.message) } ?? ""
		#expect(!message.contains("unsupported URL protocol"), "GIT_HTTP is not defined")
		#expect(!message.contains("no TLS stream"), "GIT_HTTPS_SECURETRANSPORT is not defined")
	}

	private func makeTempDir(_ label: String) throws -> URL {
		let directory = FileManager.default.temporaryDirectory
			.appendingPathComponent("swiftgit2-\(label)-\(UUID().uuidString)", isDirectory: true)
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		return directory
	}

	@Test("a SHA-256 repository is refused, and its IDs print in full")
	func sha256() throws {
		_ = SwiftGit2Init()
		defer { _ = SwiftGit2Shutdown() }
		let directory = try makeTempDir("sha256")
		defer { try? FileManager.default.removeItem(at: directory) }

		var options = git_repository_init_options()
		#expect(git_repository_init_options_init(
			&options, UInt32(GIT_REPOSITORY_INIT_OPTIONS_VERSION)) == GIT_OK.rawValue)
		options.oid_type = GIT_OID_SHA256
		var pointer: OpaquePointer?
		#expect(git_repository_init_ext(&pointer, directory.path, &options) == GIT_OK.rawValue)
		git_repository_free(pointer)

		guard case .failure = Repository.at(directory) else { Issue.record("at(_:) opened it"); return }
		guard case .failure = Repository.isValid(url: directory) else { Issue.record("isValid accepted it"); return }

		let digits = String(repeating: "0123456789abcdef", count: 4)
		var oid = git_oid()
		#expect(git_oid_from_string(&oid, digits, GIT_OID_SHA256) == GIT_OK.rawValue)
		#expect(OID(oid).description == digits)
	}

	@Test("status leaves the index file alone unless asked to update it")
	func statusIsReadOnly() throws {
		let directory = try makeTempDir("status")
		defer { try? FileManager.default.removeItem(at: directory) }
		let repository = try Repository.create(at: directory).get()
		let file = directory.appendingPathComponent("one.txt")
		try "one".write(to: file, atomically: true, encoding: .utf8)
		try repository.addAll().get()

		// Same content, new time stamp: the index entry is stale, which is what 2.0 would refresh.
		try FileManager.default.setAttributes(
			[.modificationDate: Date(timeIntervalSinceNow: -3_600)], ofItemAtPath: file.path)
		let index = directory.appendingPathComponent(".git/index")
		let before = try Data(contentsOf: index)
		_ = try repository.status().get()
		#expect(try Data(contentsOf: index) == before)

		_ = try repository.status(options: [.includeUntracked, .updateIndex]).get()
		#expect(try Data(contentsOf: index) != before)
	}

	@Test("checkout progress counts up to the total, and the block outlives the planning calls")
	func checkoutProgress() throws {
		let directory = try makeTempDir("progress")
		defer { try? FileManager.default.removeItem(at: directory) }

		let repository = try Repository.create(at: directory).get()
		let names = ["one.txt", "two.txt", "three.txt"]
		for name in names {
			try name.write(to: directory.appendingPathComponent(name), atomically: true, encoding: .utf8)
		}
		try repository.addAll().get()
		_ = try repository.commit(
			message: "Three files", signature: Signature(name: "Test", email: "test@example.com")).get()
		for name in names {
			try FileManager.default.removeItem(at: directory.appendingPathComponent(name))
		}

		var steps: [(completed: Int, total: Int)] = []
		try repository.checkout(strategy: .force, progress: { _, completed, total in
			steps.append((completed, total))
		}).get()

		#expect(steps.allSatisfy { $0.total == names.count })
		#expect(steps.map(\.completed) == steps.map(\.completed).sorted())
		#expect(steps.last?.completed == names.count)
		for name in names {
			#expect(FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path))
		}
	}
}
