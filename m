From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Sun, 06 Dec 2026 07:17:17 +0000
Subject: [PATCH v4 6/7] accel/rocket: Free the jobs left at scheduler
 teardown
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-rocket-fixes-v4-6-75a6279bce98@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796541432; l=1482;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=5kZ4MpAmtvWlprM5EFd3rAXkRjAIDGSJpjNTScCiMeg=;
 b=ctgSfhCS0oDT+m+gmaSCz4Z0/ZiPRRaee4VMsVJ7H5SAgSTKgn0EJlkgookCv76G42icu7iqT
 K1hxhBWowcBAXZ3WbwGJT7rVkFlLkwOWV/nBH6kF3ITNxvhRrjzuTrh
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

drm_sched_fini() frees the jobs still on the pending list only if the
driver has a .cancel_job callback. Rocket has none, so a job pending
when a core is unbound leaks with its BO and VM references.

Add .cancel_job: signal the job's hardware fence with -ECANCELED.

Fixes: 0810d5ad88a1 ("accel/rocket: Add job submission IOCTL")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/accel/rocket/rocket_job.c | 13 ++++++++++++-
 1 file changed, 12 insertions(+), 1 deletion(-)

diff --git a/drivers/accel/rocket/rocket_job.c b/drivers/accel/rocket/rocket_job.c
index b44101800f85..53f0751d7a1e 100644
--- a/drivers/accel/rocket/rocket_job.c
+++ b/drivers/accel/rocket/rocket_job.c
@@ -477,10 +477,21 @@ static void rocket_reset_work(struct work_struct *work)
 	rocket_reset(core, NULL);
 }
 
+static void rocket_job_cancel(struct drm_sched_job *sched_job)
+{
+	struct rocket_job *job = to_rocket_job(sched_job);
+
+	if (job->done_fence && !dma_fence_is_signaled(job->done_fence)) {
+		dma_fence_set_error(job->done_fence, -ECANCELED);
+		dma_fence_signal(job->done_fence);
+	}
+}
+
 static const struct drm_sched_backend_ops rocket_sched_ops = {
 	.run_job = rocket_job_run,
 	.timedout_job = rocket_job_timedout,
-	.free_job = rocket_job_free
+	.free_job = rocket_job_free,
+	.cancel_job = rocket_job_cancel,
 };
 
 static irqreturn_t rocket_job_irq_handler_thread(int irq, void *data)

-- 
2.55.0

