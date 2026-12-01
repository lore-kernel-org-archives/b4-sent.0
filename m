From: Benedikt Lang <ben.lang@hexdev.de>
Date: Tue, 01 Dec 2026 11:36:50 +0100
Subject: [PATCH] ahci: handle non-contiguous implemented ports
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261201-ahci-sparse-ports-v1-1-7d0a17412b57@hexdev.de>
X-B4-Tracking: v=1; b=H4sIAEGjDmsC/x3MQQqEMAxG4atI1gZaK4N6FXHR0d8xGy2JiFC8u
 2WW3+K9TAYVGA1VJsUlJsde4OuK5i3uP7AsxdS45uO96zlus7ClqAZOh57GLiB0Ad8VLah0SbH
 K/X+O0/O8VzUVPmMAAAA=
X-Change-ID: 20261109-ahci-sparse-ports-03e383ebfe4e
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, Benedikt Lang <ben.lang@hexdev.de>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796121471; l=2475;
 i=ben.lang@hexdev.de; s=20261109; h=from:subject:message-id;
 bh=fDFwkER0glge4ZV2QCIvDPbI/595zwY3FFWwHX2Z2BY=;
 b=McrI9CR07NeXIumed9KcZXZd36rABkJaGNJZsLHb1PckxzjesGkFTRYjRlmL4YRb+6KFl9HkP
 Qp50DAw1wdOAWKVSF9fXTst6DwibXi8ilDM9bI68LcSQni2dD2reNEa
X-Developer-Key: i=ben.lang@hexdev.de; a=ed25519;
 pk=sAI976wufcXuKRxDqEBSDhIgiAKwJ4x5Pf2lD8gOoQg=
X-Endpoint-Received: by B4 Relay for ben.lang@hexdev.de/20261109 with auth_id=1459
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

An implemented port can be skipped during SCSI scanning if its
physical port index is outside the range derived from CAP.NP.

This issue was found on a device where only SATA port 1 is
implemented, with an SSD containing the operating system
connected to it. CAP.NP reports 0, which means one supported
port. The existing loop only checks port 0 and misses port 1.

This patch uses fls(port_map) to include the highest implemented
port index in the initialization and scan range. The range is
determined using the larger value of CAP.NP + 1 and fls(port_map).

Tested on hardware with non-contiguous SATA ports, where ports
0 and 2 are not implemented and only port 1 is implemented.
With this change, U-Boot successfully detects the SSD on port 1
during SCSI scanning.

Build-tested with mainline U-Boot using qemu_arm64_defconfig.

The Linux kernel AHCI platform driver uses a similar approach
to determine the port range. See ahci_platform_init_host() in
drivers/ata/libahci_platform.c.

Signed-off-by: Benedikt Lang <ben.lang@hexdev.de>
---
 drivers/ata/ahci.c | 9 ++++++++-
 1 file changed, 8 insertions(+), 1 deletion(-)

diff --git a/drivers/ata/ahci.c b/drivers/ata/ahci.c
index 38e953ee79cef8773de82bd88199d297a3a133a5..4de13fd7a47bf3726278a68fb7aac3ca852489fc 100644
--- a/drivers/ata/ahci.c
+++ b/drivers/ata/ahci.c
@@ -188,7 +188,14 @@ static int ahci_host_init(struct ahci_uc_priv *uc_priv)
 	uc_priv->cap = readl(mmio + HOST_CAP);
 	uc_priv->port_map = readl(mmio + HOST_PORTS_IMPL);
 	port_map = uc_priv->port_map;
-	uc_priv->n_ports = (uc_priv->cap & 0x1f) + 1;
+
+	/*
+	 * CAP.NP reports the number of supported ports, while PI may contain
+	 * non-contiguous physical port numbers. Account for the highest
+	 * implemented port when determining the initialization and scan range.
+	 */
+	uc_priv->n_ports = max_t(unsigned int, (uc_priv->cap & 0x1f) + 1,
+				 fls(port_map));
 
 	debug("cap 0x%x  port_map 0x%x  n_ports %d\n",
 	      uc_priv->cap, uc_priv->port_map, uc_priv->n_ports);

---
base-commit: ece349ade2973e220f524ce59e59711cc919263f
change-id: 20261109-ahci-sparse-ports-03e383ebfe4e

Best regards,
-- 
Benedikt Lang
﻿hexDEV GmbH

ben.lang@hexdev.de
https://hexdev.de

Sitz der Gesellschaft:  Stuttgart
Registergericht: Amtsgericht Stuttgart, HRB 777539
Anschrift: Sautterweg 20, 70565 Stuttgart
Geschäftsführer: Christoph Fritz, Konstantin Hristozov
USt-IdNr.: DE340452004

