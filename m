From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Tue, 22 Dec 2026 21:48:53 +0300
Subject: [PATCH 4/4] drm/tests: Add KUnit tests for the DP AUX I2C adapter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261222-dp-i2c-10bit-v1-4-f08a46b7f6ee@protonmail.com>
References: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
In-Reply-To: <20261222-dp-i2c-10bit-v1-0-f08a46b7f6ee@protonmail.com>
To: Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>, 
 Jani Nikula <jani.nikula@intel.com>, Thierry Reding <treding@nvidia.com>, 
 Alex Deucher <alexander.deucher@amd.com>
Cc: Tom Chung <chiahsuan.chung@amd.com>, dri-devel@lists.freedesktop.org, 
 linux-i2c@vger.kernel.org, linux-kernel@vger.kernel.org, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797965332; l=5019;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=HI+WAXHiGTLpC1v9fnqdl/ILeJjnfJKn4TVbrBYSR7k=;
 b=CduErADolXypK6CHhfChDxUfGPvL7bykVNr1hjlkHCjhNGJbShbjie4a2Ks4QQneLKMcqVCdn
 17QQt/xd4OVBeSsFK0TM5NtHI/HfvsMLIWqouWg32ZOtAdu/d201RnP
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Check that a 7-bit transfer reaches the AUX transfer hook with its
address, and that 10-bit messages, addresses above 0x7f and SMBus block
reads fail before anything is sent. Also check that the adapter does
not report 10-bit addresses or SMBus block reads.

Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
 drivers/gpu/drm/tests/Makefile             |   1 +
 drivers/gpu/drm/tests/drm_dp_helper_test.c | 120 +++++++++++++++++++++++++++++
 2 files changed, 121 insertions(+)

diff --git a/drivers/gpu/drm/tests/Makefile b/drivers/gpu/drm/tests/Makefile
index e7193b49cf91..8c89107e7780 100644
--- a/drivers/gpu/drm/tests/Makefile
+++ b/drivers/gpu/drm/tests/Makefile
@@ -10,6 +10,7 @@ obj-$(CONFIG_DRM_KUNIT_TEST) += \
 	drm_cmdline_parser_test.o \
 	drm_connector_test.o \
 	drm_damage_helper_test.o \
+	drm_dp_helper_test.o \
 	drm_dp_mst_helper_test.o \
 	drm_exec_test.o \
 	drm_format_helper_test.o \
