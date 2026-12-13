From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:03:00 +0530
Subject: [PATCH 4/4] iio: adc: mt6359-auxadc: Disconnect the VIN pull-up on
 errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-auxadc-fixes-v1-4-36cddec191d3@yahoo.com>
References: <20261213-aries-auxadc-fixes-v1-0-36cddec191d3@yahoo.com>
In-Reply-To: <20261213-aries-auxadc-fixes-v1-0-36cddec191d3@yahoo.com>
To: Jonathan Cameron <jic23@kernel.org>, 
 David Lechner <dlechner@baylibre.com>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 Andy Shevchenko <andy@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 =?utf-8?q?N=C3=ADcolas_F=2E_R=2E_A=2E_Prado?= <nfraprado@collabora.com>
Cc: linux-iio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>, 
 Jonathan Cameron <jic23@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150777; l=1473;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=uc1r29oMJa7S6pvEygI9rD+cGD4RcE4td4eXWAnsLro=;
 b=/+c1XRev05YafpQC5snMS5nO2zh5IyLaZoJVLkuxD0GwfqPobCKZv4axN+sczsrMVf/DV4MZd
 06SJ8diNz2pDm+GE8jFytPZ9RKyyIxPd48C1NAwXUVQ/apt341L8owT
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a VIN conversion fails, the pull-up stays connected to the input,
loading what is connected to it. Disconnect it in all cases.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/iio/adc/mt6359-auxadc.c | 17 ++++++++---------
 1 file changed, 8 insertions(+), 9 deletions(-)

diff --git a/drivers/iio/adc/mt6359-auxadc.c b/drivers/iio/adc/mt6359-auxadc.c
index ed78cde4d087..c83ca68d37b1 100644
--- a/drivers/iio/adc/mt6359-auxadc.c
+++ b/drivers/iio/adc/mt6359-auxadc.c
@@ -736,20 +736,19 @@ static int mt6359_auxadc_read_adc(struct mt6359_auxadc *adc_dev,
 		adc_dev->timed_out = true;
 	}
 
-	/* If any sampling error occurred, the retrieved value is invalid */
-	if (ret)
-		return ret;
-
-	/* ...and deactivate the ADC GPIO if previously done */
+	/* Disconnect the pull-up even if the ADC did not complete. */
 	if (desc->ext_sel_idx >= 0) {
 		ext_sel = FIELD_PREP(MT6363_EXT_PURES_MASK, MT6363_PULLUP_RES_OPEN);
 
-		ret = regmap_update_bits(regmap, cinfo->regs[desc->ext_sel_idx],
-					 MT6363_EXT_PURES_MASK, ext_sel);
-		if (ret)
-			return ret;
+		adc_stop_err = regmap_update_bits(regmap, cinfo->regs[desc->ext_sel_idx],
+						  MT6363_EXT_PURES_MASK, ext_sel);
+		if (adc_stop_err)
+			return ret ?: adc_stop_err;
 	}
 
+	if (ret)
+		return ret;
+
 	/* Everything went fine, give back the ADC reading */
 	*out = val & GENMASK(chan->scan_type.realbits - 1, 0);
 	return 0;

-- 
2.56.1

