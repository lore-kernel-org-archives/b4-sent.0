From: Karp Arabachyan <karpacho8@gmail.com>
Date: Wed, 16 Dec 2026 20:06:03 +0300
Subject: [PATCH] pmdomain: mediatek: Release a partly set bus protection on
 failure
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261216-mtk-pm-bus-prot-undo-v1-1-fba03880589d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBA0auUWTvQDJJSryIu0mbUaWkSMokIp
 Xc36vIt/t9BOQsrXLodMr9EJYYGc+pgfrrwYBTfDNSTNWQsbmXFtOFUFVOOBWvwEckPNNrz4Bw
 TtDRlvsv7t73e/tY6LTyX7wuO4wM4Su7MeAAAAA==
X-Change-ID: 20261216-mtk-pm-bus-prot-undo-2d729647aae2
To: Ulf Hansson <ulfh@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797440763; l=5485;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=btQ4G0Au/S1H2HLfj9I4gPlEr3I5RZIMrmbnRGqe7kQ=;
 b=HXlvFKoG2EX+PhM9wea1rqWtxyJWAzM54RY9Zriq5he9fPPJBjpt4Gj4ISVoH3V7qGCt6Age+
 FxfGK7LuM0EA5I5rsEKXZzHS5T4RBu4RRY9Mh5yb2FMGia7UNDjD8UJ
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A domain's power-off sets its bus protection step by step and waits for
each step to be acknowledged. When an acknowledge does not come,
scpsys_bus_protect_enable() returns the error and leaves set what it
has set so far, the failed step included. The power-off fails and genpd
keeps the domain on, but with its bus closed; since genpd counts the
domain as on, no power-on comes to release it, and its devices stall
at their next bus access.

Release the failed step and the ones set before it, in reverse order,
and log it. The release is not waited for: if it is not acknowledged
either, there is nothing more to undo.

Fixes: 916d6d71ba56 ("soc: mediatek: pm-domains: Add bus protection protocol")
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
Found on a Samsung Galaxy A13 (SM-A137F, MT6768), with MT6768 power
domain data from my port, which is not upstream: one step of the camera
domain's bus protection was never acknowledged, the domain stayed on
with its bus closed, and the camera's DMA stalled at its first request.

Rebased onto next-20261214, builds without new warnings with W=1
(arm64), passes checkpatch --strict.

How this patch was made: the fix comes from my port of Linux to this
phone, whose code Claude (an AI coding assistant by Anthropic) and I
write together. I decided what to fix and how, and tested the fix on
the phone. The version posted here is Claude's work: Claude brought it
to upstream standards, rebased it onto linux-next, found the commit
that introduced the stepwise bus protection and wrote this message. I
have read the code and I am responsible for it.
---
 drivers/pmdomain/mediatek/mtk-pm-domains.c | 61 ++++++++++++++++++++++++------
 1 file changed, 49 insertions(+), 12 deletions(-)

diff --git a/drivers/pmdomain/mediatek/mtk-pm-domains.c b/drivers/pmdomain/mediatek/mtk-pm-domains.c
index 6ec77ed0d..6d448dcaf 100644
--- a/drivers/pmdomain/mediatek/mtk-pm-domains.c
+++ b/drivers/pmdomain/mediatek/mtk-pm-domains.c
@@ -214,6 +214,23 @@ static struct regmap *scpsys_bus_protect_get_sta_regmap(struct scpsys_domain *pd
 	return scpsys->bus_prot[block_idx];
 }
 
