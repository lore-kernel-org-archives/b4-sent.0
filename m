From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 22:20:43 +0530
Subject: [PATCH v2 1/5] iio: adc: mt6359-auxadc: Reject channels without a
 descriptor
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-auxadc-fixes-v2-1-ff69f02bb14d@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797180642; l=1299;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=UD4e7detmPNyp63zzJAEIJ2Th+FegpTdCvFLtqr2VgY=;
 b=NDtCKtQlufHWlaQ3/sRFPGfWh1HS0nmXQunY3XnrO3NNpt02VTIA3lAR85PIA4BWSiIRBiWu9
 ppn6b+Lr3wvBVQCjncm65CfxM80RhCLGJB64JilB0MiNBbuttCGnfGe
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The MT6357 channel table has a dcxo_v channel, but the descriptor table
has no VDCXO entry; the MT6357 has no such ADC channel. The zeroed
descriptor makes a raw read write the request bit to register index 0,
which resets the AUXADC, and a scale read divide by zero.

The channel numbers are the DT ABI, so the channel can't be removed from
the table. Reject reads of channels without a descriptor instead.

Fixes: 3587914bf61d ("iio: adc: Add support for MediaTek MT6357/8/9 Auxiliary ADC")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/iio/adc/mt6359-auxadc.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/iio/adc/mt6359-auxadc.c b/drivers/iio/adc/mt6359-auxadc.c
index 433af32a9381..180159f3ce52 100644
--- a/drivers/iio/adc/mt6359-auxadc.c
+++ b/drivers/iio/adc/mt6359-auxadc.c
@@ -768,6 +768,10 @@ static int mt6359_auxadc_read_raw(struct iio_dev *indio_dev,
 	const struct mtk_pmic_auxadc_chan *desc = &cinfo->desc[chan->scan_index];
 	int ret;
 
+	/* A channel the PMIC does not have */
+	if (!desc->r_ratio.denominator)
+		return -EOPNOTSUPP;
+
 	if (mask == IIO_CHAN_INFO_SCALE) {
 		*val = desc->r_ratio.numerator * cinfo->vref_mV;
 		*val2 = desc->r_ratio.denominator << chan->scan_type.realbits;

-- 
2.56.1

