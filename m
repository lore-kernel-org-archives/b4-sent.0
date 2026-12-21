From: Daniel Turull <daniel.turull@ericsson.com>
Date: Mon, 21 Dec 2026 13:09:57 +0000
Subject: [PATCH 3/8] busybox: fix CVE-2026-88839
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-busybox-cves-v1-3-a81b58ff5f41@ericsson.com>
References: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
In-Reply-To: <20261221-busybox-cves-v1-0-a81b58ff5f41@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Yoann Congal <yoann.congal@smile.fr>, 
 Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797858603; l=3327;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=BZ/SkbxVTI2EhDRlxX3uaDf9nUit+4DVU2qx6XgPBBM=;
 b=p3fXIIxGIKntiyXwqYuGis0d69XnE+Jz+zDoo/3AojSCcf3owxcEGFKlFktA2bIk8lKQPOQ6T
 d1jZF/TqUr/DF5+d75OfSj0SEB5XjYJc52K6GCj3vLoxIHrt13qUntC
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport the upstream fix [1] for CVE-2026-88839 [2], a heap overflow
in the passwd/group parser: tokenize() keeps using the stale *end
pointer after trimming whitespace, so parse_common() under-allocates
and gr_mem[] pointers are written out of bounds. The Red Hat report [3]
and [1] describe the same stale pointer; [1] tests *p instead. The
CVE-to-commit mapping is also recorded in Debian bug #1151052 [4] and
the NixOS tracker [5].

Tested with busybox ptest: no regressions.

[1] https://github.com/vda-linux/busybox_mirror/commit/c2dec52d37380d27d89827cf01a770f6b3b04e3a
[2] https://nvd.nist.gov/vuln/detail/CVE-2026-88839
[3] https://bugzilla.redhat.com/show_bug.cgi?id=2531353
[4] https://bugs.debian.org/cgi-bin/bugreport.cgi?bug=1151052#12
[5] https://github.com/NixOS/nixpkgs/issues/566430

AI-Generated: Uses Kiro (commit message only)
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-88839.patch           | 34 ++++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.38.0.bb        |  1 +
 2 files changed, 35 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-88839.patch b/meta/recipes-core/busybox/busybox/CVE-2026-88839.patch
new file mode 100644
index 0000000000..0191f51f71
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-88839.patch
@@ -0,0 +1,34 @@
+From fb200c3cfa981cb576027541372d32ed66fbe978 Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Tue, 22 Sep 2026 02:19:06 +0200
+Subject: [PATCH] libpwdgrp: tokenizer fix for trailing whitespace removeal.
+
+The tokenize() function trims trailing whitespace via
+overlapping_strcpy() but continues to reference the stale *end
+pointer. Fixing this.
+
+function                                             old     new   delta
+tokenize                                             120     119      -1
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-88839
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/c2dec52d37380d27d89827cf01a770f6b3b04e3a]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ libpwdgrp/pwd_grp.c | 2 +-
+ 1 file changed, 1 insertion(+), 1 deletion(-)
+
+diff --git a/libpwdgrp/pwd_grp.c b/libpwdgrp/pwd_grp.c
+index 10debbcdb..48a49fc24 100644
+--- a/libpwdgrp/pwd_grp.c
++++ b/libpwdgrp/pwd_grp.c
+@@ -171,7 +171,7 @@ static int tokenize(char *buffer, int ch)
+ 			if (p != end)
+ 				overlapping_strcpy(p, end);
+ 			num_fields++;
+-			if (*end == '\0') {
++			if (*p == '\0') {
+ 				S.tokenize_end = p + 1;
+ 				return num_fields;
+ 			}
diff --git a/meta/recipes-core/busybox/busybox_1.38.0.bb b/meta/recipes-core/busybox/busybox_1.38.0.bb
index 2a1df0ed3f..e775aae3a0 100644
--- a/meta/recipes-core/busybox/busybox_1.38.0.bb
+++ b/meta/recipes-core/busybox/busybox_1.38.0.bb
@@ -65,6 +65,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://unzip_good.zip;unpack=0 \
            file://CVE-2026-88830.patch \
            file://CVE-2026-88832.patch \
+           file://CVE-2026-88839.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg"
 SRC_URI:append:x86-64 = " file://sha_accel.cfg"

-- 
2.43.0