diff --git a/drivers/gpu/drm/tests/drm_dp_helper_test.c b/drivers/gpu/drm/tests/drm_dp_helper_test.c
new file mode 100644
index 000000000000..64271769a45c
--- /dev/null
+++ b/drivers/gpu/drm/tests/drm_dp_helper_test.c
@@ -0,0 +1,120 @@
+// SPDX-License-Identifier: GPL-2.0-only
+/*
+ * Test cases for the I2C-over-AUX bus of the DRM DP helpers
+ */
+
+#include <kunit/test.h>
+
+#include <linux/i2c.h>
+
+#include <drm/display/drm_dp_helper.h>
+
+struct drm_dp_i2c_test_aux {
+	struct drm_dp_aux aux;
+	unsigned int transfers;
+	unsigned int address;
+};
+
+static ssize_t drm_dp_i2c_test_transfer(struct drm_dp_aux *aux,
+					struct drm_dp_aux_msg *msg)
+{
+	struct drm_dp_i2c_test_aux *test_aux =
+		container_of(aux, struct drm_dp_i2c_test_aux, aux);
+
+	test_aux->transfers++;
+	test_aux->address = msg->address;
+	msg->reply = DP_AUX_NATIVE_REPLY_ACK | DP_AUX_I2C_REPLY_ACK;
+
+	return msg->size;
+}
+
+static struct drm_dp_i2c_test_aux *drm_dp_i2c_test_init(struct kunit *test)
+{
+	struct drm_dp_i2c_test_aux *test_aux;
+
+	test_aux = kunit_kzalloc(test, sizeof(*test_aux), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, test_aux);
+
+	test_aux->aux.name = "drm_dp_i2c_test";
+	test_aux->aux.transfer = drm_dp_i2c_test_transfer;
+	drm_dp_aux_init(&test_aux->aux);
+
+	return test_aux;
+}
+
+static void drm_test_dp_i2c_7bit_address(struct kunit *test)
+{
+	struct drm_dp_i2c_test_aux *test_aux = drm_dp_i2c_test_init(test);
+	u8 buf = 0;
+	struct i2c_msg msg = {
+		.addr = 0x50, .flags = I2C_M_RD, .len = 1, .buf = &buf,
+	};
+
+	KUNIT_EXPECT_EQ(test, i2c_transfer(&test_aux->aux.ddc, &msg, 1), 1);
+	KUNIT_EXPECT_EQ(test, test_aux->address, 0x50);
+}
+
+static void drm_test_dp_i2c_10bit_rejected(struct kunit *test)
+{
+	struct drm_dp_i2c_test_aux *test_aux = drm_dp_i2c_test_init(test);
+	u8 buf = 0;
+	struct i2c_msg msg = {
+		.addr = 0x50, .flags = I2C_M_TEN | I2C_M_RD, .len = 1, .buf = &buf,
+	};
+
+	KUNIT_EXPECT_EQ(test, i2c_transfer(&test_aux->aux.ddc, &msg, 1), -EINVAL);
+	KUNIT_EXPECT_EQ(test, test_aux->transfers, 0);
+}
+
+static void drm_test_dp_i2c_address_above_7bit_rejected(struct kunit *test)
+{
+	struct drm_dp_i2c_test_aux *test_aux = drm_dp_i2c_test_init(test);
+	u8 buf[2] = {};
+	struct i2c_msg msgs[] = {
+		{ .addr = 0x50, .len = 1, .buf = &buf[0] },
+		{ .addr = 0x150, .flags = I2C_M_RD, .len = 1, .buf = &buf[1] },
+	};
+
+	KUNIT_EXPECT_EQ(test, i2c_transfer(&test_aux->aux.ddc, msgs, 2), -EINVAL);
+	KUNIT_EXPECT_EQ(test, test_aux->transfers, 0);
+}
+
+static void drm_test_dp_i2c_block_read_rejected(struct kunit *test)
+{
+	struct drm_dp_i2c_test_aux *test_aux = drm_dp_i2c_test_init(test);
+	union i2c_smbus_data data = {};
+
+	KUNIT_EXPECT_EQ(test, i2c_smbus_xfer(&test_aux->aux.ddc, 0x50, 0, I2C_SMBUS_READ,
+					     0, I2C_SMBUS_BLOCK_DATA, &data), -EOPNOTSUPP);
+	KUNIT_EXPECT_EQ(test, test_aux->transfers, 0);
+}
+
+static void drm_test_dp_i2c_functionality(struct kunit *test)
+{
+	struct drm_dp_i2c_test_aux *test_aux = drm_dp_i2c_test_init(test);
+	struct i2c_adapter *ddc = &test_aux->aux.ddc;
+
+	KUNIT_EXPECT_TRUE(test, i2c_check_functionality(ddc, I2C_FUNC_I2C));
+	KUNIT_EXPECT_FALSE(test, i2c_check_functionality(ddc, I2C_FUNC_10BIT_ADDR));
+	KUNIT_EXPECT_FALSE(test, i2c_check_functionality(ddc, I2C_FUNC_SMBUS_READ_BLOCK_DATA));
+	KUNIT_EXPECT_FALSE(test, i2c_check_functionality(ddc, I2C_FUNC_SMBUS_BLOCK_PROC_CALL));
+}
+
+static struct kunit_case drm_dp_i2c_tests[] = {
+	KUNIT_CASE(drm_test_dp_i2c_7bit_address),
+	KUNIT_CASE(drm_test_dp_i2c_10bit_rejected),
+	KUNIT_CASE(drm_test_dp_i2c_address_above_7bit_rejected),
+	KUNIT_CASE(drm_test_dp_i2c_block_read_rejected),
+	KUNIT_CASE(drm_test_dp_i2c_functionality),
+	{ }
+};
+
+static struct kunit_suite drm_dp_i2c_test_suite = {
+	.name = "drm_dp_i2c",
+	.test_cases = drm_dp_i2c_tests,
+};
+
+kunit_test_suite(drm_dp_i2c_test_suite);
+
+MODULE_DESCRIPTION("Test cases for the DRM DP I2C-over-AUX bus");
+MODULE_LICENSE("GPL");

-- 
2.56.1

