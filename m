From: Suyuan Wang <shyckless@gmail.com>
Date: Wed, 16 Dec 2026 11:40:41 +0000
Subject: [PATCH] accel: ethosu: Add read fences for input buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-ethosu-read-fence-v1-1-95025a391d3e@gmail.com>
X-B4-Tracking: v=1; b=H4sIALh4ImsC/yXMQQ6DIBBG4auYWXcSIIaFVzFdUPjRcYGG0aaJ8
 e6ldfkt3jtJUQVKQ3dSxVtU1tJgHx3FOZQJLKmZnHHeOusZ+7zqwRUhcUaJ4BySNei9yaan1m0
 VWT7/5/i8rcdrQdx/I7quLw8VmQV1AAAA
X-Change-ID: 20261216-ethosu-read-fence-fad10e460f04
To: robh@kernel.org, tomeu@tomeuvizoso.net
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 ogabbay@kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797421241; l=2298;
 i=shyckless@gmail.com; s=default; h=from:subject:message-id;
 bh=IHpXKCW4SdRqRk57WtS74EQ33tAvaV/Z6wosPVohrcM=;
 b=Zsbz6b5X62w7tV8ZbdBsUmFAZu8uoG/GwaxkItC/T2zB31pGLXcH4VTCSevJdkBIU/1XEJMAt
 cmo1n3h08B1BIQQJvO+3fOXbEUn7E8UozSQ00q6NXPUvXfqPs1KtGXA
X-Developer-Key: i=shyckless@gmail.com; a=ed25519;
 pk=pMtccVGiWES3bV+7YBFuBclkvq2n2HBHQ5azaBrK2lY=
X-Endpoint-Received: by B4 Relay for shyckless@gmail.com/default with auth_id=1498
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Suyuan Wang <stevewong@hust.edu.cn>

ethosu_acquire_object_fences() collects the implicit dependencies of
every region BO, but ethosu_attach_object_fences() only adds the job's
completion fence to the BOs of output regions:

	for (i = 0; i < job->region_cnt; i++)
		if (info->output_region[job->region_bo_num[i]])
			dma_resv_add_fence(bos[i]->resv, fence, DMA_RESV_USAGE_WRITE);

A BO that is only used as an input gets no fence for the job. So
DRM_IOCTL_ETHOSU_BO_WAIT can return before the job has finished reading
it, and waiting for write access on an exported dma-buf does not wait
for that read either. A later writer that relies on implicit
synchronization can then overwrite the input while the NPU is still
using it.

Add the fence to the other region BOs as well, with
DMA_RESV_USAGE_READ. Space for one fence is already reserved for every
region BO in ethosu_acquire_object_fences().

The same problem was fixed in the Rocket driver by commit 4d8cb7be620e
("accel/rocket: publish read fences for input buffers").

Found with a static analysis tool and checked by hand.

Fixes: 5a5e9c0228e6 ("accel: Add Arm Ethos-U NPU driver")
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Suyuan Wang <stevewong@hust.edu.cn>
---
Compile tested on arm64 (W=1). I don't have Ethos-U hardware.
---
 drivers/accel/ethosu/ethosu_job.c | 8 ++++++--
 1 file changed, 6 insertions(+), 2 deletions(-)

diff --git a/drivers/accel/ethosu/ethosu_job.c b/drivers/accel/ethosu/ethosu_job.c
index d4fc71436cae..2a98f6dfd214 100644
--- a/drivers/accel/ethosu/ethosu_job.c
+++ b/drivers/accel/ethosu/ethosu_job.c
@@ -109,9 +109,13 @@ static void ethosu_attach_object_fences(struct ethosu_job *job)
 	struct drm_gem_object **bos = job->region_bo;
 	struct ethosu_validated_cmdstream_info *info = to_ethosu_bo(job->cmd_bo)->info;
 
-	for (i = 0; i < job->region_cnt; i++)
+	for (i = 0; i < job->region_cnt; i++) {
+		enum dma_resv_usage usage = DMA_RESV_USAGE_READ;
+
 		if (info->output_region[job->region_bo_num[i]])
-			dma_resv_add_fence(bos[i]->resv, fence, DMA_RESV_USAGE_WRITE);
+			usage = DMA_RESV_USAGE_WRITE;
+		dma_resv_add_fence(bos[i]->resv, fence, usage);
+	}
 }
 
 static int ethosu_job_push(struct ethosu_job *job)



