From: Samuel Herdman <lk.gzpc0@passmail.com>
Date: Fri, 18 Dec 2026 22:54:15 +1100
Subject: [PATCH BlueZ 2/3] unit/test-gatt: Add test for skipping features
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-client-features-v1-v1-2-0d4348f4151c@passmail.com>
References: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
In-Reply-To: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
To: linux-bluetooth@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797594873; l=2890;
 i=lk.gzpc0@passmail.com; s=linux-kernel-email; h=from:subject:message-id;
 bh=Spco8R0JASqnkEyO4omMj+gToaXiyJY60xdCboeMmeI=;
 b=s1nDJoC3WSV9HLabM1AtJp/AXqaYj8dV2w9baxJQuZUzNTk+QAjFlJWcHx2kOOetucES1veUU
 RYgAXea9eEbDzc44KJge9Z7sowf93Ft2cevWOtgwERxgaalTWKnFN5B
X-Developer-Key: i=lk.gzpc0@passmail.com; a=ed25519;
 pk=tqivbAq+N5SMZTlmU8VfcD5yzezM4r5J8zXeFSl+KIE=
X-Endpoint-Received: by B4 Relay for lk.gzpc0@passmail.com/linux-kernel-email with auth_id=1519
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This adds /robustness/client-features/skip which checks that Client
Supported Features is not written, and that no feature is in use, after
bt_gatt_client_skip_features.

Assisted-by: Claude:claude-opus-5-5
---
 unit/test-gatt.c | 56 ++++++++++++++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 56 insertions(+)

diff --git a/unit/test-gatt.c b/unit/test-gatt.c
index abb0de9cc..ad62bf3c9 100644
--- a/unit/test-gatt.c
+++ b/unit/test-gatt.c
@@ -2060,6 +2060,42 @@ static void test_client_cancel_features(gconstpointer data)
 	context_quit(context);
 }
 
+static void skip_features_read_cb(bool success, uint8_t att_ecode,
+					const uint8_t *value, uint16_t length,
+					void *user_data)
+{
+	struct context *context = user_data;
+
+	g_assert(success);
+
+	context_quit(context);
+}
+
+static void test_skip_features(struct context *context)
+{
+	const struct test_step *step = context->data->step;
+
+	g_assert_cmpint(bt_gatt_client_get_features(context->client), ==, 0);
+
+	/* A write of the features would be received ahead of this request */
+	g_assert(bt_gatt_client_read_value(context->client, step->handle,
+					skip_features_read_cb, context, NULL));
+}
+
+static const struct test_step test_skip_features_1 = {
+	.handle = 0x0003,
+	.func = test_skip_features,
+	.features = BT_GATT_CHRC_CLI_FEAT_ROBUST_CACHING |
+					BT_GATT_CHRC_CLI_FEAT_NFY_MULTI,
+};
+
+static void test_client_skip_features(gconstpointer data)
+{
+	struct context *context = create_context(512, data);
+
+	g_assert(bt_gatt_client_skip_features(context->client));
+}
+
 static struct context *create_server_context(gconstpointer data)
 {
 	struct context *context = create_context(512, data);
@@ -2942,6 +2978,26 @@ int main(int argc, char *argv[])
 				0x01, 0x18),
 			raw_pdu(0x08, 0x04, 0x00, 0xff, 0xff, 0x3a, 0x2b));
 
+	define_test_client("/robustness/client-features/skip",
+			test_client_skip_features, NULL, &test_skip_features_1,
+			CLIENT_INIT_PDUS,
+			raw_pdu(0x10, 0x01, 0x00, 0xff, 0xff, 0x00, 0x28),
+			raw_pdu(0x11, 0x06, 0x01, 0x00, 0x03, 0x00,
+				0x01, 0x18),
+			raw_pdu(0x10, 0x04, 0x00, 0xff, 0xff, 0x00, 0x28),
+			raw_pdu(0x01, 0x10, 0x04, 0x00, 0x0a),
+			raw_pdu(0x10, 0x01, 0x00, 0xff, 0xff, 0x01, 0x28),
+			raw_pdu(0x01, 0x10, 0x01, 0x00, 0x0a),
+			raw_pdu(0x08, 0x01, 0x00, 0x03, 0x00, 0x02, 0x28),
+			raw_pdu(0x01, 0x08, 0x01, 0x00, 0x0a),
+			raw_pdu(0x08, 0x01, 0x00, 0x03, 0x00, 0x03, 0x28),
+			raw_pdu(0x09, 0x07, 0x02, 0x00, 0x0a, 0x03, 0x00,
+				0x29, 0x2b),
+			raw_pdu(0x08, 0x03, 0x00, 0x03, 0x00, 0x03, 0x28),
+			raw_pdu(0x01, 0x08, 0x03, 0x00, 0x0a),
+			raw_pdu(0x0a, 0x03, 0x00),
+			raw_pdu(0x0b, 0x00));
+
 	service_db_1 = make_service_data_1_db();
 	service_db_2 = make_service_data_2_db();
 	service_db_3 = make_service_data_3_db();

-- 
2.54.0

