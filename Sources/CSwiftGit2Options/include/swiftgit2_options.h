#ifndef SWIFTGIT2_OPTIONS_H
#define SWIFTGIT2_OPTIONS_H

/*
 * Non-variadic wrappers for `git_libgit2_opts`, which Swift can't call (C variadic functions
 * aren't imported). Added for anglesite/SwiftGit2 (Anglesite-app#2406).
 *
 * All values are milliseconds; 0 means the system default. Each returns libgit2's status
 * (0 on success, a negative `git_error_code` otherwise).
 */

int swiftgit2_set_server_connect_timeout(int milliseconds);
int swiftgit2_get_server_connect_timeout(int *milliseconds);
int swiftgit2_set_server_timeout(int milliseconds);
int swiftgit2_get_server_timeout(int *milliseconds);

#endif
