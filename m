From: Andrea Mastellone <artu72@gmail.com>
Date: Thu, 10 Dec 2026 12:11:27 +0100
Subject: [PATCH RFC v2] Bluetooth: Add a default CE length for LE
 connection parameters
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261210-le-conn-ce-len-v2-1-a15b9d02a44d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/3XNywrCMBBA0V8Js85IHj6argTBD3ArXYRk2g60i
 SRSlNJ/F7p3feHcFSoVpgqtWKHQwpVzglYYKSCMPg2EHKEVYJQ5a6ManAhDTgkD4UQJ3amJ3h8
 dRedACngV6vmzg0943G/QSQEj13cu332y6D398xaNGq0lG3plL4HidZg9T4eQZ+i2bfsBFI4MD
 LEAAAA=
X-Change-ID: 20261208-le-conn-ce-len-958daa49ed99
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Kyle Pepper <cochcoder@proton.me>, Andrea Mastellone <artu72@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796901087; l=10178;
 i=artu72@gmail.com; s=20261206; h=from:subject:message-id;
 bh=57PdcF6EvGJyPUj3Be6e3lJECtvG3QiDUTbkZzSnkJg=;
 b=667MMMdvZs8VcwsB6BY2lgqnNxEAZSmNLry0gnZG+i29FLopAIB9qHY+iX8lpTFOQnpsVNZu+
 v79rmgmctd1C4cbMmM9c77lg+ussnNLG0C7WrdeCDom0WBj2aLvoLhe
X-Developer-Key: i=artu72@gmail.com; a=ed25519;
 pk=jWLAt9/65Fgvz8ecvhTzVp77J6wfTvGJvODuF5MRSTo=
X-Endpoint-Received: by B4 Relay for artu72@gmail.com/20261206 with auth_id=1772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The host always sends Minimum_CE_Length and Maximum_CE_Length 0 when it
sets LE connection parameters on an existing connection: in
hci_le_conn_update_sync() (parameters set through mgmt, e.g. by
bluetoothd), in le_conn_update_sync() (L2CAP Connection Parameter Update
Requests from the peripheral) and in the reply to an LE Remote Connection
Parameter Request (the Link Layer procedure).

With several connections at the same interval, a CE length of 0 can let
the controller place their connection events on top of each other, and
then it serves each link only every other event. This happens with an
Intel AX210 streaming ASHA to the two devices of a binaural hearing aid
set (Cochlear Nucleus 7 and Nucleus 8): both links run at 20 ms with one
audio packet per event, and after the update with CE length 0 one side
gets about 25 packets per second instead of 50, so its audio breaks up.
Sending the same update with a CE length of 3.75 ms (0x0006), enough for
one packet exchange, makes the controller keep the events apart, and
both sides run at 50 packets per second. Android's hearing aid profile
sets a CE length too: 7.5 ms (0x000c) as both minimum and maximum for a
20 ms interval.

Doing this from user space means sending a second update over a raw HCI
socket after the one from bluetoothd. Between the two, at every stream
start, one side ran at half rate with about 200 ms of TX latency and
lost 10 to 30 packets.

Add le_conn_min_ce_len and le_conn_max_ce_len to the default system
configuration (types 0x0025 and 0x0026, in units of 0.625 ms, default 0,
which keeps the current behaviour) and use them in these three places.
The two values are set separately, so read each once and never send a
maximum below the minimum.

Signed-off-by: Andrea Mastellone <artu72@gmail.com>
---
This is an RFC because I am not sure about the interface. The problem
and the measurements are in the commit message; the btmon captures and
the user space workaround are at
https://github.com/artu72/asha-binaural-linux

Questions:

1. Is the default system configuration the right place? It applies to
   every LE connection of the adapter, while only some links need it
   (here the two links of an ASHA set). A per-device value would need
   new fields in Load Connection Parameters. The CE length is only a
   hint for the controller, so a global default looked acceptable, and
   the default of 0 keeps the current behaviour.

2. Should the same values also be used when the connection is created
   (hci_le_create_conn_sync(), set_ext_conn_params())? This version
   covers the three places where the host sets parameters on an
   existing connection.

3. The new types also need to be documented in doc/mgmt-api.txt, and
   bluetoothd needs main.conf options to set them. I can send the BlueZ
   side if the kernel side is acceptable.

Testing: the same change as a module parameter (one value used as
minimum and maximum, in hci_le_conn_update_sync() and
le_conn_update_sync()) has been running on 7.3.7 and 7.3.8 with an
AX210 and a Nucleus 7 + Nucleus 8 pair since 6 December. After each
stream start there is a single update that already has CE length
3.75 ms, and both links run at 50 packets per second. This version is
compile-tested (W=1) on bluetooth-next. The Link Layer reply path is
not exercised by these devices: they use L2CAP Connection Parameter
Update Requests.
---
Changes in v2:
- Split the value into a minimum (0x0025) and a maximum (0x0026), like
  the other min/max pairs in the default system configuration.
