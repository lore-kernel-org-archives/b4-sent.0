From: =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
Date: Wed, 16 Dec 2026 19:09:17 +0300
Subject: [PATCH] drm/amd/display: Route DDC over AUX on links without a DDC
 pin
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261216-ddc-aux-no-pin-v1-1-e2738facee38@protonmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MTQqAIBAG0KsM37qBFPrBq0QL07FmY6EUQXT3o
 HeA96BKUalw9KDIpVX3DEemIYTN51VYIxzBtrY31vQcY2B/3px3PjSz7QY/+iWlEBIawlEk6f2
 H0/y+H1EX4ZRgAAAA
X-Change-ID: 20261216-ddc-aux-no-pin-257a8abffccf
To: Harry Wentland <harry.wentland@amd.com>, Leo Li <sunpeng.li@amd.com>, 
 Rodrigo Siqueira <siqueira@igalia.com>, 
 Alex Deucher <alexander.deucher@amd.com>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: amd-gfx@lists.freedesktop.org, dri-devel@lists.freedesktop.org, 
 linux-kernel@vger.kernel.org, Mario Limonciello <superm1@kernel.org>, 
 James Lin <PingLei.Lin@amd.com>, Chenyu Chen <chen-yu.chen@amd.com>, 
 ChiaHsuan Chung <chiahsuan.chung@amd.com>, Wayne Lin <Wayne.Lin@amd.com>, 
 =?utf-8?q?Eren_=C3=96zen?= <erenozen@protonmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797437357; l=11842;
 i=erenozen@protonmail.com; s=20261110; h=from:subject:message-id;
 bh=b6pwqGfyypzO4GE+i8chFGzw5zSyrDvzQijY5wztoWg=;
 b=Il+6cICJuxtco5FI7OIuHGTCR15KQpq5wMJC3n5hgCA/yW60dnF48ORw7SKoyr8UE45dEYk4b
 pddQJtlH9zXBseOK+qqUWyE0WdI9YuK0vxvEONhAXgzLgRKhVy8N2ct
X-Developer-Key: i=erenozen@protonmail.com; a=ed25519;
 pk=tPAwfVmIbYF3QziJ3LcoTIZDU12BsjVK+EkAB9nN1gA=
