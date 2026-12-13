From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:02:58 +0530
Subject: [PATCH 2/4] iio: adc: mt6359-auxadc: Fix the MT6363 and MT6373 VIN
 result register
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-auxadc-fixes-v1-2-36cddec191d3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150777; l=3367;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=Y2caGHsNtrv1gJnbPF49M838kDMbQAo2xW3aNG6xFhw=;
 b=YMmMMtoXKD40Z86RzqKyhm5TqMWwNTuSDQPJP7705+69pSoXTbgqjuctB5GGPZ4kHlk+SsdeG
 0ldaYnpS3IvARWsl4eArtDGEzBg12vaZPdQmHXKOI+mEF60IptnWsxi
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The result of the VIN channels is in ADC12, at 0x10d2, that is 37
registers past ADC0, not 45.

Fixes: d6f49313272b ("iio: adc: mt6359: Add support for MediaTek MT6363 PMIC AUXADC")
Fixes: 1a4deda6c68f ("iio: adc: mt6359: Add support for MediaTek MT6373 PMIC AUXADC")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/iio/adc/mt6359-auxadc.c | 25 +++++++++++++------------
 1 file changed, 13 insertions(+), 12 deletions(-)

diff --git a/drivers/iio/adc/mt6359-auxadc.c b/drivers/iio/adc/mt6359-auxadc.c
index 8fc7ba4d76b6..f9286038dc6f 100644
--- a/drivers/iio/adc/mt6359-auxadc.c
+++ b/drivers/iio/adc/mt6359-auxadc.c
@@ -48,6 +48,7 @@
 
 #define MT6363_EXT_CHAN_MASK		GENMASK(2, 0)
 #define MT6363_EXT_PURES_MASK		GENMASK(4, 3)
+#define MT6363_VIN_ADC_OFFSET		37	/* ADC12 low byte at 0x10d2 */
   #define MT6363_PULLUP_RES_100K	0
   #define MT6363_PULLUP_RES_30K		1
   #define MT6363_PULLUP_RES_OPEN	3
@@ -360,13 +361,13 @@ static const struct iio_chan_spec mt6363_auxadc_channels[] = {
 	MTK_PMIC_IIO_CHAN(MT6363, vgpu_temp, VGPU_TEMP, 40, 12, IIO_VOLTAGE),
 
 	/* For VIN, ADC12 holds the result depending on which GPIO was activated */
-	MTK_PMIC_IIO_CHAN(MT6363, in1_v, VIN1, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in2_v, VIN2, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in3_v, VIN3, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in4_v, VIN4, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in5_v, VIN5, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in6_v, VIN6, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in7_v, VIN7, 45, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in1_v, VIN1, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in2_v, VIN2, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in3_v, VIN3, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in4_v, VIN4, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in5_v, VIN5, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in6_v, VIN6, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in7_v, VIN7, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
 };
 
 static const struct mtk_pmic_auxadc_chan mt6363_auxadc_ch_desc[] = {
@@ -420,11 +421,11 @@ static const struct iio_chan_spec mt6373_auxadc_channels[] = {
 	MTK_PMIC_IIO_CHAN(MT6363, vgpu_temp, VGPU_TEMP, 40, 12, IIO_TEMP),
 
 	/* For VIN, ADC12 holds the result depending on which GPIO was activated */
-	MTK_PMIC_IIO_CHAN(MT6363, in1_v, VIN1, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in2_v, VIN2, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in3_v, VIN3, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in4_v, VIN4, 45, 15, IIO_VOLTAGE),
-	MTK_PMIC_IIO_CHAN(MT6363, in5_v, VIN5, 45, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in1_v, VIN1, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in2_v, VIN2, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in3_v, VIN3, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in4_v, VIN4, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
+	MTK_PMIC_IIO_CHAN(MT6363, in5_v, VIN5, MT6363_VIN_ADC_OFFSET, 15, IIO_VOLTAGE),
 };
 
 static const struct mtk_pmic_auxadc_chan mt6373_auxadc_ch_desc[] = {

-- 
2.56.1

