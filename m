From: Bin Kong <0x200kb@gmail.com>
Date: Sun, 27 Dec 2026 02:04:34 +0800
Subject: [PATCH] iio: adc: qcom-pm8xxx-xoadc: Assign amux_ip_rsv for parsed
 channels
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261227-lumia-02-xoadc-rsv-v1-1-0950a874fdd0@gmail.com>
X-B4-Tracking: v=1; b=H4sIALEBMGsC/yXMQQqDQAxA0atI1gbGMGjxKqWLOJPWFKsyqSKId
 +9Yl2/x/w4mScWgLXZIsqrpNGZUZQGh5/ElqDEbyFFdkWtwWD7K6Ai3iWPAZCuyrz0R30L0HeR
 wTvLU7T+9Py7b0r0lfM8THMcPCHzejHYAAAA=
X-Change-ID: 20261207-lumia-02-xoadc-rsv-a46422a8cd4b
To: Jonathan Cameron <jic23@kernel.org>
Cc: =?utf-8?q?Nuno_S=C3=A1?= <nuno.sa@analog.com>, 
 linux-kernel@vger.kernel.org, David Lechner <dlechner@baylibre.com>, 
 linux-arm-msm@vger.kernel.org, Andy Shevchenko <andy@kernel.org>, 
 linux-iio@vger.kernel.org, stable@vger.kernel.org, 
 Bin Kong <0x200kb@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798308275; l=2262;
 i=0x200kb@gmail.com; s=lumia-b4; h=from:subject:message-id;
 bh=+aWNADxt/9kmOs8SQbBCt/XylkrHCApyzjZ9DWWajMw=;
 b=MMIzvPNBExpuUkG6cy81LAERofIjN8AlifpPAAEG8vS9C3wUHzoQ8YK0BSQ5OvwkVrooKOUjE
 p1L22TMCr4hAu4qVLLkWdzdeAVCcy6RlvSGOLJmeQIcuiwOYFJ5tJMi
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

Initialize ch->amux_ip_rsv from hwchan->amux_ip_rsv and update it with
rsv when "qcom,ratiometric" is present.

Tested on Nokia Lumia 1020 (MSM8960 + PM8921).

Fixes: 63c3ecd946d4 ("iio: adc: add a driver for Qualcomm PM8xxx HK/XOADC")
Cc: stable@vger.kernel.org
Signed-off-by: Bin Kong <0x200kb@gmail.com>
---
Base: linux-next (next-20261221)

Tool disclosure: an AI coding assistant assisted with investigating the
PM8921 XOADC miscalibration and drafting this patch; the fix was verified
on real PM8921 hardware (Nokia Lumia 1020 RM-875) running Linux 6.12 and
rebased onto linux-next (next-20261221).
---
 drivers/iio/adc/qcom-pm8xxx-xoadc.c | 2 ++
 1 file changed, 2 insertions(+)

diff --git a/drivers/iio/adc/qcom-pm8xxx-xoadc.c b/drivers/iio/adc/qcom-pm8xxx-xoadc.c
index bb86b2f3a..464f84367 100644
--- a/drivers/iio/adc/qcom-pm8xxx-xoadc.c
+++ b/drivers/iio/adc/qcom-pm8xxx-xoadc.c
@@ -776,6 +776,7 @@ static int pm8xxx_xoadc_parse_channel(struct device *dev,
 	ch->label = hwchan->datasheet_name;
 	fwnode_property_read_string(fwnode, "label", &ch->label);
 	ch->hwchan = hwchan;
+	ch->amux_ip_rsv = hwchan->amux_ip_rsv;
 	/* Everyone seems to use absolute calibration except in special cases */
 	ch->calibration = VADC_CALIB_ABSOLUTE;
 	/* Everyone seems to use default ("type 2") decimation */
@@ -791,6 +792,7 @@ static int pm8xxx_xoadc_parse_channel(struct device *dev,
 			dev_err(dev, "%s invalid RSV value %d\n", name, rsv);
 			return -EINVAL;
 		}
+		ch->amux_ip_rsv = rsv;
 	}
 
 	/* Optional decimation, if omitted we use the default */

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261207-lumia-02-xoadc-rsv-a46422a8cd4b

Best regards,
--  
Bin Kong <0x200kb@gmail.com>

