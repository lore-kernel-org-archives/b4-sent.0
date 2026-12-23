From: Igor Velkov <iav@iav.lv>
Date: Wed, 23 Dec 2026 23:48:12 +0000
Subject: [PATCH 8/8] test: dm: scsi: access a disk with more than 2^32
 blocks
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-scsi-above-2tib-v1-8-9d4eb81deb03@iav.lv>
References: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
In-Reply-To: <20261223-scsi-above-2tib-v1-0-9d4eb81deb03@iav.lv>
To: Tom Rini <trini@konsulko.com>, 
 Mark Langsdorf <mark.langsdorf@gmail.com>, Andre Przywara <osp@andrep.de>, 
 u-boot@lists.u-boot-project.org, Gabe Black <gabeblack@chromium.org>, 
 Hung-Te Lin <hungte@chromium.org>, 
 Varadarajan Narayanan <quic_varada@quicinc.com>, 
 Kyungmin Park <kyungmin.park@samsung.com>, 
 Piotr Wilczek <p.wilczek@samsung.com>
Cc: Aswin Murugan <aswin.murugan@oss.qualcomm.com>, 
 Aristo Chen <aristo.chen@canonical.com>, 
 Jorge Ramirez-Ortiz <jorge.ramirez@oss.qualcomm.com>, 
 Alexey Charkov <alchark@flipper.net>, 
 =?utf-8?q?=C5=81ukasz_Majewski?= <l.majewski@samsung.com>, 
 Peng Fan <peng.fan@nxp.com>, Casey Connolly <casey.connolly@linaro.org>, 
 Denis Mukhin <dmukhin@ford.com>, Neil Armstrong <neil.armstrong@linaro.org>, 
 Ricardo Pardini <ricardo@pardini.net>, Shi Liang <dolphine1209@gmail.com>, 
 Urvashi Sharma <urvashi.sharma@oss.qualcomm.com>, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3690; i=iav@iav.lv;
 h=from:subject:message-id; bh=CBkHlVqJXpkm0s94lOycxcP4MLdwCgT82Q/YQHdREtQ=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNk6sYdUOO9/XB7d//7E/6/NmxZvZ9fwv/wvKOuby5ILl
 zf8/H3VuKOUhUGMi0FWTJFlwiGNWxlLrv719zB/ADOHlQlkCAMXpwBMxEuJ4X++cUpS9qaUSWJF
 u2Zr9On7G7g8r58Yr3n51IJFKWLrn/swMkwpda6OiF5Vbp4dftiv+rS1XivjlRzZd5vubHXjE33
 KwgYA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check the capacity, reads and writes below, above and across block 2^32.
The disk is a sparse file, created and removed by the test.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 arch/sandbox/dts/test.dts |  7 +++++
 test/dm/scsi.c            | 69 +++++++++++++++++++++++++++++++++++++++++++++++
 2 files changed, 76 insertions(+)

diff --git a/arch/sandbox/dts/test.dts b/arch/sandbox/dts/test.dts
index 4e4bc871be0..3fb427c6636 100644
--- a/arch/sandbox/dts/test.dts
+++ b/arch/sandbox/dts/test.dts
@@ -1671,6 +1671,13 @@
 		sandbox,filepath = "scsi.img";
 	};
 
