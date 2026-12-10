From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 14:18:37 +0000
Subject: [scarthgap][PATCH 7/7] busybox: fix CVE-2026-88834
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-busybox-cves-v1-7-22abfadcb8f6@ericsson.com>
References: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
In-Reply-To: <20261210-busybox-cves-v1-0-22abfadcb8f6@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912318; l=3836;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=/1X8k2vLD91NdQemJr7JLm0sgqLyUTwAyYF+jZxmEGY=;
 b=WZuwbHoFtrvXofhGBKTAPejlbB24lAh06g9M39pFbL/pJu5GNfEWyTs6MwKapfrkzhR7ozyIn
 Fg7fJN55Lm2CTLgwrInWtPNGxeTR1fKMFlT1NV197d+PH/tLCbHujZq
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
Before: PASSED: 622, FAILED: 0, SKIPPED: 90, ABORTED: 0
After: PASSED: 622, FAILED: 0, SKIPPED: 90, ABORTED: 0

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-88834.patch           | 56 ++++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.36.1.bb        |  1 +
 2 files changed, 57 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-88834.patch b/meta/recipes-core/busybox/busybox/CVE-2026-88834.patch
new file mode 100644
index 0000000000..69ce722f9e
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-88834.patch
@@ -0,0 +1,56 @@
+From 1c91f6239eabe669656695220dec792c685e2561 Mon Sep 17 00:00:00 2001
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
+index ffc58e10b..e319b25a4 100644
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
diff --git a/meta/recipes-core/busybox/busybox_1.36.1.bb b/meta/recipes-core/busybox/busybox_1.36.1.bb
index 8ec7432372..eec321ab49 100644
--- a/meta/recipes-core/busybox/busybox_1.36.1.bb
+++ b/meta/recipes-core/busybox/busybox_1.36.1.bb
@@ -74,6 +74,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-88831.patch \
            file://CVE-2026-108119.patch \
            file://CVE-2026-124742.patch \
+           file://CVE-2026-88834.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg "
 # TODO http://lists.busybox.net/pipermail/busybox/2023-January/090078.html

-- 
2.43.0

