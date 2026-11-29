From: Dickson Wu <dickson.wu@certik.com>
Date: Sun, 29 Nov 2026 15:27:53 +0000
Subject: [PATCH 6.6.y] media: cec: disable delayed work before freeing an
 interrupted transmit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261129-cec-xmit-66-v1-1-16e56acc44be@certik.com>
X-B4-Tracking: v=1; b=H4sIAHhEDGsC/02NwQ7CIBBEf6XZs1sFDSn+ivEAdLEYBcOiqWn67
 4JePM7LzJsFmHIghmO3QKZX4JBiDWLTgZtMvBCGsWaQO6mEkBodOZzvoaBSaDxZvdd+EIcB6uK
 RyYf5azuB6lX/hvMP89NeyZVmakVrmNBmE93UEFMcS0o3bHz79wDr+gGkQS2+ogAAAA==
X-Change-ID: 20261129-cec-xmit-66-afeb939f8148
In-Reply-To: <2026090930-spry-diving-8f70@gregkh>
References: <2026090930-spry-diving-8f70@gregkh>
To: stable@vger.kernel.org
Cc: hdanton@sina.com, birenpandya@gmail.com, hverkuil+cisco@kernel.org, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1795966072; l=3748;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=yP374bViYNBiKC5HwOJFEqRNKIgVmGWp7G1C7PKeSEI=;
 b=lL+keawocsbQjs4U66NZEto59IeNbw8GcfG1IU2Jt4qkTx9fvFu9u1jSPNqM6/LcNQXmuQ3Zn
 1FpGPZ8fHYnDtMEysKceTwAN+FLGg7jEMKtuOoT4WSuy68s7/20yYJb
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Biren Pandya <birenpandya@gmail.com>

commit 0fbd5c2327020858c45b2d1c65775d64cdeca523 upstream.

cec_transmit_msg_fh() drops adap->lock to wait for a blocking transmit in
wait_for_completion_killable(). If that wait is interrupted by a signal,
cancel_delayed_work_sync() can run before the CEC kthread arms the reply
timeout via schedule_delayed_work(&data->work) in cec_transmit_done_ts().
The work is then armed after the cancel, and the data is freed with its
delayed_work still pending:

  ODEBUG: free active (active state 0) object: ... hint: cec_wait_timeout

Use disable_delayed_work_sync(): it cancels the work and disables it, so
the later schedule_delayed_work() becomes a no-op and the work cannot be
re-armed. The data is freed right after, so it need not be re-enabled.

Fixes: 490d84f6d73c ("media: cec: forgot to cancel delayed work")
Reported-by: syzbot+051024d603432b4ab395@syzkaller.appspotmail.com
Closes: https://syzkaller.appspot.com/bug?extid=051024d603432b4ab395
Suggested-by: Hillf Danton <hdanton@sina.com>
Cc: stable@vger.kernel.org
Signed-off-by: Biren Pandya <birenpandya@gmail.com>
Signed-off-by: Hans Verkuil <hverkuil+cisco@kernel.org>
[ adapted to 6.6.y: detach blocked transmit before draining timeout ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.6 has no disable_delayed_work_sync(), so the waiter can't stop the
timeout work from being re-armed. Instead it drains the work only after
cec_data_cancel() has taken the transmit off the adapter, when nothing
can schedule it again, and cec_received_msg_ts() leaves that drain to
the blocking waiter. list_del() becomes list_del_init() so a late
cec_wait_timeout() sees an empty list and returns.

Tested on v6.6.163: W=1 build of drivers/media/cec/core/cec-adap.o,
base vs patched with the same config, no new warnings. Both kernels
booted in a KVM guest with vivid and registered two CEC devices. I
didn't reproduce the interrupted-transmit race itself.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/media/cec/core/cec-adap.c | 10 ++++++----
 1 file changed, 6 insertions(+), 4 deletions(-)

diff --git a/drivers/media/cec/core/cec-adap.c b/drivers/media/cec/core/cec-adap.c
index 6bd1dbf0e24a..863fd200e4cd 100644
--- a/drivers/media/cec/core/cec-adap.c
+++ b/drivers/media/cec/core/cec-adap.c
@@ -919,7 +919,6 @@ int cec_transmit_msg_fh(struct cec_adapter *adap, struct cec_msg *msg,
 	 */
 	mutex_unlock(&adap->lock);
 	err = wait_for_completion_killable(&data->c);
-	cancel_delayed_work_sync(&data->work);
 	mutex_lock(&adap->lock);
 
 	if (err)
@@ -936,9 +935,12 @@ int cec_transmit_msg_fh(struct cec_adapter *adap, struct cec_msg *msg,
 	/* The transmit completed (possibly with an error) */
 	*msg = data->msg;
 	if (WARN_ON(!list_empty(&data->list)))
-		list_del(&data->list);
+		list_del_init(&data->list);
 	if (WARN_ON(!list_empty(&data->xfer_list)))
-		list_del(&data->xfer_list);
+		list_del_init(&data->xfer_list);
+	mutex_unlock(&adap->lock);
+	cancel_delayed_work_sync(&data->work);
+	mutex_lock(&adap->lock);
 	kfree(data);
 	return 0;
 }
@@ -1211,7 +1213,7 @@ void cec_received_msg_ts(struct cec_adapter *adap,
 			list_del_init(&data->list);
 
 			/* Cancel the pending timeout work */
-			if (!cancel_delayed_work(&data->work)) {
+			if (!cancel_delayed_work(&data->work) && !data->blocking) {
 				mutex_unlock(&adap->lock);
 				cancel_delayed_work_sync(&data->work);
 				mutex_lock(&adap->lock);

---
base-commit: e2bb30811e063ce0db964484357973b855b06572
change-id: 20261129-cec-xmit-66-afeb939f8148

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

