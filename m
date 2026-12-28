From: Bin Kong <0x200kb@gmail.com>
Date: Mon, 28 Dec 2026 23:55:58 +0800
Subject: [PATCH v2] iio: adc: qcom-pm8xxx-xoadc: Assign amux_ip_rsv for
 parsed channels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261228-lumia-02-xoadc-rsv-v2-1-52a1544a7177@gmail.com>
X-B4-Tracking: v=1; b=H4sIAI2GMmsC/22NwQ6CMBAFf4X07Jp2UwE9+R+GQ2kLrAFqWmgwh
 H+3oEePk7w3s7JgPdnAbtnKvI0UyI0J8JQx3amxtUAmMUOOuUBeQD8PpIAjLE4ZDT5EUDKXiKr
 URtYsHV/eNrQc0kf15TDXT6un3bQvOgqT8++jGsW++wXwbyAKEMCvF67KQjbG8Hs7KOrP2g2s2
 rbtA/0mA9XGAAAA
X-Change-ID: 20261207-lumia-02-xoadc-rsv-a46422a8cd4b
To: Jonathan Cameron <jic23@kernel.org>
Cc: Andy Shevchenko <andy@kernel.org>, 
 =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 David Lechner <dlechner@baylibre.com>, linux-arm-msm@vger.kernel.org, 
 linux-iio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798473371; l=3065;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=hjog4UQDYPZjb6mqDlxjXRdIcAm0tRFoGYeApDFN+X4=;
 b=6qwJOisl0ZFSsWlQem8I234vY29CyGoPqDTi2AQk7Pn0GrSCBbP/fQLsi62Ugqda7NPa97ebH
 ReAYcfrUZ+jC4hfR9VITt3vZmSyaV1kxdd5bYcyKShWXSnm6lHx4fKu
X-Developer-Key: i=0x200kb@gmail.com; a=ed25519;
 pk=JxrXstI7t0Ch0PtgQy9T7B6frkqCxfLPD8H4RK9kxxU=
X-Endpoint-Received: by B4 Relay for 0x200kb@gmail.com/lumia-b4 with auth_id=1779
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

pm8xxx_read_channel_rsv() uses ch->amux_ip_rsv to program the
ADC_ARB_USRP_RSV reference selection bits on variants without
broken_ratiometric (PM8018, PM8038, and PM8921), and
pm8xxx_xoadc_parse_channel() validates the optional "qcom,ratiometric"
property into local variable rsv. However, ch->amux_ip_rsv is never
assigned anywhere in pm8xxx_xoadc_parse_channel(), leaving it stuck at
0 (AMUX_RSV0) for every channel instead of the channel table default or
the device-tree override.

Check for "qcom,ratiometric" with fwnode_property_present(), propagate
any property read error, and assign ch->amux_ip_rsv to the validated
override or fall back to hwchan->amux_ip_rsv when absent.

Fixes: 63c3ecd946d4 ("iio: adc: add a driver for Qualcomm PM8xxx HK/XOADC")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with investigating the
PM8921 XOADC miscalibration and drafting this patch. The v1 fix was
verified on Nokia Lumia 1020 (MSM8960 + PM8921) running Linux 6.12.
This v2 was compile-tested for ARM.
---
Changes in v2:
- Check for "qcom,ratiometric" with fwnode_property_present(), propagate
  read errors, and assign the default in the else branch (Jonathan
  Cameron).
- Link to v1: https://patch.msgid.link/20261227-lumia-02-xoadc-rsv-v1-1-0950a874fdd0@gmail.com
---
 drivers/iio/adc/qcom-pm8xxx-xoadc.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/drivers/iio/adc/qcom-pm8xxx-xoadc.c b/drivers/iio/adc/qcom-pm8xxx-xoadc.c
index bb86b2f3a..482f4651b 100644
--- a/drivers/iio/adc/qcom-pm8xxx-xoadc.c
+++ b/drivers/iio/adc/qcom-pm8xxx-xoadc.c
@@ -742,6 +742,7 @@ static int pm8xxx_xoadc_parse_channel(struct device *dev,
 	const char *name = fwnode_get_name(fwnode);
 	const struct xoadc_channel *hwchan;
 	u32 pre_scale_mux, amux_channel, reg[2];
+	const char *prop_name;
 	u32 rsv, dec;
 	int ret;
 	int chid;
@@ -781,7 +782,12 @@ static int pm8xxx_xoadc_parse_channel(struct device *dev,
 	/* Everyone seems to use default ("type 2") decimation */
 	ch->decimation = VADC_DEF_DECIMATION;
 
-	if (!fwnode_property_read_u32(fwnode, "qcom,ratiometric", &rsv)) {
+	prop_name = "qcom,ratiometric";
+	if (fwnode_property_present(fwnode, prop_name)) {
+		ret = fwnode_property_read_u32(fwnode, prop_name, &rsv);
+		if (ret)
+			return ret;
+
 		ch->calibration = VADC_CALIB_RATIOMETRIC;
 		if (rsv > XOADC_RSV_MAX) {
 			dev_err(dev, "%s too large RSV value %d\n", name, rsv);
@@ -791,6 +797,9 @@ static int pm8xxx_xoadc_parse_channel(struct device *dev,
 			dev_err(dev, "%s invalid RSV value %d\n", name, rsv);
 			return -EINVAL;
 		}
+		ch->amux_ip_rsv = rsv;
+	} else {
+		ch->amux_ip_rsv = hwchan->amux_ip_rsv;
 	}
 
 	/* Optional decimation, if omitted we use the default */

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261207-lumia-02-xoadc-rsv-a46422a8cd4b

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

