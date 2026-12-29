From: Alexander Sowarka <alexander.sowarka@linaro.org>
Date: Tue, 29 Dec 2026 19:35:43 -0300
Subject: [PATCH] PCI: dwc: wait for the MSI status clear before handling
 the interrupt
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-dwc-msi-ack-v1-1-f6d9f4a07134@linaro.org>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyNL3ZTyZN3c4kzdxORsXVPzVMukRAtTQ8NUEyWgjoKi1LTMCrBp0bG
 1tQDvVmD7XQAAAA==
X-Change-ID: 20261229-dwc-msi-ack-57e9ba8511e4
To: Jingoo Han <jingoohan1@gmail.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Rob Herring <robh@kernel.org>, Bjorn Helgaas <bhelgaas@google.com>, 
 Marc Zyngier <maz@kernel.org>
Cc: linux-pci@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alexander Sowarka <alexander.sowarka@linaro.org>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798583755; l=2260;
 i=alexander.sowarka@linaro.org; s=20261210; h=from:subject:message-id;
 bh=mBswCoqlzDDGmxUacLnuyZ/74homT55grNl9a+7fHYc=;
 b=fL2zlnhInccT9ZFZbHYiJnWJ3oEoooS3x2flaRAq6okbJbvIydoawl3RIX4Jc8loNFJ7xJAEw
 +XwFQRJAFUkDOidXAAMUkSJcHvMpG5lGR1B4PbzdJmI5FVrzk1Chhc5
X-Developer-Key: i=alexander.sowarka@linaro.org; a=ed25519;
 pk=oSYh11wid4qEzMbs6O8yuMq1qKM1+nALtONn8UHAEbA=
X-Endpoint-Received: by B4 Relay for alexander.sowarka@linaro.org/20261210 with auth_id=1826
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

dw_pci_bottom_ack() clears the MSI status bit, but nothing waits for the
write to complete. The device's handler can run before the write reaches
the controller. If the device raises the same MSI again after its handler
has looked for work, the late write clears that MSI as well and it is
lost.

With an NVMe SSD on a Qualcomm SM8550 and the MSI interrupt handled by a
fast core (Cortex-X3), this shows up as

  nvme nvme0: I/O tag 109 (b06d) QID 3 timeout, completion polled

and the request hangs for 30 s. Only the last request before a queue
goes idle is affected, otherwise the next interrupt picks up the
completion.

Read the status register back so that the write has completed before the
device's handler runs.

Fixes: 3f7bb2ec20ce ("PCI: dwc: Move interrupt acking into the proper callback")
Cc: stable@vger.kernel.org
Signed-off-by: Alexander Sowarka <alexander.sowarka@linaro.org>
---
Measured on a Qualcomm SM8550 with v6.18. By default its MSI interrupt is
handled by a little core (Cortex-A510), where I could not reproduce the
loss. I saw it after moving the interrupt to a faster core, which needs an
additional patch that is not in mainline. The missing wait is in common
code, so platforms that handle the interrupt on a fast core by default may
be affected without that patch.
---
 drivers/pci/controller/dwc/pcie-designware-host.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/pci/controller/dwc/pcie-designware-host.c b/drivers/pci/controller/dwc/pcie-designware-host.c
index 869a39107a81..d7ac375c3b18 100644
--- a/drivers/pci/controller/dwc/pcie-designware-host.c
+++ b/drivers/pci/controller/dwc/pcie-designware-host.c
@@ -155,6 +155,9 @@ static void dw_pci_bottom_ack(struct irq_data *d)
 	bit = d->hwirq % MAX_MSI_IRQS_PER_CTRL;
 
 	dw_pcie_writel_dbi(pci, PCIE_MSI_INTR0_STATUS + res, BIT(bit));
+
+	/* Read back to ensure the clear has landed, or it may drop a new MSI */
+	dw_pcie_readl_dbi(pci, PCIE_MSI_INTR0_STATUS + res);
 }
 
 static struct irq_chip dw_pci_msi_bottom_irq_chip = {

---
base-commit: 6628e7d4c6b25c8d18f1345e3a20d21829aae7e4
change-id: 20261229-dwc-msi-ack-57e9ba8511e4

Best regards,
-- 
Alexander Sowarka <alexander.sowarka@linaro.org>

