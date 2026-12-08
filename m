From: Andrea Mastellone <artu72@gmail.com>
Date: Tue, 08 Dec 2026 10:59:01 +0100
Subject: [PATCH RFC] Bluetooth: Add a default CE length for LE Connection
 Update
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-le-conn-ce-len-v1-1-33e3cf037ced@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQrCMBAF0KsMf92BNqg02QoewK24CMlXB8pUE
 hCh9O6C7wBvQ2czdiTZ0PixbqsjyTQIyiv7k2oVSRDGcJrCOOtCLau7FupC13ica86HyBojBsG
 78WHff3jD9XLGfd9/iKZn22UAAAA=
X-Change-ID: 20261208-le-conn-ce-len-958daa49ed99
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Kyle Pepper <cochcoder@proton.me>, Andrea Mastellone <artu72@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796723962; l=7097;
 i=artu72@gmail.com; s=20261206; h=from:subject:message-id;
 bh=fqsfKwWhaygSMMVN1xE0LbopDW+UQirD26A3s+X/RFE=;
 b=mK5dzsQEeBtufg42zKYl4Ja1RhUuLg9J34+7uSHDq/JBtWKJlzhtKAHi7LlrQbXc4Pj+zUqH1
 4kEK5c94pLEDqU6bX/xGgFnZQLAoxiXaUdZ0A74GKeT6chRAJ4TxJOk
X-Developer-Key: i=artu72@gmail.com; a=ed25519;
 pk=jWLAt9/65Fgvz8ecvhTzVp77J6wfTvGJvODuF5MRSTo=
X-Endpoint-Received: by B4 Relay for artu72@gmail.com/20261206 with auth_id=1772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

LE Connection Update is always sent with Minimum_CE_Length and
Maximum_CE_Length 0, both by hci_le_conn_update_sync() (parameters set
through mgmt, e.g. by bluetoothd) and by le_conn_update_sync()
(parameter requests from the peripheral).

With several connections at the same interval, a CE length of 0 can let
the controller place their connection events on top of each other, and
then it serves each link only every other event. This happens with an
Intel AX210 streaming ASHA to the two devices of a binaural hearing aid
set (Cochlear Nucleus 7 and Nucleus 8): both links run at 20 ms with one
audio packet per event, and after the update with CE length 0 one side
gets about 25 packets per second instead of 50, so its audio breaks up.
Sending the same update with a CE length of 3.75 ms (0x0006), enough for
one packet exchange, makes the controller keep the events apart, and
both sides run at 50 packets per second.

Doing this from user space means sending a second update over a raw HCI
socket after the one from bluetoothd. Between the two, at every stream
start, one side ran at half rate with about 200 ms of TX latency and
lost 10 to 30 packets.

Add le_conn_ce_len to the default system configuration (type 0x0025, in
units of 0.625 ms, default 0, which keeps the current behaviour) and use
it as minimum and maximum CE length in LE Connection Update.

Signed-off-by: Andrea Mastellone <artu72@gmail.com>
---
This is an RFC because I am not sure about the interface. The problem
and the measurements are in the commit message; the btmon captures and
the user space workaround are at
https://github.com/artu72/asha-binaural-linux

Questions:

1. Is a default system configuration parameter the right place? It
   applies to every LE connection of the adapter, while only some links
   need it (here the two links of an ASHA set). A per-device value would
   need a new field in Load Connection Parameters. The CE length is only
   a hint for the controller, so a global default looked acceptable.

2. Should the same value also be used when the connection is created
   (hci_le_create_conn_sync(), set_ext_conn_params()) and in the reply to
   LE Remote Connection Parameter Request? This patch only changes the
   two LE Connection Update paths, which are the ones I could test.

3. The new type also needs to be documented in doc/mgmt-api.txt, and
   bluetoothd needs a main.conf option to set it. I can send the BlueZ
   side if the kernel side is acceptable.

Testing: the same change as a module parameter (le_conn_ce_len=6, used
in the same two places) has been running on 7.3.7 and 7.3.8 with an
AX210 and a Nucleus 7 + Nucleus 8 pair since 6 December. After each
stream start there is a single update that already has CE length
3.75 ms, and both links run at 50 packets per second. This patch is
compile-tested (W=1) on bluetooth-next.
---
 include/net/bluetooth/hci_core.h | 1 +
 net/bluetooth/hci_conn.c         | 4 ++--
 net/bluetooth/hci_core.c         | 1 +
 net/bluetooth/hci_sync.c         | 4 ++--
 net/bluetooth/mgmt_config.c      | 6 ++++++
 5 files changed, 12 insertions(+), 4 deletions(-)

