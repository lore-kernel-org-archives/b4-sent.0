From: Seimon Williams <seimon@mobot.uk.com>
Date: Fri, 18 Dec 2026 15:06:11 +0000
Subject: [PATCH rtw-next] wifi: rtw88: splice C2H events queue to local to
 prevent racing
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-rtw88-c2h-race-v1-1-ca2ee9adf1f5@mobot.uk.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yWMQQ6CQAxFr0K6tgltgjPhKsYF1CJlMZrOqCSEu
 zPq8uX/9zbI6qYZ+mYD17dle6QKdGpA5iHdFe1WGbjlMzFF9PKJEYVn9EEUu4klKBGHEKBKT9f
 J1l/wAvWLSdcC1/+SX+OiUr492PcDWf9WW3wAAAA=
X-Change-ID: 20261218-rtw88-c2h-race-5f2c7e112777
To: Ping-Ke Shih <pkshih@realtek.com>
Cc: linux-wireless@vger.kernel.org, Seimon Williams <seimon@mobot.uk.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797606386; l=2077;
 i=seimon@mobot.uk.com; s=20261218; h=from:subject:message-id;
 bh=luVm7fWHLHWG0Mnac+aZ9SsTZYAP2pQd0aP1aD/wO84=;
 b=M536KPQ2Tc25pnc6HHphJWkeHau0V1D+I/3PwhyZwQdl/Wu3eO/6nXVReETnBnVN+K/9GkK59
 6jGqXJjvNn6AXFtn6f4zKan2tRl4fk07pagY5Vb4jrfF//PTVMoC2R9
X-Developer-Key: i=seimon@mobot.uk.com; a=ed25519;
 pk=IToQh8Aq3VJCKbzOiY4ERcEtId6blK4lT6WUuGP2Uz0=
X-Endpoint-Received: by B4 Relay for seimon@mobot.uk.com/20261218 with auth_id=1926
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The RX path queues C2H events with skb_queue_tail() and schedules
c2h_work, which walks the queue with skb_queue_walk_safe() without
holding its lock. The walk can then race with a later enqueue on another
CPU. On arm64 the walker can see the new skb linked in before that skb's
next pointer is written, take NULL as the next entry and dereference it:

  Unable to handle kernel NULL pointer dereference at virtual address 0000000000000000
  Workqueue: phy0 rtw_c2h_work
  pc : rtw_c2h_work+0x58/0x78
  Call trace:
   rtw_c2h_work+0x58/0x78
   process_one_work+0x170/0x3fc
   worker_thread+0x320/0x438
   kthread+0x110/0x114
   ret_from_fork+0x10/0x20

Splice the queue to a local list under its lock, then walk that, as
commit b47d748110fd ("wifi: rtw89: splice C2H events queue to local to
prevent racing") does for rtw89.

Signed-off-by: Seimon Williams <seimon@mobot.uk.com>
---
 drivers/net/wireless/realtek/rtw88/main.c | 11 +++++++++--
 1 file changed, 9 insertions(+), 2 deletions(-)

diff --git a/drivers/net/wireless/realtek/rtw88/main.c b/drivers/net/wireless/realtek/rtw88/main.c
index e0aee595e..f7bda14b7 100644
--- a/drivers/net/wireless/realtek/rtw88/main.c
+++ b/drivers/net/wireless/realtek/rtw88/main.c
@@ -316,9 +316,16 @@ static void rtw_c2h_work(struct work_struct *work)
 {
 	struct rtw_dev *rtwdev = container_of(work, struct rtw_dev, c2h_work);
 	struct sk_buff *skb, *tmp;
+	struct sk_buff_head c2hq;
+	unsigned long flags;
 
-	skb_queue_walk_safe(&rtwdev->c2h_queue, skb, tmp) {
-		skb_unlink(skb, &rtwdev->c2h_queue);
+	__skb_queue_head_init(&c2hq);
+
+	spin_lock_irqsave(&rtwdev->c2h_queue.lock, flags);
+	skb_queue_splice_init(&rtwdev->c2h_queue, &c2hq);
+	spin_unlock_irqrestore(&rtwdev->c2h_queue.lock, flags);
+
+	skb_queue_walk_safe(&c2hq, skb, tmp) {
 		rtw_fw_c2h_cmd_handle(rtwdev, skb);
 		dev_kfree_skb_any(skb);
 	}

---
base-commit: efc24ec80017ce5a8566aedcf2bb67d2b5d8c4ea
change-id: 20261218-rtw88-c2h-race-5f2c7e112777

Best regards,
--  
Seimon Williams <seimon@mobot.uk.com>

