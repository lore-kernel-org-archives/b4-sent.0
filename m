From: Dave Airlie <airlied@redhat.com>
Date: Tue, 15 Dec 2026 16:13:57 +1000
Subject: [PATCH 2/4] drm/nouveau/abi16: return engine classes from the
 device sclass query
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-nouveau-no-wake-v1-2-f498cc90a688@redhat.com>
References: <20261215-nouveau-no-wake-v1-0-f498cc90a688@redhat.com>
In-Reply-To: <20261215-nouveau-no-wake-v1-0-f498cc90a688@redhat.com>
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, David Airlie <airlied@gmail.com>
Cc: dri-devel@lists.freedesktop.org, nouveau@lists.freedesktop.org, 
 Dave Airlie <airlied@redhat.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3764; i=airlied@redhat.com;
 h=from:subject:message-id; bh=ka3ygziyRuhVMXRhA0K76hyc4sYu3fFbU19MvP1iWxA=;
 b=owEBbQKS/ZANAwAKAQx081l5xIa+AcsmYgBrINqsFKH4eVd2AZ2nDO1rctuhDrbCncTRX4ESo
 B88ckUxYP6JAjMEAAEKAB0WIQQQptkdobBb0p9t66wMdPNZecSGvgUCayDarAAKCRAMdPNZecSG
 vkfnD/9Mt7mDA644c2/EJQ1h57tKUuX1EszznbbfoYsAoQMbHx3Eok56QXjuCJO2fyXfqKrF8UH
 ACja9BRhaxx5iyliqaGZDIg0/33r6RcY2Hyuk8EW5ECu2vNxSP6cabSTwgXOY8y3h3i+px9AEP9
 L7POJxubpo5c68a8yiM6X5/q6X72LMp6W4gwKQPG3LzPQwMzIeSCSbEpZt2Nb/F+TPn0ESvRBLB
 qeE+WubSXfAzYbyozJPdCC2LCv5mPiexL86bFfGw7TwwvlTNnvzo83YeyIZ4R0C9vLUWRi4wlcz
 ZL3F18S1Uqx0mJTWYv4NzRB4bt0SqSi3zzwyvFlOspLycSL16oGtTpmx1xyOwnnPKZCwMszj9cV
 9MHw9ymYq66X9Lh5CLVFqs6qUIiF/FnN4WuavSPwm0cW6Y9zua1VyvabYwtv/UwgcLF23a8VJi/
 NCf28pAB0qkecyxvEaUb4cKho0yjM+Rvz/UJeaDMxdTkdJqpnB+iKCr4lTVYKw2cXqhy92spdoS
 ew86hnDiQQWGUT/NUghSutGcNxLrDSrehaxwkwC/qmm8Uo4y1SASTN/TSOG2TVtDM5VvozzUHQ3
 RFVG+BERKJzeAcs6kVHSUW3LrWd3DLfdPSOFVESBgwwvsVhuxA5ubGC7Q1TfjAOiJWCVCk1yaPu
 zSy7AjFKnRGX0og==
X-Developer-Key: i=airlied@redhat.com; a=openpgp;
 fpr=10A6D91DA1B05BD29F6DEBAC0C74F35979C486BE
X-Endpoint-Received: by B4 Relay for airlied@redhat.com/default with auth_id=1321
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This adds a new interface to the sclass handling NVIF ioctl,
where passing in NVIF_IOCTL_V0_SCLASS_TOKEN_DEVICE (-1) will
not use an active channel and will probe all classes available
on the device.

This will enumerate all classes available (including video),
and return them to userspace without waking up the GPU.

Signed-off-by: Dave Airlie <airlied@redhat.com>
---
 drivers/gpu/drm/nouveau/include/nvif/ioctl.h |  3 ++
 drivers/gpu/drm/nouveau/nouveau_abi16.c      | 55 +++++++++++++++++++++-------
 2 files changed, 44 insertions(+), 14 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/include/nvif/ioctl.h b/drivers/gpu/drm/nouveau/include/nvif/ioctl.h
