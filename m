From: Sebastian LUCAS <gomme600@gmail.com>
Date: Tue, 08 Dec 2026 16:41:32 +0100
Subject: [PATCH wireless-next 5/7] wifi: mwifiex: don't queue work on
 workqueues being destroyed
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-mwifiex-host-mlme-fixes-v1-5-ed6d16639549@gmail.com>
References: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
In-Reply-To: <20261208-mwifiex-host-mlme-fixes-v1-0-ed6d16639549@gmail.com>
To: Brian Norris <briannorris@chromium.org>, 
 Francesco Dolcini <francesco@dolcini.it>
Cc: David Lin <yu-hao.lin@nxp.com>, linux-wireless@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Sebastian LUCAS <sebastian.lucas@actia.fr>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796744525; l=8528;
 i=gomme600@gmail.com; s=b4web; h=from:subject:message-id;
 bh=2fGZHLHZXet4AELJU8FgbBrbdZmx+haCfkIE34vibBg=;
 b=gD0ARpn2gQ5IUMJr9VaEsx1SHx6IyhfkqKzA0bZUJzmiob8nrkPF9vut47XkUKsFyXwRoeHV7
 j/COLCgFFCbAyJJflIXAZ2nJBJfmrrdoAwC6hLs0FoH7atnut/Bddeo
X-Developer-Key: i=gomme600@gmail.com; a=ed25519;
 pk=/HiazxZc9wDoTxBDZT9YkSdrk6MXUAFD28cKiEMk0Po=
X-Endpoint-Received: by B4 Relay for gomme600@gmail.com/b4web with auth_id=1801
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Sebastian LUCAS <sebastian.lucas@actia.fr>

mwifiex_terminate_workqueue() destroys the main, rx and host MLME
workqueues and then clears the pointers, without any synchronization
with the code paths queuing work on them. During teardown, e.g. when
hostapd sends a deauth while the AP interface is being shut down, a
TX / event / command path can call queue_work() on a workqueue that is
being destroyed or with a NULL workqueue, leading to a NULL pointer
dereference in __queue_work().

Detach the workqueue pointers under main_proc_lock / rx_proc_lock
before destroying them, and make the queuing helpers check, under the
same locks, that the workqueue still exists and that the adapter is not
being removed. Add mwifiex_queue_host_mlme_work() for the host MLME
workqueue and convert the remaining open coded queue_work() calls to
the helpers.

Signed-off-by: Sebastian LUCAS <sebastian.lucas@actia.fr>
---
 drivers/net/wireless/marvell/mwifiex/cfg80211.c  |  3 +-
 drivers/net/wireless/marvell/mwifiex/cmdevt.c    |  4 +-
 drivers/net/wireless/marvell/mwifiex/main.c      | 67 +++++++++++++++++-------
 drivers/net/wireless/marvell/mwifiex/main.h      |  1 +
 drivers/net/wireless/marvell/mwifiex/scan.c      |  2 +-
 drivers/net/wireless/marvell/mwifiex/sta_event.c |  3 +-
 6 files changed, 53 insertions(+), 27 deletions(-)

diff --git a/drivers/net/wireless/marvell/mwifiex/cfg80211.c b/drivers/net/wireless/marvell/mwifiex/cfg80211.c
index 0eaa92f6b..8004401d6 100644
--- a/drivers/net/wireless/marvell/mwifiex/cfg80211.c
+++ b/drivers/net/wireless/marvell/mwifiex/cfg80211.c
@@ -4548,8 +4548,7 @@ mwifiex_cfg80211_associate(struct wiphy *wiphy, struct net_device *dev,
 	if (priv->assoc_rsp_size) {
 		priv->req_bss = req->bss;
 		adapter->assoc_resp_received = true;
-		queue_work(adapter->host_mlme_workqueue,
-			   &adapter->host_mlme_work);
+		mwifiex_queue_host_mlme_work(adapter);
 	}
 
 	cfg80211_put_bss(priv->adapter->wiphy, req->bss);
diff --git a/drivers/net/wireless/marvell/mwifiex/cmdevt.c b/drivers/net/wireless/marvell/mwifiex/cmdevt.c
index 6e04d7da6..81b64a80b 100644
--- a/drivers/net/wireless/marvell/mwifiex/cmdevt.c
+++ b/drivers/net/wireless/marvell/mwifiex/cmdevt.c
@@ -194,7 +194,7 @@ static int mwifiex_dnld_cmd_to_fw(struct mwifiex_adapter *adapter,
 			    "DNLD_CMD: FW in reset state, ignore cmd %#x\n",
 			cmd_code);
 		mwifiex_recycle_cmd_node(adapter, cmd_node);
-		queue_work(adapter->workqueue, &adapter->main_work);
+		mwifiex_queue_main_work(adapter);
 		return -1;
 	}
 
