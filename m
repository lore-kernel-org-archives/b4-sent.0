From: Daniel Turull <daniel.turull@ericsson.com>
Date: Mon, 21 Dec 2026 13:09:58 +0000
Subject: [PATCH 4/8] busybox: fix CVE-2026-108119
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-busybox-cves-v1-4-a81b58ff5f41@ericsson.com>
References: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
In-Reply-To: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Yoann Congal <yoann.congal@smile.fr>, 
 Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797858603; l=9702;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=menDtjFXxbpVTbQsjPRfcejEXVkg8YWfcXyWdde2Zlo=;
 b=fNvRZTZ3kckzztJHQPhHy/GN5w5yc5T5cTl9v8xIgt8eARz13O0BJt2s8BBRmfMFeVdOzZmrh
 AcvYhZ9pANSCTBRSRG3c4CXvJXmauwIM/ba5io98qNRSelwrhwQ46SC
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport the two upstream fixes [1][2] for CVE-2026-108119 [3], a tar
extraction-root escape: deferred symlinks/hardlinks are created
without checking that their parent path is still inside the
extraction directory, and a name of exactly ".." is not caught by
the member-name sanitizer, so a chained symlink ending in ".." lets a
hardlink land outside it (Red Hat report [4]). [1] treats ".." as
unsafe; [2] refuses to create a deferred link unless every parent
component is a real directory, and adds a tar.tests case for this
attack. The CVE-to-commit mapping is also recorded in Debian bug
#1150771 [5].

Tested with busybox ptest: no regressions, the new tar test passes.

[1] https://github.com/vda-linux/busybox_mirror/commit/5da20102b5db249c76edddd2cf608394a1ad34dc
[2] https://github.com/vda-linux/busybox_mirror/commit/382008b3f07d78e3abbc50d00bb857622dbbfac6
[3] https://nvd.nist.gov/vuln/detail/CVE-2026-108119
[4] https://bugzilla.redhat.com/show_bug.cgi?id=2548611
[5] https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1150771#12

AI-Generated: Uses Kiro (commit message only)
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-108119-01.patch       |  32 ++++
 .../busybox/busybox/CVE-2026-108119-02.patch       | 171 +++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.38.0.bb        |   2 +
 3 files changed, 205 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-108119-01.patch b/meta/recipes-core/busybox/busybox/CVE-2026-108119-01.patch
