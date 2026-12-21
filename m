From: Daniel Turull <daniel.turull@ericsson.com>
Date: Mon, 21 Dec 2026 13:10:00 +0000
Subject: [PATCH 6/8] busybox: fix CVE-2026-88840
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-busybox-cves-v1-6-a81b58ff5f41@ericsson.com>
References: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
In-Reply-To: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Yoann Congal <yoann.congal@smile.fr>, 
 Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797858603; l=3456;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=7dLZFSUZHuRbuQeZpbVPvBvdL9onjavKj5eBohq6DvE=;
 b=Pi22UyI55rMbbF7sQBya2MNZBnPxaOsakUEvuo5gA49FJVVaOlUF1afBe5AhgiWejNZaIR+Lk
 7DH7hAPAKEvC+mw6zHWW1mZpy8YLxZNxouMkrok5QGeESWjc0OsFhYH
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport the upstream fix [1] for CVE-2026-88840 [2], a pre-auth 1-byte
heap over-read in the TLS server: get_client_hello() reads the
compression-methods length byte without checking that any data is
left after the cipher list. The Red Hat report [3] identifies this
read; [1] makes the length check require that byte. The server code
was added in 1.38.0 [4], so this version is affected. The
CVE-to-commit mapping is also recorded in the NixOS tracker [5].

Tested with busybox ptest: no regressions.

[1] https://github.com/vda-linux/busybox_mirror/commit/e97224f8fbad11a4d00feaec3391c27ed773f147
[2] https://nvd.nist.gov/vuln/detail/CVE-2026-88840
[3] https://bugzilla.redhat.com/show_bug.cgi?id=2531354
[4] https://security-tracker.debian.org/tracker/CVE-2026-88840
[5] https://github.com/NixOS/nixpkgs/issues/566430

AI-Generated: Uses Kiro (commit message only)
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-88840.patch           | 39 ++++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.38.0.bb        |  1 +
 2 files changed, 40 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-88840.patch b/meta/recipes-core/busybox/busybox/CVE-2026-88840.patch
new file mode 100644
index 0000000000..a90204dcc7
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-88840.patch
@@ -0,0 +1,39 @@
+From 351e247b0d87ff804aacda2293a59590f051292c Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Tue, 22 Sep 2026 02:38:38 +0200
+Subject: [PATCH] tls: fix off-by-one access past the end of the received
+ packet.
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-88840
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/e97224f8fbad11a4d00feaec3391c27ed773f147]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ networking/tls.c | 6 ++++--
+ 1 file changed, 4 insertions(+), 2 deletions(-)
+
+diff --git a/networking/tls.c b/networking/tls.c
+index a75642045..6ae51244d 100644
+--- a/networking/tls.c
++++ b/networking/tls.c
+@@ -2467,7 +2467,9 @@ static void get_client_hello(tls_state_t *tls)
+ 	p += 2;
+ 	len -= 2;
+ 
+-	if (len < cipher_list_len) {
++	if (len <= cipher_list_len) {
++		/* The "<=" is subtle: it aborts even if we do have cipher list,
++		 * but have no compression size byte after it */
+ 		bb_simple_error_msg_and_die("malformed ClientHello");
+ 	}
+ 
+@@ -2522,7 +2524,7 @@ static void get_client_hello(tls_state_t *tls)
+ 	len -= cipher_list_len;
+ 
+ 	/* Skip compression methods */
+-	len -= 1 + p[0];
++	len -= 1 + p[0]; /* touching p[0] is allowed: len was > cipher_list_len */
+ 	p += 1 + p[0];
+ 
+ 	/* Parse extensions if present */
diff --git a/meta/recipes-core/busybox/busybox_1.38.0.bb b/meta/recipes-core/busybox/busybox_1.38.0.bb
index f24c741af2..178194846a 100644
--- a/meta/recipes-core/busybox/busybox_1.38.0.bb
+++ b/meta/recipes-core/busybox/busybox_1.38.0.bb
@@ -69,6 +69,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-108119-01.patch \
            file://CVE-2026-108119-02.patch \
            file://CVE-2026-88831.patch \
+           file://CVE-2026-88840.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg"
 SRC_URI:append:x86-64 = " file://sha_accel.cfg"

-- 
2.43.0

