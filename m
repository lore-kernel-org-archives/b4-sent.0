From: Dave Airlie <airlied@redhat.com>
Date: Mon, 07 Dec 2026 13:28:34 +1000
Subject: [PATCH 4/8] nouveau/gsp: add non-vram support to the vmm/gr
 handling
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nouveau-cleanups-v1-4-8f214108993f@redhat.com>
References: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
In-Reply-To: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3229; i=airlied@redhat.com;
 h=from:subject:message-id; bh=4EQihLmsaJCr72/wTGNvignVd2ABwPi90drIgP7efAA=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFifmalv9MlpayOoWCSOXWm3yFy1l9OHUWzZBb
 Y4ejeGZ3LCJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYn5gAKCRAMdPNZecSG
 voUAD/9Ey95TmMClh0NmTsrCQTun/CDX7EZvc7aGoKYUOY2pEiE0SXh0FGazZA5FBBYtJ9YzKhV
 fEgGpxuiWGDCj8OWjSkO112e5pBC33Cf4LKAnvZNwTl8K/eKrbJFOd7ahtsxiYvgmJGKorHbEVJ
 sAQSc53g86D8nIb4Y9yknPPzxoxBbGSo2x9Ef/JCPgHsY3gpoY1z8kQp/nLjwXcPgR/H3tID1zd
 FnB5hkQMkZChJD+lSEHQI0MWR36+WwMPTntHiT+lh6kQQBACYyWCbqfvjy/PInp3oPaS97+gM2l
 4YswDtQQqXZJ5W56uLxmj6ddR1/IXaEFNUv3OFnvy823B2UlNUiRb1vduiDtEtDlA60I1aFy0Pg
 isg3IsYiUKjuUKXPdq5ui9Dh2igkpgs/shkPsTAnB+MSyBv9IcWfDJQbbaNmtqVZNrKEtUYiAPT
 wQBtbUq/7QZ5RZCC3QjxUhWPDQFkGoe0pICXspVwHnZyLGRDp6h5mgWVYuUyiId44BdsvWAENhD
 nzad886E1mW4+9y22xR62RB7by8rYsGTK/hEkC5z9pRaBN6uKePdzppHeXoGRGPtGSVzrTb3L++
 UBkuv2GTKLQiFfMv3oCB0G9n957QrSAFop33XrSf6Y86KQNdfH5kMXlYGkUowRtvykSGzxs7vkB
 mFNBqEssjKbHmkg==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This shouldn't change any current behaviour, it just enhances
the code to allow other behaviour later.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gr.c  |  6 +++++-
 drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/vmm.c | 19 +++++++++++++++++--
 2 files changed, 22 insertions(+), 3 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gr.c b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gr.c
index 4bec793a2caf..a36de4e5633b 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gr.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/gr.c
@@ -125,7 +125,11 @@ r535_gr_promote_ctx(struct r535_gr *gr, bool golden, struct nvkm_vmm *vmm,
 		if (entry->bInitialize) {
 			entry->gpuPhysAddr = nvkm_memory_addr(pmem[i]);
 			entry->size = gr->ctxbuf[i].size;
-			entry->physAttr = 4;
+			entry->physAttr = 4; // GPU CACHEABLE NO
+			if (nvkm_memory_target(pmem[i]) == NVKM_MEM_TARGET_HOST)
+				entry->physAttr |= 1;
+			else if (nvkm_memory_target(pmem[i]) == NVKM_MEM_TARGET_NCOH)
+				entry->physAttr |= 2;
 		}
 
 		nvkm_debug(subdev,
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/vmm.c b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/vmm.c
index 1ff42f1a8486..d2c788d23dad 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/vmm.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/vmm.c
@@ -49,6 +49,10 @@ r535_mmu_vaspace_del(struct nvkm_vmm *vmm)
 	nvkm_vmm_put(vmm, &vmm->rm.rsvd);
 }
 
+#define GMMU_APERTURE_VIDEO 1
+#define GMMU_APERTURE_SYS_NONCOH 3
+#define GMMU_APERTURE_SYS_COH 4
+
 int
 r535_mmu_vaspace_new(struct nvkm_vmm *vmm, u32 handle, bool external)
 {
@@ -122,7 +126,13 @@ r535_mmu_vaspace_new(struct nvkm_vmm *vmm, u32 handle, bool external)
 
 			ctrl->levels[i].physAddress = pd->pt[0]->addr;
 			ctrl->levels[i].size = BIT_ULL(desc->bits) * desc->size;
-			ctrl->levels[i].aperture = 1;
+			if (nvkm_memory_target(pd->pt[0]->memory) == NVKM_MEM_TARGET_VRAM)
+				ctrl->levels[i].aperture = GMMU_APERTURE_VIDEO;
+			else if (nvkm_memory_target(pd->pt[0]->memory) == NVKM_MEM_TARGET_HOST)
+				ctrl->levels[i].aperture = GMMU_APERTURE_SYS_COH;
+			else
+				ctrl->levels[i].aperture = GMMU_APERTURE_SYS_NONCOH;
+
 			ctrl->levels[i].pageShift = page_shift;
 
 			pd = pd->pde[0];
@@ -140,7 +150,12 @@ r535_mmu_vaspace_new(struct nvkm_vmm *vmm, u32 handle, bool external)
 
 		ctrl->physAddress = vmm->pd->pt[0]->addr;
 		ctrl->numEntries = 1 << vmm->func->page[0].desc->bits;
-		ctrl->flags = NVDEF(NV0080_CTRL_DMA_SET_PAGE_DIRECTORY, FLAGS, APERTURE, VIDMEM);
+		if (nvkm_memory_target(vmm->pd->pt[0]->memory) == NVKM_MEM_TARGET_VRAM)
+			ctrl->flags = NVDEF(NV0080_CTRL_DMA_SET_PAGE_DIRECTORY, FLAGS, APERTURE, VIDMEM);
+		else if (nvkm_memory_target(vmm->pd->pt[0]->memory) == NVKM_MEM_TARGET_HOST)
+			ctrl->flags = NVDEF(NV0080_CTRL_DMA_SET_PAGE_DIRECTORY, FLAGS, APERTURE, SYSMEM_COH);
+		else
+			ctrl->flags = NVDEF(NV0080_CTRL_DMA_SET_PAGE_DIRECTORY, FLAGS, APERTURE, SYSMEM_NONCOH);
 		ctrl->hVASpace = vmm->rm.object.handle;
 
 		ret = nvkm_gsp_rm_ctrl_wr(&vmm->rm.device.object, ctrl);

-- 
2.56.1

