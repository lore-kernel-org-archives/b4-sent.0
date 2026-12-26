From: Aaron Kling <webgeek1234@gmail.com>
Date: Sat, 26 Dec 2026 10:14:36 -0600
Subject: [PATCH] drm/nouveau: Support reclocking on gv11b
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261226-gv11b-devfreq-v1-1-ba291b05db47@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqDMBAF0KsMf23AySJorlK6aJKvzkbbBEJBv
 LvgO8A70ViNDVFOVHZrduyIooMgb599pbOCKPCjD+p9cGtXTa6wL5U/V5QhpzmRecIg+FYu9n+
 +1/u6bnw4v0ZfAAAA
X-Change-ID: 20261226-gv11b-devfreq-d1e6cb9beec8
To: Lyude Paul <lyude.paul@maintainer.cc>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 David Airlie <airlied@gmail.com>, Simona Vetter <simona@ffwll.ch>
Cc: linux-kernel@vger.kernel.org, dri-devel@lists.freedesktop.org, 
 nouveau@lists.freedesktop.org, Mikko Perttunen <mperttunen@nvidia.com>, 
 Aaron Kling <webgeek1234@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798301705; l=8806;
 i=webgeek1234@gmail.com; s=20250217; h=from:subject:message-id;
 bh=NYx2DMHEOND6fXDlGs/mOHsW3cwk8WMiXqJNq0uvnXs=;
 b=V06s8wR+/dd2pnKlnhYbHdX3CoGg136Ka0ZH90O/IjAnMfC+VaWgLlrD6RyTBe/KPv6JdOmE2
 wmPoKXNWDiPCzInPrKgHSgbz7O8Y0+vnV1ZGjeJzJmq8V81FGeLN+qf
X-Developer-Key: i=webgeek1234@gmail.com; a=ed25519;
 pk=TQwd6q26txw7bkK7B8qtI/kcAohZc7bHHGSD7domdrU=
X-Endpoint-Received: by B4 Relay for webgeek1234@gmail.com/20250217 with auth_id=342
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This is functionally the same as gp10b, but with a different pstate
table. There are also multiple skus with different max frequencies. This
is handled by reading the gpu clock, which defaults to max frequency,
and selecting the appropriate table from that.

Signed-off-by: Aaron Kling <webgeek1234@gmail.com>
---
 drivers/gpu/drm/nouveau/include/nvkm/subdev/clk.h  |   1 +
 drivers/gpu/drm/nouveau/nvkm/engine/device/base.c  |   1 +
 drivers/gpu/drm/nouveau/nvkm/subdev/clk/Kbuild     |   1 +
 .../drm/nouveau/nvkm/subdev/clk/gk20a_devfreq.c    |   1 +
 drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.c    |   8 +-
 drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.h    |   5 +
 drivers/gpu/drm/nouveau/nvkm/subdev/clk/gv11b.c    | 173 +++++++++++++++++++++
 7 files changed, 186 insertions(+), 4 deletions(-)

diff --git a/drivers/gpu/drm/nouveau/include/nvkm/subdev/clk.h b/drivers/gpu/drm/nouveau/include/nvkm/subdev/clk.h
index 6a09d397c651a..0e4d466f3b241 100644
--- a/drivers/gpu/drm/nouveau/include/nvkm/subdev/clk.h
+++ b/drivers/gpu/drm/nouveau/include/nvkm/subdev/clk.h
@@ -135,4 +135,5 @@ int gk104_clk_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct
 int gk20a_clk_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_clk **);
 int gm20b_clk_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_clk **);
 int gp10b_clk_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_clk **);
+int gv11b_clk_new(struct nvkm_device *, enum nvkm_subdev_type, int inst, struct nvkm_clk **);
 #endif
diff --git a/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c b/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c
index da274a0a46574..a3955bedd8b7b 100644
--- a/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c
+++ b/drivers/gpu/drm/nouveau/nvkm/engine/device/base.c
@@ -2341,6 +2341,7 @@ nv15b_chipset = {
 	.acr      = { 0x00000001, gv11b_acr_new },
 	.bar      = { 0x00000001, gv11b_bar_new },
 	.bus      = { 0x00000001, gf100_bus_new },
+	.clk      = { 0x00000001, gv11b_clk_new },
 	.fault    = { 0x00000001, gv100_fault_new },
 	.fb       = { 0x00000001, gp10b_fb_new },
 	.fuse     = { 0x00000001, gm107_fuse_new },
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/Kbuild b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/Kbuild
index be8f3283ee16f..6e3803ed4d2ef 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/Kbuild
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/Kbuild
@@ -11,6 +11,7 @@ nvkm-y += nvkm/subdev/clk/gk104.o
 nvkm-y += nvkm/subdev/clk/gk20a.o
 nvkm-y += nvkm/subdev/clk/gm20b.o
 nvkm-y += nvkm/subdev/clk/gp10b.o
+nvkm-y += nvkm/subdev/clk/gv11b.o
 nvkm-$(CONFIG_PM_DEVFREQ) += nvkm/subdev/clk/gk20a_devfreq.o
 
 nvkm-y += nvkm/subdev/clk/pllnv04.o
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gk20a_devfreq.c b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gk20a_devfreq.c
index 94deb699bedcc..b5b7f9df67356 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gk20a_devfreq.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gk20a_devfreq.c
@@ -82,6 +82,7 @@ static struct gk20a_devfreq *dev_to_gk20a_devfreq(struct device *dev)
 	case 0x12b: /* GM20B */
 		return gk20a_clk(clk)->devfreq;
 	case 0x13b: /* GP10B */
+	case 0x15b: /* GV11B */
 		return gp10b_clk(clk)->devfreq;
 	default:
 		return NULL;
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.c b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.c
index 7fa8beb951806..4ba8fb4c1e840 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.c
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.c
@@ -9,7 +9,7 @@
 #include "gk20a.h"
 #include "gp10b.h"
 
-static int
+int
 gp10b_clk_init(struct nvkm_clk *base)
 {
 	struct gp10b_clk *clk = gp10b_clk(base);
@@ -31,7 +31,7 @@ gp10b_clk_init(struct nvkm_clk *base)
 	return 0;
 }
 
-static int
+int
 gp10b_clk_read(struct nvkm_clk *base, enum nv_clk_src src)
 {
 	struct gp10b_clk *clk = gp10b_clk(base);
@@ -46,7 +46,7 @@ gp10b_clk_read(struct nvkm_clk *base, enum nv_clk_src src)
 	}
 }
 
