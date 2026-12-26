From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:09:54 +0800
Subject: [PATCH 1/2] wifi: wcn36xx: Prepare SMD receive state before
 opening WLAN_CTRL
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-09-wcn36xx-smd-init-v1-1-f4c5d8bae3fc@gmail.com>
References: <20261227-lumia-09-wcn36xx-smd-init-v1-0-f4c5d8bae3fc@gmail.com>
In-Reply-To: <20261227-lumia-09-wcn36xx-smd-init-v1-0-f4c5d8bae3fc@gmail.com>
To: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Jeff Johnson <jjohnson@kernel.org>
Cc: linux-wireless@vger.kernel.org, wcn36xx@lists.infradead.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308595; l=8183;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=PB+dddr42FKmLH+Pi/5iuKwC1IRV0ugZDIhFZFvIVnM=;
 b=eh+pbZSFGqpPP+QBZ6FVkXIFQu5bnpqshrIxnSvdlxcpmwayBR+ODLLvfnTqysrxuJLsjAltC
 DxK2zgU16vZADaU9NPsFVwzE0MXNe3BEcwqbuez3LgQjDuwZ234crM0
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

wcn36xx_probe() opens the WLAN_CTRL RPMsg channel before
wcn->hal_rsp_compl, wcn->hal_ind_lock, or wcn->hal_ind_wq have been
initialized (hal_rsp_compl is currently initialized lazily on the first
wcn36xx_smd_send_and_wait() call, and hal_ind_* in wcn36xx_smd_open()).
During WCNSS/RIVA remoteproc recovery on a Lumia 1020, reopening
WLAN_CTRL delivered a packet before the first request was sent, hitting
"spinlock bad magic" in complete(&wcn->hal_rsp_compl) from
wcn36xx_smd_rsp_process().

Similarly, a late response arriving after wait_for_completion_timeout()
expires can race with reuse of the shared wcn->hal_buf, and an
indication arriving before wcn36xx_smd_open() or during
wcn36xx_smd_close() can dereference an uninitialized or destroyed
hal_ind_wq.

Initialize hal_rx_lock and hal_rsp_compl in wcn36xx_probe() before
opening WLAN_CTRL. Rearm hal_rsp_compl per request under hal_rx_lock,
track active requests with hal_rsp_pending so unclaimed responses are
dropped without touching hal_buf, publish hal_ind_wq under hal_rx_lock
in wcn36xx_smd_open(), and detach it under hal_rx_lock before
cancel_work_sync() and destroy_workqueue() in wcn36xx_smd_close().

Tested on Nokia Lumia 1020 (MSM8960 / WCN3660): verified normal Wi-Fi
operation and confirmed the completion spinlock crash no longer occurs
across repeated RIVA remoteproc recovery cycles.

Fixes: 8e84c2582169 ("wcn36xx: mac80211 driver for Qualcomm WCN3660/WCN3680 hardware")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
 drivers/net/wireless/ath/wcn36xx/main.c    |  4 ++
 drivers/net/wireless/ath/wcn36xx/smd.c     | 66 +++++++++++++++++++++++-------
 drivers/net/wireless/ath/wcn36xx/wcn36xx.h |  4 +-
 3 files changed, 58 insertions(+), 16 deletions(-)

diff --git a/drivers/net/wireless/ath/wcn36xx/main.c b/drivers/net/wireless/ath/wcn36xx/main.c
index ad8a4bd91..56afbd451 100644
--- a/drivers/net/wireless/ath/wcn36xx/main.c
+++ b/drivers/net/wireless/ath/wcn36xx/main.c
@@ -1585,6 +1585,10 @@ static int wcn36xx_probe(struct platform_device *pdev)
 	mutex_init(&wcn->scan_lock);
 	__skb_queue_head_init(&wcn->amsdu);
 
