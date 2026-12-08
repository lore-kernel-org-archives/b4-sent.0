From: Cunhao Lu <1579567540@qq.com>
Date: Tue, 08 Dec 2026 18:47:03 +0800
Subject: [PATCH v6 7/7] pmdomain: rockchip: Add RK3572 power domains
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-add-board-ok3572-c-pmdomain-v6-7-600a5260268d@qq.com>
References: <20261208-add-board-ok3572-c-pmdomain-v6-0-600a5260268d@qq.com>
In-Reply-To: <20261208-add-board-ok3572-c-pmdomain-v6-0-600a5260268d@qq.com>
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Elaine Zhang <zhangqing@rock-chips.com>, Ulf Hansson <ulfh@kernel.org>, 
 Lina Iyer <lina.iyer@linaro.org>, Kevin Hilman <khilman@baylibre.com>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-rockchip@lists.infradead.org, linux-kernel@vger.kernel.org, 
 linux-pm@vger.kernel.org, Cunhao Lu <1579567540@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796726818; l=15077;
 i=1579567540@qq.com; s=20261015; h=from:subject:message-id;
 bh=/Yr/vpQrA+WtJRhbWjfZ63TTjwHer7LOjihn5TqFgfE=;
 b=QAXizLdCD7askgBnXgU7VQ0pikN0BzdF7ZI0AYFfm/e2/TuNw088sR05qLzm2hVubW7aCJuby
 XNWaqW+ZH8aDEEH9vjtP91083ghILa+RWnB0OQZHVaqG1aMjpsZ/5a8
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

Signed-off-by: Cunhao Lu <1579567540@qq.com>
---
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

Q: Can a failed power-off leave the NIU idle or miss an OFF notification?

A: Yes. In the baseline, the NIU can stay idle if power-off fails after
   idle entry and genpd skips power-on on resume. A retry can overwrite
   saved QoS while the domain still reports ON or miss the firmware
   notification if OFF completes after the timeout. This patch leaves
   these shutdown recovery gaps unresolved.

Link: https://sashiko.dev/#/patchset/20261023-add-board-ok3572-c-pmdomain-v2-0-79ddd42e92c1@qq.com?part=2

Q: Can an interrupted memory reset leave memory forced off?

A: Yes. In the baseline, a timeout waiting for memory to power off can
   leave force-off asserted. If memory powers off later, a retry can
   skip the reset and leave force-off asserted. The shared reset path
   has the same trigger and consequences, so this patch leaves the
   issue unresolved.

Link: https://sashiko.dev/#/patchset/20261023-add-board-ok3572-c-pmdomain-v2-0-79ddd42e92c1@qq.com?part=2

Q: Can failed rollback leave hardware ON while genpd records OFF?

A: Yes. In the baseline, an idle-exit error followed by failed rollback
   can leave hardware ON while runtime genpd records the domain as OFF
   and may try to power down its parent. A shift-ready timeout on VOP,
   PHP or GPU can now also trigger rollback. The driver retries rollback
   on the next transition. This patch leaves persistent rollback
   failures unresolved.

Link: https://sashiko.dev/#/patchset/20261026-add-board-ok3572-c-pmdomain-v3-0-70d614d3d921@qq.com?part=2
---
 drivers/pmdomain/rockchip/pm-domains.c | 156 +++++++++++++++++++++++++++++++--
 1 file changed, 149 insertions(+), 7 deletions(-)

