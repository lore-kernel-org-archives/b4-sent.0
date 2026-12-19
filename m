From: Devon Openheim <devopenm@proton.me>
Date: Sat, 19 Dec 2026 16:39:42 +0100
Subject: [PATCH] rpmsg: qcom_smd: support wakeup interrupt for SMD edges
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-qcom-smd-wakeup-v1-1-46de1a370dca@proton.me>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWMQQ6CMBBFr0Jm7RhbFaJXMS7a6SDVUHBG0IRwd
 1tdvpf/3wLKElnhXC0gPEeNQ8pgNhVQ59KNMYbMYHe2Ntac8ElDj9oHfLsHTyO25lhbE4hpbyG
 /RuE2fn7Fy/XPOvk706tkysI7ZfTiEnVFzc32gEINFg/r+gURhdk3kwAAAA==
X-Change-ID: 20261219-qcom-smd-wakeup-f15621dcec32
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: Konrad Dybcio <konradybcio@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-remoteproc@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Devon Openheim <devopenm@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797694781; l=3868;
 i=devopenm@proton.me; s=20261208; h=from:subject:message-id;
 bh=jHPfuh2I8f5Q/Z0ugiljjWkvIO7L6I8o0oEErNtqqQ8=;
 b=XqTxUda/EhXpbma7+RMJfDnJ4c1Dgr07kww9rsLp9WACZ/hMIiXe8q14GEmpFNndxVwgxU7Lh
 JxvdmXC3eXBD9rEmOmCtvC8izl2v+MVcB3GgpTK6vFEgEK49vmpoM8x
X-Developer-Key: i=devopenm@proton.me; a=ed25519;
 pk=5QN9wX/PLHcvwrRZJtOUPxIcu+sgtgwwMGDIbYnlbeM=
X-Endpoint-Received: by B4 Relay for devopenm@proton.me/20261208 with auth_id=1792
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Qualcomm SMD edges carry IPC traffic from remote processors such as the
modem (MPSS), ADSP, WCNSS, and RPM. Currently qcom_smd_parse_edge()
requests the edge interrupt without registering a wake IRQ or marking
the edge device wakeup-capable.

During s2idle suspend, suspend_device_irqs() masks the SMD edge IRQ,
preventing the modem from waking the application processor when an
incoming voice call or SMS arrives over QRTR/SMD. The pending call
indication is only delivered once the system is woken manually by
another source such as the power button.

Following the same pattern as drivers/soc/qcom/smp2p.c, mark each SMD
edge device wakeup-capable (disabled by default) and attach its edge
IRQ via dev_pm_set_wake_irq(), clearing it on error and edge removal.
Using dev_pm_set_wake_irq() instead of IRQF_NO_SUSPEND lets the PM core
arm the IRQ as a wakeup interrupt only while wakeup is enabled in sysfs,
and lets it resume and replay the edge interrupt handler normally after
s2idle, rather than running handlers with interrupts masked during
suspend. Keeping wakeup disabled by default avoids regressions or
spurious wakeups on noisy DSP/RPM edges while allowing userspace to
enable wakeup selectively on the modem edge, e.g. for incoming calls
and SMS.

Signed-off-by: Devon Openheim <devopenm@proton.me>
---
Mark SMD edge devices wakeup-capable and register their edge IRQ
with dev_pm_set_wake_irq(), following drivers/soc/qcom/smp2p.c.
Wakeup stays disabled by default; userspace can enable it per edge
in sysfs, e.g. on the modem edge so incoming calls/SMS over
QRTR/SMD wake the AP from s2idle instead of being masked by
suspend_device_irqs() until a manual wakeup.

Tested on Motorola Moto G5S (msm8937): compile-checked with
LLVM=1 ARCH=arm64 W=1 (clean, checkpatch --strict clean).
On-device, with wakeup enabled only on the modem edge via udev
(pronto/lpass remain disabled), the phone entered s2idle and an
incoming cellular call woke it unattended - suspend exit and
ModemManager 'ringing-in' at the same second, no power-button
press, no dmesg regressions.
---
 drivers/rpmsg/qcom_smd.c | 17 +++++++++++++++++
 1 file changed, 17 insertions(+)

diff --git a/drivers/rpmsg/qcom_smd.c b/drivers/rpmsg/qcom_smd.c
index 7dbe1c6ef..f9b755f91 100644
--- a/drivers/rpmsg/qcom_smd.c
+++ b/drivers/rpmsg/qcom_smd.c
@@ -12,6 +12,7 @@
 #include <linux/of_irq.h>
 #include <linux/of_platform.h>
 #include <linux/platform_device.h>
+#include <linux/pm_wakeirq.h>
 #include <linux/regmap.h>
 #include <linux/sched.h>
 #include <linux/sizes.h>
@@ -1428,6 +1429,20 @@ static int qcom_smd_parse_edge(struct device *dev,
 
 	edge->irq = irq;
 
+	/*
+	 * Treat the SMD edge interrupt as a wakeup source, but keep it
+	 * disabled by default so userspace can selectively enable wakeup
+	 * per edge (e.g. modem edge for incoming calls and SMS without
+	 * waking on noisy DSP or RPM edges).
+	 */
+	device_set_wakeup_capable(dev, true);
+	ret = dev_pm_set_wake_irq(dev, irq);
+	if (ret) {
+		dev_err(dev, "failed to set smd wake irq\n");
+		device_set_wakeup_capable(dev, false);
+		goto put_node;
+	}
+
 	return 0;
 
 put_node:
@@ -1519,6 +1534,7 @@ struct qcom_smd_edge *qcom_smd_register_edge(struct device *parent,
 	return edge;
 
 unregister_dev:
+	dev_pm_clear_wake_irq(&edge->dev);
 	if (!IS_ERR_OR_NULL(edge->mbox_chan))
 		mbox_free_channel(edge->mbox_chan);
 
@@ -1542,6 +1558,7 @@ void qcom_smd_unregister_edge(struct qcom_smd_edge *edge)
 {
 	int ret;
 
+	dev_pm_clear_wake_irq(&edge->dev);
 	disable_irq(edge->irq);
 	cancel_work_sync(&edge->scan_work);
 	cancel_work_sync(&edge->state_work);

---
base-commit: c7e6e95444f8ce006354c276220cbcf1948d086a
change-id: 20261219-qcom-smd-wakeup-f15621dcec32

Best regards,
--  
Devon Openheim <devopenm@proton.me>

