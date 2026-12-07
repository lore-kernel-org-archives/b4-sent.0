From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 07 Dec 2026 17:25:25 +0800
Subject: [PATCH wireless 1/4] wifi: nxpwifi: validate GET_HW_SPEC TLV
 lengths before parsing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nxpwifi-fw-lengths-v1-1-9204d8bafbe5@gmail.com>
References: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
In-Reply-To: <20261207-nxpwifi-fw-lengths-v1-0-9204d8bafbe5@gmail.com>
To: Jeff Chen <jeff.chen_1@nxp.com>
Cc: linux-wireless@vger.kernel.org, 
 Francesco Dolcini <francesco@dolcini.it>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796635524; l=2286;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=y2A5ULS77nGlOVKouYEaicYO7k1atpWO+m03Rbaucw8=;
 b=o5+GWJbC2n/BlVTeu3aF7n0fxnuLwLg2z9oOwhMSGHqimbQ0xuaramEPZOdedD4EqFfUYH1Ay
 eh7cQe+fMLUDhxs3zVawBOv5ocQX2sLEU+XJSOcQaCwSLorhD8TaDJY
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

nxpwifi_ret_sta_get_hw_spec() does not check that a GET_HW_SPEC TLV
fits in the bytes left. A TLV that is too long makes left_len negative.
The loop compares left_len with a size_t, so the walk then reads past
the response until it faults. A response size below S_DS_GEN wraps
resp_size in a u16 and also sends the walk past the response.

Compute the TLV space without the wrap and stop at a TLV that does not
fit.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 73b01e57ed3e ("wifi: nxp: add nxpwifi driver for IW61x")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/nxp/nxpwifi/sta_cmd.c | 12 +++++++++---
 1 file changed, 9 insertions(+), 3 deletions(-)

diff --git a/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c b/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c
index 56c2d99722d8..09f9e3b2570d 100644
--- a/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c
+++ b/drivers/net/wireless/nxp/nxpwifi/sta_cmd.c
@@ -51,6 +51,7 @@ nxpwifi_ret_sta_get_hw_spec(struct nxpwifi_private *priv,
 	struct hw_spec_secure_boot_uuid *sb_uuid;
 	u16 resp_size, api_id;
 	int i, left_len, parsed_len = 0;
+	int tlv_len;
 
 	adapter->fw_cap_info = le32_to_cpu(hw_spec->fw_cap_info);
 
@@ -89,12 +90,17 @@ nxpwifi_ret_sta_get_hw_spec(struct nxpwifi_private *priv,
 		adapter->is_hw_11ac_capable = false;
 	}
 
-	resp_size = le16_to_cpu(resp->size) - S_DS_GEN;
-	if (resp_size > sizeof(struct host_cmd_ds_get_hw_spec)) {
+	resp_size = le16_to_cpu(resp->size);
+	if (resp_size > S_DS_GEN + sizeof(struct host_cmd_ds_get_hw_spec)) {
 		/* we have variable HW SPEC information */
-		left_len = resp_size - sizeof(struct host_cmd_ds_get_hw_spec);
+		left_len = resp_size - S_DS_GEN -
+			   sizeof(struct host_cmd_ds_get_hw_spec);
 		while (left_len > sizeof(struct nxpwifi_ie_types_header)) {
 			tlv = (void *)&hw_spec->tlv + parsed_len;
+			tlv_len = sizeof(*tlv) + le16_to_cpu(tlv->len);
+			if (tlv_len > left_len)
+				break;
+
 			switch (le16_to_cpu(tlv->type)) {
 			case TLV_TYPE_API_REV:
 				api_rev = (struct hw_spec_api_rev *)tlv;

-- 
2.34.1