+	/* This is used for the large-disk SCSI test */
+	scsi-large {
+		status = "disabled";
+		compatible = "sandbox,scsi";
+		sandbox,filepath = "scsi-large.img";
+	};
+
 	sound {
 		compatible = "sandbox,sound";
 		cpu {
diff --git a/test/dm/scsi.c b/test/dm/scsi.c
index 66859c991df..6f364b3832a 100644
--- a/test/dm/scsi.c
+++ b/test/dm/scsi.c
@@ -3,13 +3,23 @@
  * Copyright (C) 2015 Google, Inc
  */
 
+#include <blk.h>
 #include <dm.h>
+#include <os.h>
 #include <part.h>
 #include <scsi.h>
+#include <dm/device-internal.h>
+#include <dm/lists.h>
+#include <dm/root.h>
 #include <dm/test.h>
 #include <test/test.h>
 #include <test/ut.h>
 
+#define LARGE_FILE	"scsi-large.img"
+#define LARGE_BLKSZ	512
+#define LARGE_LIMIT	(1ULL << 32)
+#define LARGE_BLOCKS	(LARGE_LIMIT + 0x800)
+
 /* Test that sandbox SCSI works correctly */
 static int dm_test_scsi_base(struct unit_test_state *uts)
 {
@@ -36,3 +46,62 @@ static int dm_test_scsi_base(struct unit_test_state *uts)
 	return 0;
 }
 DM_TEST(dm_test_scsi_base, UTF_SCAN_PDATA | UTF_SCAN_FDT);
+
+/* Test access to a disk with more than 2^32 blocks */
+static int dm_test_scsi_large(struct unit_test_state *uts)
+{
+	char low[LARGE_BLKSZ], high[2 * LARGE_BLKSZ], buf[2 * LARGE_BLKSZ];
+	const lbaint_t limit = (lbaint_t)LARGE_LIMIT;
+	const off_t last = LARGE_BLOCKS * LARGE_BLKSZ - 1;
+	struct udevice *dev, *blk;
+	struct blk_desc *desc;
+	ofnode node;
+	bool ok;
+	int fd, ret;
+
+	if (sizeof(lbaint_t) < sizeof(u64))
+		return -EAGAIN;
+
+	node = ofnode_find_subnode(oftree_root(oftree_default()), "scsi-large");
+	ut_assert(ofnode_valid(node));
+	ut_assertok(lists_bind_fdt(dm_root(), node, &dev, NULL, false));
+
+	/* Not every filesystem can hold a sparse file of this size */
+	fd = os_open(LARGE_FILE, OS_O_RDWR | OS_O_CREAT | OS_O_TRUNC);
+	ut_assert(fd >= 0);
+	ok = os_lseek(fd, last, OS_SEEK_SET) == last && os_write(fd, "", 1) == 1;
+	os_close(fd);
+	if (!ok) {
+		os_unlink(LARGE_FILE);
+		return -EAGAIN;
+	}
+
+	/* The driver keeps the file open after the unlink */
+	ret = device_probe(dev);
+	os_unlink(LARGE_FILE);
+	ut_assertok(ret);
+
+	ut_assertok(scsi_scan_dev(dev, false));
+	ut_assertok(blk_get_from_parent(dev, &blk));
+	desc = dev_get_uclass_plat(blk);
+	ut_asserteq_64(LARGE_BLOCKS, desc->lba);
+	ut_asserteq(LARGE_BLKSZ, desc->blksz);
+
+	/* A truncated block number would hit the low block */
+	memset(low, 'l', sizeof(low));
+	memset(high, 'h', sizeof(high));
+	ut_asserteq(1, blk_write(blk, 8, 1, low));
+	ut_asserteq(1, blk_write(blk, limit + 8, 1, high));
+	ut_asserteq(1, blk_read(blk, 8, 1, buf));
+	ut_asserteq_mem(low, buf, LARGE_BLKSZ);
+	ut_asserteq(1, blk_read(blk, limit + 8, 1, buf));
+	ut_asserteq_mem(high, buf, LARGE_BLKSZ);
+
+	/* Cross the limit in one request */
+	ut_asserteq(2, blk_write(blk, limit - 1, 2, high));
+	ut_asserteq(2, blk_read(blk, limit - 1, 2, buf));
+	ut_asserteq_mem(high, buf, sizeof(high));
+
+	return 0;
+}
+DM_TEST(dm_test_scsi_large, UTF_SCAN_PDATA | UTF_SCAN_FDT);

-- 
2.53.0

