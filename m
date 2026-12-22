From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 22 Dec 2026 23:19:45 +0300
Subject: [PATCH 2/2] drm/tests: Add KUnit tests for the MST remote I2C
 request limits
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-dp-mst-i2c-len-v1-2-1566eb2224e5@protonmail.com>
References: <20261222-dp-mst-i2c-len-v1-0-1566eb2224e5@protonmail.com>
In-Reply-To: <20261222-dp-mst-i2c-len-v1-0-1566eb2224e5@protonmail.com>
To: Lyude Paul <lyude@redhat.com>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: =?utf-8?q?Ville_Syrj=C3=A4l=C3=A4?= <ville.syrjala@linux.intel.com>, 
 Sam McNally <sammc@chromium.org>, Imre Deak <imre.deak@intel.com>, 
 Wayne Lin <Wayne.Lin@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797970802; l=6420;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=I4UavF9YEpnqtjGQgQmTSg6ml38d7Yr7103VTY5eyAo=;
 b=JU6R9cEiAYjkgv3eBscqFKWJVevzeb1zKFYwXpdCiNaoHe4bh6UwNyNLfl1lLNAicMPwUyUim
 9DNV1dizOxxBRooE/KAe2IjEvvCJZGDvD2b0FvH2FS4pZpsha1/DwB2
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Export remote_i2c_read_ok() and remote_i2c_write_ok() for tests as
drm_dp_mst_remote_i2c_read_ok() and drm_dp_mst_remote_i2c_write_ok().
Check that requests that don't fit in the sideband message buffer, or
have more than 3 writes, are rejected, and that the largest ones that
fit are accepted.

Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/gpu/drm/display/drm_dp_mst_topology.c      | 10 ++--
 .../gpu/drm/display/drm_dp_mst_topology_internal.h |  5 ++
 drivers/gpu/drm/tests/drm_dp_mst_helper_test.c     | 55 ++++++++++++++++++++++
 3 files changed, 66 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/display/drm_dp_mst_topology.c b/drivers/gpu/drm/display/drm_dp_mst_topology.c
index f3d39f1fbd35..9e0cc4a2c3e5 100644
--- a/drivers/gpu/drm/display/drm_dp_mst_topology.c
+++ b/drivers/gpu/drm/display/drm_dp_mst_topology.c
@@ -5810,7 +5810,7 @@ EXPORT_SYMBOL(drm_dp_mst_topology_mgr_destroy);
  */
 #define DP_REMOTE_I2C_MAX_REQ_SIZE 255
 
-static bool remote_i2c_read_ok(const struct i2c_msg msgs[], int num)
+bool drm_dp_mst_remote_i2c_read_ok(const struct i2c_msg msgs[], int num)
 {
 	/* request type, port/count, read address and read length */
 	int size = 4;
@@ -5833,8 +5833,9 @@ static bool remote_i2c_read_ok(const struct i2c_msg msgs[], int num)
 	return msgs[num - 1].flags & I2C_M_RD &&
 		msgs[num - 1].len <= 0xff;
 }
+EXPORT_SYMBOL_FOR_TESTS_ONLY(drm_dp_mst_remote_i2c_read_ok);
 
-static bool remote_i2c_write_ok(const struct i2c_msg msgs[], int num)
+bool drm_dp_mst_remote_i2c_write_ok(const struct i2c_msg msgs[], int num)
 {
 	/* request type, port, address and length, then the data */
 	int max_len = DP_REMOTE_I2C_MAX_REQ_SIZE - 4;
@@ -5848,6 +5849,7 @@ static bool remote_i2c_write_ok(const struct i2c_msg msgs[], int num)
 
 	return !(msgs[num - 1].flags & I2C_M_RD) && msgs[num - 1].len <= max_len;
 }
