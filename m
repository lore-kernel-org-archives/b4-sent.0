From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 14:15:37 +0000
Subject: [wrynose][PATCH 1/7] busybox: fix CVE-2026-88830
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-busybox-cves-v1-1-131ccc42f758@ericsson.com>
References: <20261210-busybox-cves-v1-0-131ccc42f758@ericsson.com>
In-Reply-To: <20261210-busybox-cves-v1-0-131ccc42f758@ericsson.com>
To: openembedded-core@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796912150; l=3684;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=cdaNF8QCTjH9Cy/oruwNb+ifLUM8vqymAEfCfg6zywA=;
 b=UE0uefUJPdqdUJdH8hGWlAeOufrU+r9SzM0LsC/5TE66eRmI+MQDdn/hEonHjRyuapM+Fm5cC
 DsjF0R1S7CwDxvQWtzHI6E2VFxzBddY3XAP2c1Y/RU2LH7wdj8Mz7yY
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Backport patch to fix CVE-2026-88830.

References:
  https://nvd.nist.gov/vuln/detail/CVE-2026-88830

Upstream fix:
  https://github.com/vda-linux/busybox_mirror/commit/89ac82774

Tested with ptest:
Before: PASSED: 662, FAILED: 0, SKIPPED: 89, ABORTED: 0
After: PASSED: 662, FAILED: 0, SKIPPED: 89, ABORTED: 0

Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 .../busybox/busybox/CVE-2026-88830.patch           | 59 ++++++++++++++++++++++
 meta/recipes-core/busybox/busybox_1.37.0.bb        |  1 +
 2 files changed, 60 insertions(+)

diff --git a/meta/recipes-core/busybox/busybox/CVE-2026-88830.patch b/meta/recipes-core/busybox/busybox/CVE-2026-88830.patch
new file mode 100644
index 0000000000..f700c91205
--- /dev/null
+++ b/meta/recipes-core/busybox/busybox/CVE-2026-88830.patch
@@ -0,0 +1,59 @@
+From a0fbfdaa2577b63135ab171107ddbec8b3493409 Mon Sep 17 00:00:00 2001
+From: Denys Vlasenko <vda.linux@googlemail.com>
+Date: Mon, 21 Sep 2026 03:19:28 +0200
+Subject: [PATCH] tls: fix undersized buffer calculation
+
+All callers of pstm_montgomery_reduce() are currently in pstm_exptmod()
+and they all pass a preallocated temporary buffer, so the incorrect code
+is unreachable. But fix it anyway.
+
+function                                             old     new   delta
+pstm_montgomery_reduce                               431     430      -1
+
+Signed-off-by: Denys Vlasenko <vda.linux@googlemail.com>
+
+CVE: CVE-2026-88830
+Upstream-Status: Backport [https://github.com/vda-linux/busybox_mirror/commit/89ac82774]
+Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
+---
+ networking/tls_pstm_montgomery_reduce.c | 10 +++++++---
+ 1 file changed, 7 insertions(+), 3 deletions(-)
+
+diff --git a/networking/tls_pstm_montgomery_reduce.c b/networking/tls_pstm_montgomery_reduce.c
+index 4181a0590..b58b3a4ee 100644
+--- a/networking/tls_pstm_montgomery_reduce.c
++++ b/networking/tls_pstm_montgomery_reduce.c
+@@ -370,6 +370,7 @@ int32 FAST_FUNC pstm_montgomery_reduce(psPool_t *pool, pstm_int *a, pstm_int *m,
+ 	pstm_digit	*c, *_c, *tmpm, mu;
+ 	int32		oldused, x, y;
+ 	int		pa; //bbox: was int16
++	uint32          cSize;
+ 
+ 	pa = m->used;
+ 	if (pa > a->alloc) {
+@@ -377,11 +378,13 @@ int32 FAST_FUNC pstm_montgomery_reduce(psPool_t *pool, pstm_int *a, pstm_int *m,
+ 		return PS_LIMIT_FAIL;
+ 	}
+ 
+-	if (paD && paDlen >= (uint32)2*pa+1) {
++	cSize = (2 * pa + 1) * sizeof(pstm_digit);
++	if (paD && paDlen >= cSize) {
+ 		c = paD;
+ 		memset(c, 0x0, paDlen);
+ 	} else {
+-		c = xzalloc(2*pa+1);//bbox
++		//bbox: dead code, all callers always pass paD:
++		c = xzalloc(cSize); //bbox
+ 	}
+ 	/* copy the input */
+ 	oldused = a->used;
+@@ -441,7 +444,8 @@ int32 FAST_FUNC pstm_montgomery_reduce(psPool_t *pool, pstm_int *a, pstm_int *m,
+ 			x = PS_MEM_FAIL;
+ 		}
+ 	}
+-	if (paDlen < (uint32)2*pa+1) {
++	//bbox: dead code, all callers always pass paD:
++	if (c != paD) {
+ 		psFree(c, pool);
+ 	}
+ 	return x;
diff --git a/meta/recipes-core/busybox/busybox_1.37.0.bb b/meta/recipes-core/busybox/busybox_1.37.0.bb
index b020c923be..62a1abd7c0 100644
--- a/meta/recipes-core/busybox/busybox_1.37.0.bb
+++ b/meta/recipes-core/busybox/busybox_1.37.0.bb
@@ -67,6 +67,7 @@ SRC_URI = "https://busybox.net/downloads/busybox-${PV}.tar.bz2;name=tarball \
            file://CVE-2026-29004-01.patch \
            file://CVE-2026-29004-02.patch \
            file://CVE-2026-38754.patch \
+           file://CVE-2026-88830.patch \
            "
 SRC_URI:append:libc-musl = " file://musl.cfg"
 SRC_URI:append:x86-64 = " file://sha_accel.cfg"

-- 
2.43.0

