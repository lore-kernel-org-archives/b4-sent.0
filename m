From: Liangchuan Mi <dev@miliangchuan.cn>
Date: Sat, 02 Jan 2027 17:47:32 +0800
Subject: [PATCH] thermal/drivers/mediatek/lvts: Fix golden temp bit offset
 for MT7987
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-mt7987-golden-temp-v1-1-3ccb35602a3b@miliangchuan.cn>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/y2Oy27DIBBFf8Vi3YlgwHaxoqr/UWUxwDilCnZic
 BMpyr+HPFajI9175l5F5iVyFkNzFQv/xxznqYL6aIT/pWnPEENlgRJ7qSRCKr397GE/HwJPUDg
 dAVtGaRi71ihRi8eFx3h5Sn92L86r+2NfHqZ3YuHTWr+VV0w4ygx+TimWoQk0auoCW/K+c4pQW
 WsxGI1kNbuWesNStvqhSpwzPWcOzbau7KRWWK/ReqOttAgKDnFaL9/jGc7sNoG/xO52uwPbXdT
 G+gAAAA==
X-Change-ID: 20270102-mt7987-golden-temp-25e204e26541
To: "Rafael J. Wysocki" <rafael@kernel.org>, 
 Daniel Lezcano <daniel.lezcano@kernel.org>, Zhang Rui <rui.zhang@intel.com>, 
 Lukasz Luba <lukasz.luba@arm.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-pm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 Frank Wunderlich <frank-w@public-files.de>, 
 Daniel Golle <daniel@makrotopia.org>, Laura Nao <laura.nao@collabora.com>, 
 Liangchuan Mi <dev@miliangchuan.cn>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798883254; l=3602;
 i=dev@miliangchuan.cn; s=20270101; h=from:subject:message-id;
 bh=1Z1pOcOxryIuBp1wiYU19z+rW1aR8aTPqzy5xdZQPac=;
 b=pXi38WaeKFwwxnE+0GCLAPp63oSptcgvpCTL5wTD1BklJr2OnbCJC3G158uKgd2l3HYMzsGa8
 mQhrmoYYBmAAKchfNvSCosmzjlE7L3259V3V8HicNK/hKlvoJqHU0Y3
X-Developer-Key: i=dev@miliangchuan.cn; a=ed25519;
 pk=+9Yjm0wuDRgNIPif15kZBhzWU2hx206ikhmnzqqKqYI=
X-Endpoint-Received: by B4 Relay for dev@miliangchuan.cn/20270101 with auth_id=2073
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver takes the golden temperature from the first 32-bit word of
the factory calibration data. For MT7987 the bit offset is set to 32,
which is past the end of that word, as it only has bits 0 to 31. C does
not define what happens when a 32-bit value is shifted by 32 bits. I
tested this on my MT7987B and got 0. The driver takes 0 to mean that the
chip has no calibration data, so it uses the default values instead.

I searched online and found that MediaTek's own 5.4 driver reads the
golden temperature from bits 24 to 31. See the link below for the code.
Set the offset to 24, the same as for MT7988.

On this MT7987B router the first word is 0x3c000000, so the golden
temperature value is 60. With an offset of 32, the driver prints "fake
golden temp=50", which means that it uses the default value. In my tests
at idle, the CPU reads about 4 degrees Celsius lower with 32 than with
24, and the 2.5G PHY reads about 3 degrees lower.

I tested the latest driver from the thermal tree together with Frank
Wunderlich's patch for the missing MT7987 fields. It was built as a
module and loaded on a 6.12 system. It was not tested on a full new
kernel.

An AI coding assistant found the bug, drafted the fix and ran the tests.
I reviewed the fix line by line. I wrote this commit message in Chinese.
An AI assistant translated it into English, and I checked every line of
the translation.

Fixes: 78c24e67d6f8 ("thermal/drivers/mediatek/lvts_thermal: Add mt7987 support")
Link: https://github.com/mediatek/mtk-openwrt-feeds/blob/01ca3d000fcf588d1ffd22778c64794080cfd26b/21.02/files/target/linux/mediatek/files-5.4/drivers/thermal/mediatek/soc_temp_lvts.c#L1673
Signed-off-by: Liangchuan Mi <dev@miliangchuan.cn>
---
This patch applies on top of Frank Wunderlich's v2:
https://lore.kernel.org/r/20260312202433.39092-1-linux@fw-web.de

His patch adds the missing conversion callbacks and the number of
calibration bytes. I tested his patch on my MT7987B router, and the
driver does not crash. Without it, this change has no benefit on its
own, and reading the temperature still crashes the kernel.

MediaTek's own 5.4 driver and the OpenWrt patch that adds MT7987 support
to my 6.12 kernel both read the golden temperature starting from bit 24.
Mainline has 32, so I believe that it should be 24.

The code that reads the golden temperature is shared by all chips that
this driver supports. It has not changed in mainline since 6.12, and my
test already used the latest driver. So I do not expect a different
result on a newer kernel.
---
 drivers/thermal/mediatek/lvts_thermal.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/thermal/mediatek/lvts_thermal.c b/drivers/thermal/mediatek/lvts_thermal.c
index 5c5c63e65..75c9060a8 100644
--- a/drivers/thermal/mediatek/lvts_thermal.c
+++ b/drivers/thermal/mediatek/lvts_thermal.c
@@ -2101,7 +2101,7 @@ static const struct lvts_data mt7987_lvts_ap_data = {
 	.num_init_cmd	= ARRAY_SIZE(mt7987_init_cmds),
 	.temp_factor	= LVTS_COEFF_A_MT7987,
 	.temp_offset	= LVTS_COEFF_B_MT7987,
-	.gt_calib_bit_offset = 32,
+	.gt_calib_bit_offset = 24,
 	.def_calibration = 19380,
 	.num_cal_offsets = LVTS_NUM_CAL_OFFSETS_MT7988,
 	.ops = &lvts_platform_ops_mt7988,

---
base-commit: daf3a6de9acc6b1a219992d432a93eb5a74e0053
change-id: 20270102-mt7987-golden-temp-25e204e26541
prerequisite-message-id: <20260312202433.39092-1-linux@fw-web.de>
prerequisite-patch-id: a32a28633d7ed7de4361993b7cf75d3e4f533a0a

Best regards,
--  
Liangchuan Mi <dev@miliangchuan.cn>