diff --git a/drivers/pmdomain/rockchip/pm-domains.c b/drivers/pmdomain/rockchip/pm-domains.c
index c308fa32aca0..72a3687fb2de 100644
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
@@ -108,10 +113,13 @@ struct rockchip_pm_domain {
 	struct device_node *node;
 	struct regulator *supply;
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
@@ -267,6 +275,36 @@ struct rockchip_pmu {
 #define DOMAIN_RK3568(name, pwr, req, wakeup, regulator)		\
 	DOMAIN_M_R(name, pwr, pwr, req, req, req, wakeup, regulator)
 
+#define RK3572_DOMAIN(_name, p_offset, pwr, status, repair, r_offset, req, fw) \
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
+	.fw_mask = (fw),
+
+#define DOMAIN_RK3572(name, p_offset, pwr, status, repair, r_offset, req, fw) \
+{							\
+	RK3572_DOMAIN(name, p_offset, pwr, status, repair, r_offset, req, fw)	\
+}
+
+#define DOMAIN_RK3572_P(name, p_offset, pwr, status, repair, r_offset, req, fw) \
+{							\
+	RK3572_DOMAIN(name, p_offset, pwr, status, repair, r_offset, req, fw)	\
+	.keepon_startup = true,				\
+}
+
 #define DOMAIN_RK3576(name, p_offset, pwr, status, r_status, r_offset, req, idle, g_mask, delay, wakeup)	\
 	DOMAIN_M_O_R_G(name, p_offset, pwr, status, 0, r_status, r_status, r_offset, req, idle, idle, g_mask, delay, wakeup, false)
 
@@ -668,7 +706,7 @@ static int rockchip_do_pmu_set_power_domain(struct rockchip_pm_domain *pd,
  * The caller holds the PMU lock and transition resources. Use the low-level
  * power-off path to avoid overwriting the saved QoS state.
  */
-static void rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
+static int rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
 {
 	int ret;
 
@@ -677,7 +715,7 @@ static void rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
 		dev_err(pd->pmu->dev,
 			"failed to idle domain '%s' on rollback: %d\n",
 			pd->genpd.name, ret);
-		return;
+		return ret;
 	}
 
 	ret = rockchip_do_pmu_set_power_domain(pd, false);
@@ -685,6 +723,22 @@ static void rockchip_pd_power_on_rollback(struct rockchip_pm_domain *pd)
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
@@ -694,7 +748,12 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 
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
@@ -705,6 +764,19 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 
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
 
@@ -714,6 +786,10 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
 			goto out;
 	}
 
+	/* An ON status alone does not establish readiness. */
+	if (power_on && pmu->info->track_power_on)
+		WRITE_ONCE(pd->on_pending, true);
+
 	ret = rockchip_do_pmu_set_power_domain(pd, power_on);
 	if (ret < 0)
 		goto out;
@@ -721,9 +797,14 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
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
@@ -733,6 +814,19 @@ static int rockchip_pd_power(struct rockchip_pm_domain *pd, bool power_on)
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
 	rockchip_pmu_ungate_clk(pd, false);
 	clk_bulk_disable(pd->num_clks, pd->clks);
@@ -972,7 +1066,9 @@ static int rockchip_pm_add_one_domain(struct rockchip_pmu *pmu,
 	pd->genpd.power_on = rockchip_pd_power_on;
 	pd->genpd.attach_dev = rockchip_pd_attach_dev;
 	pd->genpd.detach_dev = rockchip_pd_detach_dev;
-	pd->genpd.flags = GENPD_FLAG_PM_CLK | GENPD_FLAG_NO_STAY_ON;
+	pd->genpd.flags = GENPD_FLAG_PM_CLK;
+	if (!pd_info->keepon_startup)
+		pd->genpd.flags |= GENPD_FLAG_NO_STAY_ON;
 	if (pd_info->active_wakeup)
 		pd->genpd.flags |= GENPD_FLAG_ACTIVE_WAKEUP;
 
@@ -1160,6 +1256,13 @@ static int rockchip_pm_domain_probe(struct platform_device *pdev)
 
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
 
@@ -1413,6 +1516,22 @@ static const struct rockchip_domain_info rk3568_pm_domains[] = {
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
+	[RK3572_PD_GPU]		= DOMAIN_RK3572("gpu",       0x4, BIT(2),  0,      BIT(15), 0x4, BIT(3),  BIT(29)),
+};
+
 static const struct rockchip_domain_info rk3576_pm_domains[] = {
 	[RK3576_PD_NPU]		= DOMAIN_RK3576_R("npu",  0x0, BIT(0),  BIT(0), 0,       0x0, 0,       0,       0,       0,    false),
 	[RK3576_PD_NVM]		= DOMAIN_RK3576("nvm",    0x0, BIT(6),  0,      BIT(6),  0x4, BIT(2),  BIT(18), BIT(2),  0,    false),
@@ -1636,6 +1755,25 @@ static const struct rockchip_pmu_info rk3568_pmu = {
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
@@ -1747,6 +1885,10 @@ static const struct of_device_id rockchip_pm_domain_dt_match[] = {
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
2.34.1

