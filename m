From: Timur Mirzoev <timurholcim@gmail.com>
Date: Fri, 11 Dec 2026 18:33:23 +0400
Subject: [PATCH v2] pinctrl: intel: Request the IRQ after registering the
 GPIO chip
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-pinctrl-intel-mask-before-irq-v2-1-e5bce16d4c98@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42OQQ6CMBBFr2K6dgwtQqMr72FYtHWQUSg4rURDu
 LutXsDl+//n5S8iIBMGcdwsgnGmQKNPoLYb4Trjrwh0SSxUoWqppISJvIvcA/mIPQwm3MFiO3I
 a8gMutdZGF7osVCWSY2Js6fX1n5sfh6e9oYtZmhfWBATLxrsuR0kYkXPRUYgjv7/PZpkF/56YJ
 Ugoa1XudVu11cGeroOhfufGQTTrun4AenPh/fUAAAA=
X-Change-ID: 20261211-pinctrl-intel-mask-before-irq-d677a7073025
To: Mika Westerberg <westeri@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Linus Walleij <linusw@kernel.org>
Cc: linux-gpio@vger.kernel.org, stable@vger.kernel.org, 
 Andy Shevchenko <andriy.shevchenko@intel.com>, 
 Timur Mirzoev <timurholcim@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796999602; l=4401;
 i=timurholcim@gmail.com; s=20261211; h=from:subject:message-id;
 bh=2PI+vr+LZkZx+tjcnZUr9BtoxkQnnN0edLebQYEykX8=;
 b=dIzRfm02hPlz28fWbxZClTgg0b1WOZFDZrsLj8KvKLoUHgB2E3zqzCp8DQClnGKcpa/uPkLKK
 1sadGOgCpZHDCo2kCcqCzV2agje4UzLV3hR/ZbY2Kxx4GgSzw18hOc5
X-Developer-Key: i=timurholcim@gmail.com; a=ed25519;
 pk=gwN1Rn+GF0XWqIwkjtdnWS5YIroip4aJECAxsgTNQhU=
X-Endpoint-Received: by B4 Relay for timurholcim@gmail.com/20261211 with auth_id=1833
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

intel_gpio_probe() requests the parent interrupt before it registers
the GPIO chip. The GPIO IRQ domain is created, and the pad interrupts
are masked and cleared by intel_gpio_irq_init_hw(), only when the chip
is registered. If firmware leaves a pad interrupt enabled and pending,
the parent interrupt fires in this window and intel_gpio_irq() calls
generic_handle_domain_irq() with gc->irq.domain still NULL. The hwirq
is then resolved in the default (x86 vector) domain and the interrupt
is delivered to an unrelated Linux IRQ with the same number, while the
pad stays pending.

This happens on an ASUS Vivobook Pro 15 OLED N6506MJ (Meteor Lake-H,
INTC1083, BIOS N6506MJ.313) after a warm reboot: the touchpad pad
(hwirq 130) is left enabled and pending and gets delivered to IRQ 130,
an NVMe queue vector. nvme_irq() returns IRQ_NONE, IRQ 14 fires about
220,000 times in 38 s, the kernel reports "irq 130: nobody cared" and
the CPU servicing IRQ 14 hits a soft lockup. With pinctrl_meteorlake
built as a module, 3 of 4 warm reboots after heavy dGPU load hung.

Request the parent interrupt after the GPIO chip is registered. By
then the IRQ domain exists and ->init_hw() has masked and cleared all
pad interrupts, so stale ones from firmware are gone and any enabled
later are dispatched to the right IRQ. With devm, the interrupt is now
also released before the GPIO chip and its IRQ domain on unbind.

This was tested only on the Meteor Lake machine above. The change
does not add or remove any register writes, it only moves the
request_irq() call, so the other platforms using this driver see the
same initialization sequence.

Tested with a boot-time kprobe on generic_handle_domain_irq():
- without this patch, every boot had 19-95 calls with a NULL domain
  (hwirq 130) during pinctrl probe;
- with this patch there were none, in 1 idle reboot and 1 warm reboot
  after 10 minutes of dGPU load, and there were no hangs. The touchpad
  also works after an s2idle suspend/resume cycle.

Fixes: 193b40c8258f ("pinctrl: intel: Add support for multiple GPIO chips sharing the interrupt")
Cc: stable@vger.kernel.org
Closes: https://lore.kernel.org/linux-gpio/CANRTNrMwu27kejOB=G3XoTKHuD5wbwvjymyEmThWB_zFkBH6Sg@mail.gmail.com/
Suggested-by: Andy Shevchenko <andriy.shevchenko@intel.com>
Signed-off-by: Timur Mirzoev <timurholcim@gmail.com>
---
Changes in v2:
- Request the IRQ after registering the GPIO chip instead of masking the
  pad interrupts before requesting it (Andy)
- Link to v1: https://patch.msgid.link/20261211-pinctrl-intel-mask-before-irq-v1-1-362347f5f59b@gmail.com
---
 drivers/pinctrl/intel/pinctrl-intel.c | 22 +++++++++++-----------
 1 file changed, 11 insertions(+), 11 deletions(-)

diff --git a/drivers/pinctrl/intel/pinctrl-intel.c b/drivers/pinctrl/intel/pinctrl-intel.c
index 51a86975909c..c27a2086a659 100644
--- a/drivers/pinctrl/intel/pinctrl-intel.c
+++ b/drivers/pinctrl/intel/pinctrl-intel.c
@@ -1406,16 +1406,6 @@ static int intel_gpio_probe(struct intel_pinctrl *pctrl, int irq)
 	pctrl->chip.add_pin_ranges = intel_gpio_add_pin_ranges;
 	pctrl->irq = irq;
 
-	/*
-	 * On some platforms several GPIO controllers share the same interrupt
-	 * line.
-	 */
-	ret = devm_request_irq(pctrl->dev, irq, intel_gpio_irq,
-			       IRQF_SHARED | IRQF_NO_THREAD,
-			       dev_name(pctrl->dev), pctrl);
-	if (ret)
-		return ret;
-
 	/* Setup IRQ chip */
 	girq = &pctrl->chip.irq;
 	gpio_irq_chip_set_chip(girq, &intel_gpio_irq_chip);
@@ -1430,7 +1420,17 @@ static int intel_gpio_probe(struct intel_pinctrl *pctrl, int irq)
 	if (ret)
 		return dev_err_probe(pctrl->dev, ret, "failed to register gpiochip\n");
 
-	return 0;
+	/*
+	 * Request the interrupt only now, when the IRQ domain exists and
+	 * ->init_hw() has masked and cleared any pad interrupts left enabled
+	 * by firmware.
+	 *
+	 * On some platforms several GPIO controllers share the same interrupt
+	 * line.
+	 */
+	return devm_request_irq(pctrl->dev, irq, intel_gpio_irq,
+				IRQF_SHARED | IRQF_NO_THREAD,
+				dev_name(pctrl->dev), pctrl);
 }
 
 static int intel_pinctrl_add_padgroups_by_gpps(struct intel_pinctrl *pctrl,

---
base-commit: b3b75d4f18c4fe2f2be3cb718095483d46330808
change-id: 20261211-pinctrl-intel-mask-before-irq-d677a7073025

Best regards,
--  
Timur Mirzoev <timurholcim@gmail.com>

