From: Muness Castle <muness@gmail.com>
Date: Tue, 22 Dec 2026 18:03:20 -0500
Subject: [PATCH] blk-mq-sched: preserve nr_requests across nr_hw_queues
 updates
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-preserve-nr-requests-v1-1-12e7943c7635@gmail.com>
X-B4-Tracking: v=1; b=H4sIALcBK2sC/yWMQQ6CUAwFr0K6tgm/oiRexbiAz1Pr4qstEBLC3
 a26nGRmVnKYwulUrWSY1fVZAtKuonzvyg2sQzBJLcckIvwyRDKDi7HhPcFH577N9UFS1+zRUqQ
 hXXX5bc+XP/vUP5DH74u27QPCnKP5eAAAAA==
X-Change-ID: 20261222-preserve-nr-requests-b7c0521a43e7
To: Jens Axboe <axboe@kernel.dk>
Cc: linux-block@vger.kernel.org, Nilay Shroff <nilay@linux.ibm.com>, 
 Yu Kuai <yukuai3@huawei.com>, Ming Lei <ming.lei@redhat.com>, 
 Muness Castle <muness@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797980601; l=3941;
 i=muness@gmail.com; s=default; h=from:subject:message-id;
 bh=q5Oe21TRMWpq9SDxACVz9ojdWC+45t0W+mzU2Zs8EmQ=;
 b=5tYJw0hw4PxNFCcDzPfv3jGd9Qr2OGqgOJRLfiAEN6ero0IR5Mhu2c0wwg1hV/jZ+8UgbMDzE
 B8yAMUKb67NBJ/yggUhHSFUey1NMEqX6J7caIixs7a1illgqQL+0qqS
X-Developer-Key: i=muness@gmail.com; a=ed25519;
 pk=CeuHI1uwRcea/uWSYKXSFiSA5Em8VgDH2xNX6HpjDpo=
X-Endpoint-Received: by B4 Relay for muness@gmail.com/default with auth_id=1970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When __blk_mq_update_nr_hw_queues() reallocates scheduler resources for
queues that already have an I/O scheduler attached,
blk_mq_alloc_sched_res_batch() calls blk_mq_alloc_sched_res(), which
always sizes scheduler tags using blk_mq_default_nr_requests(set). On
reattach, blk_mq_init_sched() overwrites q->nr_requests with
et->nr_requests, silently reverting any userspace queue/nr_requests
tuning (and derived async_depth) back to the default after events such
as controller resets, queue-count changes, or resume.

Pass nr_requests into blk_mq_alloc_sched_res(). Keep
blk_mq_default_nr_requests(set) for explicit scheduler switches in
elevator_change(), and pass q->nr_requests from
blk_mq_alloc_sched_res_batch() so the existing queue depth is preserved
across nr_hw_queues updates.

Reading q->nr_requests in blk_mq_alloc_sched_res_batch() is serialized
against queue_requests_store() and elevator switches by
set->update_nr_hwq_lock (held for write), and q->nr_requests is already
bounded to (set->reserved_tags, MAX_SCHED_RQ] while an elevator is
attached.

Tested with null_blk (hw_queue_depth=64) in QEMU arm64 with
CONFIG_PROVE_LOCKING=y across submit_queues 1 -> 2 -> 1 for both
non-shared and shared_tag_bitmap=1 tagsets with mq-deadline (1024 and
32), kyber (512), and bfq (512); nr_requests and derived async_depth are
preserved, while an explicit mq-deadline -> kyber switch still resets to
the default (128).

Signed-off-by: Muness Castle <muness@gmail.com>
---
 block/blk-mq-sched.c | 9 +++++----
 block/blk-mq-sched.h | 3 ++-
 block/elevator.c     | 3 ++-
 3 files changed, 9 insertions(+), 6 deletions(-)

diff --git a/block/blk-mq-sched.c b/block/blk-mq-sched.c
index d7b45778732b..2ef2f2fca7ea 100644
--- a/block/blk-mq-sched.c
+++ b/block/blk-mq-sched.c
@@ -552,12 +552,12 @@ struct elevator_tags *blk_mq_alloc_sched_tags(struct blk_mq_tag_set *set,
 int blk_mq_alloc_sched_res(struct request_queue *q,
 		struct elevator_type *type,
 		struct elevator_resources *res,
-		unsigned int nr_hw_queues)
+		unsigned int nr_hw_queues,
+		unsigned int nr_requests)
 {
 	struct blk_mq_tag_set *set = q->tag_set;
 
-	res->et = blk_mq_alloc_sched_tags(set, nr_hw_queues,
-			blk_mq_default_nr_requests(set));
+	res->et = blk_mq_alloc_sched_tags(set, nr_hw_queues, nr_requests);
 	if (!res->et)
 		return -ENOMEM;
 
@@ -595,7 +595,8 @@ int blk_mq_alloc_sched_res_batch(struct xarray *elv_tbl,
 			}
 
 			ret = blk_mq_alloc_sched_res(q, q->elevator->type,
-					&ctx->res, nr_hw_queues);
+					&ctx->res, nr_hw_queues,
+					q->nr_requests);
 			if (ret)
 				goto out_unwind;
 		}
diff --git a/block/blk-mq-sched.h b/block/blk-mq-sched.h
index 5678e15bd33c..c085b49cb590 100644
--- a/block/blk-mq-sched.h
+++ b/block/blk-mq-sched.h
@@ -28,7 +28,8 @@ struct elevator_tags *blk_mq_alloc_sched_tags(struct blk_mq_tag_set *set,
 int blk_mq_alloc_sched_res(struct request_queue *q,
 		struct elevator_type *type,
 		struct elevator_resources *res,
-		unsigned int nr_hw_queues);
+		unsigned int nr_hw_queues,
+		unsigned int nr_requests);
 int blk_mq_alloc_sched_res_batch(struct xarray *elv_tbl,
 		struct blk_mq_tag_set *set, unsigned int nr_hw_queues);
 int blk_mq_alloc_sched_ctx_batch(struct xarray *elv_tbl,
diff --git a/block/elevator.c b/block/elevator.c
index 502858417175..6fa6fd4a9849 100644
--- a/block/elevator.c
+++ b/block/elevator.c
@@ -676,7 +676,8 @@ static int elevator_change(struct request_queue *q, struct elv_change_ctx *ctx)
 
 	if (strncmp(ctx->name, "none", 4)) {
 		ret = blk_mq_alloc_sched_res(q, ctx->type, &ctx->res,
-				set->nr_hw_queues);
+				set->nr_hw_queues,
+				blk_mq_default_nr_requests(set));
 		if (ret)
 			return ret;
 	}

---
base-commit: e46edab31f2e4aed7a7b44218c351b8e986f92f4
change-id: 20261222-preserve-nr-requests-b7c0521a43e7

Best regards,
--  
Muness Castle <muness@gmail.com>