new file mode 100644
index 0000000000..9191395ccd
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-108119-01.patch
@@ -0,0 +1,32 @@
+From 5da20102b5db249c76edddd2cf608394a1ad34dc Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Fri, 9 Oct 2026 15:09:26 +0200
+Subject: [PATCH] tar: ".." is also an unsafe filename, treat as such
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-108119
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/5da20102b5db249c76edddd2cf608394a1ad34dc]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+
+---
+ archival/libarchive/unsafe_prefix.c | 6 ++++++
+ 1 file changed, 6 insertions(+)
+
+diff --git a/archival/libarchive/unsafe_prefix.c b/archival/libarchive/unsafe_prefix.c
+index 89a371a7f..ab70ff816 100644
+--- a/archival/libarchive/unsafe_prefix.c
++++ b/archival/libarchive/unsafe_prefix.c
+@@ -8,6 +8,12 @@
+ const char* FAST_FUNC skip_unsafe_prefix(const char *str)
+ {
+ 	const char *cp = str;
++
++	/* if "..": malicious, return "" */
++	/* (causes harmless errors trying to create or hardlink a file named "") */
++	if (cp[0] == '.' && cp[1] == '.' && cp[2] == '\0')
++		return cp + 2;
++
+ 	while (1) {
+ 		const char *cp2;
+ 		if (*cp == '/') {
diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-108119-02.patch b/meta/recipes-core/busybox/busybox/CVE-2026-108119-02.patch
new file mode 100644
index 0000000000..074a79b614
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-108119-02.patch
@@ -0,0 +1,171 @@
+From 996a13581cb8ca27b746b6b0143836e6b1c48b6b Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Fri, 9 Oct 2026 16:37:30 +0200
+Subject: [PATCH] tar: protect against Symlink+Hardlink attack
+
+function                                             old     new   delta
+create_links_from_list                                93     190     +97
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-108119
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/382008b3f07d78e3abbc50d00bb857622dbbfac6]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ archival/libarchive/unsafe_symlink_target.c | 54 ++++++++++++++++++---
+ testsuite/tar.tests                         | 39 +++++++++++++--
+ 2 files changed, 81 insertions(+), 12 deletions(-)
+
+diff --git a/archival/libarchive/unsafe_symlink_target.c b/archival/libarchive/unsafe_symlink_target.c
+index d764c89ab..65c782bdd 100644
+--- a/archival/libarchive/unsafe_symlink_target.c
++++ b/archival/libarchive/unsafe_symlink_target.c
+@@ -17,26 +17,64 @@ void FAST_FUNC create_or_remember_link(llist_t **link_placeholders,
+ 		return;
+ 	}
+ 	if (symlink(target, linkname) != 0) {
+-		/* shared message */
++		// shared message
+ 		bb_perror_msg_and_die("can't create %slink '%s' to '%s'",
+ 			"sym", linkname, target
+ 		);
+ 	}
+ }
+ 
++static int all_dir_components_are_dirs(char *path)
++{
++	struct stat sb;
++	char *slash;
++
++	slash = path;
++	while ((slash = strchr(slash, '/')) != NULL) {
++		int ok;
++		*slash = '\0';
++		ok = (lstat(path, &sb) == 0 && S_ISDIR(sb.st_mode));
++		*slash++ = '/';
++		if (!ok)
++			return 0;
++	}
++	return 1;
++}
++
+ void FAST_FUNC create_links_from_list(llist_t *list)
+ {
++	// This idea sounds better (fewer file ops):
++        //  Create hardlinks first, then symlinks.
++	// ^^^ but it breaks the "hardlink to symlink" case:
++	//  mkdir dir
++	//  >dir/a
++	//  ln -s ../dir/a dir/b
++	//  ln dir/b dir/c
++	//  mkdir new; tar cf - dir/a dir/b dir/c | tar -C new -xvf -
++	// On extract, 'c' will have no 'b' to be a hardlink to.
++
+ 	while (list) {
+ 		char *target;
++		char *linkname = list->data + 1;
+ 
+-		target = list->data + 1 + strlen(list->data + 1) + 1;
+-		if ((*list->data ? link : symlink) (target, list->data + 1)) {
+-			/* shared message */
+-			bb_error_msg_and_die("can't create %slink '%s' to '%s'",
+-				*list->data ? "hard" : "sym",
+-				list->data + 1, target
++		target = linkname + strlen(linkname) + 1;
++
++		// Check whether the linkname has suspicious components:
++		// SYMLINK_OUTSIDE_EXTRACT_DIR/etc/passwd sort of thing.
++		// (Our delayed creation of symlinks is not defending against it,
++		// we could create SYMLINK_OUTSIDE_EXTRACT_DIR ourself!)
++		if (!all_dir_components_are_dirs(linkname)) {
++			errno = ENOTDIR;
++			goto err;
++		}
++		if ((list->data[0] ? link : symlink) (target, linkname)) {
++			// shared message
++ err:
++			bb_perror_msg_and_die("can't create %slink '%s' to '%s'",
++				list->data[0] ? "hard" : "sym",
++				linkname, target
+ 			);
+-			/* Note: GNU tar 1.34 errors out only _after_ all links are (attempted to be) created */
++			// Note: GNU tar 1.34 errors out only _after_ all links are (attempted to be) created
+ 		}
+ 		list = list->link;
+ 	}
+diff --git a/testsuite/tar.tests b/testsuite/tar.tests
+index 83fa58eac..bbccb1958 100755
+--- a/testsuite/tar.tests
++++ b/testsuite/tar.tests
+@@ -280,7 +280,7 @@ optional UUDECODE FEATURE_TAR_AUTODETECT FEATURE_SEAMLESS_BZ2
+ testing "tar does not extract into symlinks" "\
+ >>/tmp/passwd && uudecode -o input && tar xf input 2>&1 && rm passwd; cat /tmp/passwd; echo \$?
+ " "\
+-tar: can't create symlink 'passwd' to '/tmp/passwd'
++tar: can't create symlink 'passwd' to '/tmp/passwd': File exists
+ 0
+ " \
+ "" "\
+@@ -300,7 +300,7 @@ optional UUDECODE FEATURE_TAR_AUTODETECT FEATURE_SEAMLESS_BZ2
+ testing "tar -k does not extract into symlinks" "\
+ >>/tmp/passwd && uudecode -o input && tar xf input -k 2>&1 && rm passwd; cat /tmp/passwd; echo \$?
+ " "\
+-tar: can't create symlink 'passwd' to '/tmp/passwd'
++tar: can't create symlink 'passwd' to '/tmp/passwd': File exists
+ 0
+ " \
+ "" "\
+@@ -350,7 +350,7 @@ ls symlink/bb_test_evilfile
+ anything.txt
+ symlink
+ symlink/bb_test_evilfile
+-tar: can't create symlink 'symlink' to '/tmp'
++tar: can't create symlink 'symlink' to '/tmp': File exists
+ 1
+ ls: /tmp/bb_test_evilfile: No such file or directory
+ ls: bb_test_evilfile: No such file or directory
+@@ -376,7 +376,7 @@ mkdir dir
+ ln -s ../dir/a dir/b
+ ln dir/b dir/c
+ mkdir new
+-tar cf - dir/* | tar -C new -xvf - 2>&1
++tar cf - dir/a dir/b dir/c | tar -C new -xvf - 2>&1
+ ' "\
+ dir/a
+ dir/b
+@@ -386,4 +386,35 @@ dir/c
+ SKIP=
+ cd .. || exit 1; rm -rf tar.tempdir 2>/dev/null
+ 
++mkdir tar.tempdir && cd tar.tempdir || exit 1
++testing "tar Symlink+Hardlink attack: create symlink-to-outside and then create a hardlink in it" '\
++exec 2>&1
++mkdir 2tar || exit 1
++(
++cd 2tar || exit 1
++ln -s ..    gate
++ln -s gate  alias
++ln -s alias portal
++          > seed
++ln     seed portal/ESCAPED
++#^^^ the ESCAPED file is actually in ..!
++tar cf 2tar.tar \
++        alias \
++        gate \
++        portal \
++        seed \
++        portal/ESCAPED
++rm portal/ESCAPED alias gate portal seed
++tar xf 2tar.tar
++echo $?
++)
++test -e ESCAPED && echo "ESCAPED!"
++' "\
++tar: can't create directory 'portal': No such file or directory
++tar: can't create hardlink 'portal/ESCAPED' to 'seed': Not a directory
++1
++" \
++"" ""
++cd .. || exit 1; rm -rf tar.tempdir 2>/dev/null
++
+ exit $FAILCOUNT
diff --git a/meta/recipes-core/busybox/busybox_1.38.0.bb b/meta/recipes-core/busybox/busybox_1.38.0.bb
index e775aae3a0..b49a13e48e 100644
--- a/meta/recipes-core/busybox/busybox_1.38.0.bb
+++ b/meta/recipes-core/busybox/busybox_1.38.0.bb
@@ -66,6 +66,8 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-88830.patch \
            file://CVE-2026-88832.patch \
            file://CVE-2026-88839.patch \
+           file://CVE-2026-108119-01.patch \
+           file://CVE-2026-108119-02.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg"
 SRC_URI:append:x86-64 = " file://sha_accel.cfg"

-- 
2.43.0