X-Endpoint-Received: by B4 Relay for erenozen@protonmail.com/20261110 with auth_id=1479
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Commit 04df54016a88 ("drm/amd/display: Guard connector I2C transfer
without DDC pin") moved the ddc_pin check to the top of
amdgpu_dm_i2c_xfer(), in front of the routing of DDC to native DP
sinks over the AUX channel. That avoids the NULL dereference of
ddc_service->link in the dm_test_i2c_xfer_no_ddc_pin() KUnit test, but
it also stops the AUX routing on links that have no DDC pin.

The AUX path does not use the DDC pin. dm_dp_aux_transfer() goes
through link_aux_transfer_raw(), which sends AUX through DMUB or the
link's AUX instance on links without one. Userspace can already reach
that path through the connector's "AMDGPU DM aux hw bus N" adapter.

ddc_service_construct() leaves ddc_pin NULL on USB4 DPIA links, on
force_to_use_aux links and when the VBIOS has no i2c record for the
connector. On those links the connector's "ddc" bus returns -EIO
again, so DDC/CI through it stops working. fwupd uses that bus for
DDC/CI, which is why the AUX routing was added.

Move the ddc_pin check back below the AUX routing, in front of the
hardware i2c path only. Links with a DDC pin behave as before, and
non-DP sinks on links without one still get -EIO. Every non-OEM
adapter has a link, so give the fake ddc_service in
dm_test_i2c_xfer_no_ddc_pin() a zeroed one.

Add KUnit tests: a DP sink is served over AUX with and without a DDC
pin. Without a DDC pin, an HDMI sink, a missing sink and an AUX bus
that is not set up get -EIO.

Fixes: 04df54016a88 ("drm/amd/display: Guard connector I2C transfer without DDC pin")
Link: https://lore.kernel.org/all/20261125065631.3889665-16-chen-yu.chen@amd.com/
Link: https://lore.kernel.org/all/20261118-superm1-amdgpu-ddc-v4-1-539eaeb4edd7@kernel.org/
Cc: Mario Limonciello <superm1@kernel.org>
Cc: James Lin <PingLei.Lin@amd.com>
Cc: Chenyu Chen <chen-yu.chen@amd.com>
Cc: ChiaHsuan Chung <chiahsuan.chung@amd.com>
Cc: Wayne Lin <Wayne.Lin@amd.com>
Signed-off-by: Eren Özen <erenozen@protonmail.com>
---
Mario, if you would rather fold this into a v5, that is fine with me.
I raised the lost routing in my reply to [PATCH 15/27]
"drm/amd/display: Guard connector I2C transfer without DDC pin" and in
the DDC v4 thread (see the Link: tags).

In amd-staging-drm-next the fixed commit is 1773bd25a4b2.

I ran the amdgpu_dm KUnit suite (UML): 1972/1972 pass. Without the
amdgpu_dm_connector.c hunk, the new no-pin DP test fails with -EIO.
I don't have USB4 DPIA or force_to_use_aux hardware, so I could not
test it on a real link.

AI note: prepared with help from Claude (claude-opus-5-5); reviewed
and tested by me.
---
 .../amd/display/amdgpu_dm/amdgpu_dm_connector.c    |   8 +-
 .../amdgpu_dm/tests/amdgpu_dm_connector_test.c     | 170 +++++++++++++++++++++
 2 files changed, 175 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_connector.c b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_connector.c
index 362a3c6ce7e3..3d490d79f663 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_connector.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/amdgpu_dm_connector.c
@@ -3515,9 +3515,6 @@ STATIC_IFN_KUNIT int amdgpu_dm_i2c_xfer(struct i2c_adapter *i2c_adap,
 	int i;
 	int result = -EIO;
 
-	if (!ddc_service->ddc_pin)
-		return result;
-
 	if (!i2c->oem) {
 		struct dc_link *link = ddc_service->link;
 		struct amdgpu_dm_connector *aconnector = link->priv;
@@ -3527,6 +3524,8 @@ STATIC_IFN_KUNIT int amdgpu_dm_i2c_xfer(struct i2c_adapter *i2c_adap,
 		 * channel; the physical i2c pins only reach DVI/HDMI sinks
 		 * (e.g. DP++ with a passive adapter).  Route accordingly so
 		 * the connector's single "ddc" bus works for either sink.
+		 * This must come before the ddc_pin check: USB4 DPIA and
+		 * force_to_use_aux links have no DDC pin, only AUX.
 		 */
 		if (aconnector && link->local_sink &&
 		    dc_is_dp_signal(link->local_sink->sink_signal) &&
@@ -3534,6 +3533,9 @@ STATIC_IFN_KUNIT int amdgpu_dm_i2c_xfer(struct i2c_adapter *i2c_adap,
 			return i2c_transfer(&aconnector->dm_dp_aux.aux.ddc, msgs, num);
 	}
 
+	if (!ddc_service->ddc_pin)
+		return result;
+
 	cmd.payloads = kzalloc_objs(struct i2c_payload, num);
 
 	if (!cmd.payloads)
diff --git a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_connector_test.c b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_connector_test.c
index 5b0f41d0d5e3..9437490f2466 100644
--- a/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_connector_test.c
+++ b/drivers/gpu/drm/amd/display/amdgpu_dm/tests/amdgpu_dm_connector_test.c
@@ -6489,6 +6489,8 @@ static void dm_test_i2c_xfer_no_ddc_pin(struct kunit *test)
 	KUNIT_ASSERT_NOT_NULL(test, i2c);
 	ddc = kunit_kzalloc(test, sizeof(*ddc), GFP_KERNEL);
 	KUNIT_ASSERT_NOT_NULL(test, ddc);
+	ddc->link = kunit_kzalloc(test, sizeof(*ddc->link), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, ddc->link);
 
 	i2c->ddc_service = ddc;
 	i2c_set_adapdata(&i2c->base, i2c);
@@ -6632,6 +6634,170 @@ static void dm_test_i2c_xfer_rejects_addr_above_7bit(struct kunit *test)
 	KUNIT_EXPECT_EQ(test, amdgpu_dm_i2c_xfer(&ctx->i2c->base, msgs, 2), -EINVAL);
 }
 
+/* Fake DP AUX i2c bus that records the transfers routed to it. */
+static int dm_test_i2c_aux_xfers;
+static struct i2c_msg *dm_test_i2c_aux_msgs;
+static int dm_test_i2c_aux_num;
+
+static int dm_test_i2c_aux_xfer(struct i2c_adapter *adap,
+				struct i2c_msg *msgs, int num)
+{
+	dm_test_i2c_aux_xfers++;
+	dm_test_i2c_aux_msgs = msgs;
+	dm_test_i2c_aux_num = num;
+	return num;
+}
+
+static const struct i2c_algorithm dm_test_i2c_aux_algo = {
+	.master_xfer = dm_test_i2c_aux_xfer,
+};
+
+static void dm_test_i2c_aux_lock_bus(struct i2c_adapter *adap, unsigned int flags) {}
+
+static void dm_test_i2c_aux_unlock_bus(struct i2c_adapter *adap, unsigned int flags) {}
+
+static const struct i2c_lock_operations dm_test_i2c_aux_lock_ops = {
+	.lock_bus = dm_test_i2c_aux_lock_bus,
+	.unlock_bus = dm_test_i2c_aux_unlock_bus,
+};
+
+/*
+ * Build the adapter of a link whose connector has the fake DP AUX i2c bus
+ * above and a sink with @signal attached. Without @has_pin the ddc_service has
+ * no ddc_pin, as on USB4 DPIA and force_to_use_aux links.
+ */
+static struct amdgpu_i2c_adapter *
+dm_test_i2c_aux_setup(struct kunit *test, enum signal_type signal, bool has_pin)
+{
+	struct amdgpu_dm_connector *aconnector;
+	struct amdgpu_i2c_adapter *i2c;
+	struct ddc_service *ddc;
+	struct dc_link *link;
+	struct dc_sink *sink;
+
+	i2c = kunit_kzalloc(test, sizeof(*i2c), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, i2c);
+	ddc = kunit_kzalloc(test, sizeof(*ddc), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, ddc);
+	link = kunit_kzalloc(test, sizeof(*link), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, link);
+	sink = kunit_kzalloc(test, sizeof(*sink), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, sink);
+	aconnector = kunit_kzalloc(test, sizeof(*aconnector), GFP_KERNEL);
+	KUNIT_ASSERT_NOT_NULL(test, aconnector);
+	if (has_pin) {
+		ddc->ddc_pin = kunit_kzalloc(test, sizeof(*ddc->ddc_pin), GFP_KERNEL);
+		KUNIT_ASSERT_NOT_NULL(test, ddc->ddc_pin);
+	}
+
+	aconnector->dm_dp_aux.aux.ddc.algo = &dm_test_i2c_aux_algo;
+	aconnector->dm_dp_aux.aux.ddc.lock_ops = &dm_test_i2c_aux_lock_ops;
+	sink->sink_signal = signal;
+	link->local_sink = sink;
+	link->priv = aconnector;
+	ddc->link = link;
+	i2c->ddc_service = ddc;
+	i2c_set_adapdata(&i2c->base, i2c);
+
+	dm_test_i2c_aux_xfers = 0;
+	dm_test_i2c_aux_msgs = NULL;
+	dm_test_i2c_aux_num = 0;
+
+	return i2c;
+}
+
+/**
+ * dm_test_i2c_xfer_no_ddc_pin_dp_sink_uses_aux - Test AUX routing without a DDC pin
+ * @test: The KUnit test context
+ *
+ * USB4 DPIA and force_to_use_aux links have no DDC pin. DDC to a native DP
+ * sink on such a link must still go over the connector's DP AUX i2c bus
+ * instead of failing with -EIO.
+ */
+static void dm_test_i2c_xfer_no_ddc_pin_dp_sink_uses_aux(struct kunit *test)
+{
+	struct amdgpu_i2c_adapter *i2c =
+		dm_test_i2c_aux_setup(test, SIGNAL_TYPE_DISPLAY_PORT, false);
+	u8 buf = 0;
+	struct i2c_msg msg = {
+		.addr = 0x37, .flags = I2C_M_RD, .len = 1, .buf = &buf,
+	};
+
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_i2c_xfer(&i2c->base, &msg, 1), 1);
+	KUNIT_EXPECT_EQ(test, dm_test_i2c_aux_xfers, 1);
+	KUNIT_EXPECT_PTR_EQ(test, dm_test_i2c_aux_msgs, &msg);
+	KUNIT_EXPECT_EQ(test, dm_test_i2c_aux_num, 1);
+}
+
+/**
+ * dm_test_i2c_xfer_ddc_pin_dp_sink_uses_aux - Test AUX routing with a DDC pin
+ * @test: The KUnit test context
+ *
+ * A link with a DDC pin still sends DDC to a native DP sink over AUX.
+ */
+static void dm_test_i2c_xfer_ddc_pin_dp_sink_uses_aux(struct kunit *test)
+{
+	struct amdgpu_i2c_adapter *i2c =
+		dm_test_i2c_aux_setup(test, SIGNAL_TYPE_DISPLAY_PORT, true);
+	u8 buf = 0;
+	struct i2c_msg msg = {
+		.addr = 0x37, .flags = I2C_M_RD, .len = 1, .buf = &buf,
+	};
+
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_i2c_xfer(&i2c->base, &msg, 1), 1);
+	KUNIT_EXPECT_EQ(test, dm_test_i2c_aux_xfers, 1);
+	KUNIT_EXPECT_PTR_EQ(test, dm_test_i2c_aux_msgs, &msg);
+	KUNIT_EXPECT_EQ(test, dm_test_i2c_aux_num, 1);
+}
+
+/**
+ * dm_test_i2c_xfer_no_ddc_pin_hdmi_sink_fails - Test a non-DP sink without a DDC pin
+ * @test: The KUnit test context
+ *
+ * A non-DP sink needs the physical DDC pins. Without a DDC pin the transfer
+ * must fail with -EIO and must not be sent over AUX.
+ */
+static void dm_test_i2c_xfer_no_ddc_pin_hdmi_sink_fails(struct kunit *test)
+{
+	struct amdgpu_i2c_adapter *i2c =
+		dm_test_i2c_aux_setup(test, SIGNAL_TYPE_HDMI_TYPE_A, false);
+	u8 buf = 0;
+	struct i2c_msg msg = {
+		.addr = 0x37, .flags = I2C_M_RD, .len = 1, .buf = &buf,
+	};
+
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_i2c_xfer(&i2c->base, &msg, 1), -EIO);
+	KUNIT_EXPECT_EQ(test, dm_test_i2c_aux_xfers, 0);
+}
+
+/**
+ * dm_test_i2c_xfer_no_ddc_pin_no_aux_fails - Test no AUX route without a DDC pin
+ * @test: The KUnit test context
+ *
+ * Without a DDC pin, a DP link whose AUX i2c bus is not set up yet or that
+ * has no sink (e.g. an MST root) cannot send DDC: the transfer fails with
+ * -EIO.
+ */
+static void dm_test_i2c_xfer_no_ddc_pin_no_aux_fails(struct kunit *test)
+{
+	struct amdgpu_i2c_adapter *i2c =
+		dm_test_i2c_aux_setup(test, SIGNAL_TYPE_DISPLAY_PORT, false);
+	struct dc_link *link = i2c->ddc_service->link;
+	struct amdgpu_dm_connector *aconnector = link->priv;
+	u8 buf = 0;
+	struct i2c_msg msg = {
+		.addr = 0x37, .flags = I2C_M_RD, .len = 1, .buf = &buf,
+	};
+
+	aconnector->dm_dp_aux.aux.ddc.algo = NULL;
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_i2c_xfer(&i2c->base, &msg, 1), -EIO);
+
+	aconnector->dm_dp_aux.aux.ddc.algo = &dm_test_i2c_aux_algo;
+	link->local_sink = NULL;
+	KUNIT_EXPECT_EQ(test, amdgpu_dm_i2c_xfer(&i2c->base, &msg, 1), -EIO);
+	KUNIT_EXPECT_EQ(test, dm_test_i2c_aux_xfers, 0);
+}
+
 /* Fake ddc_service chain for amdgpu_dm_create_i2c() tests. */
 struct dm_test_create_i2c_ctx {
 	struct ddc_service *ddc;
@@ -11228,6 +11394,10 @@ static struct kunit_case amdgpu_dm_connector_tests[] = {
 	KUNIT_CASE(dm_test_i2c_xfer_oem_no_device),
 	KUNIT_CASE(dm_test_i2c_xfer_rejects_ten_bit_addr),
 	KUNIT_CASE(dm_test_i2c_xfer_rejects_addr_above_7bit),
+	KUNIT_CASE(dm_test_i2c_xfer_no_ddc_pin_dp_sink_uses_aux),
+	KUNIT_CASE(dm_test_i2c_xfer_ddc_pin_dp_sink_uses_aux),
+	KUNIT_CASE(dm_test_i2c_xfer_no_ddc_pin_hdmi_sink_fails),
+	KUNIT_CASE(dm_test_i2c_xfer_no_ddc_pin_no_aux_fails),
 	/* amdgpu_dm_create_i2c */
 	KUNIT_CASE(dm_test_create_i2c_oem),
 	KUNIT_CASE(dm_test_create_i2c_hw_bus),

---
base-commit: e7b61e848adbfe70a19a9505852d853cd9c8ffde
change-id: 20261216-ddc-aux-no-pin-257a8abffccf

Best regards,
-- 
Eren Özen <erenozen@protonmail.com>

