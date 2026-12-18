From: Samuel Herdman <lk.gzpc0@passmail.com>
Date: Fri, 18 Dec 2026 22:54:16 +1100
Subject: [PATCH BlueZ 3/3] device: Skip client features on broken devices
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-client-features-v1-v1-3-0d4348f4151c@passmail.com>
References: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
In-Reply-To: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
To: linux-bluetooth@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797594873; l=3237;
 i=lk.gzpc0@passmail.com; s=linux-kernel-email; h=from:subject:message-id;
 bh=SB2xuOy1YF4Yyu2nyq6zQLdYEGQw/Pk5Bzvd4H4R5Qk=;
 b=zI0ZnV99Vi1VLjj8t1ushjVm2C+eI2eAKM2csY8VA0EksmJXTUz2N6oYifnEV2kaEdJk7gpBt
 Kw67VU9ZQgsD4dINEa4gziCVItHMYBhrBnAALSll/EdgkfaCXNQBKj/
X-Developer-Key: i=lk.gzpc0@passmail.com; a=ed25519;
 pk=tqivbAq+N5SMZTlmU8VfcD5yzezM4r5J8zXeFSl+KIE=
X-Endpoint-Received: by B4 Relay for lk.gzpc0@passmail.com/linux-kernel-email with auth_id=1519
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some audio devices open an ATT channel over BR/EDR when they reconnect
and stop responding once Client Supported Features is written on it. No
Write Response is sent, AVDTP Discover times out and the link is lost
to the supervision timeout, so there is no audio:

  < ACL Data TX: Handle 50 flags 0x00 dlen 8
        Channel: 67 len 4 [PSM 31 mode Basic (0x00)] {chan 2}
        ATT: Write Request (0x12) len 3
          Handle: 0x0017
            Data[1]: 05
  < ACL Data TX: Handle 50 flags 0x00 dlen 6
        Channel: 66 len 2 [PSM 25 mode Basic (0x00)] {chan 1}
        AVDTP: Discover (0x01) Command (0x00) type 0x00 label 15 nosp 0
  = bluetoothd: cancel_request() Discover: Connection timed out (110)
  > HCI Event: Disconnect Complete (0x05) plen 4
          Reason: Connection Timeout (0x08)

This happens with the Sony ULT FIELD 1 and, as reported in the first
link, the Marshall Motif II A.N.C.

Skip the write for these devices when connected over BR/EDR.

Link: https://github.com/bluez/bluez/issues/2800
Link: https://github.com/bluez/bluez/issues/1092
Fixes: 55b0d66add69 ("shared/gatt-client: Write Client Features")
Assisted-by: Claude:claude-opus-5-5
---
 src/device.c | 45 +++++++++++++++++++++++++++++++++++++++++++++
 1 file changed, 45 insertions(+)

diff --git a/src/device.c b/src/device.c
index 2d385ed04..be3553226 100644
--- a/src/device.c
+++ b/src/device.c
@@ -6501,6 +6501,46 @@ static void gatt_debug(const char *str, void *user_data)
 	DBG_IDX(0xffff, "%s", str);
 }
 
+/* Devices that stop responding, until the link is lost, when Client Supported
+ * Features is written over BR/EDR.
+ */
+static const struct {
+	uint16_t source;
+	uint16_t vendor;
+	uint16_t product;
+	const char *name;
+} no_client_features[] = {
+	/* Sony ULT FIELD 1, PnP ID from SDP */
+	{ 0x0001, 0x054c, 0x0f20 },
+	/* Sony ULT FIELD 1, PnP ID from Device Information Service which is not
+	 * specific to it so match the name as well.
+	 */
+	{ 0x0002, 0x1915, 0xeeee, "ULT FIELD 1" },
+	/* Marshall Motif II A.N.C. */
+	{ 0x0001, 0x0094, 0x0004 },
+};
+
+static bool device_skip_client_features(struct btd_device *device)
+{
+	size_t i;
+
+	if (bt_att_get_link_type(device->att) != BT_ATT_BREDR)
+		return false;
+
+	for (i = 0; i < G_N_ELEMENTS(no_client_features); i++) {
+		if (device->vendor_src != no_client_features[i].source ||
+			device->vendor != no_client_features[i].vendor ||
+			device->product != no_client_features[i].product)
+			continue;
+
+		if (!no_client_features[i].name ||
+			strstr(device->name, no_client_features[i].name))
+			return true;
+	}
+
+	return false;
+}
+
 static void gatt_client_init(struct btd_device *device)
 {
 	uint8_t features;
@@ -6536,6 +6576,11 @@ static void gatt_client_init(struct btd_device *device)
 
 	bt_gatt_client_set_debug(device->client, gatt_debug, NULL, NULL);
 
+	if (device_skip_client_features(device)) {
+		DBG("Skipping Client Supported Features");
+		bt_gatt_client_skip_features(device->client);
+	}
+
 	/*
 	 * If we have cache, notify existing service about the new connection
 	 * so they can react to notifications while discovering services

-- 
2.54.0

