From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:24 +0800
Subject: [PATCH iwlwifi-next 3/4] wifi: iwlwifi: dvm: fix the RX MPDU
 length check
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iwlwifi-dvm-fw-checks-v1-3-b84e12bb9750@gmail.com>
References: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
In-Reply-To: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230661; l=1327;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=rAkuXJ7gA2GrAnSLdnR35XFwwpi/UMrW2qJDM18StQE=;
 b=pNo9TM99eRxzMoFTgD9u+jnPa57yb1YhYm3wXPIwiAQ+YUCGAGEtRLKsFvviPcgtOTT9J+m5x
 kkclwI3uyZaCKsArmDdR3nWay9NaD0CChb6xLf0x1qMs3VMQ8LlE2NL
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwlagn_rx_reply_rx() checks byte_count against iwl_rx_packet_len(),
which counts the 4-byte command header. With a byte_count up to 4 bytes
too large, the RX status word after the frame is read past the
notification. For a notification at the end of the receive buffer, this
read leaves the buffer.

Use iwl_rx_packet_payload_len() for both checks, as
iwl_mvm_rx_rx_mpdu() does.

Found with a CodeQL-based static analysis tool.
Reproduced in a userspace harness under AddressSanitizer. Not tested
on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/intel/iwlwifi/dvm/rx.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/net/wireless/intel/iwlwifi/dvm/rx.c b/drivers/net/wireless/intel/iwlwifi/dvm/rx.c
index bc11aec2d328..2c7d10694cfc 100644
--- a/drivers/net/wireless/intel/iwlwifi/dvm/rx.c
+++ b/drivers/net/wireless/intel/iwlwifi/dvm/rx.c
@@ -780,7 +780,7 @@ static void iwlagn_rx_reply_rx(struct iwl_priv *priv,
 	struct iwl_rx_phy_res *phy_res;
 	__le32 rx_pkt_status;
 	struct iwl_rx_mpdu_res_start *amsdu;
-	u32 len, pkt_len = iwl_rx_packet_len(pkt);
+	u32 len, pkt_len = iwl_rx_packet_payload_len(pkt);
 	u32 ampdu_status;
 	u32 rate_n_flags;
 

-- 
2.34.1