- Read each value once (READ_ONCE/WRITE_ONCE) and never send a maximum
  below the minimum.
- Also use the values in the reply to LE Remote Connection Parameter
  Request, and fix the commit message, which attributed peripheral
  requests in general to le_conn_update_sync().
- Mention Android's CE length for hearing aids (7.5 ms at 20 ms).
- Link to v1: https://lore.kernel.org/r/20261208-le-conn-ce-len-v1-1-33e3cf037ced@gmail.com
---
 include/net/bluetooth/hci_core.h |  4 ++++
 net/bluetooth/hci_conn.c         | 17 +++++++++++++++--
 net/bluetooth/hci_core.c         |  2 ++
 net/bluetooth/hci_event.c        |  3 +--
 net/bluetooth/hci_sync.c         |  3 +--
 net/bluetooth/mgmt_config.c      | 14 ++++++++++++++
 6 files changed, 37 insertions(+), 6 deletions(-)

diff --git a/include/net/bluetooth/hci_core.h b/include/net/bluetooth/hci_core.h
index a5a759e8f257..e1e4309d5e64 100644
--- a/include/net/bluetooth/hci_core.h
+++ b/include/net/bluetooth/hci_core.h
@@ -417,6 +417,8 @@ struct hci_dev {
 	__u16		le_conn_max_interval;
 	__u16		le_conn_latency;
 	__u16		le_supv_timeout;
+	__u16		le_conn_min_ce_len;
+	__u16		le_conn_max_ce_len;
 	__u16		le_min_rate_interval;
 	__u16		le_def_tx_len;
 	__u16		le_def_tx_time;
@@ -2682,6 +2684,8 @@ void mgmt_conn_subrate_notify(struct hci_dev *hdev, struct hci_conn *conn,
 			      u8 status);
 
 int hci_abort_conn(struct hci_conn *conn, u8 reason);
+void hci_le_conn_ce_len(struct hci_dev *hdev, __le16 *min_ce_len,
+			__le16 *max_ce_len);
 void hci_le_conn_update(struct hci_conn *conn, u16 min, u16 max, u16 latency,
 		      u16 to_multiplier);
 
diff --git a/net/bluetooth/hci_conn.c b/net/bluetooth/hci_conn.c
index efeeb78585c4..6cfeec532f4c 100644
--- a/net/bluetooth/hci_conn.c
+++ b/net/bluetooth/hci_conn.c
@@ -501,6 +501,20 @@ bool hci_setup_sync(struct hci_conn *conn, __u16 handle)
 	return hci_setup_sync_conn(conn, handle);
 }
 
