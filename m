From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 07 Dec 2026 17:25:27 +0800
Subject: [PATCH wireless 3/4] wifi: nxpwifi: validate scan response extents
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nxpwifi-fw-lengths-v1-3-9204d8bafbe5@gmail.com>
References: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
In-Reply-To: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
To: Jeff Chen <jeff.chen_1@nxp.com>
Cc: linux-wireless@vger.kernel.org, 
 Francesco Dolcini <francesco@dolcini.it>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635524; l=2539;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=4noGsRlXGyUC27RTNHlCvymjThEbIYoEdEScSQCFZNI=;
 b=7U169J3W6qUbVhbwcOa8iROpshf8H7Mp33qRt+LHgynp/YxFAfxtKURirbOjIsJSSKu6LreWZ
 +029UAHmUqEA7AgroBl0hque9VR5XIestbf7fn0Zmcdvx0zXWGRJlEx
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nxpwifi_ret_802_11_scan() subtracts the firmware's bss_descript_size
from resp->size to get the size of the TLV area. Nothing checks that
the BSS data fits in the response. A larger value wraps tlv_buf_size,
so nxpwifi_find_tlv() and the BSS parser read past the response. For
BG_SCAN_QUERY the old size also ignores the 4-byte report_condition.

Reject a response that is too short for its fixed part or its BSS
data. Compute the TLV size from the real offset of the BSS data.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 73b01e57ed3e ("wifi: nxp: add nxpwifi driver for IW61x")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/nxp/nxpwifi/scan.c | 14 ++++++++++----
 1 file changed, 10 insertions(+), 4 deletions(-)

diff --git a/drivers/net/wireless/nxp/nxpwifi/scan.c b/drivers/net/wireless/nxp/nxpwifi/scan.c
index d68fe4c5a32f..2055a586aca2 100644
--- a/drivers/net/wireless/nxp/nxpwifi/scan.c
+++ b/drivers/net/wireless/nxp/nxpwifi/scan.c
@@ -1950,6 +1950,7 @@ int nxpwifi_ret_802_11_scan(struct nxpwifi_private *priv,
 	u32 bytes_left;
 	u32 idx;
 	u32 tlv_buf_size;
+	u32 fixed_size;
 	const struct nxpwifi_ie_types_chan_band_list_param_set *chan_band_tlv;
 	const struct chan_band_param_set *chan_band;
 	u8 is_bgscan_resp;
@@ -1982,6 +1983,14 @@ int nxpwifi_ret_802_11_scan(struct nxpwifi_private *priv,
 		    bytes_left);
 
 	scan_resp_size = le16_to_cpu(resp->size);
+	fixed_size = scan_rsp->bss_desc_and_tlv_buffer - (u8 *)resp;
+	if (scan_resp_size < fixed_size ||
+	    bytes_left > scan_resp_size - fixed_size) {
+		nxpwifi_dbg(adapter, ERROR,
+			    "SCAN_RESP: BSS data exceeds response\n");
+		ret = -EINVAL;
+		goto check_next_scan;
+	}
 
 	nxpwifi_dbg(adapter, INFO,
 		    "info: SCAN_RESP: returned %d APs before parsing\n",
@@ -1993,10 +2002,7 @@ int nxpwifi_ret_802_11_scan(struct nxpwifi_private *priv,
 	 * TLV buffer size = scan_resp_size minus the fixed fields, BSS
 	 * description data, and the command response header (S_DS_GEN).
 	 */
-	tlv_buf_size = scan_resp_size - (bytes_left
-					 + sizeof(scan_rsp->bss_descript_size)
-					 + sizeof(scan_rsp->number_of_sets)
-					 + S_DS_GEN);
+	tlv_buf_size = scan_resp_size - fixed_size - bytes_left;
 
 	tlv_data = (scan_rsp->bss_desc_and_tlv_buffer +
 					  bytes_left);

-- 
2.34.1

