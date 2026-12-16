From: Bin Luo <luob87709@gmail.com>
To: Hans Verkuil <hverkuil@kernel.org>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org
Subject: [PATCH] media: cec: core: avoid dropping adap->lock for blocking
 transmits in cec_received_msg_ts()
Date: Wed, 16 Dec 2026 10:33:13 +0800
Message-ID: <20261216023313.501-1-luob87709@gmail.com>
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
MIME-Version: 1.0
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797388393; l=3737;
 i=luob87709@gmail.com; h=from:subject:message-id;
 bh=QnW62F4xUwzBb5jT02lzAsYSWlqeuaVZaha5pRJRpA0=;
 b=GXaTZIX14hDe9v3DS5wWI2rOwr+o4jKUvEukNnD34YqGnLr6SmxKe+Azn898KZIE53tx8Dfiq
 7wfgrHpsijhCXupX43xo8VtD2OfiH+lx8FHG2MYkkaCiigiX26/TCjL
X-Developer-Key: i=luob87709@gmail.com; a=ed25519;
 pk=qac/JyfPpjPD91IsbcZY5AvHG2LdM5meIPeVzh4kuN0=
X-Endpoint-Received: by B4 Relay for luob87709@gmail.com/default with auth_id=1739
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Bin Luo <luob87709@gmail.com>

In cec_received_msg_ts(), when a received message matches a pending entry
in adap->wait_queue, the entry is unlinked from adap->wait_queue and
cancel_delayed_work(&data->work) is called. If cancel_delayed_work()
returns false, cec_received_msg_ts() temporarily releases adap->lock to
call cancel_delayed_work_sync(&data->work) before reacquiring adap->lock
and dereferencing data->fh and calling cec_data_completed(data).

For blocking transmits, this unlock opens a use-after-free window against
an interrupted cec_transmit_msg_fh():

  CPU 0 (cec_transmit_msg_fh)        CPU 1 (cec_received_msg_ts)
  ---------------------------        ---------------------------
  wait_for_completion_killable()
    -> interrupted by signal
  disable_delayed_work_sync()
                                     mutex_lock(&adap->lock)
                                     list_del_init(&data->list)
                                     cancel_delayed_work() -> false
                                     mutex_unlock(&adap->lock)
  mutex_lock(&adap->lock)
  !data->completed -> cancel
  kfree(data)
  mutex_unlock(&adap->lock)
                                     cancel_delayed_work_sync()
                                     mutex_lock(&adap->lock)
                                     if (data->fh)            // UAF read
                                     cec_data_completed(data) // UAF r/w

This can happen both when cec_transmit_msg_fh() already disabled
data->work via disable_delayed_work_sync() before acquiring adap->lock
(causing cancel_delayed_work() to return false), and when
cec_wait_timeout() is concurrently running while cec_transmit_msg_fh() is
interrupted.

On v7.4-rc4 with KASAN and vivid CEC, this reproduces as:

  BUG: KASAN: slab-use-after-free in cec_received_msg_ts+0x24e1/0x2660
  Read of size 8 at addr ffff88800cada468 by task vivid_cec-vivid/77
  Freed by task 111:
   kfree+0x303/0x530
   cec_transmit_msg_fh+0x1459/0x26e0
  BUG: KASAN: slab-use-after-free in cec_data_completed+0x1ad/0x1e0

For blocking transmits, cec_transmit_msg_fh() always calls
disable_delayed_work_sync(&data->work) before freeing data, and
cec_wait_timeout() checks list_empty(&data->list) under adap->lock. Thus
cec_received_msg_ts() only needs to drop adap->lock and call
cancel_delayed_work_sync(&data->work) for non-blocking transmits
(!data->blocking), where cec_data_completed() itself frees data.

Fixes: 9fe2816816a3 ("media: cec: cec-adap: always cancel work in cec_transmit_msg_fh")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Luo <luob87709@gmail.com>
---
 drivers/media/cec/core/cec-adap.c | 14 ++++++++++++--
 1 file changed, 12 insertions(+), 2 deletions(-)

diff --git a/drivers/media/cec/core/cec-adap.c b/drivers/media/cec/core/cec-adap.c
index ee8a200..1f05a3e 100644
--- a/drivers/media/cec/core/cec-adap.c
+++ b/drivers/media/cec/core/cec-adap.c
@@ -1295,8 +1295,18 @@ void cec_received_msg_ts(struct cec_adapter *adap,
 			/* Remove it from the wait_queue */
 			list_del_init(&data->list);
 
-			/* Cancel the pending timeout work */
-			if (!cancel_delayed_work(&data->work)) {
+			/*
+			 * Cancel the pending timeout work.
+			 *
+			 * For blocking transmits, cec_transmit_msg_fh() always
+			 * calls disable_delayed_work_sync(&data->work) before
+			 * freeing data, so do not drop adap->lock here;
+			 * otherwise an interrupted cec_transmit_msg_fh() could
+			 * acquire adap->lock and free data before we reacquire
+			 * it.
+			 */
+			if (!cancel_delayed_work(&data->work) &&
+			    !data->blocking) {
 				mutex_unlock(&adap->lock);
 				cancel_delayed_work_sync(&data->work);
 				mutex_lock(&adap->lock);
-- 
2.43.0