@@ -663,7 +663,7 @@ int mwifiex_send_cmd(struct mwifiex_private *priv, u16 cmd_no,
 		mwifiex_queue_scan_cmd(priv, cmd_node);
 	} else {
 		mwifiex_insert_cmd_to_pending_q(adapter, cmd_node);
-		queue_work(adapter->workqueue, &adapter->main_work);
+		mwifiex_queue_main_work(adapter);
 		if (cmd_node->wait_q_enabled)
 			ret = mwifiex_wait_queue_complete(adapter, cmd_node);
 	}
diff --git a/drivers/net/wireless/marvell/mwifiex/main.c b/drivers/net/wireless/marvell/mwifiex/main.c
index c8df3edff..9de2a59d9 100644
--- a/drivers/net/wireless/marvell/mwifiex/main.c
+++ b/drivers/net/wireless/marvell/mwifiex/main.c
@@ -152,23 +152,36 @@ void mwifiex_queue_main_work(struct mwifiex_adapter *adapter)
 	spin_lock_irqsave(&adapter->main_proc_lock, flags);
 	if (adapter->mwifiex_processing) {
 		adapter->more_task_flag = true;
-		spin_unlock_irqrestore(&adapter->main_proc_lock, flags);
-	} else {
-		spin_unlock_irqrestore(&adapter->main_proc_lock, flags);
+	} else if (adapter->workqueue &&
+		   !test_bit(MWIFIEX_SURPRISE_REMOVED, &adapter->work_flags)) {
 		queue_work(adapter->workqueue, &adapter->main_work);
 	}
+	spin_unlock_irqrestore(&adapter->main_proc_lock, flags);
 }
 EXPORT_SYMBOL_GPL(mwifiex_queue_main_work);
 
+/* Queue the host MLME work unless the workqueue is being torn down.
+ * Serialized against mwifiex_terminate_workqueue() via main_proc_lock.
+ */
+void mwifiex_queue_host_mlme_work(struct mwifiex_adapter *adapter)
+{
+	unsigned long flags;
+
+	spin_lock_irqsave(&adapter->main_proc_lock, flags);
+	if (adapter->host_mlme_workqueue &&
+	    !test_bit(MWIFIEX_SURPRISE_REMOVED, &adapter->work_flags))
+		queue_work(adapter->host_mlme_workqueue,
+			   &adapter->host_mlme_work);
+	spin_unlock_irqrestore(&adapter->main_proc_lock, flags);
+}
+
 static void mwifiex_queue_rx_work(struct mwifiex_adapter *adapter)
 {
 	spin_lock_bh(&adapter->rx_proc_lock);
-	if (adapter->rx_processing) {
-		spin_unlock_bh(&adapter->rx_proc_lock);
-	} else {
-		spin_unlock_bh(&adapter->rx_proc_lock);
+	if (!adapter->rx_processing && adapter->rx_workqueue &&
+	    !test_bit(MWIFIEX_SURPRISE_REMOVED, &adapter->work_flags))
 		queue_work(adapter->rx_workqueue, &adapter->rx_work);
-	}
+	spin_unlock_bh(&adapter->rx_proc_lock);
 }
 
 static int mwifiex_process_rx(struct mwifiex_adapter *adapter)
