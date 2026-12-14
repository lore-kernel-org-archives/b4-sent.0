From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Mon, 14 Dec 2026 14:44:22 +0800
Subject: [PATCH iwlwifi-next 1/4] wifi: iwlwifi: dvm: validate sta_id and
 tid in BA notification
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261214-iwlwifi-dvm-fw-checks-v1-1-b84e12bb9750@gmail.com>
References: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
In-Reply-To: <20261214-iwlwifi-dvm-fw-checks-v1-0-b84e12bb9750@gmail.com>
To: Miri Korenblit <miriam.rachel.korenblit@intel.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, linux-wireless@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797230661; l=1215;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=ZP6prwNmhtSuVXkyr+6HH/+1Y4rgz7R4SI0mtFSe1H0=;
 b=8tgmWfuOBZXmFYMa6xRJtRVqt19a3HKZ+wQZkGeGXl13ocNRKTyORzoZHcu57LOwI5nM15LI7
 wy6KK1EyXiTDLvV6Ha0i9u20iB4D4AwS4f5k/pLZ4n9+qjovBZr6DxV
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

iwlagn_rx_reply_compressed_ba() uses the u8 sta_id and tid from the
firmware to index priv->tid_data[16][8] without a check. Larger values
read and can write out of bounds.

Return early on such values, as for scd_flow.

Found with a CodeQL-based static analysis tool.
Reproduced in a userspace harness under UBSan and AddressSanitizer.
Not tested on hardware.

Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/net/wireless/intel/iwlwifi/dvm/tx.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/net/wireless/intel/iwlwifi/dvm/tx.c b/drivers/net/wireless/intel/iwlwifi/dvm/tx.c
index 8dbc52971e7b..177783cdc7e1 100644
--- a/drivers/net/wireless/intel/iwlwifi/dvm/tx.c
+++ b/drivers/net/wireless/intel/iwlwifi/dvm/tx.c
@@ -1288,6 +1288,10 @@ void iwlagn_rx_reply_compressed_ba(struct iwl_priv *priv,
 
 	sta_id = ba_resp->sta_id;
 	tid = ba_resp->tid;
+	if (sta_id >= IWLAGN_STATION_COUNT || tid >= IWL_MAX_TID_COUNT) {
+		IWL_ERR(priv, "BA for invalid sta_id %d tid %d\n", sta_id, tid);
+		return;
+	}
 	agg = &priv->tid_data[sta_id][tid].agg;
 
 	spin_lock_bh(&priv->sta_lock);

-- 
2.34.1

