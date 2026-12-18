From: Cunhao Lu <1579567540@qq.com>
Date: Fri, 18 Dec 2026 09:04:36 +0000
Subject: [PATCH v7 7/7] pmdomain: rockchip: Add RK3572 power domains
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261218-add-board-ok3572-c-pmdomain-v7-7-716d4a7448d3@qq.com>
References: <20261218-add-board-ok3572-c-pmdomain-v7-0-716d4a7448d3@qq.com>
In-Reply-To: <20261218-add-board-ok3572-c-pmdomain-v7-0-716d4a7448d3@qq.com>
To: Ulf Hansson <ulfh@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Elaine Zhang <zhangqing@rock-chips.com>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: Lina Iyer <lina.iyer@linaro.org>, Kevin Hilman <khilman@baylibre.com>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>, linux-pm@vger.kernel.org, 
 linux-rockchip@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797584699; l=19071;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=AE0u8nUNooaQ3X9PSKXY3vUrF+WCqcDKczzo1LpyrNM=;
 b=gD5YsC/IKrJ6BVits57xYkJHKh8KIiXx032xjmGZI1kJe57iKpRMivzct+JWTuL6gQ0+kqRHM
 tPjsKyz0Om6CSJ/c2QE/+6kE/mUeqR1wG+9OXsS1ZIuK+yhpzkRLtXU
X-Developer-Key: i=1579567540@qq.com; a=ed25519;
 pk=sUTWrzlIwT4C7ctjNfVZAzzg0G7QUn2XxRGpYsw4RtM=
X-Endpoint-Received: by B4 Relay for 1579567540@qq.com/20261015 with auth_id=1177
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the RK3572 PMU layout for the 13 domains outside the NPU power tree.
Keep boot-enabled IMG, VOP, VOP_PRE and VO powered until genpd releases
startup protection at sync_state.

The PMU can report VOP, PHP and GPU as ON before their shift interfaces
are ready. Wait for the system GRF shift-ready bits after idle exit
and before restoring QoS.

A timed-out power-on request can complete after the driver returns.
Track incomplete power-on so a retry still exits idle and restores QoS.
Finish any pending rollback before issuing another ON request.

The GPU has a separate voltage domain, VD_GPU. Enable its optional
supply before powering on the domain.

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
Changes in v7:
- Honor domain-supply on the GPU domain (Sashiko).
- Complete GPU power-on if shutdown at probe leaves the domain idle.

Changes in v6:
- Limit driver support to the 13 non-NPU domains.
- Fix retries after late power-on or a failed power-on rollback.
- Explain why the shift-ready check precedes QoS restore.
- Move PMU register handling changes into preparatory patches.

Changes in v4:
- Drop generic pending-state tracking and power-off recovery; reuse the
  separate power-on rollback fix for firmware readiness errors.
- Support all 14 domains, including NPU voltage-domain control and
  cleanup after failed transitions.
- Retain boot-enabled IMG, VOP, VOP_PRE and VO domains until sync_state.
- Use firmware shift-ready naming for the GRF status.
- Build ungate write masks with unsigned arithmetic.

Changes in v3:
- Track incomplete shutdowns to preserve QoS and complete firmware updates.
- Preserve pending memory resets across shutdown and cancel unfinished
  power-on requests.
- Attempt to restore the domain after power-off errors, while preserving
  the original error returned to genpd.

Changes in v2:
- Record low-level power-on and restoration stages before hardware
  operations, so a retry cannot skip unfinished low-level work.
- Retain pending memory resets even if memory is off on retry, and
  avoid repeating completed resets during restoration.
- Preserve QoS snapshots across failed power-on and shutdown; clear
  progress after successful power-on or shutdown.

---

References:

Finley Xiao: RK3572 power-domain support
https://github.com/rockchip-linux/kernel/commit/ac06def92d0abb61f5262b9c099831802cd90ef2

Finley Xiao: IMG startup protection
https://github.com/rockchip-linux/kernel/commit/71cc8905484f2a3a9fae4562fbd5f2d1fa31fa4c

Finley Xiao: delayed release of startup protection
https://github.com/rockchip-linux/kernel/commit/c7709ff2668a4ce3813f4df838743af562568150