@@ -509,20 +522,34 @@ static void mwifiex_free_adapter(struct mwifiex_adapter *adapter)
  */
 static void mwifiex_terminate_workqueue(struct mwifiex_adapter *adapter)
 {
-	if (adapter->workqueue) {
-		destroy_workqueue(adapter->workqueue);
-		adapter->workqueue = NULL;
-	}
+	struct workqueue_struct *workqueue, *rx_workqueue, *host_mlme_workqueue;
+	unsigned long flags;
 
-	if (adapter->rx_workqueue) {
-		destroy_workqueue(adapter->rx_workqueue);
-		adapter->rx_workqueue = NULL;
-	}
+	/* Detach the workqueues under the locks used by the queue helpers
+	 * before destroying them, so that concurrent TX / event / command
+	 * paths (e.g. hostapd sending a deauth during teardown) cannot call
+	 * queue_work() on a workqueue that is being destroyed.
+	 */
+	spin_lock_irqsave(&adapter->main_proc_lock, flags);
+	workqueue = adapter->workqueue;
+	adapter->workqueue = NULL;
+	host_mlme_workqueue = adapter->host_mlme_workqueue;
+	adapter->host_mlme_workqueue = NULL;
+	spin_unlock_irqrestore(&adapter->main_proc_lock, flags);
 
-	if (adapter->host_mlme_workqueue) {
-		destroy_workqueue(adapter->host_mlme_workqueue);
-		adapter->host_mlme_workqueue = NULL;
-	}
+	spin_lock_bh(&adapter->rx_proc_lock);
+	rx_workqueue = adapter->rx_workqueue;
+	adapter->rx_workqueue = NULL;
+	spin_unlock_bh(&adapter->rx_proc_lock);
+
+	if (workqueue)
+		destroy_workqueue(workqueue);
+
+	if (rx_workqueue)
+		destroy_workqueue(rx_workqueue);
+
+	if (host_mlme_workqueue)
+		destroy_workqueue(host_mlme_workqueue);
 }
 
 /*
diff --git a/drivers/net/wireless/marvell/mwifiex/main.h b/drivers/net/wireless/marvell/mwifiex/main.h
index 5dd01bacc..451439f41 100644
--- a/drivers/net/wireless/marvell/mwifiex/main.h
+++ b/drivers/net/wireless/marvell/mwifiex/main.h
@@ -1668,6 +1668,7 @@ void mwifiex_upload_device_dump(struct mwifiex_adapter *adapter);
 void *mwifiex_alloc_dma_align_buf(int rx_len, gfp_t flags);
 void mwifiex_fw_dump_event(struct mwifiex_private *priv);
 void mwifiex_queue_main_work(struct mwifiex_adapter *adapter);
+void mwifiex_queue_host_mlme_work(struct mwifiex_adapter *adapter);
 int mwifiex_get_wakeup_reason(struct mwifiex_private *priv, u16 action,
 			      int cmd_type,
 			      struct mwifiex_ds_wakeup_reason *wakeup_reason);
diff --git a/drivers/net/wireless/marvell/mwifiex/scan.c b/drivers/net/wireless/marvell/mwifiex/scan.c
index bdd4b8465..6bbad1ace 100644
--- a/drivers/net/wireless/marvell/mwifiex/scan.c
+++ b/drivers/net/wireless/marvell/mwifiex/scan.c
@@ -1553,7 +1553,7 @@ int mwifiex_scan_networks(struct mwifiex_private *priv,
 			list_del(&cmd_node->list);
 			spin_unlock_bh(&adapter->scan_pending_q_lock);
 			mwifiex_insert_cmd_to_pending_q(adapter, cmd_node);
-			queue_work(adapter->workqueue, &adapter->main_work);
+			mwifiex_queue_main_work(adapter);
 
 			/* Perform internal scan synchronously */
 			if (!priv->scan_request) {
diff --git a/drivers/net/wireless/marvell/mwifiex/sta_event.c b/drivers/net/wireless/marvell/mwifiex/sta_event.c
index fecd88967..0c311688a 100644
--- a/drivers/net/wireless/marvell/mwifiex/sta_event.c
+++ b/drivers/net/wireless/marvell/mwifiex/sta_event.c
@@ -753,8 +753,7 @@ int mwifiex_process_sta_event(struct mwifiex_private *priv)
 			if (adapter->host_mlme_enabled) {
 				adapter->priv_link_lost = priv;
 				adapter->host_mlme_link_lost = true;
-				queue_work(adapter->host_mlme_workqueue,
-					   &adapter->host_mlme_work);
+				mwifiex_queue_host_mlme_work(adapter);
 			} else {
 				mwifiex_reset_connect_state(priv, reason_code,
 							    true);

-- 
2.39.5

