#include "swiftgit2_options.h"
#include <git2/common.h>

/* See swiftgit2_options.h. Added for anglesite/SwiftGit2 (Anglesite-app#2406). */

int swiftgit2_set_server_connect_timeout(int milliseconds)
{
	return git_libgit2_opts(GIT_OPT_SET_SERVER_CONNECT_TIMEOUT, milliseconds);
}

int swiftgit2_get_server_connect_timeout(int *milliseconds)
{
	return git_libgit2_opts(GIT_OPT_GET_SERVER_CONNECT_TIMEOUT, milliseconds);
}

int swiftgit2_set_server_timeout(int milliseconds)
{
	return git_libgit2_opts(GIT_OPT_SET_SERVER_TIMEOUT, milliseconds);
}

int swiftgit2_get_server_timeout(int *milliseconds)
{
	return git_libgit2_opts(GIT_OPT_GET_SERVER_TIMEOUT, milliseconds);
}
