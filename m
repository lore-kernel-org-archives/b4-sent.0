From: Timur Mirzoev <timurholcim@gmail.com>
Date: Fri, 11 Dec 2026 12:30:04 +0400
Subject: [PATCH] pinctrl: intel: Mask and clear interrupts before
 requesting the IRQ
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-pinctrl-intel-mask-before-irq-v1-1-362347f5f59b@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBCF4auUWTuQRGzAq4iLJJ3a0ZrWmVSE0
 rub6vJ/PL4VlIRJ4dysIPRm5SnXsIcG0hDyjZC72uCMa62zFmfOqciInAuN+Az6wEj9JPUoL+x
 a74M3/mjcCaoxC/X8+fmX6791iXdKZUf3RwxKGCXkNOxTBQsJbNsXDo6uqJoAAAA=
X-Change-ID: 20261211-pinctrl-intel-mask-before-irq-d677a7073025
To: Mika Westerberg <westeri@kernel.org>, Andy Shevchenko <andy@kernel.org>, 
 Linus Walleij <linusw@kernel.org>
Cc: linux-gpio@vger.kernel.org, stable@vger.kernel.org, 
 Timur Mirzoev <timurholcim@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796977803; l=3628;
 i=timurholcim@gmail.com; s=20261211; h=from:subject:message-id;
 bh=ziXE7iIVnFMw0bHG/latckWA6oq9k9lGml7YUfTPpUU=;
 b=P5bJw263CVtytWhjTni1n1fttDZ2z00APHCj+P3RrpQxWAV891g94goZihxhehupruknwkA3m
 7UuB8y3OLTAB49DHap6bjZKDZfmxTMIu8HxNxjlSv4+Rvgr9sKeUKLP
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

Mask and clear all pad interrupts before requesting the parent IRQ.
Commit e986f0e602f1 ("pinctrl: intel: fix unexpected interrupt") added
this clearing for a similar firmware issue, but from ->init_hw(), which
runs only after the interrupt has been requested.

This was tested only on the Meteor Lake machine above. It should be
safe for the other platforms using this driver:
intel_gpio_irq_init() already runs on all of them a few lines later
in the same probe (from ->init_hw()) and on every resume (from
intel_pinctrl_resume_noirq()). It only writes the GPI_IE and GPI_IS
registers of this controller's own communities, which are already
mapped at this point. The GPIO chip is not registered yet, so no
consumer can have set up a GPIO interrupt that would be lost. Other
controllers sharing the parent interrupt are not touched.

Tested with a boot-time kprobe on generic_handle_domain_irq():
- without this patch, every boot had 19-95 calls with a NULL domain
  (hwirq 130) during pinctrl probe;
- with this patch there were none, in 1 idle reboot and 2 warm
  reboots after 10 minutes of dGPU load, and there were no hangs.

Fixes: 193b40c8258f ("pinctrl: intel: Add support for multiple GPIO chips sharing the interrupt")
Cc: stable@vger.kernel.org
Closes: https://lore.kernel.org/linux-gpio/CANRTNrMwu27kejOB=G3XoTKHuD5wbwvjymyEmThWB_zFkBH6Sg@mail.gmail.com/
Signed-off-by: Timur Mirzoev <timurholcim@gmail.com>
---
 drivers/pinctrl/intel/pinctrl-intel.c | 8 ++++++++
 1 file changed, 8 insertions(+)

diff --git a/drivers/pinctrl/intel/pinctrl-intel.c b/drivers/pinctrl/intel/pinctrl-intel.c
index 51a86975909c..28aea8722dda 100644
--- a/drivers/pinctrl/intel/pinctrl-intel.c
+++ b/drivers/pinctrl/intel/pinctrl-intel.c
@@ -1406,6 +1406,14 @@ static int intel_gpio_probe(struct intel_pinctrl *pctrl, int irq)
 	pctrl->chip.add_pin_ranges = intel_gpio_add_pin_ranges;
 	pctrl->irq = irq;
 
+	/*
+	 * Firmware may leave GPIO interrupts enabled and pending, e.g. across
+	 * a warm reboot. Mask and clear them before requesting the interrupt:
+	 * the IRQ domain does not exist until the GPIO chip is registered, so
+	 * the handler cannot dispatch them to the right IRQ yet.
+	 */
+	intel_gpio_irq_init(pctrl);
+
 	/*
 	 * On some platforms several GPIO controllers share the same interrupt
 	 * line.

---
base-commit: b3b75d4f18c4fe2f2be3cb718095483d46330808
change-id: 20261211-pinctrl-intel-mask-before-irq-d677a7073025

Best regards,
--  
Timur Mirzoev <timurholcim@gmail.com>

