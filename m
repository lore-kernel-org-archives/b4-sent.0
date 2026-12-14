From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:25 +0800
Subject: [PATCH iwlwifi-next 4/4] wifi: iwlwifi: dvm: validate REPLY_TX
 response length
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iwlwifi-dvm-fw-checks-v1-4-b84e12bb9750@gmail.com>
References: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
In-Reply-To: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230661; l=2107;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=+49vqG4vcREVdjO3/3Gdk7io4d1546ZcJvtqdFNX03A=;
 b=A0LnhfEgi9xm/m9l0L5YgilXr+g6lx/3gTFdhR9p5X1q2Pii9RvCDbtbfqdQvUxfa8w18vYbs
 1qOX8cRt99oCOD+IngKS+EuH4b3vZ8xNqHxDq0onVaXKHomfAWv98Ox
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwlagn_rx_reply_tx() reads frame_count status entries and the SSN word
after them. A short response with a large frame_count makes it read
about 1 KB past the response, which can be past the end of the receive
buffer.

Add the length check that iwl_mvm_rx_tx_cmd() has.

Found with a CodeQL-based static analysis tool.
Reproduced in a userspace harness under AddressSanitizer. Not tested
on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/intel/iwlwifi/dvm/tx.c | 16 ++++++++++++++--
 1 file changed, 14 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/intel/iwlwifi/dvm/tx.c b/drivers/net/wireless/intel/iwlwifi/dvm/tx.c
index 177783cdc7e1..9894a1e84e97 100644
--- a/drivers/net/wireless/intel/iwlwifi/dvm/tx.c
+++ b/drivers/net/wireless/intel/iwlwifi/dvm/tx.c
@@ -1116,9 +1116,10 @@ void iwlagn_rx_reply_tx(struct iwl_priv *priv, struct iwl_rx_cmd_buffer *rxb)
 	int txq_id = SEQ_TO_QUEUE(sequence);
 	int cmd_index __maybe_unused = SEQ_TO_INDEX(sequence);
 	struct iwlagn_tx_resp *tx_resp = (void *)pkt->data;
+	u32 len = iwl_rx_packet_payload_len(pkt);
 	struct ieee80211_hdr *hdr;
-	u32 status = le16_to_cpu(tx_resp->status.status);
-	u16 ssn = iwlagn_get_scd_ssn(tx_resp);
+	u32 status;
+	u16 ssn;
 	int tid;
 	int sta_id;
 	int freed;
@@ -1128,6 +1129,17 @@ void iwlagn_rx_reply_tx(struct iwl_priv *priv, struct iwl_rx_cmd_buffer *rxb)
 	struct iwl_rxon_context *ctx;
 	bool is_agg = (txq_id >= IWLAGN_FIRST_AMPDU_QUEUE);
 
+	/* the SCD SSN word follows the frame_count status entries */
+	if (len < sizeof(*tx_resp) ||
+	    len < offsetof(struct iwlagn_tx_resp, status) +
+		  (tx_resp->frame_count + 1) * sizeof(__le32)) {
+		IWL_ERR(priv, "Invalid REPLY_TX size %u\n", len);
+		return;
+	}
+
+	status = le16_to_cpu(tx_resp->status.status);
+	ssn = iwlagn_get_scd_ssn(tx_resp);
+
 	tid = (tx_resp->ra_tid & IWLAGN_TX_RES_TID_MSK) >>
 		IWLAGN_TX_RES_TID_POS;
 	sta_id = (tx_resp->ra_tid & IWLAGN_TX_RES_RA_MSK) >>

-- 
2.34.1