+static void scpsys_bus_protect_write(struct regmap *regmap,
+				     const struct scpsys_bus_prot_data *bpd,
+				     bool set)
+{
+	u32 mask = bpd->bus_prot_set_clr_mask;
+
+	if (bpd->flags & BUS_PROT_REG_UPDATE) {
+		if (set)
+			regmap_set_bits(regmap, bpd->bus_prot_set, mask);
+		else
+			regmap_clear_bits(regmap, bpd->bus_prot_clr, mask);
+	} else {
+		regmap_write(regmap, set ? bpd->bus_prot_set : bpd->bus_prot_clr,
+			     mask);
+	}
+}
+
 static int scpsys_bus_protect_clear(struct scpsys_domain *pd,
 				    const struct scpsys_bus_prot_data *bpd)
 {
@@ -225,10 +242,7 @@ static int scpsys_bus_protect_clear(struct scpsys_domain *pd,
 
 	expected_ack = (bpd->bus_prot_sta_block == BUS_PROT_BLOCK_INFRA_NAO ? sta_mask : 0);
 
-	if (bpd->flags & BUS_PROT_REG_UPDATE)
-		regmap_clear_bits(regmap, bpd->bus_prot_clr, bpd->bus_prot_set_clr_mask);
-	else
-		regmap_write(regmap, bpd->bus_prot_clr, bpd->bus_prot_set_clr_mask);
+	scpsys_bus_protect_write(regmap, bpd, false);
 
 	if (bpd->flags & BUS_PROT_IGNORE_CLR_ACK)
 		return 0;
@@ -246,10 +260,7 @@ static int scpsys_bus_protect_set(struct scpsys_domain *pd,
 	u32 sta_mask = bpd->bus_prot_sta_mask;
 	u32 val;
 
-	if (bpd->flags & BUS_PROT_REG_UPDATE)
-		regmap_set_bits(regmap, bpd->bus_prot_set, bpd->bus_prot_set_clr_mask);
-	else
-		regmap_write(regmap, bpd->bus_prot_set, bpd->bus_prot_set_clr_mask);
+	scpsys_bus_protect_write(regmap, bpd, true);
 
 	return regmap_read_poll_timeout(sta_regmap, bpd->bus_prot_sta,
 					val, (val & sta_mask) == sta_mask,
@@ -258,9 +269,11 @@ static int scpsys_bus_protect_set(struct scpsys_domain *pd,
 
 static int scpsys_bus_protect_enable(struct scpsys_domain *pd, u8 flags)
 {
-	for (int i = 0; i < SPM_MAX_BUS_PROT_DATA; i++) {
-		const struct scpsys_bus_prot_data *bpd = &pd->data->bp_cfg[i];
-		int ret;
+	const struct scpsys_bus_prot_data *bpd;
+	int i, ret;
+
+	for (i = 0; i < SPM_MAX_BUS_PROT_DATA; i++) {
+		bpd = &pd->data->bp_cfg[i];
 
 		if (!bpd->bus_prot_set_clr_mask)
 			break;
@@ -274,10 +287,34 @@ static int scpsys_bus_protect_enable(struct scpsys_domain *pd, u8 flags)
 		else
 			ret = scpsys_bus_protect_set(pd, bpd);
 		if (ret)
-			return ret;
+			goto err_release;
 	}
 
 	return 0;
+
+err_release:
+	/*
+	 * A domain whose power-off fails stays on for genpd, so it must stay
+	 * usable: release the step that was not acknowledged and the ones
+	 * set before it, in reverse order. The release is not waited for:
+	 * if it is not acknowledged either, there is nothing more to undo.
+	 */
+	dev_err_ratelimited(pd->scpsys->dev,
+			    "%s: bus protection step %d not acknowledged (%d), released\n",
+			    pd->genpd.name, i, ret);
+
+	for (; i >= 0; i--) {
+		bpd = &pd->data->bp_cfg[i];
+
+		if ((bpd->flags & BUS_PROT_IGNORE_SUBCLK) !=
+		    (flags & BUS_PROT_IGNORE_SUBCLK))
+			continue;
+
+		scpsys_bus_protect_write(scpsys_bus_protect_get_regmap(pd, bpd), bpd,
+					 bpd->flags & BUS_PROT_INVERTED);
+	}
+
+	return ret;
 }
 
 static int scpsys_bus_protect_disable(struct scpsys_domain *pd, u8 flags)

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261216-mtk-pm-bus-prot-undo-2d729647aae2

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

