From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:47 +0530
Subject: [PATCH v2 5/5] iio: adc: mt6359-auxadc: Disconnect the VIN pull-up
 on errors
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-auxadc-fixes-v2-5-ff69f02bb14d@yahoo.com>
References: <20261213-aries-auxadc-fixes-v2-0-ff69f02bb14d@yahoo.com>
In-Reply-To: <20261213-aries-auxadc-fixes-v2-0-ff69f02bb14d@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180642; l=1917;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=dYCxW2dUYzXurb9Iwuq4NNGpfcnHnTTqpPwsciBlej4=;
 b=li/yDxpBgQ6FLGsaaj/DO/RD2LqNL9CgkgzSlFEniUMn9zU92i/xrnznu4alD0reZOwVgAgjY
 Fg7EuVz/bIBDDV7HUM8TWxVBhWiP8lquSEWyzpznWrLTPFcWIe5WYvl
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When a VIN conversion fails, the pull-up stays connected to the input,
loading what is connected to it. Disconnect it in all cases.

Fixes: d6f49313272b ("iio: adc: mt6359: Add support for MediaTek MT6363 PMIC AUXADC")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/iio/adc/mt6359-auxadc.c | 19 +++++++++----------
 1 file changed, 9 insertions(+), 10 deletions(-)

diff --git a/drivers/iio/adc/mt6359-auxadc.c b/drivers/iio/adc/mt6359-auxadc.c
index a0f02a1acf8e..2a86b91121bd 100644
--- a/drivers/iio/adc/mt6359-auxadc.c
+++ b/drivers/iio/adc/mt6359-auxadc.c
@@ -702,7 +702,7 @@ static int mt6359_auxadc_read_adc(struct mt6359_auxadc *adc_dev,
 	const struct mtk_pmic_auxadc_info *cinfo = adc_dev->chip_info;
 	const struct mtk_pmic_auxadc_chan *desc = &cinfo->desc[chan->scan_index];
 	struct regmap *regmap = adc_dev->regmap;
-	int ret, adc_stop_err;
+	int ret, adc_stop_err, pullup_err = 0;
 	u8 ext_sel;
 	u32 val;
 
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
+		pullup_err = regmap_update_bits(regmap, cinfo->regs[desc->ext_sel_idx],
+						MT6363_EXT_PURES_MASK, ext_sel);
 	}
 
+	if (ret)
+		return ret;
+	if (pullup_err)
+		return pullup_err;
+
 	/* Everything went fine, give back the ADC reading */
 	*out = val & GENMASK(chan->scan_type.realbits - 1, 0);
 	return 0;

-- 
2.56.1

