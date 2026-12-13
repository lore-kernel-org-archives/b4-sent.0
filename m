From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:45 +0530
Subject: [PATCH 3/6] pmdomain: mediatek: Undo the bus protection of a
 failed power off
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-pmdomain-v1-3-325880e0685d@yahoo.com>
References: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
In-Reply-To: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-pm@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150822; l=4313;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=PSlxfrskfLNu/IGUEY/0QMLPe2Fwk1GPhEgGwtw9sZM=;
 b=FWvRm1MQP/P4g6m01+0fWu4A3L8AM4u1ohJVfpXKgKZyuSdLA8DXg8wJJ92GuVsVPVWegozIk
 iHAuFeHIfwKBF5wyfEtowoIic8BFlzR2h9PqU0xf8zBxwxSV75QNNLw
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When enabling one of the bus protection steps of a domain times out
during power off, scpsys_power_off_internal() returns the error and
genpd keeps the domain on, but the bus protection steps that were already
enabled stay so. The domain is then on, but with part of its bus
isolated from the rest of the system.

That happens on MT6983 when the VDE1 video decoder domain is powered off
while its SMI arbiter can't acknowledge the protection request:

  vdec1: bus protection 0x100000 at 0xc1c failed: -110 (rollback 0)

Disable the protection steps already enabled when a later one fails,
in reverse order, so the domain stays usable.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/pmdomain/mediatek/mtk-pm-domains.c | 27 +++++++++++++++++++--------
 1 file changed, 19 insertions(+), 8 deletions(-)

diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.c b/drivers/pmdomain/mediatek/mtk-pm-domains.c
index 29759aee5107..ae2119949e1d 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.c
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.c
@@ -271,7 +271,9 @@ static int scpsys_bus_protect_set(struct scpsys_domain *pd,
 					MTK_POLL_DELAY_US, MTK_POLL_TIMEOUT);
 }
 
-static int scpsys_bus_protect_enable(struct scpsys_domain *pd, u8 flags)
+static int scpsys_bus_protect_disable(struct scpsys_domain *pd, u8 flags, int last);
+
+static int scpsys_bus_protect_enable(struct scpsys_domain *pd, u8 flags, bool rollback)
 {
 	for (int i = 0; i < SPM_MAX_BUS_PROT_DATA; i++) {
 		const struct scpsys_bus_prot_data *bpd = &pd->data->bp_cfg[i];
@@ -288,6 +290,14 @@ static int scpsys_bus_protect_enable(struct scpsys_domain *pd, u8 flags)
 			ret = scpsys_bus_protect_clear(pd, bpd);
 		else
 			ret = scpsys_bus_protect_set(pd, bpd);
+		if (ret && rollback) {
+			int undo = scpsys_bus_protect_disable(pd, flags, i);
+
+			dev_warn_ratelimited(pd->scpsys->dev,
+					     "%s: bus protection %#x at %#x failed: %d (rollback %d)\n",
+					     pd->genpd.name, bpd->bus_prot_set_clr_mask,
+					     bpd->bus_prot_sta, ret, undo);
+		}
 		if (ret)
 			return ret;
 	}
@@ -295,9 +305,9 @@ static int scpsys_bus_protect_enable(struct scpsys_domain *pd, u8 flags)
 	return 0;
 }
 
-static int scpsys_bus_protect_disable(struct scpsys_domain *pd, u8 flags)
+static int scpsys_bus_protect_disable(struct scpsys_domain *pd, u8 flags, int last)
 {
-	for (int i = SPM_MAX_BUS_PROT_DATA - 1; i >= 0; i--) {
+	for (int i = last; i >= 0; i--) {
 		const struct scpsys_bus_prot_data *bpd = &pd->data->bp_cfg[i];
 		int ret;
 
@@ -743,7 +753,7 @@ static int scpsys_power_on(struct generic_pm_domain *genpd)
 	 * into two parts, one is set before subsys clocks enabled, and another
 	 * need to enable after subsys clocks enable.
 	 */
-	ret = scpsys_bus_protect_disable(pd, BUS_PROT_IGNORE_SUBCLK);
+	ret = scpsys_bus_protect_disable(pd, BUS_PROT_IGNORE_SUBCLK, SPM_MAX_BUS_PROT_DATA - 1);
 	if (ret < 0)
 		goto err_pwr_ack;
 
@@ -766,7 +776,7 @@ static int scpsys_power_on(struct generic_pm_domain *genpd)
 			goto err_disable_subsys_clks;
 	}
 
-	ret = scpsys_bus_protect_disable(pd, 0);
+	ret = scpsys_bus_protect_disable(pd, 0, SPM_MAX_BUS_PROT_DATA - 1);
 	if (ret < 0)
 		goto err_disable_sram;
 
@@ -780,7 +790,7 @@ static int scpsys_power_on(struct generic_pm_domain *genpd)
 	return 0;
 
 err_enable_bus_protect:
-	scpsys_bus_protect_enable(pd, 0);
+	scpsys_bus_protect_enable(pd, 0, false);
 err_disable_sram:
 	if (!MTK_SCPD_CAPS(pd, MTK_SCPD_SIMPLE_PWRSEQ) &&
 	    !MTK_SCPD_CAPS(pd, MTK_SCPD_MODEM_SECURE_PWRSEQ))
@@ -801,7 +811,8 @@ static int scpsys_power_off_internal(struct scpsys_domain *pd)
 	struct scpsys *scpsys = pd->scpsys;
 	int ret;
 
-	ret = scpsys_bus_protect_enable(pd, 0);
+	/* genpd leaves an unsuccessful power-off domain on. Restore its bus. */
+	ret = scpsys_bus_protect_enable(pd, 0, true);
 	if (ret < 0)
 		return ret;
 
@@ -821,7 +832,7 @@ static int scpsys_power_off_internal(struct scpsys_domain *pd)
 
 	clk_bulk_disable_unprepare(pd->num_subsys_clks, pd->subsys_clks);
 
-	ret = scpsys_bus_protect_enable(pd, BUS_PROT_IGNORE_SUBCLK);
+	ret = scpsys_bus_protect_enable(pd, BUS_PROT_IGNORE_SUBCLK, false);
 	if (ret < 0)
 		return ret;
 

-- 
2.56.1