---

FAQ:

Q: Does the GPU recovery also cover runtime power-off failures?

A: No. After a failed runtime power-off, genpd can skip the power-on
   callback and leave the NIU idle. The probe fix relies on that
   callback, so this series leaves runtime recovery unchanged.

Link: https://sashiko.dev/#/patchset/20261023-add-board-ok3572-c-pmdomain-v2-0-79ddd42e92c1@qq.com?part=2

Q: Can failed rollback leave hardware ON while genpd records OFF?

A: Yes. In the baseline, an idle-exit error followed by failed rollback
   can leave hardware ON while runtime genpd records the domain as OFF
   and may try to power down its parent. A shift-ready timeout on VOP,
   PHP or GPU can now also trigger rollback. The driver retries rollback
   on the next transition. This series stops at retrying rollback
   because genpd receives only the power-on error and cannot tell
   whether it is safe to power down the parent.

Link: https://sashiko.dev/#/patchset/20261026-add-board-ok3572-c-pmdomain-v3-0-70d614d3d921@qq.com?part=2

Q: Can a power-on timeout during system resume block later power-offs?

A: Yes. genpd marks the domain ON despite the timeout and skips further
   power-on attempts. The driver returns -EBUSY on power-off to avoid
   reading inaccessible QoS registers. This series keeps that guard
   because we have no verified way to cancel a pending ON safely.

Link: https://sashiko.dev/#/patchset/20261208-add-board-ok3572-c-pmdomain-v6-0-600a5260268d@qq.com?part=7
---
 drivers/pmdomain/rockchip/pm-domains.c | 204 ++++++++++++++++++++++++++++++---
 1 file changed, 191 insertions(+), 13 deletions(-)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index e7d4bb8d3136..0066b233efa7 100644
--- a/drivers/pmdomain/rockchip/pm-domains.c
+++ b/drivers/pmdomain/rockchip/pm-domains.c
@@ -40,6 +40,7 @@
 #include <dt-bindings/power/rockchip,rk3528-power.h>
 #include <dt-bindings/power/rockchip,rk3562-power.h>
 #include <dt-bindings/power/rk3568-power.h>
+#include <dt-bindings/power/rockchip,rk3572-power-controller.h>
 #include <dt-bindings/power/rockchip,rk3576-power.h>
 #include <dt-bindings/power/rk3588-power.h>
 
