From: Ben Grisdale <bengris32@protonmail.ch>
Date: Mon, 21 Dec 2026 12:13:34 +0000
Subject: [PATCH v2 1/5] thermal/drivers/mediatek: Return invalid
 temperature for raw == 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-mt6797-thermal-support-v2-1-3ba853f2f264@protonmail.ch>
References: <20261221-mt6797-thermal-support-v2-0-3ba853f2f264@protonmail.ch>
In-Reply-To: <20261221-mt6797-thermal-support-v2-0-3ba853f2f264@protonmail.ch>
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Sascha Hauer <s.hauer@pengutronix.de>, 
 Henry Yen <henry.yen@mediatek.com>
Cc: Roman Vivchar <rva333@protonmail.com>, linux-pm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, devicetree@vger.kernel.org, 
 Ben Grisdale <bengris32@protonmail.ch>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797855223; l=1187;
 i=bengris32@protonmail.ch; s=20261018; h=from:subject:message-id;
 bh=kuxh7DevnWRQ/hyOA5JJDf59SwLQ+q1i5S+TXCxTlSY=;
 b=Q5fTuUjE9QPUhu3I7YebepmrfdbmTNVpu2ydqGK4BoadxGH1DK0hTWG+j39OCxSr3+6xCGyYx
 9cEgLOpIa89BautZn2cTvOQZ7IPv2cv4qplCM/ko5rjQRJsK74n7Olr
X-Developer-Key: i=bengris32@protonmail.ch; a=ed25519;
 pk=4ewFRC2yNph/tXokHVzIDlgOA9Hxecf1AlBuD4eOnaU=
X-Endpoint-Received: by B4 Relay for bengris32@protonmail.ch/20261018 with auth_id=1233
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

raw_to_mcelsius_v2() returns 0 when the raw sensor value is 0, which
can happen before the first AUXADC conversion has completed after the
controller is initialised. As 0 lies within the range accepted by
mtk_thermal_temp_is_valid(), this is reported as a valid reading of
0 degrees Celsius instead of being discarded.

Return THERMAL_TEMP_INVALID instead, so that the reading is filtered
out like any other invalid value.

Fixes: 89945047b166 ("thermal: mediatek: Add tsensor support for V2 thermal system")
Signed-off-by: Ben Grisdale <bengris32@protonmail.ch>
---
 drivers/thermal/mediatek/auxadc_thermal.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/thermal/mediatek/auxadc_thermal.c b/drivers/thermal/mediatek/auxadc_thermal.c
index 434f856c0f04..57a067dc4a94 100644
--- a/drivers/thermal/mediatek/auxadc_thermal.c
+++ b/drivers/thermal/mediatek/auxadc_thermal.c
@@ -734,7 +734,7 @@ static int raw_to_mcelsius_v2(struct mtk_thermal *mt, int sensno, s32 raw)
 	s32 tmp;
 
 	if (raw == 0)
-		return 0;
+		return THERMAL_TEMP_INVALID;
 
 	raw &= 0xfff;
 	g_gain = 10000 + (((mt->adc_ge - 512) * 10000) >> 12);

-- 
2.56.1

