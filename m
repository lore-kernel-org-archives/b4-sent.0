From: David Heidelberg <david@ixit.cz>
Date: Thu, 17 Dec 2026 01:57:47 +0100
Subject: [PATCH RFC] spmi: pmic-arb: Clear stale unmapped arbiter IRQs
 before enabling APID
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-b4-spmi-pmic-arb-clear-stale-v1-1-b8a2b01e0b4b@ixit.cz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMMQ7CMAyF4atUnrGUpChFrEgcgBUxOMGAUWkru
 1SVqt6dAMMb/jd8CxirsMG+WkB5EpO+K+E3FeQHdXdGuZaG4EL0wTeYtmjDS7AsI2nC3DIp2kg
 tY137uHNMMTYOCjEo32T+8Wc4HQ9w+Z/2Tk/O4xeGdf0AMGO59IUAAAA=
X-Change-ID: 20261217-b4-spmi-pmic-arb-clear-stale-331680ea6670
To: Abel Vesa <abelvesa@kernel.org>, Stephen Boyd <sboyd@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 David Heidelberg <david@ixit.cz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5005; i=david@ixit.cz;
 h=from:subject:message-id; bh=OtMWGu0b+N4M0RD+OwswYdHKiw75aAdkUn/vputUKjA=;
 b=owEBbQKS/ZANAwAIAWACP8TTSSByAcsmYgBrIzOPIpoijDcgpbZe4EeSd1aXkiGEh3/LPESjg
 B+CbbPYJveJAjMEAAEIAB0WIQTXegnP7twrvVOnBHRgAj/E00kgcgUCayMzjwAKCRBgAj/E00kg
 csMoD/9qBpdueZipGLvrYPfhWdIrbhqprW03e+n1D6KuSRRKQ9uKIJhlAb+iov6w/Ez46EKQjC9
 w4nOmsg2PwKagjijlAH10e9jW3KURY6ozB2lj6HvmoczN65Xx6lRF0uUTh+Y3xE1KGfwrZCngRr
 0I8AGnYD0pu/Ntukw7ZSdH8ihs2pkoIoVGVJvKBt1LZYnO8su83P1qgOkJQHmdzRuGqphvxpaa7
 wyL1ZFsK20fZO934uH18zExYuYLsatx0VfPvv6EEvVTuytVIKAxXxPrG7LaLasGnLD+jax77EhE
 mfotAaWcTPlDu5LKXPoDV36HaZgEf/0uq8S70kqZFtkyKmt2cBQFTiRNcD/8X2h4MSLAC2KY4X5
 TD8mXOQmWwmmknUku19RsTTMmANbwWLIlHzqEfLoXIKqXjkE9j3lyBFyjLKfWl/BKNwYwvapHf1
 +buAC4mIh+2yTcpMASOBH503JQCEKWP+tmAHni86QFle16aYa3h9uP3TvJeXvdOvisg3TVQhF8Y
 XexXSDQknXi4rw/k5BsfSh+taBAJDuxpwQbd5rD20m8yODRRkHZBFpkIB8UdPB8UDrbqxPGJC7t
 dsmOx2XSG+KQEgQT1SEjTNnzDK2UZF1LOGu9ISvQAT/RY5AmHnI7LePKG1DRRq3YB6HkQkZoMV9
 +ll0z1yE27MzD6Q==
X-Developer-Key: i=david@ixit.cz; a=openpgp;
 fpr=D77A09CFEEDC2BBD53A7047460023FC4D3492072
X-Endpoint-Received: by B4 Relay for david@ixit.cz/default with auth_id=355
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The SPMI PMIC arbiter enables interrupt accumulation (ACC_ENABLE) per
peripheral (APID) rather than per individual IRQ line, while IRQ_STATUS
holds 8 latched interrupt bits independently of the PMIC peripheral's
own LATCHED_STS register.

Because qpnpint_irq_domain_activate() only clears the requested bit in
the PMIC and never clears the arbiter's IRQ_STATUS, unmasking any IRQ on
that APID sets ACC_ENABLE and immediately raises the parent chained IRQ
for those stale unmapped bits, triggering cleanup_irq() and
handle_bad_irq() (bad_chained_irq).

