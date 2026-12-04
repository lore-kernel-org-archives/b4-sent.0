From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Fri, 04 Dec 2026 06:35:07 +0000
Subject: [PATCH v2 4/4] accel/rocket: Reset the core at unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261204-rocket-fixes-v2-4-e9f9bb6f1304@gmail.com>
References: <20261204-rocket-fixes-v2-0-e9f9bb6f1304@gmail.com>
In-Reply-To: <20261204-rocket-fixes-v2-0-e9f9bb6f1304@gmail.com>
To: Tomeu Vizoso <tomeu@tomeuvizoso.net>, Oded Gabbay <ogabbay@kernel.org>
Cc: Heiko Stuebner <heiko@sntech.de>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, 
 Sumit Semwal <sumit.semwal@linaro.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, Midgy BALON <midgy971@gmail.com>, 
 Jiaxing Hu <gahing@gahingwoo.com>, dri-devel@lists.freedesktop.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-media@vger.kernel.org, linaro-mm-sig@lists.linaro.org, 
 stable@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796366104; l=2340;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=Llwnpz7lemGq3AKXsu1LSt8XvlhCvCFXNmpRcx0n730=;
 b=o6T14GfuL8zDdfZEm/UbHL74hTRfxyGwxhDSCvjTpOqbVznb4JL2VcLVTSDSWnDt6Lhu2B8Uz
 RyLZA5V2+jlD/2uxOyHMwmsd7Cm9AXyzYsSBZbq6BUbSCGIQRgFRZxZ
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_sched_fini() leaves the job on the NPU running. If it completes
before devres frees the interrupt, rocket_job_handle_irq() detaches
a NULL IOMMU group. If it hangs, its fence never signals and a file
close waiting for it blocks forever.

Reset the core before stopping the scheduler, as on a timeout, and
do not start jobs after that.

Fixes: 0810d5ad88a1 ("accel/rocket: Add job submission IOCTL")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/accel/rocket/rocket_core.h |  2 ++
 drivers/accel/rocket/rocket_job.c  | 13 +++++++++++++
 2 files changed, 15 insertions(+)

diff --git a/drivers/accel/rocket/rocket_core.h b/drivers/accel/rocket/rocket_core.h
index 0b7e82ae7ef2..6bbdba221e9e 100644
--- a/drivers/accel/rocket/rocket_core.h
+++ b/drivers/accel/rocket/rocket_core.h
@@ -64,6 +64,8 @@ struct rocket_core {
 		atomic_t pending;
 	} reset;
 
+	bool removing;
+
 	struct drm_gpu_scheduler sched;
 	u64 fence_context;
 	u64 emit_seqno;
diff --git a/drivers/accel/rocket/rocket_job.c b/drivers/accel/rocket/rocket_job.c
index 8bc0b80d9190..2d636f983ced 100644
--- a/drivers/accel/rocket/rocket_job.c
+++ b/drivers/accel/rocket/rocket_job.c
@@ -334,6 +334,9 @@ static struct dma_fence *rocket_job_run(struct drm_sched_job *sched_job)
 	if (unlikely(job->base.s_fence->finished.error))
 		return NULL;
 
+	if (READ_ONCE(core->removing))
+		return ERR_PTR(-ENODEV);
+
 	/*
 	 * Nothing to execute: can happen if the job has finished while
 	 * we were resetting the NPU.
@@ -515,6 +518,7 @@ int rocket_job_init(struct rocket_core *core)
 	int ret;
 
 	INIT_WORK(&core->reset.work, rocket_reset_work);
+	core->removing = false;
 	spin_lock_init(&core->fence_lock);
 	mutex_init(&core->job_lock);
 
@@ -554,6 +558,15 @@ int rocket_job_init(struct rocket_core *core)
 
 void rocket_job_fini(struct rocket_core *core)
 {
+	/*
+	 * drm_sched_fini() leaves the job on the NPU. Reset the core on the
+	 * timeout queue, serialised with timeouts; that cancels pending jobs.
+	 */
+	WRITE_ONCE(core->removing, true);
+	atomic_set(&core->reset.pending, 1);
+	queue_work(core->reset.wq, &core->reset.work);
+	flush_work(&core->reset.work);
+
 	drm_sched_fini(&core->sched);
 
 	cancel_work_sync(&core->reset.work);

-- 
2.55.0