+/* Minimum and maximum CE length for the LE connection parameters sent by the
+ * host. The two values are set separately through mgmt, so read each once
+ * and never return a maximum below the minimum.
+ */
+void hci_le_conn_ce_len(struct hci_dev *hdev, __le16 *min_ce_len,
+			__le16 *max_ce_len)
+{
+	u16 min_ce = READ_ONCE(hdev->le_conn_min_ce_len);
+	u16 max_ce = READ_ONCE(hdev->le_conn_max_ce_len);
+
+	*min_ce_len = cpu_to_le16(min_ce);
+	*max_ce_len = cpu_to_le16(max(min_ce, max_ce));
+}
+
 struct le_conn_update_data {
 	struct hci_conn *conn;
 	u16	min;
@@ -536,8 +550,7 @@ static int le_conn_update_sync(struct hci_dev *hdev, void *data)
 	cp.conn_interval_max	= cpu_to_le16(d->max);
 	cp.conn_latency		= cpu_to_le16(d->latency);
 	cp.supervision_timeout	= cpu_to_le16(d->to_multiplier);
-	cp.min_ce_len		= cpu_to_le16(0x0000);
-	cp.max_ce_len		= cpu_to_le16(0x0000);
+	hci_le_conn_ce_len(hdev, &cp.min_ce_len, &cp.max_ce_len);
 	timeout			= conn->conn_timeout;
 
 	hci_dev_unlock(hdev);
diff --git a/net/bluetooth/hci_core.c b/net/bluetooth/hci_core.c
index 024960e9af66..be0caf570849 100644
--- a/net/bluetooth/hci_core.c
+++ b/net/bluetooth/hci_core.c
@@ -2639,6 +2639,8 @@ struct hci_dev *hci_alloc_dev_priv(int sizeof_priv)
 	hdev->le_conn_max_interval = 0x0028;
 	hdev->le_conn_latency = 0x0000;
 	hdev->le_supv_timeout = 0x002a;
+	hdev->le_conn_min_ce_len = 0x0000;
+	hdev->le_conn_max_ce_len = 0x0000;
 	hdev->le_def_tx_len = 0x001b;
 	hdev->le_def_tx_time = 0x0148;
 	hdev->le_max_tx_len = 0x001b;
diff --git a/net/bluetooth/hci_event.c b/net/bluetooth/hci_event.c
index 98070f5e8285..9060334f3c31 100644
--- a/net/bluetooth/hci_event.c
+++ b/net/bluetooth/hci_event.c
@@ -7671,8 +7671,7 @@ static void hci_le_remote_conn_param_req_evt(struct hci_dev *hdev, void *data,
 	cp.interval_max = ev->interval_max;
 	cp.latency = ev->latency;
 	cp.timeout = ev->timeout;
-	cp.min_ce_len = 0;
-	cp.max_ce_len = 0;
+	hci_le_conn_ce_len(hdev, &cp.min_ce_len, &cp.max_ce_len);
 
 	hci_send_cmd(hdev, HCI_OP_LE_CONN_PARAM_REQ_REPLY, sizeof(cp), &cp);
 
diff --git a/net/bluetooth/hci_sync.c b/net/bluetooth/hci_sync.c
index ece4d8e44713..8e0e07e86c72 100644
--- a/net/bluetooth/hci_sync.c
+++ b/net/bluetooth/hci_sync.c
@@ -8205,8 +8205,7 @@ int hci_le_conn_update_sync(struct hci_dev *hdev, struct hci_conn *conn,
 	cp.conn_interval_max	= cpu_to_le16(params->conn_max_interval);
 	cp.conn_latency		= cpu_to_le16(params->conn_latency);
 	cp.supervision_timeout	= cpu_to_le16(params->supervision_timeout);
-	cp.min_ce_len		= cpu_to_le16(0x0000);
-	cp.max_ce_len		= cpu_to_le16(0x0000);
+	hci_le_conn_ce_len(hdev, &cp.min_ce_len, &cp.max_ce_len);
 
 	return __hci_cmd_sync_status(hdev, HCI_OP_LE_CONN_UPDATE,
 				     sizeof(cp), &cp, HCI_CMD_TIMEOUT);
diff --git a/net/bluetooth/mgmt_config.c b/net/bluetooth/mgmt_config.c
index ccba61f94977..fae9df18b577 100644
--- a/net/bluetooth/mgmt_config.c
+++ b/net/bluetooth/mgmt_config.c
@@ -95,6 +95,8 @@ int read_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		HDEV_PARAM_U8(hdt_def_format);
 		HDEV_PARAM_U16(hdt_def_rates);
 		HDEV_PARAM_U8(eks_oppt);
+		HDEV_PARAM_U16(le_conn_min_ce_len);
+		HDEV_PARAM_U16(le_conn_max_ce_len);
 	} __packed rp = {
 		TLV_SET_U16(0x0000, def_page_scan_type),
 		TLV_SET_U16(0x0001, def_page_scan_int),
@@ -133,6 +135,8 @@ int read_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		TLV_SET_U8(0x0022, hdt_def_format),
 		TLV_SET_U16(0x0023, hdt_def_rates),
 		TLV_SET_U8(0x0024, eks_oppt),
+		TLV_SET_U16(0x0025, le_conn_min_ce_len),
+		TLV_SET_U16(0x0026, le_conn_max_ce_len),
 	};
 
 	bt_dev_dbg(hdev, "sock %p", sk);
@@ -241,6 +245,8 @@ int set_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		case 0x001d:
 		case 0x001e:
 		case 0x0023:
+		case 0x0025:
+		case 0x0026:
 			exp_type_len = sizeof(u16);
 			break;
 		case 0x001f:
@@ -444,6 +450,14 @@ int set_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		case 0x0024:
 			hdev->eks_oppt = !!TLV_GET_U8(buffer);
 			break;
+		case 0x0025:
+			WRITE_ONCE(hdev->le_conn_min_ce_len,
+				   TLV_GET_LE16(buffer));
+			break;
+		case 0x0026:
+			WRITE_ONCE(hdev->le_conn_max_ce_len,
+				   TLV_GET_LE16(buffer));
+			break;
 		default:
 			bt_dev_warn(hdev, "unsupported parameter %u", type);
 			break;

---
base-commit: 37d36a7c7d904fe7f4151c575ddebe2111a7cad1
change-id: 20261208-le-conn-ce-len-958daa49ed99

Best regards,
-- 
Andrea Mastellone <artu72@gmail.com>