Clear the activated IRQ bit and any stale unmapped IRQ_STATUS bits for
the APID in qpnpint_irq_domain_activate(), and clear any remaining
unmapped IRQ_STATUS bits before setting ACC_ENABLE on the 0 -> 1
transition in qpnpint_irq_unmask(). Only bits with no mapping in
bus->domain are cleared, leaving mapped IRQs untouched and preserving
the cleanup_irq() behavior introduced by commit b6c176172119 ("spmi:
pmic-arb: do not ack and clear peripheral interrupts in cleanup_irq").

Signed-off-by: David Heidelberg <david@ixit.cz>
---
Found due PMI8998 fuel-gauge BATT_SOC lines msoc-low, msoc-high, and
msoc-full being unused at the point, after driver got initialized:

spmi spmi-0: cleanup_irq apid=219 sid=0x2 per=0x40 irq=4
spmi spmi-0: cleanup_irq apid=219 sid=0x2 per=0x40 irq=6
spmi spmi-0: cleanup_irq apid=219 sid=0x2 per=0x40 irq=7
irq 84, desc: 00000000b5e0b9ef, depth: 0, count: 0, unhandled: 0
 ->handle_irq():  0000000026ba2ac1, pmic_arb_chained_irq+0x0/0x2ec
 ->irq_data.chip(): 000000006692380f, qcom_pdc_gic_chip+0x0/0x118
 ->action(): 00000000f3da14a0
 ->action->handler(): 0000000049e7e57f, bad_chained_irq+0x0/0x4c
     IRQ_LEVEL set
    IRQ_NOPROBE set
  IRQ_NOREQUEST set
 IRQ_NOTHREAD set
---
 drivers/spmi/spmi-pmic-arb.c | 37 +++++++++++++++++++++++++++++++++++--
 1 file changed, 35 insertions(+), 2 deletions(-)

diff --git a/drivers/spmi/spmi-pmic-arb.c b/drivers/spmi/spmi-pmic-arb.c
index 78b63fdae5b14..8a6c65b68a4c6 100644
--- a/drivers/spmi/spmi-pmic-arb.c
+++ b/drivers/spmi/spmi-pmic-arb.c
@@ -842,27 +842,58 @@ static void qpnpint_irq_ack(struct irq_data *d)
 static void qpnpint_irq_mask(struct irq_data *d)
 {
 	u8 irq = hwirq_to_irq(d->hwirq);
 	u8 data = BIT(irq);
 
 	qpnpint_spmi_write(d, QPNPINT_REG_EN_CLR, &data, 1);
 }
 
+static void qpnpint_clear_unmapped_irqs(struct spmi_pmic_arb_bus *bus, u16 apid)
+{
+	struct spmi_pmic_arb *pmic_arb = bus->pmic_arb;
+	const struct pmic_arb_ver_ops *ver_ops = pmic_arb->ver_ops;
+	u8 sid = (bus->apid_data[apid].ppid >> 8) & 0x1F;
+	u8 per = bus->apid_data[apid].ppid & 0xFF;
+	u32 status, id, clear = 0;
+
+	status = readl_relaxed(ver_ops->irq_status(bus, apid)) & 0xFF;
+	while (status) {
+		id = (ffs(status) - 1) & FIELD_MAX(HWIRQ_IRQID_MASK);
+		status &= ~BIT(id);
+		if (!irq_find_mapping(bus->domain,
+				      spec_to_hwirq(sid, per, id, apid)))
+			clear |= BIT(id);
+	}
+
+	if (clear)
+		writel_relaxed(clear, ver_ops->irq_clear(bus, apid));
+}
+
 static void qpnpint_irq_unmask(struct irq_data *d)
 {
 	struct spmi_pmic_arb_bus *bus = irq_data_get_irq_chip_data(d);
 	struct spmi_pmic_arb *pmic_arb = bus->pmic_arb;
 	const struct pmic_arb_ver_ops *ver_ops = pmic_arb->ver_ops;
 	u8 irq = hwirq_to_irq(d->hwirq);
 	u16 apid = hwirq_to_apid(d->hwirq);
+	unsigned long flags;
 	u8 buf[2];
 
-	writel_relaxed(SPMI_PIC_ACC_ENABLE_BIT,
-			ver_ops->acc_enable(bus, apid));
+	if (!(readl_relaxed(ver_ops->acc_enable(bus, apid)) &
+	      SPMI_PIC_ACC_ENABLE_BIT)) {
+		raw_spin_lock_irqsave(&bus->lock, flags);
+		if (!(readl_relaxed(ver_ops->acc_enable(bus, apid)) &
+		      SPMI_PIC_ACC_ENABLE_BIT)) {
+			qpnpint_clear_unmapped_irqs(bus, apid);
+			writel_relaxed(SPMI_PIC_ACC_ENABLE_BIT,
+				       ver_ops->acc_enable(bus, apid));
+		}
+		raw_spin_unlock_irqrestore(&bus->lock, flags);
+	}
 
 	qpnpint_spmi_read(d, QPNPINT_REG_EN_SET, &buf[0], 1);
 	if (!(buf[0] & BIT(irq))) {
 		/*
 		 * Since the interrupt is currently disabled, write to both the
 		 * LATCHED_CLR and EN_SET registers so that a spurious interrupt
 		 * cannot be triggered when the interrupt is enabled
 		 */
@@ -951,16 +982,18 @@ static int qpnpint_irq_domain_activate(struct irq_domain *domain,
 			sid, periph, irq, pmic_arb->ee,
 			bus->apid_data[apid].irq_ee);
 		return -ENODEV;
 	}
 
 	buf = BIT(irq);
 	qpnpint_spmi_write(d, QPNPINT_REG_EN_CLR, &buf, 1);
 	qpnpint_spmi_write(d, QPNPINT_REG_LATCHED_CLR, &buf, 1);
+	writel_relaxed(buf, pmic_arb->ver_ops->irq_clear(bus, apid));
+	qpnpint_clear_unmapped_irqs(bus, apid);
 
 	return 0;
 }
 
 static struct irq_chip pmic_arb_irqchip = {
 	.name		= "pmic_arb",
 	.irq_ack	= qpnpint_irq_ack,
 	.irq_mask	= qpnpint_irq_mask,

---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261217-b4-spmi-pmic-arb-clear-stale-331680ea6670

Best regards,
--  
David Heidelberg <david@ixit.cz>