index 00015412cb3e..cb8191661d6c 100644
--- a/drivers/gpu/drm/nouveau/include/nvif/ioctl.h
+++ b/drivers/gpu/drm/nouveau/include/nvif/ioctl.h
@@ -40,6 +40,9 @@ struct nvif_ioctl_sclass_v0 {
 	} oclass[];
 };
 
+/* nvif_ioctl_v0::token value for NVIF_IOCTL_V0_SCLASS */
+#define NVIF_IOCTL_V0_SCLASS_TOKEN_DEVICE         (~0ULL)         /* device-wide object classes, plus all runlist engine classes */
+
 struct nvif_ioctl_new_v0 {
 	/* nvif_ioctl ... */
 	__u8  version;
diff --git a/drivers/gpu/drm/nouveau/nouveau_abi16.c b/drivers/gpu/drm/nouveau/nouveau_abi16.c
index edf867c1fdcb..e56ffcf9878a 100644
--- a/drivers/gpu/drm/nouveau/nouveau_abi16.c
+++ b/drivers/gpu/drm/nouveau/nouveau_abi16.c
@@ -29,6 +29,8 @@
 #include <nvif/cl0002.h>
 #include <nvif/unpack.h>
 
+#include <engine/fifo.h>
+
 #include "nouveau_drv.h"
 #include "nouveau_dma.h"
 #include "nouveau_exec.h"
@@ -843,9 +845,10 @@ static int
 nouveau_abi16_ioctl_sclass(struct nouveau_abi16 *abi16, struct nvif_ioctl_v0 *ioctl, u32 argc)
 {
 	struct nvif_ioctl_sclass_v0 *args;
-	struct nouveau_abi16_chan *chan;
-	struct nvif_sclass *sclass;
-	int ret;
+	struct nouveau_abi16_chan *chan = NULL;
+	struct nouveau_drm *drm = abi16->cli->drm;
+	struct nvif_sclass *sclass, *esclass = NULL;
+	int ret, eret = 0;
 
 	if (!ioctl->route || argc < sizeof(*args))
 		return -EINVAL;
@@ -855,22 +858,46 @@ nouveau_abi16_ioctl_sclass(struct nouveau_abi16 *abi16, struct nvif_ioctl_v0 *io
 	if (argc != args->count * sizeof(args->oclass[0]))
 		return -EINVAL;
 
-	chan = nouveau_abi16_chan(abi16, ioctl->token);
-	if (!chan)
-		return -EINVAL;
+	if (ioctl->token != NVIF_IOCTL_V0_SCLASS_TOKEN_DEVICE) {
+		chan = nouveau_abi16_chan(abi16, ioctl->token);
+		if (!chan)
+			return -EINVAL;
 
-	ret = nvif_object_sclass_get(&chan->chan->user, &sclass);
-	if (ret < 0)
-		return ret;
+		ret = nvif_object_sclass_get(&chan->chan->user, &sclass);
+		if (ret < 0)
+			return ret;
+	} else {
+		ret = nvif_object_sclass_get(&drm->client.device.object, &sclass);
+		if (ret < 0)
+			return ret;
+
+		/* The engine classes are served from static kernel data
+		 * (also on RM), so this is safe while suspended and with
+		 * an uninitialised client.
+		 */
+		eret = nvkm_fifo_engine_sclass_get(nvxx_device(drm), &esclass);
+		if (eret < 0) {
+			nvif_object_sclass_put(&sclass);
+			return eret;
+		}
+	}
+
+	for (int i = 0; i < min_t(int, args->count, ret + eret); i++) {
+		const struct nvif_sclass *sc;
+
+		if (i < ret)
+			sc = &sclass[i];
+		else
+			sc = &esclass[i - ret];
 
-	for (int i = 0; i < min_t(u8, args->count, ret); i++) {
-		args->oclass[i].oclass = sclass[i].oclass;
-		args->oclass[i].minver = sclass[i].minver;
-		args->oclass[i].maxver = sclass[i].maxver;
+		args->oclass[i].oclass = sc->oclass;
+		args->oclass[i].minver = sc->minver;
+		args->oclass[i].maxver = sc->maxver;
 	}
-	args->count = ret;
+	args->count = ret + eret;
 
 	nvif_object_sclass_put(&sclass);
+	kfree(esclass);
 	return 0;
 }
 

-- 
2.56.1

