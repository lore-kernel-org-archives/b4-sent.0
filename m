From: Ilia Snezhkov <iasnezhkov@gmail.com>
To: daniel.lezcano@kernel.org, rafael@kernel.org, rui.zhang@intel.com, 
 lukasz.luba@arm.com
Cc: matthias.bgg@gmail.com, angelogioacchino.delregno@collabora.com, 
 bchihi@baylibre.com, nfraprado@collabora.com, linux-pm@vger.kernel.org, 
 linux-mediatek@lists.infradead.org, linux-arm-kernel@lists.infradead.org, 
 phone-devel@vger.kernel.org, linux-kernel@vger.kernel.org
Subject: [PATCH v2 2/5] thermal/drivers/mediatek/lvts: fix 32-bit overflow
 in temp_to_raw
Date: Thu, 03 Dec 2026 02:19:58 +0000
Message-Id: <20261203021956.43607-3-iasnezhkov@gmail.com>
In-Reply-To: <20261203021956.43607-1-iasnezhkov@gmail.com>
References: <20261203021956.43607-1-iasnezhkov@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796264396; l=2274;
 i=iasnezhkov@gmail.com; s=mindone2026; h=from:subject:message-id;
 bh=MgoOnkrVOsQiUj3x3VRf2zqUQ8kcBe3phsqYU5LvLbg=;
 b=DVUNEwJ+eRcXzU1V3+XdSqlyCczKw6OphXJGE6Frk0ZYnCr3Nq9MaySIni4hgeF8W3Jtl+fk4
 F2eC9UHbUHND1H3OtbgvjcRzcxgmSu3IcsY0ii5J8jHl5wZiGWByDqc
X-Developer-Key: i=iasnezhkov@gmail.com; a=ed25519;
 pk=hQgXfiWi4ukk2jh4BHu1vRVhg9BUivo//AFp50AKMag=
X-Endpoint-Received: by B4 Relay for iasnezhkov@gmail.com/mindone2026 with auth_id=1643
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

lvts_temp_to_raw_mt7988() subtracts two 32-bit ints before casting to
s64, shifts left by 14 bits, and truncates the shifted numerator to
u32 before calling div_s64().

Whenever golden_temp_offset - temperature >= 262144, the shifted value
exceeds U32_MAX and wraps modulo 2^32, producing a small raw value
that represents a much higher temperature than requested. With
LVTS_COEFF_B_MT8195 (250460), this happens for any temperature <=
13316 mC at the default golden_temp of 50 (golden_temp_offset = 275460)
and up to 18816 mC at golden_temp = 61 (just below
LVTS_GOLDEN_TEMP_MAX = 62). In addition, temperatures at or above
golden_temp_offset produce a negative difference, which causes a
negative left shift and unsigned wraparound.

Promote golden_temp_offset to s64 before subtracting, return 0 early
when the difference is non-positive, and pass the s64 shifted value
directly to div_s64().

Fixes: f5f633b18234 ("thermal/drivers/mediatek: Add the Low Voltage Thermal Sensor driver")
Signed-off-by: Ilia Snezhkov <iasnezhkov@gmail.com>
---
Changes in v2:
- Narrowed to lvts_temp_to_raw_mt7988() only (INT_MAX trip handling
  moved to patch 4/5).
- Return 0 early when golden_temp_offset - temperature <= 0 to avoid
  left-shifting a negative s64.
- Corrected the golden_temp boundary example (LVTS_GOLDEN_TEMP_MAX=62).

Found and drafted with an AI coding assistant.

 drivers/thermal/mediatek/lvts_thermal.c | 7 ++++---
 1 file changed, 4 insertions(+), 3 deletions(-)

diff --git a/drivers/thermal/mediatek/lvts_thermal.c b/drivers/thermal/mediatek/lvts_thermal.c
index e034c6c..6d39025 100644
--- a/drivers/thermal/mediatek/lvts_thermal.c
+++ b/drivers/thermal/mediatek/lvts_thermal.c
@@ -322,11 +322,12 @@ static int lvts_raw_to_temp_mt7988(u32 raw_temp, int temp_factor)
 
 static u32 lvts_temp_to_raw_mt7988(int temperature, int temp_factor)
 {
-	u32 raw_temp = ((s64)(golden_temp_offset - temperature)) << 14;
+	s64 diff = (s64)golden_temp_offset - temperature;
 
-	raw_temp = div_s64(raw_temp, -temp_factor);
+	if (diff <= 0)
+		return 0;
 
-	return raw_temp;
+	return div_s64(diff << 14, -temp_factor);
 }
 
 static u32 lvts_temp_to_raw_mt8196(int temperature, int temp_factor)
-- 
2.54.0 (Apple Git-157)


