From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 07 Dec 2026 17:25:26 +0800
Subject: [PATCH wireless 2/4] wifi: nxpwifi: handle command responses
 shorter than the fixed part
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nxpwifi-fw-lengths-v1-2-9204d8bafbe5@gmail.com>
References: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
In-Reply-To: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
To: Jeff Chen <jeff.chen_1@nxp.com>
Cc: linux-wireless@vger.kernel.org, 
 Francesco Dolcini <francesco@dolcini.it>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635524; l=3098;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=ShjiDCmjcHcilXYjvp0RPygMxLzQDkWyuuBx/C6wYgg=;
 b=rRODMaAwrdvV5Kht3z3uW/kFfCBZJw5Fjeg3HR1kJM5dULtE22YCFYyZHBNtKxFv0PRtWuJJy
 rkxOUU4/GEbAzuEKtHTzd3dys09tBVNFdyNGUHJZgi/yeNSJMFgD4Lk
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nxpwifi_ret_802_11_scan_ext(), nxpwifi_ret_sta_tx_rate_cfg() and
nxpwifi_ret_sta_chan_region_cfg() subtract the fixed part from
resp->size in a u16. A shorter response wraps the TLV budget to about
64 KB. The walk then reads past a command buffer of at most 4 KB. The
size check in nxpwifi_process_cmdresp() does not catch this.

Reject such a response in the rate and region handlers, as
nxpwifi_ret_11ax_cfg() does. In the scan handler, skip the walk so the
scan still completes.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 73b01e57ed3e ("wifi: nxp: add nxpwifi driver for IW61x")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/nxp/nxpwifi/scan.c    | 7 +++++--
 drivers/net/wireless/nxp/nxpwifi/sta_cmd.c | 6 ++++++
 2 files changed, 11 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/nxp/nxpwifi/scan.c b/drivers/net/wireless/nxp/nxpwifi/scan.c
index 877cb0c64beb..d68fe4c5a32f 100644
--- a/drivers/net/wireless/nxp/nxpwifi/scan.c
+++ b/drivers/net/wireless/nxp/nxpwifi/scan.c
@@ -2376,7 +2376,7 @@ int nxpwifi_ret_802_11_scan_ext(struct nxpwifi_private *priv,
 	struct host_cmd_ds_802_11_scan_ext *ext_scan_resp;
 	struct nxpwifi_ie_types_header *tlv;
 	struct nxpwifi_ietypes_chanstats *tlv_stat;
-	u16 buf_left, type, len;
+	u16 resp_size, buf_left, type, len;
 
 	struct host_cmd_ds_command *cmd_ptr;
 	struct cmd_ctrl_node *cmd_node;
@@ -2387,7 +2387,10 @@ int nxpwifi_ret_802_11_scan_ext(struct nxpwifi_private *priv,
 	ext_scan_resp = &resp->params.ext_scan;
 
 	tlv = (void *)ext_scan_resp->tlv_buffer;
-	buf_left = le16_to_cpu(resp->size) - (sizeof(*ext_scan_resp) + S_DS_GEN);
+	resp_size = le16_to_cpu(resp->size);
+	buf_left = 0;
+	if (resp_size > sizeof(*ext_scan_resp) + S_DS_GEN)
+		buf_left = resp_size - (sizeof(*ext_scan_resp) + S_DS_GEN);
 
 	while (buf_left >= sizeof(struct nxpwifi_ie_types_header)) {
 		type = le16_to_cpu(tlv->type);
diff --git a/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c b/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c
index 09f9e3b2570d..051f7c599892 100644
--- a/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c
+++ b/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c
@@ -2019,6 +2019,9 @@ nxpwifi_ret_sta_tx_rate_cfg(struct nxpwifi_private *priv,
 	u16 tlv, tlv_buf_len, tlv_buf_left;
 	u8 *tlv_buf;
 
+	if (le16_to_cpu(resp->size) < S_DS_GEN + sizeof(*rate_cfg))
+		return -EINVAL;
+
 	tlv_buf = ((u8 *)rate_cfg) + sizeof(struct host_cmd_ds_tx_rate_cfg);
 	tlv_buf_left = le16_to_cpu(resp->size) - S_DS_GEN - sizeof(*rate_cfg);
 
@@ -2928,6 +2931,9 @@ nxpwifi_ret_sta_chan_region_cfg(struct nxpwifi_private *priv,
 	if (action != HOST_ACT_GEN_GET)
 		return 0;
 
+	if (le16_to_cpu(resp->size) < S_DS_GEN + sizeof(*reg))
+		return -EINVAL;
+
 	tlv_buf = (u8 *)reg + sizeof(*reg);
 	tlv_buf_left = le16_to_cpu(resp->size) - S_DS_GEN - sizeof(*reg);
 

-- 
2.34.1