+EXPORT_SYMBOL_FOR_TESTS_ONLY(drm_dp_mst_remote_i2c_write_ok);
 
 static int drm_dp_mst_i2c_read(struct drm_dp_mst_branch *mstb,
 			       struct drm_dp_mst_port *port,
@@ -5962,9 +5964,9 @@ static int drm_dp_mst_i2c_xfer(struct i2c_adapter *adapter,
 	if (!mstb)
 		return -EREMOTEIO;
 
-	if (remote_i2c_read_ok(msgs, num)) {
+	if (drm_dp_mst_remote_i2c_read_ok(msgs, num)) {
 		ret = drm_dp_mst_i2c_read(mstb, port, msgs, num);
-	} else if (remote_i2c_write_ok(msgs, num)) {
+	} else if (drm_dp_mst_remote_i2c_write_ok(msgs, num)) {
 		ret = drm_dp_mst_i2c_write(mstb, port, msgs, num);
 	} else {
 		drm_dbg_kms(mgr->dev, "Unsupported I2C transaction for MST device\n");
diff --git a/drivers/gpu/drm/display/drm_dp_mst_topology_internal.h b/drivers/gpu/drm/display/drm_dp_mst_topology_internal.h
index f41c34e26be2..99e85ea8d31f 100644
--- a/drivers/gpu/drm/display/drm_dp_mst_topology_internal.h
+++ b/drivers/gpu/drm/display/drm_dp_mst_topology_internal.h
@@ -10,9 +10,12 @@
 #ifndef _DRM_DP_MST_HELPER_INTERNAL_H_
 #define _DRM_DP_MST_HELPER_INTERNAL_H_
 
+#include <linux/types.h>
+
 struct drm_dp_sideband_msg_req_body;
 struct drm_dp_sideband_msg_tx;
 struct drm_printer;
+struct i2c_msg;
 
 void
 drm_dp_encode_sideband_req(const struct drm_dp_sideband_msg_req_body *req,
@@ -22,5 +25,7 @@ int drm_dp_decode_sideband_req(const struct drm_dp_sideband_msg_tx *raw,
 void
 drm_dp_dump_sideband_msg_req_body(const struct drm_dp_sideband_msg_req_body *req,
 				  int indent, struct drm_printer *printer);
+bool drm_dp_mst_remote_i2c_read_ok(const struct i2c_msg msgs[], int num);
+bool drm_dp_mst_remote_i2c_write_ok(const struct i2c_msg msgs[], int num);
 
 #endif /* !_DRM_DP_MST_HELPER_INTERNAL_H_ */
diff --git a/drivers/gpu/drm/tests/drm_dp_mst_helper_test.c b/drivers/gpu/drm/tests/drm_dp_mst_helper_test.c
index 9e0e2fb65944..d48e02d0e7be 100644
--- a/drivers/gpu/drm/tests/drm_dp_mst_helper_test.c
+++ b/drivers/gpu/drm/tests/drm_dp_mst_helper_test.c
@@ -7,6 +7,8 @@
 
 #include <kunit/test.h>
 
+#include <linux/i2c.h>
+
 #include <drm/display/drm_dp_mst_helper.h>
 #include <drm/drm_print.h>
 
@@ -558,11 +560,64 @@ drm_dp_mst_sideband_msg_req_desc(const struct drm_dp_mst_sideband_msg_req_test *
 KUNIT_ARRAY_PARAM(drm_dp_mst_sideband_msg_req, drm_dp_mst_sideband_msg_req_cases,
 		  drm_dp_mst_sideband_msg_req_desc);
 
+static void drm_dp_mst_i2c_msgs_init(struct i2c_msg *msgs, int num, int writes)
+{
+	int i;
+
+	for (i = 0; i < num; i++) {
+		msgs[i].flags = i < writes ? 0 : I2C_M_RD;
+		msgs[i].len = 1;
+	}
+}
+
+static void drm_test_dp_mst_remote_i2c_read_limits(struct kunit *test)
+{
+	struct i2c_msg msgs[5];
+
+	/* 4 bytes + 3 bytes and the data of each write, at most 255 */
+	drm_dp_mst_i2c_msgs_init(msgs, 2, 1);
+	msgs[0].len = 248;
+	msgs[1].len = 255;
+	KUNIT_EXPECT_TRUE(test, drm_dp_mst_remote_i2c_read_ok(msgs, 2));
+	msgs[0].len = 249;
+	KUNIT_EXPECT_FALSE(test, drm_dp_mst_remote_i2c_read_ok(msgs, 2));
+
+	drm_dp_mst_i2c_msgs_init(msgs, 3, 2);
+	msgs[0].len = 255;
+	msgs[1].len = 255;
+	KUNIT_EXPECT_FALSE(test, drm_dp_mst_remote_i2c_read_ok(msgs, 3));
+
+	/* at most 3 write transactions */
+	drm_dp_mst_i2c_msgs_init(msgs, 4, 3);
+	msgs[0].len = 240;
+	KUNIT_EXPECT_TRUE(test, drm_dp_mst_remote_i2c_read_ok(msgs, 4));
+	msgs[0].len = 241;
+	KUNIT_EXPECT_FALSE(test, drm_dp_mst_remote_i2c_read_ok(msgs, 4));
+	drm_dp_mst_i2c_msgs_init(msgs, 5, 4);
+	KUNIT_EXPECT_FALSE(test, drm_dp_mst_remote_i2c_read_ok(msgs, 5));
+}
+
+static void drm_test_dp_mst_remote_i2c_write_limits(struct kunit *test)
+{
+	struct i2c_msg msgs[1];
+
+	/* 4 bytes + the data, at most 255 */
+	drm_dp_mst_i2c_msgs_init(msgs, 1, 1);
+	msgs[0].len = 251;
+	KUNIT_EXPECT_TRUE(test, drm_dp_mst_remote_i2c_write_ok(msgs, 1));
+	msgs[0].len = 252;
+	KUNIT_EXPECT_FALSE(test, drm_dp_mst_remote_i2c_write_ok(msgs, 1));
+	msgs[0].len = 255;
+	KUNIT_EXPECT_FALSE(test, drm_dp_mst_remote_i2c_write_ok(msgs, 1));
+}
+
 static struct kunit_case drm_dp_mst_helper_tests[] = {
 	KUNIT_CASE_PARAM(drm_test_dp_mst_calc_pbn_mode, drm_dp_mst_calc_pbn_mode_gen_params),
 	KUNIT_CASE_PARAM(drm_test_dp_mst_calc_pbn_div, drm_dp_mst_calc_pbn_div_gen_params),
 	KUNIT_CASE_PARAM(drm_test_dp_mst_sideband_msg_req_decode,
 			 drm_dp_mst_sideband_msg_req_gen_params),
+	KUNIT_CASE(drm_test_dp_mst_remote_i2c_read_limits),
+	KUNIT_CASE(drm_test_dp_mst_remote_i2c_write_limits),
 	{ }
 };
 

-- 
2.56.1

