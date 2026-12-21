From: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
Date: Mon, 21 Dec 2026 19:07:30 +0530
Subject: [PATCH 1/2] drm/xe: Re-arm TLB invalidation timeout on timeout_wq
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-tlb-inval-reset-order-v1-1-345ba3e9df51@gmail.com>
References: <20261221-fix-tlb-inval-reset-order-v1-0-345ba3e9df51@gmail.com>
In-Reply-To: <20261221-fix-tlb-inval-reset-order-v1-0-345ba3e9df51@gmail.com>
To: intel-xe@lists.freedesktop.org
Cc: Brian Nguyen <brian3.nguyen@intel.com>, linux-kernel@vger.kernel.org, 
 David Airlie <airlied@gmail.com>, Rodrigo Vivi <rodrigo.vivi@intel.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 =?utf-8?q?Thomas_Hellstr=C3=B6m?= <thomas.hellstrom@linux.intel.com>, 
 Matthew Brost <matthew.brost@intel.com>, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797860249; l=2035;
 i=learn.rahul.rai@gmail.com; s=20260822; h=from:subject:message-id;
 bh=jP+GDRKAEvKdI8MkmAi23A82ZorVfCxxKQkez+v9bBI=;
 b=M7rlymmDHddOJGtmK1MuQr2vHSQSc2+TrfB/bBhhWZYxtqaRgNsjzHD+IGQq0gYrbfRGTse4V
 LafvbIG5u52BABlcV6tybGzaPm/prEY2a4wEIP3mCbaNku20kchyxo2
X-Developer-Key: i=learn.rahul.rai@gmail.com; a=ed25519;
 pk=FKMDyIZj21KmruJbeSaCjxqun1AusvFUl0dM21tRMF4=
X-Endpoint-Received: by B4 Relay for learn.rahul.rai@gmail.com/20260822 with auth_id=970
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

xe_gt_tlb_inval_init_early() sets tlb_inval->timeout_wq to gt->ordered_wq
so that fence_tdr is serialized with gt_reset_worker() and
gt_wedge_worker(), and every other caller in xe_tlb_inval.c queues or
modifies fence_tdr on timeout_wq. xe_tlb_inval_reset_timeout(), called
when a G2H ack arrives with TLB_INVALIDATION_SEQNO_INVALID, passes
system_wq instead.

After such an ack, fence_tdr runs on system_wq and can overlap
gt_reset_worker(). That lets fence_tdr signal -ETIME fences before
do_gt_reset() completes and capture a devcoredump mid-reset, violating
the serialized gt_reset expectation documented on __xe_devcoredump().
Re-arm on tlb_inval->timeout_wq to match xe_tlb_inval_done_handler() and
keep fence_tdr serialized with GT resets.

Note that xe_tlb_inval_reset() still uses cancel_delayed_work() rather
than cancel_delayed_work_sync(); teardown draining in tlb_inval_fini()
is left unchanged here.

This bug was found by reading the code and has not been reproduced on
hardware. xe_tlb_inval.o was built with W=1, CONFIG_DRM_XE=m, and
CONFIG_DRM_XE_DEBUG=y on x86_64 with no warnings, and the change has not
been run. This patch and message were drafted with help from an AI
coding assistant.

Fixes: 44ece2251859 ("drm/xe: Do not forward invalid TLB invalidation seqnos to upper layers")
Signed-off-by: Rahul Kumar Rai <learn.rahul.rai@gmail.com>
---
 drivers/gpu/drm/xe/xe_tlb_inval.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/gpu/drm/xe/xe_tlb_inval.c b/drivers/gpu/drm/xe/xe_tlb_inval.c
index 1fd39434dc0e..72fc6b4dc92f 100644
--- a/drivers/gpu/drm/xe/xe_tlb_inval.c
+++ b/drivers/gpu/drm/xe/xe_tlb_inval.c
@@ -267,7 +267,7 @@ static void xe_tlb_inval_reset_timeout(struct xe_tlb_inval *tlb_inval)
 {
 	lockdep_assert_held(&tlb_inval->pending_lock);
 
-	mod_delayed_work(system_wq, &tlb_inval->fence_tdr,
+	mod_delayed_work(tlb_inval->timeout_wq, &tlb_inval->fence_tdr,
 			 tlb_inval->ops->timeout_delay(tlb_inval));
 }
 

-- 
2.53.0