@@ -51,11 +52,13 @@ struct rockchip_domain_info {
 	int idle_mask;
 	int ack_mask;
 	bool active_wakeup;
+	bool keepon_startup;
 	bool need_regulator;
 	int pwr_w_mask;
 	int req_w_mask;
 	int mem_status_mask;
 	int repair_status_mask;
+	u32 fw_mask;
 	u32 clk_ungate_mask;
 	u32 pwr_offset;
 	u32 mem_offset;
@@ -67,6 +70,7 @@ struct rockchip_domain_info {
 
 struct rockchip_pmu_info {
 	bool chain_status_inverted;
+	bool track_power_on;
 
 	u32 pwr_offset;
 	u32 status_offset;
@@ -74,6 +78,7 @@ struct rockchip_pmu_info {
 	u32 idle_offset;
 	u32 ack_offset;
 	u32 mem_pwr_offset;
+	u32 fw_status_offset;
 	u32 chain_status_offset;
 	u32 mem_status_offset;
 	u32 repair_status_offset;
@@ -107,11 +112,16 @@ struct rockchip_pm_domain {
 	struct clk_bulk_data *clks;
 	struct device_node *node;
 	struct regulator *supply;
+	bool use_supply;
+	bool supply_held;
 	bool off_at_probe;
+	bool on_pending;
+	bool rollback_pending;
 };
 
 struct rockchip_pmu {
 	struct device *dev;
+	struct regmap *grf;
 	struct regmap *regmap;
 	const struct rockchip_pmu_info *info;
 	struct mutex mutex; /* mutex lock for pmu */
@@ -267,6 +277,38 @@ struct rockchip_pmu {
 #define DOMAIN_RK3568(name, pwr, req, wakeup, regulator)		\
 	DOMAIN_M_R(name, pwr, pwr, req, req, req, wakeup, regulator)
 
+#define RK3572_DOMAIN(_name, p_offset, pwr, status, repair, r_offset, req, fw, keepon, regulator) \
+{							\
+	.name = _name,					\
+	.pwr_offset = p_offset,				\
+	.pwr_mask = (pwr),				\
+	.pwr_w_mask = (pwr) << 16,			\
+	.status_mask = (status),			\
+	.mem_offset = p_offset,				\
+	.mem_status_mask = (pwr),			\
+	.repair_status_mask = (repair),			\
+	.req_offset = r_offset,				\
+	.req_mask = (req),				\
+	.req_w_mask = (req) << 16,			\
+	.status_offset = r_offset,			\
+	.idle_mask = (req),				\
+	.ack_mask = (req),				\
+	.clk_ungate_offset = r_offset,			\
+	.clk_ungate_mask = (req),			\
+	.fw_mask = (fw),				\
+	.keepon_startup = keepon,			\
+	.need_regulator = regulator,			\
+}
+
+#define DOMAIN_RK3572(name, p_offset, pwr, status, repair, r_offset, req, fw)	\
+	RK3572_DOMAIN(name, p_offset, pwr, status, repair, r_offset, req, fw, false, false)
+
+#define DOMAIN_RK3572_P(name, p_offset, pwr, status, repair, r_offset, req, fw)	\
+	RK3572_DOMAIN(name, p_offset, pwr, status, repair, r_offset, req, fw, true, false)
+
+#define DOMAIN_RK3572_R(name, p_offset, pwr, status, repair, r_offset, req, fw)	\
+	RK3572_DOMAIN(name, p_offset, pwr, status, repair, r_offset, req, fw, false, true)
+
 #define DOMAIN_RK3576(name, p_offset, pwr, status, r_status, r_offset, req, idle, g_mask, delay, wakeup)	\
 	DOMAIN_M_O_R_G(name, p_offset, pwr, status, 0, r_status, r_status, r_offset, req, idle, idle, g_mask, delay, wakeup, false)
 
@@ -630,6 +672,13 @@ static int rockchip_do_pmu_set_power_domain(struct rockchip_pm_domain *pd,
 	if (on && pd->info->mem_status_mask)
 		is_mem_on = rockchip_pmu_domain_is_mem_on(pd);
 
+	/* Avoid resetting live memory if the domain never powered off. */
+	if (on && pmu->info->track_power_on && pd->off_at_probe) {
+		if (rockchip_pmu_domain_is_on(pd))
+			is_mem_on = false;
+		pd->off_at_probe = false;
+	}
+
 	if (pd->info->pwr_w_mask)
 		regmap_write(pmu->regmap, pmu->info->pwr_offset + pd_pwr_offset,
 			     on ? pd->info->pwr_w_mask :
@@ -668,7 +717,7 @@ static int rockchip_do_pmu_set_power_domain(struct rockchip_pm_domain *pd,
  * The caller holds the PMU lock and transition resources. Use the low-level
  * power-off path to avoid overwriting the saved QoS state.
  */
-static void rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
+static int rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
 {
 	int ret;
 
@@ -677,7 +726,7 @@ static void rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
 		dev_err(pd->pmu->dev,
 			"failed to idle domain '%s' on rollback: %d\n",
 			pd->genpd.name, ret);
-		return;
+		return ret;
 	}
 
 	ret = rockchip_do_pmu_set_power_domain(pd, false);
@@ -685,6 +734,22 @@ static void rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
 		dev_err(pd->pmu->dev,
 			"failed to power off domain '%s' on rollback: %d\n",
 			pd->genpd.name, ret);
+
+	return ret;
+}
+
+static int rockchip_pmu_wait_fw_shift_ready(struct rockchip_pm_domain *pd)
+{
+	struct rockchip_pmu *pmu = pd->pmu;
+	u32 mask = pd->info->fw_mask;
+	unsigned int val;
+
+	if (!mask)
+		return 0;
+
+	/* The PMU can report ON before the shift interface is ready. */
+	return regmap_read_poll_timeout(pmu->grf, pmu->info->fw_status_offset,
+				       val, (val & mask) == mask, 0, 10000);
 }
 
 static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
@@ -694,7 +759,12 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 
 	guard(mutex)(&pmu->mutex);
 
-	if (rockchip_pmu_domain_is_on(pd) == power_on)
+	/* An unresolved ON can leave the QoS registers inaccessible. */
+	if (!power_on && pd->on_pending && !pd->rollback_pending)
+		return -EBUSY;
+
+	if (!pd->on_pending && !pd->rollback_pending &&
+	    rockchip_pmu_domain_is_on(pd) == power_on)
 		return 0;
 
 	ret = clk_bulk_enable(pd->num_clks, pd->clks);
@@ -705,6 +775,19 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 
 	rockchip_pmu_ungate_clk(pd, true);
 
+	/* Finish the rollback before issuing another ON request. */
+	if (pd->rollback_pending) {
+		ret = rockchip_pd_power_on_rollback(pd);
+		if (ret)
+			goto out;
+
+		pd->rollback_pending = false;
+		if (!power_on) {
+			WRITE_ONCE(pd->on_pending, false);
+			goto out;
+		}
+	}
+
 	if (!power_on) {
 		rockchip_pmu_save_qos(pd);
 
@@ -714,6 +797,10 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 			goto out;
 	}
 
+	/* An ON status alone does not establish readiness. */
+	if (power_on && pmu->info->track_power_on)
+		WRITE_ONCE(pd->on_pending, true);
+
 	ret = rockchip_do_pmu_set_power_domain(pd, power_on);
 	if (ret < 0)
 		goto out;
@@ -721,9 +808,14 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 	if (power_on) {
 		/* if powering up, leave idle mode */
 		ret = rockchip_pmu_set_idle_request(pd, false);
-		if (ret < 0) {
-			rockchip_pd_power_on_rollback(pd);
-			goto out;
+		if (ret < 0)
+			goto rollback;
+
+		ret = rockchip_pmu_wait_fw_shift_ready(pd);
+		if (ret) {
+			dev_err(pmu->dev, "failed to get firmware ready for domain '%s': %d\n",
+				pd->genpd.name, ret);
+			goto rollback;
 		}
 
 		/* Some domains need to settle before the QoS registers answer. */
@@ -733,7 +825,24 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 		rockchip_pmu_restore_qos(pd);
 	}
 
+	if (power_on && pmu->info->track_power_on)
+		WRITE_ONCE(pd->on_pending, false);
+
+	goto out;
+
+rollback:
+	if (rockchip_pd_power_on_rollback(pd)) {
+		if (pmu->info->track_power_on)
+			pd->rollback_pending = true;
+	} else if (pmu->info->track_power_on) {
+		WRITE_ONCE(pd->on_pending, false);
+	}
+
 out:
+	/* The NIU can stay idle if power-off at probe fails. */
+	if (ret && !power_on && pmu->info->track_power_on && pd->off_at_probe)
+		WRITE_ONCE(pd->on_pending, true);
+
 	rockchip_pmu_ungate_clk(pd, false);
 	clk_bulk_disable(pd->num_clks, pd->clks);
 
@@ -742,14 +851,23 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 
 static int rockchip_pd_regulator_disable(struct rockchip_pm_domain *pd)
 {
-	return IS_ERR_OR_NULL(pd->supply) ? 0 : regulator_disable(pd->supply);
+	if (IS_ERR_OR_NULL(pd->supply))
+		return 0;
+
+	if (pd->pmu->info->track_power_on && !pd->supply_held)
+		return 0;
+
+	/* Even a failed disable may have dropped our reference. */
+	pd->supply_held = false;
+	return regulator_disable(pd->supply);
 }
 
 static int rockchip_pd_regulator_enable(struct rockchip_pm_domain *pd)
 {
 	struct rockchip_pmu *pmu = pd->pmu;
+	int ret;
 
-	if (!pd->info->need_regulator)
+	if (!pd->use_supply || pd->supply_held)
 		return 0;
 
 	if (IS_ERR_OR_NULL(pd->supply)) {
@@ -759,7 +877,11 @@ static int rockchip_pd_regulator_enable(struct rockchip_pm_domain *pd)
 			return PTR_ERR(pd->supply);
 	}
 
-	return regulator_enable(pd->supply);
+	ret = regulator_enable(pd->supply);
+	if (!ret && pmu->info->track_power_on)
+		pd->supply_held = true;
+
+	return ret;
 }
 
 static int rockchip_pd_power_on(struct generic_pm_domain *domain)
@@ -772,8 +894,9 @@ static int rockchip_pd_power_on(struct generic_pm_domain *domain)
 		return dev_err_probe(pd->pmu->dev, ret,
 				     "Failed to enable supply\n");
 
+	/* A late ON or failed rollback still needs the supply until retry. */
 	ret = rockchip_pd_power(pd, true);
-	if (ret)
+	if (ret && !pd->on_pending)
 		rockchip_pd_regulator_disable(pd);
 
 	return ret;
@@ -954,6 +1077,11 @@ static int rockchip_pm_add_one_domain(struct rockchip_pmu *pmu,
 	else
 		pd->genpd.name = kbasename(node->full_name);
 
+	/* A lookup without a local supply can find a sibling domain's rail. */
+	pd->use_supply = pd_info->need_regulator;
+	if (pmu->info->track_power_on && pd->use_supply)
+		pd->use_supply = of_property_present(node, "domain-supply");
+
 	/*
 	 * power domain's needing a regulator should default to off, since
 	 * the regulator state is unknown at probe time. Also the regulator
@@ -967,14 +1095,15 @@ static int rockchip_pm_add_one_domain(struct rockchip_pmu *pmu,
 	 * rockchip_pm_power_off_subtree() switches the whole subtree off,
 	 * children first, once it is complete.
 	 */
-	pd->off_at_probe = pd->info->need_regulator ||
-			   (parent && parent->off_at_probe);
+	pd->off_at_probe = pd->use_supply || (parent && parent->off_at_probe);
 
 	pd->genpd.power_off = rockchip_pd_power_off;
 	pd->genpd.power_on = rockchip_pd_power_on;
 	pd->genpd.attach_dev = rockchip_pd_attach_dev;
 	pd->genpd.detach_dev = rockchip_pd_detach_dev;
-	pd->genpd.flags = GENPD_FLAG_PM_CLK | GENPD_FLAG_NO_STAY_ON;
+	pd->genpd.flags = GENPD_FLAG_PM_CLK;
+	if (!pd_info->keepon_startup)
+		pd->genpd.flags |= GENPD_FLAG_NO_STAY_ON;
 	if (pd_info->active_wakeup)
 		pd->genpd.flags |= GENPD_FLAG_ACTIVE_WAKEUP;
 
@@ -1108,6 +1237,9 @@ static int rockchip_pm_power_off_subtree(struct rockchip_pmu *pmu,
 		return 0;
 
 	ret = rockchip_pd_power(pd, false);
+	if (pmu->info->track_power_on && !pd->on_pending)
+		pd->off_at_probe = false;
+
 	if (ret)
 		dev_warn(pmu->dev, "failed to switch off %s at probe: %d\n",
 			 pd->genpd.name, ret);
@@ -1183,6 +1315,13 @@ static int rockchip_pm_domain_probe(struct platform_device *pdev)
 
 	pmu->info = pmu_info;
 
+	if (pmu_info->fw_status_offset) {
+		pmu->grf = syscon_regmap_lookup_by_phandle(np, "rockchip,grf");
+		if (IS_ERR(pmu->grf))
+			return dev_err_probe(dev, PTR_ERR(pmu->grf),
+					     "failed to get system GRF\n");
+	}
+
 	pmu->genpd_data.domains = pmu->domains;
 	pmu->genpd_data.num_domains = pmu_info->num_domains;
 
@@ -1425,6 +1564,22 @@ static const struct rockchip_domain_info rk3568_pm_domains[] = {
 	[RK3568_PD_PIPE]	= DOMAIN_RK3568("pipe", BIT(8), BIT(11), true, false),
 };
 
+static const struct rockchip_domain_info rk3572_pm_domains[] = {
+	[RK3572_PD_NVM1]	= DOMAIN_RK3572("nvm1",      0x0, BIT(4),  0,      BIT(3),  0x0, BIT(6),  0),
+	[RK3572_PD_DSMC]	= DOMAIN_RK3572("dsmc",      0x0, BIT(5),  BIT(5), 0,       0x0, BIT(7),  0),
+	[RK3572_PD_AUDIO]	= DOMAIN_RK3572("audio",     0x0, BIT(6),  0,      BIT(4),  0x0, BIT(8),  0),
+	[RK3572_PD_PHP]		= DOMAIN_RK3572("php",       0x0, BIT(7),  0,      BIT(5),  0x0, BIT(9),  BIT(28)),
+	[RK3572_PD_VDEC]	= DOMAIN_RK3572("vdec",      0x0, BIT(8),  0,      BIT(6),  0x0, BIT(10), 0),
+	[RK3572_PD_IMG]		= DOMAIN_RK3572_P("img",     0x0, BIT(9),  0,      BIT(7),  0x0, BIT(11), 0),
+	[RK3572_PD_VI]		= DOMAIN_RK3572("vi",        0x0, BIT(10), 0,      BIT(8),  0x0, BIT(12), 0),
+	[RK3572_PD_VENC]	= DOMAIN_RK3572("venc",      0x0, BIT(11), 0,      BIT(9),  0x0, BIT(13), 0),
+	[RK3572_PD_VOP]		= DOMAIN_RK3572_P("vop",     0x0, BIT(12), 0,      BIT(10), 0x0, BIT(14), BIT(23)),
+	[RK3572_PD_VOP_PRE]	= DOMAIN_RK3572_P("vop_pre", 0x0, BIT(13), 0,      BIT(11), 0x0, 0,       0),
+	[RK3572_PD_VO]		= DOMAIN_RK3572_P("vo",      0x0, BIT(14), 0,      BIT(12), 0x0, BIT(15), 0),
+	[RK3572_PD_NVM0]	= DOMAIN_RK3572("nvm0",      0x0, BIT(15), 0,      BIT(13), 0x4, BIT(0),  0),
+	[RK3572_PD_GPU]		= DOMAIN_RK3572_R("gpu",     0x4, BIT(2),  0,      BIT(15), 0x4, BIT(3),  BIT(29)),
+};
+
 static const struct rockchip_domain_info rk3576_pm_domains[] = {
 	[RK3576_PD_NPU]		= DOMAIN_RK3576_R("npu",  0x0, BIT(0),  BIT(0), 0,       0x0, 0,       0,       0,       0,    false),
 	[RK3576_PD_NVM]		= DOMAIN_RK3576("nvm",    0x0, BIT(6),  0,      BIT(6),  0x4, BIT(2),  BIT(18), BIT(2),  0,    false),
@@ -1648,6 +1803,25 @@ static const struct rockchip_pmu_info rk3568_pmu = {
 	.domain_info = rk3568_pm_domains,
 };
 
+static const struct rockchip_pmu_info rk3572_pmu = {
+	.pwr_offset = 0x210,
+	.status_offset = 0x230,
+	.chain_status_offset = 0x250,
+	.chain_status_inverted = true,
+	.mem_status_offset = 0x260,
+	.mem_pwr_offset = 0x300,
+	.req_offset = 0x110,
+	.idle_offset = 0x130,
+	.ack_offset = 0x120,
+	.repair_status_offset = 0x570,
+	.clk_ungate_offset = 0x150,
+	.fw_status_offset = 0x140,
+	.track_power_on = true,
+
+	.num_domains = ARRAY_SIZE(rk3572_pm_domains),
+	.domain_info = rk3572_pm_domains,
+};
+
 static const struct rockchip_pmu_info rk3576_pmu = {
 	.pwr_offset = 0x210,
 	.status_offset = 0x230,
@@ -1759,6 +1933,10 @@ static const struct of_device_id rockchip_pm_domain_dt_match[] = {
 		.compatible = "rockchip,rk3568-power-controller",
 		.data = (void *)&rk3568_pmu,
 	},
+	{
+		.compatible = "rockchip,rk3572-power-controller",
+		.data = (void *)&rk3572_pmu,
+	},
 	{
 		.compatible = "rockchip,rk3576-power-controller",
 		.data = (void *)&rk3576_pmu,

-- 
2.53.0

