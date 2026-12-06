From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sun, 06 Dec 2026 07:17:16 +0000
Subject: [PATCH v4 5/7] accel/rocket: Reset the core at unbind
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rocket-fixes-v4-5-75a6279bce98@gmail.com>
References: <20261206-rocket-fixes-v4-0-75a6279bce98@gmail.com>
In-Reply-To: <20261206-rocket-fixes-v4-0-75a6279bce98@gmail.com>
To: Tomeu Vizoso <tomeu@tomeuvizoso.net>, Oded Gabbay <ogabbay@kernel.org>
Cc: Heiko Stuebner <heiko@sntech.de>, 
 Jeff Hugo <jeff.hugo@oss.qualcomm.com>, 
 Sumit Semwal <sumit.semwal@linaro.org>, 
 =?utf-8?q?Christian_K=C3=B6nig?= <christian.koenig@amd.com>, 
 Philipp Stanner <phasta@kernel.org>, Danilo Krummrich <dakr@kernel.org>, 
 Matthew Brost <matthew.brost@intel.com>, 
 Igor Paunovic <royalnet026@gmail.com>, Midgy BALON <midgy971@gmail.com>, 
 Jiaxing Hu <gahing@gahingwoo.com>, dri-devel@lists.freedesktop.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-media@vger.kernel.org, linaro-mm-sig@lists.linaro.org, 
 stable@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796541431; l=3110;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=gGPGAXvcHdZGCVDGnFTs/b73ZyqcJhBpqURt4NX1v5E=;
 b=IQa2MzmAqcL4SAzLwaUH0PRWOrzcQFVOURl4uohIfqufuOXIptclYBEa0D7hgYRXjkF1FZEEa
 +maU+dcuMUYAv/AxDB6QwLWaXJpSuefOlsBKGVs7Bjpkkhh2xb3ozlN
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_sched_fini() leaves the job on the NPU running. If it completes
before devres frees the interrupt, rocket_job_handle_irq() detaches
a NULL IOMMU group. If it hangs, its fence never signals and a file
close waiting for it blocks forever.

Reset the core before stopping the scheduler, as on a timeout, and
do not start jobs after that. Timeouts from then on leave the core to
that reset, so none restarts the scheduler during drm_sched_fini().

Fixes: 0810d5ad88a1 ("accel/rocket: Add job submission IOCTL")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/accel/rocket/rocket_core.h |  2 ++
 drivers/accel/rocket/rocket_job.c  | 17 +++++++++++++++++
 2 files changed, 19 insertions(+)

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
index d83306eaeb86..b44101800f85 100644
--- a/drivers/accel/rocket/rocket_job.c
+++ b/drivers/accel/rocket/rocket_job.c
@@ -330,6 +330,9 @@ static struct dma_fence *rocket_job_run(struct drm_sched_job *sched_job)
 	if (unlikely(job->base.s_fence->finished.error))
 		return NULL;
 
+	if (READ_ONCE(core->removing))
+		return ERR_PTR(-ENODEV);
+
 	/*
 	 * Nothing to execute: can happen if the job has finished while
 	 * we were resetting the NPU.
@@ -453,6 +456,10 @@ static enum drm_gpu_sched_stat rocket_job_timedout(struct drm_sched_job *sched_j
 	struct rocket_device *rdev = job->rdev;
 	struct rocket_core *core = sched_to_core(rdev, sched_job->sched);
 
+	/* The reset work queued by rocket_job_fini() resets the core */
+	if (READ_ONCE(core->removing))
+		return DRM_GPU_SCHED_STAT_NO_HANG;
+
 	dev_err(core->dev, "NPU job timed out");
 
 	atomic_set(&core->reset.pending, 1);
@@ -466,6 +473,7 @@ static void rocket_reset_work(struct work_struct *work)
 	struct rocket_core *core;
 
 	core = container_of(work, struct rocket_core, reset.work);
+	atomic_set(&core->reset.pending, 1);
 	rocket_reset(core, NULL);
 }
 
@@ -514,6 +522,7 @@ int rocket_job_init(struct rocket_core *core)
 	int ret;
 
 	INIT_WORK(&core->reset.work, rocket_reset_work);
+	core->removing = false;
 	spin_lock_init(&core->fence_lock);
 	mutex_init(&core->job_lock);
 
@@ -553,6 +562,14 @@ int rocket_job_init(struct rocket_core *core)
 
 void rocket_job_fini(struct rocket_core *core)
 {
+	/*
+	 * drm_sched_fini() leaves the job on the NPU. Reset the core on the
+	 * timeout queue, after any running timeout; that cancels pending jobs.
+	 */
+	WRITE_ONCE(core->removing, true);
+	queue_work(core->reset.wq, &core->reset.work);
+	flush_work(&core->reset.work);
+
 	drm_sched_fini(&core->sched);
 
 	cancel_work_sync(&core->reset.work);

-- 
2.55.0

