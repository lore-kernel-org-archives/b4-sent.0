From: Samuel Herdman <lk.gzpc0@passmail.com>
Date: Fri, 18 Dec 2026 22:54:14 +1100
Subject: [PATCH BlueZ 1/3] shared/gatt-client: Add skip features function
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-client-features-v1-v1-1-0d4348f4151c@passmail.com>
References: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
In-Reply-To: <20261218-client-features-v1-v1-0-0d4348f4151c@passmail.com>
To: linux-bluetooth@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797594873; l=2190;
 i=lk.gzpc0@passmail.com; s=linux-kernel-email; h=from:subject:message-id;
 bh=OAc/xNQivH+iUaAcj6SYVlyktdZo0hsV1nP8KGgBOK0=;
 b=gaN76cPnry+QLGBuMWMjY7knqsuZGdmD9xmQrynA1+aXftHLD7AfDa38O7l4sstp/ZPIM7lq5
 MB14HQf6NnJBmLMpj9lVbjoDTo1SSiksj08K9zt5hTFVrXvijvqgJl0
X-Developer-Key: i=lk.gzpc0@passmail.com; a=ed25519;
 pk=tqivbAq+N5SMZTlmU8VfcD5yzezM4r5J8zXeFSl+KIE=
X-Endpoint-Received: by B4 Relay for lk.gzpc0@passmail.com/linux-kernel-email with auth_id=1519
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This adds bt_gatt_client_skip_features which prevents Client Supported
Features from being written, for servers that can't handle it. The
features are cleared as the server won't have been told about them.

Assisted-by: Claude:claude-opus-5-5
---
 src/shared/gatt-client.c | 16 ++++++++++++++++
 src/shared/gatt-client.h |  1 +
 2 files changed, 17 insertions(+)

diff --git a/src/shared/gatt-client.c b/src/shared/gatt-client.c
index 2870d5445..f4cad8fb3 100644
--- a/src/shared/gatt-client.c
+++ b/src/shared/gatt-client.c
@@ -49,6 +49,7 @@ struct bt_gatt_client {
 	struct bt_att *att;
 	int ref_count;
 	uint8_t features;
+	bool skip_features;
 
 	struct bt_gatt_client *parent;
 	struct queue *clones;
@@ -2105,6 +2106,9 @@ static void write_client_features(struct bt_gatt_client *client)
 	uint16_t handle;
 	const uint8_t *feat = NULL;
 
+	if (client->skip_features)
+		return;
+
 	bt_uuid16_create(&uuid, GATT_CHARAC_CLI_FEAT);
 
 	gatt_db_find_by_type(client->db, 0x0001, 0xffff, &uuid,
@@ -2753,6 +2757,18 @@ bool bt_gatt_client_set_debug(struct bt_gatt_client *client,
 	return true;
 }
 
+bool bt_gatt_client_skip_features(struct bt_gatt_client *client)
+{
+	if (!client)
+		return false;
+
+	/* The server won't be told about any feature so don't use them */
+	client->skip_features = true;
+	client->features = 0;
+
+	return true;
+}
+
 uint16_t bt_gatt_client_get_mtu(struct bt_gatt_client *client)
 {
 	if (!client || !client->att)
diff --git a/src/shared/gatt-client.h b/src/shared/gatt-client.h
index 65266e11a..5f210cace 100644
--- a/src/shared/gatt-client.h
+++ b/src/shared/gatt-client.h
@@ -66,6 +66,7 @@ uint16_t bt_gatt_client_get_mtu(struct bt_gatt_client *client);
 struct bt_att *bt_gatt_client_get_att(struct bt_gatt_client *client);
 struct gatt_db *bt_gatt_client_get_db(struct bt_gatt_client *client);
 uint8_t bt_gatt_client_get_features(struct bt_gatt_client *client);
+bool bt_gatt_client_skip_features(struct bt_gatt_client *client);
 
 bool bt_gatt_client_cancel(struct bt_gatt_client *client, unsigned int id);
 bool bt_gatt_client_cancel_all(struct bt_gatt_client *client);

-- 
2.54.0