+	/* WLAN_CTRL can deliver packets as soon as the endpoint opens. */
+	spin_lock_init(&wcn->hal_rx_lock);
+	init_completion(&wcn->hal_rsp_compl);
+
 	wcn->hal_buf = devm_kmalloc(wcn->dev, WCN36XX_HAL_BUF_SIZE, GFP_KERNEL);
 	if (!wcn->hal_buf) {
 		ret = -ENOMEM;
diff --git a/drivers/net/wireless/ath/wcn36xx/smd.c b/drivers/net/wireless/ath/wcn36xx/smd.c
index 32dec45db..06346d22f 100644
--- a/drivers/net/wireless/ath/wcn36xx/smd.c
+++ b/drivers/net/wireless/ath/wcn36xx/smd.c
@@ -422,14 +422,18 @@ static void wcn36xx_smd_set_sta_params(struct wcn36xx *wcn,
 static int wcn36xx_smd_send_and_wait(struct wcn36xx *wcn, size_t len)
 {
 	int ret;
-	unsigned long start;
+	unsigned long start, flags;
 	struct wcn36xx_hal_msg_header *hdr =
 		(struct wcn36xx_hal_msg_header *)wcn->hal_buf;
 	u16 req_type = hdr->msg_type;
 
 	wcn36xx_dbg_dump(WCN36XX_DBG_SMD_DUMP, "HAL >>> ", wcn->hal_buf, len);
 
-	init_completion(&wcn->hal_rsp_compl);
+	spin_lock_irqsave(&wcn->hal_rx_lock, flags);
+	reinit_completion(&wcn->hal_rsp_compl);
+	wcn->hal_rsp_pending = true;
+	spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
+
 	start = jiffies;
 	ret = rpmsg_send(wcn->smd_channel, wcn->hal_buf, len);
 	if (ret) {
@@ -448,6 +452,11 @@ static int wcn36xx_smd_send_and_wait(struct wcn36xx *wcn, size_t len)
 		    req_type, hdr->msg_type,
 		    jiffies_to_msecs(jiffies - start));
 out:
+	/* A timed-out response must not race reuse of the HAL buffer. */
+	spin_lock_irqsave(&wcn->hal_rx_lock, flags);
+	wcn->hal_rsp_pending = false;
+	spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
+
 	return ret;
 }
 
@@ -3252,6 +3261,8 @@ int wcn36xx_smd_rsp_process(struct rpmsg_device *rpdev,
 	struct ieee80211_hw *hw = priv;
 	struct wcn36xx *wcn = hw->priv;
 	struct wcn36xx_hal_ind_msg *msg_ind;
+	unsigned long flags;
+
 	wcn36xx_dbg_dump(WCN36XX_DBG_SMD_DUMP, "SMD <<< ", buf, len);
 
 	if (len < sizeof(*msg_header)) {
@@ -3311,9 +3322,14 @@ int wcn36xx_smd_rsp_process(struct rpmsg_device *rpdev,
 			wcn36xx_warn("HAL response too large: %d\n", len);
 			break;
 		}
-		memcpy(wcn->hal_buf, buf, len);
-		wcn->hal_rsp_len = len;
-		complete(&wcn->hal_rsp_compl);
+		spin_lock_irqsave(&wcn->hal_rx_lock, flags);
+		if (wcn->hal_rsp_pending) {
+			wcn->hal_rsp_pending = false;
+			memcpy(wcn->hal_buf, buf, len);
+			wcn->hal_rsp_len = len;
+			complete(&wcn->hal_rsp_compl);
+		}
+		spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
 		break;
 
 	case WCN36XX_HAL_COEX_IND:
@@ -3334,10 +3350,15 @@ int wcn36xx_smd_rsp_process(struct rpmsg_device *rpdev,
 		msg_ind->msg_len = len;
 		memcpy(msg_ind->msg, buf, len);
 
-		spin_lock(&wcn->hal_ind_lock);
+		spin_lock_irqsave(&wcn->hal_rx_lock, flags);
+		if (!wcn->hal_ind_wq) {
+			spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
+			kfree(msg_ind);
+			break;
+		}
 		list_add_tail(&msg_ind->list, &wcn->hal_ind_queue);
 		queue_work(wcn->hal_ind_wq, &wcn->hal_ind_work);
-		spin_unlock(&wcn->hal_ind_lock);
+		spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
 		wcn36xx_dbg(WCN36XX_DBG_HAL, "indication arrived\n");
 		break;
 	default:
@@ -3358,10 +3379,10 @@ static void wcn36xx_ind_smd_work(struct work_struct *work)
 		struct wcn36xx_hal_ind_msg *hal_ind_msg;
 		unsigned long flags;
 
-		spin_lock_irqsave(&wcn->hal_ind_lock, flags);
+		spin_lock_irqsave(&wcn->hal_rx_lock, flags);
 
 		if (list_empty(&wcn->hal_ind_queue)) {
-			spin_unlock_irqrestore(&wcn->hal_ind_lock, flags);
+			spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
 			return;
 		}
 
@@ -3369,7 +3390,7 @@ static void wcn36xx_ind_smd_work(struct work_struct *work)
 					       struct wcn36xx_hal_ind_msg,
 					       list);
 		list_del(&hal_ind_msg->list);
-		spin_unlock_irqrestore(&wcn->hal_ind_lock, flags);
+		spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
 
 		msg_header = (struct wcn36xx_hal_msg_header *)hal_ind_msg->msg;
 
@@ -3413,13 +3434,18 @@ static void wcn36xx_ind_smd_work(struct work_struct *work)
 
 int wcn36xx_smd_open(struct wcn36xx *wcn)
 {
-	wcn->hal_ind_wq = create_freezable_workqueue("wcn36xx_smd_ind");
-	if (!wcn->hal_ind_wq)
+	struct workqueue_struct *wq;
+	unsigned long flags;
+
+	wq = create_freezable_workqueue("wcn36xx_smd_ind");
+	if (!wq)
 		return -ENOMEM;
 
 	INIT_WORK(&wcn->hal_ind_work, wcn36xx_ind_smd_work);
 	INIT_LIST_HEAD(&wcn->hal_ind_queue);
-	spin_lock_init(&wcn->hal_ind_lock);
+	spin_lock_irqsave(&wcn->hal_rx_lock, flags);
+	wcn->hal_ind_wq = wq;
+	spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
 
 	return 0;
 }
@@ -3427,10 +3453,20 @@ int wcn36xx_smd_open(struct wcn36xx *wcn)
 void wcn36xx_smd_close(struct wcn36xx *wcn)
 {
 	struct wcn36xx_hal_ind_msg *msg, *tmp;
+	struct workqueue_struct *wq;
+	unsigned long flags;
+
+	spin_lock_irqsave(&wcn->hal_rx_lock, flags);
+	wq = wcn->hal_ind_wq;
+	wcn->hal_ind_wq = NULL;
+	spin_unlock_irqrestore(&wcn->hal_rx_lock, flags);
 
 	cancel_work_sync(&wcn->hal_ind_work);
-	destroy_workqueue(wcn->hal_ind_wq);
+	if (wq)
+		destroy_workqueue(wq);
 
-	list_for_each_entry_safe(msg, tmp, &wcn->hal_ind_queue, list)
+	list_for_each_entry_safe(msg, tmp, &wcn->hal_ind_queue, list) {
+		list_del(&msg->list);
 		kfree(msg);
+	}
 }
diff --git a/drivers/net/wireless/ath/wcn36xx/wcn36xx.h b/drivers/net/wireless/ath/wcn36xx/wcn36xx.h
index 8c43f67bd..36787e77c 100644
--- a/drivers/net/wireless/ath/wcn36xx/wcn36xx.h
+++ b/drivers/net/wireless/ath/wcn36xx/wcn36xx.h
@@ -251,10 +251,12 @@ struct wcn36xx {
 	u8			*hal_buf;
 	size_t			hal_rsp_len;
 	struct mutex		hal_mutex;
+	/* Serializes response handoff and indication queue lifetime. */
+	spinlock_t		hal_rx_lock;
+	bool			hal_rsp_pending;
 	struct completion	hal_rsp_compl;
 	struct workqueue_struct	*hal_ind_wq;
 	struct work_struct	hal_ind_work;
-	spinlock_t		hal_ind_lock;
 	struct list_head	hal_ind_queue;
 
 	struct cfg80211_scan_request *scan_req;

-- 
2.52.1