diff --git a/include/net/bluetooth/hci_core.h b/include/net/bluetooth/hci_core.h
index a5a759e8f257..db60cf0445db 100644
--- a/include/net/bluetooth/hci_core.h
+++ b/include/net/bluetooth/hci_core.h
@@ -417,6 +417,7 @@ struct hci_dev {
 	__u16		le_conn_max_interval;
 	__u16		le_conn_latency;
 	__u16		le_supv_timeout;
+	__u16		le_conn_ce_len;
 	__u16		le_min_rate_interval;
 	__u16		le_def_tx_len;
 	__u16		le_def_tx_time;
diff --git a/net/bluetooth/hci_conn.c b/net/bluetooth/hci_conn.c
index efeeb78585c4..4bb82c8682de 100644
--- a/net/bluetooth/hci_conn.c
+++ b/net/bluetooth/hci_conn.c
@@ -536,8 +536,8 @@ static int le_conn_update_sync(struct hci_dev *hdev, void *data)
 	cp.conn_interval_max	= cpu_to_le16(d->max);
 	cp.conn_latency		= cpu_to_le16(d->latency);
 	cp.supervision_timeout	= cpu_to_le16(d->to_multiplier);
-	cp.min_ce_len		= cpu_to_le16(0x0000);
-	cp.max_ce_len		= cpu_to_le16(0x0000);
+	cp.min_ce_len		= cpu_to_le16(hdev->le_conn_ce_len);
+	cp.max_ce_len		= cpu_to_le16(hdev->le_conn_ce_len);
 	timeout			= conn->conn_timeout;
 
 	hci_dev_unlock(hdev);
diff --git a/net/bluetooth/hci_core.c b/net/bluetooth/hci_core.c
index 024960e9af66..13fd0c7348fa 100644
--- a/net/bluetooth/hci_core.c
+++ b/net/bluetooth/hci_core.c
@@ -2639,6 +2639,7 @@ struct hci_dev *hci_alloc_dev_priv(int sizeof_priv)
 	hdev->le_conn_max_interval = 0x0028;
 	hdev->le_conn_latency = 0x0000;
 	hdev->le_supv_timeout = 0x002a;
+	hdev->le_conn_ce_len = 0x0000;
 	hdev->le_def_tx_len = 0x001b;
 	hdev->le_def_tx_time = 0x0148;
 	hdev->le_max_tx_len = 0x001b;
diff --git a/net/bluetooth/hci_sync.c b/net/bluetooth/hci_sync.c
index ece4d8e44713..9aa2ba342434 100644
--- a/net/bluetooth/hci_sync.c
+++ b/net/bluetooth/hci_sync.c
@@ -8205,8 +8205,8 @@ int hci_le_conn_update_sync(struct hci_dev *hdev, struct hci_conn *conn,
 	cp.conn_interval_max	= cpu_to_le16(params->conn_max_interval);
 	cp.conn_latency		= cpu_to_le16(params->conn_latency);
 	cp.supervision_timeout	= cpu_to_le16(params->supervision_timeout);
-	cp.min_ce_len		= cpu_to_le16(0x0000);
-	cp.max_ce_len		= cpu_to_le16(0x0000);
+	cp.min_ce_len		= cpu_to_le16(hdev->le_conn_ce_len);
+	cp.max_ce_len		= cpu_to_le16(hdev->le_conn_ce_len);
 
 	return __hci_cmd_sync_status(hdev, HCI_OP_LE_CONN_UPDATE,
 				     sizeof(cp), &cp, HCI_CMD_TIMEOUT);
diff --git a/net/bluetooth/mgmt_config.c b/net/bluetooth/mgmt_config.c
index ccba61f94977..9dcbe610ddee 100644
--- a/net/bluetooth/mgmt_config.c
+++ b/net/bluetooth/mgmt_config.c
@@ -95,6 +95,7 @@ int read_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		HDEV_PARAM_U8(hdt_def_format);
 		HDEV_PARAM_U16(hdt_def_rates);
 		HDEV_PARAM_U8(eks_oppt);
+		HDEV_PARAM_U16(le_conn_ce_len);
 	} __packed rp = {
 		TLV_SET_U16(0x0000, def_page_scan_type),
 		TLV_SET_U16(0x0001, def_page_scan_int),
@@ -133,6 +134,7 @@ int read_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		TLV_SET_U8(0x0022, hdt_def_format),
 		TLV_SET_U16(0x0023, hdt_def_rates),
 		TLV_SET_U8(0x0024, eks_oppt),
+		TLV_SET_U16(0x0025, le_conn_ce_len),
 	};
 
 	bt_dev_dbg(hdev, "sock %p", sk);
@@ -241,6 +243,7 @@ int set_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		case 0x001d:
 		case 0x001e:
 		case 0x0023:
+		case 0x0025:
 			exp_type_len = sizeof(u16);
 			break;
 		case 0x001f:
@@ -444,6 +447,9 @@ int set_def_system_config(struct sock *sk, struct hci_dev *hdev, void *data,
 		case 0x0024:
 			hdev->eks_oppt = !!TLV_GET_U8(buffer);
 			break;
+		case 0x0025:
+			hdev->le_conn_ce_len = TLV_GET_LE16(buffer);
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

