From: Karp Arabachyan <karpacho8@gmail.com>
Date: Tue, 15 Dec 2026 01:46:20 +0300
Subject: [PATCH] rtc: mt6397: Add alarm_irq_enable()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-rtc-mt6397-alarm-off-v1-1-9e06fe9bb62a@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQ6CMBBA0auQWTsJLbQGr2JclGGKYwTMtBoTw
 t2psnyL/1dIrMIJLtUKyh9JsswF5lQB3cM8MspQDLa23ljjUDPhlH3TnTE8g064xIiucX3o2Pm
 WCEr6Uo7y/W+vt8Pp3T+Y8u8F27YDJGvjvXgAAAA=
X-Change-ID: 20261215-rtc-mt6397-alarm-off-535ba9e564cc
To: Eddie Huang <eddie.huang@mediatek.com>, 
 Sean Wang <sean.wang@mediatek.com>, 
 Alexandre Belloni <alexandre.belloni@bootlin.com>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-rtc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, stable@vger.kernel.org, 
 Karp Arabachyan <karpacho8@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797288380; l=2776;
 i=karpacho8@gmail.com; s=20261214; h=from:subject:message-id;
 bh=Ln0nRp769/FJS6tHA1bmtFzIW0sRvby85asT7bAM4s8=;
 b=L5TkBTtTemKvvvvzl0dLc5ZDYtPW4TPMGm5q3jhOq/9gnFt3pGaxOvWIM7M/w3KJ5nr9qxrlz
 BwPRXlT3GtKDKbCK4Dj3cjtBAcC/fRbnLkufA56YTP5q1j36QL5avKQ
X-Developer-Key: i=karpacho8@gmail.com; a=ed25519;
 pk=isAeDsLzAggQuxLMx36bYb1MGG32Hqe0nigmU/noZRY=
X-Endpoint-Received: by B4 Relay for karpacho8@gmail.com/20261214 with auth_id=1881
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The driver has no alarm_irq_enable() callback, so the RTC core cannot
disable the alarm: writing 0 to wakealarm, the RTC_AIE_OFF ioctl and
the removal of the last RTC timer all leave the alarm armed in the
PMIC, and a cancelled alarm still fires.

Add the callback. It sets or clears the one-shot alarm interrupt
enable bits and commits them with the write trigger, as
mtk_rtc_set_alarm() does.

Fixes: fc2979118f3f ("rtc: mediatek: Add MT6397 RTC driver")
Cc: stable@vger.kernel.org
Signed-off-by: Karp Arabachyan <karpacho8@gmail.com>
---
Found on a Samsung Galaxy A13 (SM-A137F, MediaTek MT6768 with the
MT6358 PMIC) while adding power-on alarm support for it, by reading the
driver and the RTC core: rtc_alarm_disable() does nothing without this
callback. With the patch, after a wakealarm is set and then cleared
with `echo 0 > /sys/class/rtc/rtc0/wakealarm`, /proc/driver/rtc shows
"alarm_IRQ: no".

Tested on v7.3 on the phone. Rebased onto next-20261214, where it
builds without new warnings with W=1 (arm64) and passes checkpatch
--strict.

How this patch was made: the fix comes from my port of Linux to this
phone, whose code Claude (an AI coding assistant by Anthropic) and I
write together. I decided what to fix and how, and tested the fix on
the phone. The version posted here is Claude's work: Claude brought it
to upstream standards, rebased it onto linux-next, checked the facts
against the driver and the RTC core and wrote this message. I have
read the code and I am responsible for it.
---
 drivers/rtc/rtc-mt6397.c | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/drivers/rtc/rtc-mt6397.c b/drivers/rtc/rtc-mt6397.c
index ab402f9f8..9061b5505 100644
--- a/drivers/rtc/rtc-mt6397.c
+++ b/drivers/rtc/rtc-mt6397.c
@@ -238,11 +238,28 @@ static int mtk_rtc_set_alarm(struct device *dev, struct rtc_wkalrm *alm)
 	return ret;
 }
 
+static int mtk_rtc_alarm_irq_enable(struct device *dev, unsigned int enabled)
+{
+	struct mt6397_rtc *rtc = dev_get_drvdata(dev);
+	int ret;
+
+	mutex_lock(&rtc->lock);
+	ret = regmap_update_bits(rtc->regmap, rtc->addr_base + RTC_IRQ_EN,
+				 RTC_IRQ_EN_ONESHOT_AL,
+				 enabled ? RTC_IRQ_EN_ONESHOT_AL : 0);
+	if (!ret)
+		ret = mtk_rtc_write_trigger(rtc);
+	mutex_unlock(&rtc->lock);
+
+	return ret;
+}
+
 static const struct rtc_class_ops mtk_rtc_ops = {
 	.read_time  = mtk_rtc_read_time,
 	.set_time   = mtk_rtc_set_time,
 	.read_alarm = mtk_rtc_read_alarm,
 	.set_alarm  = mtk_rtc_set_alarm,
+	.alarm_irq_enable = mtk_rtc_alarm_irq_enable,
 };
 
 /*

---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261215-rtc-mt6397-alarm-off-535ba9e564cc

Best regards,
--  
Karp Arabachyan <karpacho8@gmail.com>

