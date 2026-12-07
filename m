From: Dave Airlie <airlied@redhat.com>
Date: Mon, 07 Dec 2026 13:28:36 +1000
Subject: [PATCH 6/8] nouveau/gsp: disp: add non-vram memory target support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261207-nouveau-cleanups-v1-6-8f214108993f@redhat.com>
References: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
In-Reply-To: <20261207-nouveau-cleanups-v1-0-8f214108993f@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2549; i=airlied@redhat.com;
 h=from:subject:message-id; bh=PWu6uwP37RTsg92gZKVHvTDoQGZTSRptQKwiPnxDMRA=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrFifm+1um4qmm8SXo5uXs/sS/oTtC+uKpE+1nI
 5X9ZwHTumCJAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCaxYn5gAKCRAMdPNZecSG
 vjrlD/0VUji+hp6Wg35ePtBaxxYK+LSm8WLfEf3mQcH1s+dOrL3q7FFiqKiKLRs7P4jVD3OaEId
 l/rjnb4F4YGyJuXr0gKUAQj1tlGEPH6moTazJ2Xm6SlpPctfGClUr80TcU1UeGD+nWEAIpkREEW
 g/GRyy2We6Jr8o2CY+8u2r57+O7LBtv03rkpBh0QBRziUW4XcvLC6kXFcqTXdHVQwBm9RTNMMb+
 wGji0vV1nUnH2uKISy9klxVVcA+r8DDBPNjLy/8WeYG5Pz67AO+hYIe4zCutPLuowuV4Y31U2Z5
 5mbR4Yvn5FX+b9XI/AJlwVOFdRJXzOTiT4ricui1ndTXg/r4wuIfWA0JPFBL6Ptx1t9DgdE3UOK
 wl6Hoq/uUeUlwMUjK6E7gnn6juXhM2zKQQZhS78VeBAh4BPXZP+ajjSp9CyOE1W36+OStpFMJc8
 L2hbB4A/hYAmyBoGKtZPtw0CSTQ5T7VB3veXi/5LL+bdKGthgg/t8/Qmxb3CtWcSDfThJDyxWmg
 A5n7PK289F/811FKkhki68mhb7JmeGiw1UO/fjtfj/2LZTjiHS0pnCExbLEAX+fCSxLLjtTMZmG
 FpJGam0Z8mPpRYvvjHGfhz5Wr8VyO3q5/Ia+9GhJKZ+Z0i98wTZM7wkt55J3FFX8BNpQeIC78Dw
 +2ZnWfhvrDbxabQ==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This just allows for other types of memory to be used,
it should have no effect on current supported systems.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c | 18 +++++++++++++-----
 .../drm/nouveau/nvkm/subdev/gsp/rm/r535/nvrm/disp.h    |  2 ++
 2 files changed, 15 insertions(+), 5 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c
index f5f22173fc2c..1bffe0fb346b 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/disp.c
@@ -1482,9 +1482,6 @@ r535_disp_oneinit(struct nvkm_disp *disp)
 	if (ret)
 		return ret;
 
-	if (WARN_ON(nvkm_memory_target(disp->inst->memory) != NVKM_MEM_TARGET_VRAM))
-		return -EINVAL;
-
 	ctrl = nvkm_gsp_rm_ctrl_get(&gsp->internal.device.subdevice,
 				    NV2080_CTRL_CMD_INTERNAL_DISPLAY_WRITE_INST_MEM,
 				    sizeof(*ctrl));
@@ -1493,8 +1490,19 @@ r535_disp_oneinit(struct nvkm_disp *disp)
 
 	ctrl->instMemPhysAddr = nvkm_memory_addr(disp->inst->memory);
 	ctrl->instMemSize = nvkm_memory_size(disp->inst->memory);
-	ctrl->instMemAddrSpace = ADDR_FBMEM;
-	ctrl->instMemCpuCacheAttr = NV_MEMORY_WRITECOMBINED;
+
+	enum nvkm_memory_target target = nvkm_memory_target(disp->inst->memory);
+
+	if (target == NVKM_MEM_TARGET_HOST) {
+		ctrl->instMemAddrSpace = ADDR_SYSMEM;
+		ctrl->instMemCpuCacheAttr = NV_MEMORY_CACHED;
+	} else if (target == NVKM_MEM_TARGET_NCOH) {
+		ctrl->instMemAddrSpace = ADDR_SYSMEM;
+		ctrl->instMemCpuCacheAttr = NV_MEMORY_UNCACHED;
+	} else {
+		ctrl->instMemAddrSpace = ADDR_FBMEM;
+		ctrl->instMemCpuCacheAttr = NV_MEMORY_WRITECOMBINED;
+	}
 
 	ret = nvkm_gsp_rm_ctrl_wr(&gsp->internal.device.subdevice, ctrl);
 	if (ret)
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/nvrm/disp.h b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/nvrm/disp.h
index 7b7539639540..5fb4a5b628a6 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/nvrm/disp.h
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/gsp/rm/r535/nvrm/disp.h
@@ -16,6 +16,8 @@ typedef struct NV2080_CTRL_INTERNAL_DISPLAY_WRITE_INST_MEM_PARAMS {
     NvU32 instMemCpuCacheAttr;
 } NV2080_CTRL_INTERNAL_DISPLAY_WRITE_INST_MEM_PARAMS;
 
+#define NV_MEMORY_CACHED             0
+#define NV_MEMORY_UNCACHED           1
 #define NV_MEMORY_WRITECOMBINED      2
 
 #define NV04_DISPLAY_COMMON                      (0x00000073)

-- 
2.56.1