-static int
+int
 gp10b_clk_calc(struct nvkm_clk *base, struct nvkm_cstate *cstate)
 {
 	struct gp10b_clk *clk = gp10b_clk(base);
@@ -57,7 +57,7 @@ gp10b_clk_calc(struct nvkm_clk *base, struct nvkm_cstate *cstate)
 	return 0;
 }
 
-static int
+int
 gp10b_clk_prog(struct nvkm_clk *base)
 {
 	struct gp10b_clk *clk = gp10b_clk(base);
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.h b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.h
index 178e3bcdbbf75..7c4184b356d87 100644
--- a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.h
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gp10b.h
@@ -15,4 +15,9 @@ struct gp10b_clk {
 
 #define gp10b_clk(p) container_of((p), struct gp10b_clk, base)
 
+int gp10b_clk_init(struct nvkm_clk *);
+int gp10b_clk_read(struct nvkm_clk *, enum nv_clk_src);
+int gp10b_clk_calc(struct nvkm_clk *, struct nvkm_cstate *);
+int gp10b_clk_prog(struct nvkm_clk *);
+
 #endif
diff --git a/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gv11b.c b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gv11b.c
new file mode 100644
index 0000000000000..c07a2ef5b7f36
--- /dev/null
+++ b/drivers/gpu/drm/nouveau/nvkm/subdev/clk/gv11b.c
@@ -0,0 +1,173 @@
+// SPDX-License-Identifier: MIT
+#include <subdev/clk.h>
+#include <subdev/timer.h>
+#include <core/device.h>
+#include <core/tegra.h>
+
+#include "priv.h"
+#include "gk20a_devfreq.h"
+#include "gk20a.h"
+#include "gp10b.h"
+
+static struct nvkm_pstate
+gv11b_pstates[] = {
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 114750,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 204000,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 306000,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 408000,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 510000,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 599250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 701250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 752250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 803250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 905250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 956250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 1007250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 1058250,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 1109250,
+		},
+	},
+	/* Only available on AGX sku's */
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 1198500,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 1287750,
+		},
+	},
+	{
+		.base = {
+			.domain[nv_clk_src_gpc] = 1377000,
+		},
+	},
+};
+
+static const struct nvkm_clk_func
+gv11b_clk = {
+	.init = gp10b_clk_init,
+	.read = gp10b_clk_read,
+	.calc = gp10b_clk_calc,
+	.prog = gp10b_clk_prog,
+	.tidy = gk20a_clk_tidy,
+	.pstates = gv11b_pstates,
+	.nr_pstates = ARRAY_SIZE(gv11b_pstates),
+	.domains = {
+		{ nv_clk_src_gpc, 0xff, 0, "core", GK20A_CLK_GPC_MDIV },
+		{ nv_clk_src_max }
+	}
+};
+
+static const struct nvkm_clk_func
+gv11b_p3668_clk = {
+	.init = gp10b_clk_init,
+	.read = gp10b_clk_read,
+	.calc = gp10b_clk_calc,
+	.prog = gp10b_clk_prog,
+	.tidy = gk20a_clk_tidy,
+	.pstates = gv11b_pstates,
+	/* P3668 caps at 1109.25 MHz */
+	.nr_pstates = ARRAY_SIZE(gv11b_pstates) - 3,
+	.domains = {
+		{ nv_clk_src_gpc, 0xff, 0, "core", GK20A_CLK_GPC_MDIV },
+		{ nv_clk_src_max }
+	}
+};
+
+int
+gv11b_clk_new(struct nvkm_device *device, enum nvkm_subdev_type type, int inst,
+	      struct nvkm_clk **pclk)
+{
+	struct nvkm_device_tegra *tdev = device->func->tegra(device);
+	const struct nvkm_clk_func *func;
+	struct gp10b_clk *clk;
+	int ret, i;
+
+	/* BPMP default is max clock, so this effectively gets max frequency */
+	switch (clk_get_rate(tdev->clk) / GK20A_CLK_GPC_MDIV) {
+	/* P2888, full spec */
+	case 1377000:
+		func = &gv11b_clk;
+		break;
+	/* P3668, lower max clock */
+	case 1109250:
+		func = &gv11b_p3668_clk;
+		break;
+	default:
+		return -EOPNOTSUPP;
+	}
+
+	clk = kzalloc_obj(*clk);
+	if (!clk)
+		return -ENOMEM;
+	*pclk = &clk->base;
+	clk->clk = tdev->clk;
+
+	/* Finish initializing the pstates */
+	for (i = 0; i < func->nr_pstates; i++) {
+		INIT_LIST_HEAD(&func->pstates[i].list);
+		func->pstates[i].pstate = i + 1;
+	}
+
+	ret = nvkm_clk_ctor(func, device, type, inst, true, &clk->base);
+	if (ret)
+		return ret;
+
+	return 0;
+}

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261226-gv11b-devfreq-d1e6cb9beec8

Best regards,
-- 
Aaron Kling <webgeek1234@gmail.com>

