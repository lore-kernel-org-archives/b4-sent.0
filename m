From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 14:15:43 +0000
Subject: [wrynose][PATCH 7/7] busybox: fix CVE-2026-88834
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-busybox-cves-v1-7-131ccc42f758@ericsson.com>
References: <20261210-busybox-cves-v1-0-131ccc42f758@ericsson.com>
In-Reply-To: <20261210-busybox-cves-v1-0-131ccc42f758@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912150; l=3808;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=9kjAXIJ7OckrXsJDlrtINyNuLpo1aYofklyhQfOLf2I=;
 b=4UBSzKC4JWQNKmPmqPVTiBtH75UsSDoOkdH2J0kgmKg3Cf/J8LanE0a7AAH5+EFYaGeKK/U8E
 58jGkVL5ob0BOa0TD3d/rE8hRjDb/CNLY0q81Q8TLQa7P9Vju9lwLcX
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport patch to fix CVE-2026-88834.

References:
  https://nvd.nist.gov/vuln/detail/CVE-2026-88834

Upstream fix:
  https://github.com/vda-linux/busybox_mirror/commit/b829bba95095b87834628adb38ea14b5885c0fbc

Tested with ptest:
Before: PASSED: 662, FAILED: 0, SKIPPED: 89, ABORTED: 0
After: PASSED: 662, FAILED: 0, SKIPPED: 89, ABORTED: 0

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-88834.patch           | 56 ++++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.37.0.bb        |  1 +
 2 files changed, 57 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-88834.patch b/meta/recipes-core/busybox/busybox/CVE-2026-88834.patch
new file mode 100644
index 0000000000..2fda4f616a
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-88834.patch
@@ -0,0 +1,56 @@
+From c5f773c1efff24103d3ebffbc75bf498ed1f40be Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Mon, 5 Oct 2026 22:59:11 +0200
+Subject: [PATCH] httpd: do not try to use obviously bogus password from
+ /etc/passwd
+
+If password is 'x' or '*' and yet, /etc/shadow has no entry,
+do not run the crypt machinery - go to the next entry.
+
+function                                             old     new   delta
+check_user_passwd                                    444     462     +18
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-88834
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/b829bba95095b87834628adb38ea14b5885c0fbc]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ networking/httpd.c | 10 ++++------
+ 1 file changed, 4 insertions(+), 6 deletions(-)
+
+diff --git a/networking/httpd.c b/networking/httpd.c
+index ddcb03bca..e73fd48b6 100644
+--- a/networking/httpd.c
++++ b/networking/httpd.c
+@@ -2049,7 +2049,6 @@ static int check_user_passwd(const char *path, char *user_and_passwd)
+ # if ENABLE_FEATURE_SHADOWPASSWDS && !ENABLE_PAM
+ 			char sp_buf[256];
+ # endif
+-
+ 			colon_after_user = strchr(user_and_passwd, ':');
+ 			if (!colon_after_user)
+ 				goto bad_input;
+@@ -2104,8 +2103,9 @@ static int check_user_passwd(const char *path, char *user_and_passwd)
+ 					 * At least glibc 2.4 does this. Be extra paranoid here. */
+ 					struct spwd *result = NULL;
+ 					r = getspnam_r(pw->pw_name, &spw, sp_buf, sizeof(sp_buf), &result);
+-					if (r == 0 && result)
+-						passwd = result->sp_pwdp;
++					if (r != 0 || !result)
++						continue; /* no shadow, and passwd entry is bogus one-char string */
++					passwd = result->sp_pwdp;
+ 				}
+ #  endif
+ 				/* In this case, passwd is ALWAYS encrypted:
+@@ -2118,9 +2118,7 @@ static int check_user_passwd(const char *path, char *user_and_passwd)
+ 
+ 			if (passwd[0] == '$' && isdigit(passwd[1])) {
+ 				char *encrypted;
+-# if !ENABLE_PAM
+- check_encrypted:
+-# endif
++ IF_NOT_PAM(check_encrypted:)
+ 				/* encrypt pwd from peer and check match with local one */
+ 				encrypted = pw_encrypt(
+ 					/* pwd (from peer): */  colon_after_user + 1,
diff --git a/meta/recipes-core/busybox/busybox_1.37.0.bb b/meta/recipes-core/busybox/busybox_1.37.0.bb
index e7473e70d2..41d15980b3 100644
--- a/meta/recipes-core/busybox/busybox_1.37.0.bb
+++ b/meta/recipes-core/busybox/busybox_1.37.0.bb
@@ -73,6 +73,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-88831.patch \
            file://CVE-2026-108119.patch \
            file://CVE-2026-124742.patch \
+           file://CVE-2026-88834.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg"
 SRC_URI:append:x86-64 = " file://sha_accel.cfg"

-- 
2.43.0

