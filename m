From: Daniel Turull <daniel.turull@ericsson.com>
Date: Thu, 10 Dec 2026 07:49:03 +0000
Subject: [meta-oe][PATCH 2/3] fio,libc-bench: use https for SRC_URI
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-srcuri_changes-v1-2-3cb1fb2c740d@ericsson.com>
References: <20261210-srcuri_changes-v1-0-3cb1fb2c740d@ericsson.com>
In-Reply-To: <20261210-srcuri_changes-v1-0-3cb1fb2c740d@ericsson.com>
To: openembedded-devel@lists.openembedded.org
Cc: Daniel Turull <daniel.turull@ericsson.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796888950; l=2067;
 i=daniel.turull@ericsson.com; s=20261019; h=from:subject:message-id;
 bh=z2zhPVCuSd0Of25ktdlttL7AbhR9wGNC/6wVlDlZQgA=;
 b=4+PRPVD4d4s55GWM+TsjNxloohpeuYJL3ap4P3yon4JPiQSyYCvIgBAj+GlJvo6FGeQz4jzwo
 f3pxbcYQdVfA1nYymhGRDwsOlHxDrp3HauWdzcjF7XGbYzaEGSz14+8
X-Developer-Key: i=daniel.turull@ericsson.com; a=ed25519;
 pk=1QF/qsfvjFl7t7iTI/kFZLai0GKLGnc1IqJ5WJopBbY=
X-Endpoint-Received: by B4 Relay for daniel.turull@ericsson.com/20261019 with auth_id=1240
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Fetch over https instead of the unauthenticated git:// protocol. The
repository URL also changes, because the old one does not serve https:

- fio: use the canonical git.kernel.org repository from the README
  (git.kernel.dk does not serve https).
- libc-bench: the https endpoint is under /git/; the bare path
  redirects to cgit.

Verified with 'bitbake -c fetch fio libc-bench' from an empty DL_DIR.

AI-Generated: Uses Kiro
Signed-off-by: Daniel Turull <daniel.turull@ericsson.com>
---
 meta-oe/recipes-benchmark/fio/fio_3.43.bb              | 2 +-
 meta-oe/recipes-benchmark/libc-bench/libc-bench_git.bb | 2 +-
 2 files changed, 2 insertions(+), 2 deletions(-)

diff --git a/meta-oe/recipes-benchmark/fio/fio_3.43.bb b/meta-oe/recipes-benchmark/fio/fio_3.43.bb
index e6445c2bfb..34bbf372ee 100644
--- a/meta-oe/recipes-benchmark/fio/fio_3.43.bb
+++ b/meta-oe/recipes-benchmark/fio/fio_3.43.bb
@@ -23,7 +23,7 @@ PACKAGECONFIG ??= "${PACKAGECONFIG_NUMA}"
 PACKAGECONFIG[numa] = ",--disable-numa,numactl"
 
 SRC_URI = " \
-    git://git.kernel.dk/fio.git;branch=master;tag=${BP} \
+    git://git.kernel.org/pub/scm/linux/kernel/git/axboe/fio;protocol=https;branch=master;tag=${BP} \
     file://0001-configure-Link-with-libatomic-when-64-bit-atomics-ne.patch \
 "
 SRCREV = "d2dcd7e053d1902d2420f151c83990e6acdd9f8c"
diff --git a/meta-oe/recipes-benchmark/libc-bench/libc-bench_git.bb b/meta-oe/recipes-benchmark/libc-bench/libc-bench_git.bb
index 30313f4315..015ba7e275 100644
--- a/meta-oe/recipes-benchmark/libc-bench/libc-bench_git.bb
+++ b/meta-oe/recipes-benchmark/libc-bench/libc-bench_git.bb
@@ -9,7 +9,7 @@ LIC_FILES_CHKSUM = "file://COPYRIGHT;md5=9a825c63897c53f487ef900598c31527"
 SRCREV = "b6b2ce5f9f87a09b14499cb00c600c601f022634"
 PV = "20110206+git"
 
-SRC_URI = "git://git.musl-libc.org/libc-bench;branch=master \
+SRC_URI = "git://git.musl-libc.org/git/libc-bench;protocol=https;branch=master \
            file://0001-build-Do-not-override-ldflags-from-environment.patch \
            "
 

-- 
2.43.0

