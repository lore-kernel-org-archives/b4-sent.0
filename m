From: Dickson Wu <dickson.wu@certik.com>
Date: Sat, 12 Dec 2026 03:33:21 +0000
Subject: [PATCH 6.12.y 1/2] block: move blk_mq_add_queue_tag_set() after
 blk_mq_map_swqueue()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261212-blkmq-612-v1-1-331bc7ad0c1b@certik.com>
References: <20261212-blkmq-612-v1-0-331bc7ad0c1b@certik.com>
In-Reply-To: <20261212-blkmq-612-v1-0-331bc7ad0c1b@certik.com>
To: stable@vger.kernel.org
Cc: Ming Lei <ming.lei@redhat.com>, Jens Axboe <axboe@kernel.dk>, 
 Josef Bacik <josef@toxicpanda.com>, linux-block@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797046400; l=1765;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=ND6C77KrBh/q+ZtOy9IQo9afafZLN3Qw1m8u4owFY5A=;
 b=cO8rFQ31vmasp5oXPa38+KSYqvVXWZ2zHuYROJQcEoabMlg6ZI6uIVumhOeGnNoOpwXDn3iDj
 9wYBMfZgLuADcVn9tDKTGTgmeZ4S2LII1H0xd8nKzozurxwiYdXhgJj
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Ming Lei <ming.lei@redhat.com>

commit f24d47edd1119b162a986bf1e88f30ec88c28029 upstream.

Move blk_mq_add_queue_tag_set() after blk_mq_map_swqueue(), and publish
this request queue to tagset after everything is setup.

This way is safe because BLK_MQ_F_TAG_QUEUE_SHARED isn't used by
blk_mq_map_swqueue(), and this flag is mainly checked in fast IO code
path.

Prepare for removing ->elevator_lock from blk_mq_map_swqueue() which
is supposed to be called when elevator switch can't be done.

Reviewed-by: Nilay Shroff <nilay@linux.ibm.com>
Reviewed-by: Christoph Hellwig <hch@lst.de>
Reviewed-by: Hannes Reinecke <hare@suse.de>
Reported-by: Nilay Shroff <nilay@linux.ibm.com>
Closes: https://lore.kernel.org/linux-block/567cb7ab-23d6-4cee-a915-c8cdac903ddd@linux.ibm.com/
Signed-off-by: Ming Lei <ming.lei@redhat.com>
Link: https://lore.kernel.org/r/20250505141805.2751237-2-ming.lei@redhat.com
Signed-off-by: Jens Axboe <axboe@kernel.dk>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Clean cherry-pick.

Tested on v6.12.121: W=1 build and QEMU/KVM boot; see the cover letter.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.

 block/blk-mq.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/block/blk-mq.c b/block/blk-mq.c
index ff05eb1050992..e4c14b08ceb7e 100644
--- a/block/blk-mq.c
+++ b/block/blk-mq.c
@@ -4593,8 +4593,8 @@ int blk_mq_init_allocated_queue(struct blk_mq_tag_set *set,
 	q->nr_requests = set->queue_depth;
 
 	blk_mq_init_cpu_queues(q, set->nr_hw_queues);
-	blk_mq_add_queue_tag_set(set, q);
 	blk_mq_map_swqueue(q);
+	blk_mq_add_queue_tag_set(set, q);
 	return 0;
 
 err_hctxs:

-- 
2.43.0

