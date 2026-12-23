From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Tue, 22 Dec 2026 20:10:28 -0600
Subject: [PATCH ath-next v2] wifi: ath10k: don't arm the scan timeout for a
 scan that did not start
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-b4-ath10k-scan-timeout-v2-1-fd2b443d0d0a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAJMtK2sC/yWM0Q6CMAwAf4X02Sas4jT+iuFhjCLVOMxaDAnh3
 5n6eLncraCchRWu1QqZP6IypQJ0qCCOId0ZpS8MVJN35C7YNRhsdPUTNYaEJi+eZkN/jiGcaOj
 p6KHE78yDLL/xDUqAiReD9m907h4c7fuFbdsBAMboDIQAAAA=
X-Change-ID: 20261218-b4-ath10k-scan-timeout-67caa52fd236
To: Jeff Johnson <jjohnson@kernel.org>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Jeff Johnson <jeff.johnson@oss.qualcomm.com>, 
 linux-wireless@vger.kernel.org, ath10k@lists.infradead.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797991827; l=2616;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=C933H77nUJfSnya/HLjJ4RAKdA/W0tS9Ms9HGB+CDeM=;
 b=z13zVsro7yxNBGS9Jg5SHXc0ImStK+UZSkIFjPgTJcK05shgT7vdt+ohlOb01ax4V37gogn6o
 qVhmHcBu5fMDdmBlF2loVH5nf5Cczx8NLsSOM1fl7mQbdQk2Km0CTSL
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When ath10k_start_scan() fails, ath10k_hw_scan() sets the scan state
back to idle and returns the error to mac80211, but first still queues
ar->scan.timeout. The timeout then stays pending for the full scan time
(20 s by default) although no scan is running. A scan started within
that time gets no timeout of its own, as the work is already pending,
and the stale one aborts it early.

Don't queue the timeout when the scan did not start, as
ath10k_remain_on_channel() already does. Until commit 634349bae0b2
("ath10k: move hw_scan worker queuing") ath10k_start_scan() queued it,
on success only.

ath11k has the same code; there, a QCN9074 firmware crash during a scan
left such a timeout pending.

Fixes: 634349bae0b2 ("ath10k: move hw_scan worker queuing")
Reviewed-by: Loic Poulain <loic.poulain@oss.qualcomm.com>
Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
This was patch 3 of the series "wifi: ath10k/ath11k: firmware recovery
deadlock and stale scan timeouts", where Loic reviewed it. It is sent
again on its own so that it does not wait for the two ath11k patches of
that series, which stay as they were posted. The code is unchanged.

The stale timeout was seen on ath11k, which has the same code: on a
QCN9074 a firmware crash failed a scan start with -110, the timeout was
armed anyway and fired after the dead radio had been unbound. On
ath10k this is compile-tested only (x86_64, W=1, on ath-next).

The change and this message were written with Claude, an AI coding
assistant.

Changes in v2:
- Sent on its own instead of as patch 3 of 3. No code change.
- Picked up the Reviewed-by from Loic.
- Dropped the Assisted-by trailer; the note on AI use is above.
- Link to v1: https://lore.kernel.org/all/20261105-ath-recovery-scan-timeout-v1-3-99a70d89e114@gmail.com/
---
 drivers/net/wireless/ath/ath10k/mac.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/net/wireless/ath/ath10k/mac.c b/drivers/net/wireless/ath/ath10k/mac.c
index 9501aa15fceae..aa5346b9c8169 100644
--- a/drivers/net/wireless/ath/ath10k/mac.c
+++ b/drivers/net/wireless/ath/ath10k/mac.c
@@ -6489,6 +6489,7 @@ static int ath10k_hw_scan(struct ieee80211_hw *hw,
 		spin_lock_bh(&ar->data_lock);
 		ar->scan.state = ATH10K_SCAN_IDLE;
 		spin_unlock_bh(&ar->data_lock);
+		goto exit;
 	}
 
 	ieee80211_queue_delayed_work(ar->hw, &ar->scan.timeout,

---
base-commit: 6c17058df51333bde765894cdb421862187d8c9d
change-id: 20261218-b4-ath10k-scan-timeout-67caa52fd236

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

