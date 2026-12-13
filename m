From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Date: Sun, 13 Dec 2026 14:02:57 +0530
Subject: [PATCH 1/4] iio: adc: mt6359-auxadc: Fix the MT6363 VIN input
 select register
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-aries-auxadc-fixes-v1-1-36cddec191d3@yahoo.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150777; l=960;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=OE5qfX0N6KYTLwZdUsD2D1+I3GSefbrgCvpOu96cIZ8=;
 b=PB2qdelGnE6NlL796dffAzf6fik9Le2SMYjCvwhYOxlE2t41y6jMWxjYsElxC3aoBxGebLtAv
 40B/Rl/GGHXA9d9pw1bXbwWkXZCUZD6ZDfFqdmgyVDmeYg3uLDLVtH3
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The VIN channels select their input in PMIC_AUXADC_SDMADC_CON0, which is
missing from the register table of the MT6363 and MT6373. Reading a VIN
channel then writes the input select and pull-up to register 0 of the
PMIC.

Add the register.

Fixes: d6f49313272b ("iio: adc: mt6359: Add support for MediaTek MT6363 PMIC AUXADC")
Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
 drivers/iio/adc/mt6359-auxadc.c | 1 +
 1 file changed, 1 insertion(+)

diff --git a/drivers/iio/adc/mt6359-auxadc.c b/drivers/iio/adc/mt6359-auxadc.c
index 433af32a9381..8fc7ba4d76b6 100644
--- a/drivers/iio/adc/mt6359-auxadc.c
+++ b/drivers/iio/adc/mt6359-auxadc.c
@@ -408,6 +408,7 @@ static const u16 mt6363_auxadc_regs[] = {
 	[PMIC_AUXADC_RQST1]	= 0x1109,
 	[PMIC_AUXADC_RQST3]	= 0x110c,
 	[PMIC_AUXADC_ADC0]	= 0x1088,
+	[PMIC_AUXADC_SDMADC_CON0] = 0x11c4,
 	[PMIC_AUXADC_IMP0]	= 0x1208,
 	[PMIC_AUXADC_IMP1]	= 0x1209,
 };

-- 
2.56.1

