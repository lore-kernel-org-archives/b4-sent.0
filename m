From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 14:18:35 +0000
Subject: [scarthgap][PATCH 5/7] busybox: fix CVE-2026-108119
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-busybox-cves-v1-5-22abfadcb8f6@ericsson.com>
References: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
In-Reply-To: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912318; l=7380;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=BK84Sms2odIKPr27tDP77h/tQqlKKDIIgcBV0jA3qq8=;
 b=qQYmV/OMpPOnQo5fuqwD/afekwe3ZgIQ6Nzc/NM62JdHCFCIwif3xgswBtAfkWwQflOT5ef4T
 CYUc0v2sWf7CLZ84x29dmujis3U3Gp1iVPzfcOB2gGxrcJj4LUDmtuV
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport patch to fix CVE-2026-108119.

References:
  https://nvd.nist.gov/vuln/detail/CVE-2026-108119

Upstream fix:
  https://github.com/vda-linux/busybox_mirror/commit/382008b3f07d78e3abbc50d00bb857622dbbfac6

Tested with ptest:
Before: PASSED: 622, FAILED: 0, SKIPPED: 90, ABORTED: 0
After: PASSED: 623, FAILED: 0, SKIPPED: 90, ABORTED: 0

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-108119.patch          | 171 +++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.36.1.bb        |   1 +
 2 files changed, 172 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-108119.patch b/meta/recipes-core/busybox/busybox/CVE-2026-108119.patch
new file mode 100644
index 0000000000..535bfc63de
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-108119.patch
@@ -0,0 +1,171 @@
+From c179a7e7b5dfdb81bcbf8afc69b41d97a89900c9 Mon Sep 17 00:00:00 2001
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
+index 78e768174..085b3ce7e 100755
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
diff --git a/meta/recipes-core/busybox/busybox_1.36.1.bb b/meta/recipes-core/busybox/busybox_1.36.1.bb
index dba8489eb9..bc50b23a90 100644
--- a/meta/recipes-core/busybox/busybox_1.36.1.bb
+++ b/meta/recipes-core/busybox/busybox_1.36.1.bb
@@ -72,6 +72,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-88832.patch \
            file://CVE-2026-88839.patch \
            file://CVE-2026-88831.patch \
+           file://CVE-2026-108119.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg "
 # TODO http://lists.busybox.net/pipermail/busybox/2023-January/090078.html

-- 
2.43.0

