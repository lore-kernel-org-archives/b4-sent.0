From: Daniel Scheller <d.scheller@gmx.net>
Date: Thu, 03 Dec 2026 22:49:10 +0100
Subject: [PATCH] nvme-pci: add NVME_QUIRK_NO_FUA for Kingston KC3000
 w/Phison E18 controller
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261203-nvme-kc3000-nofua-v1-1-6639a5aadcf1@gmx.net>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQqDMBBA0avIrB2YJKDFq5QuYjKx02IsiYog3
 t1Ul2/x/w6Zk3CGrtoh8SpZplig6grc28aBUXwxaNKN0mQwriPj1xkiwjiFxWLvmlZ5G7x5BCj
 dL3GQ7Xo+X7fz0n/Yzf8RHMcJjIw6P3UAAAA=
X-Change-ID: 20261203-nvme-kc3000-nofua-bc671dafd38f
To: Keith Busch <kbusch@kernel.org>, Jens Axboe <axboe@kernel.dk>, 
 Christoph Hellwig <hch@lst.de>, Sagi Grimberg <sagi@grimberg.me>
Cc: linux-nvme@lists.infradead.org, Daniel Scheller <d.scheller@gmx.net>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796334567; l=3083;
 i=d.scheller@gmx.net; s=20261129; h=from:subject:message-id;
 bh=+SGs8eF7ejyTBA2Oa9ziEt3Ud2X3bsUcoH8XLuhqrcQ=;
 b=EpJsEHNfawm173hxk1xT8ljm5GKk3192zv+BFs4YnZz6a450HLjRzgbud7zSvet5jGuWVPja8
 jjCJifmVkusC7IPLw/AzOSqtHDEZET40v75SAXtepRdR1CUE3g0r3fz
X-Developer-Key: i=d.scheller@gmx.net; a=ed25519;
 pk=2LcH+xQ4VWOYJQT3ZdSU/QHVsQ0fbgmqrzjNQvHryDw=
X-Endpoint-Received: by B4 Relay for d.scheller@gmx.net/20261129 with auth_id=1685
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Reports indicate that newer Kingston KC3000 variants using the Phison E18
controller and firmware EIFK51.2 fail to enter low-power states after FUA
writes, resulting in increased idle power consumption and temperatures.

Disabling FUA has been reported to work around this issue.

Apply the existing NVME_QUIRK_NO_FUA quirk for these devices.

Also, add a note to the NVME_QUIRK_NO_FUA definition that FUA may also
cause other issues besides high latency.

Link: https://bugs.launchpad.net/ubuntu/+source/nvme-cli/+bug/2064042
Link: https://unix.stackexchange.com/questions/793790/how-do-i-debug-nvme-ssd-heating-while-idle-when-booting-from-it
Signed-off-by: Daniel Scheller <d.scheller@gmx.net>
---
I personally have three such NVMe drives in use (two 2TB variants running
in a homelab server, one 1TB variant on a Raspberry Pi 5). All three have
firmware EIFK51.2 installed, and all exhibited the same overheating
behavior without NO_FUA:

* After the initial drive initialization and completion of those initial
  write workloads, temperatures remained at 70 degrees Celsius or higher
  even while the drives were idle.
* After applying the NVME_QUIRK_NO_FUA quirk to the KC3000 PCI ID, idle
  temperatures settled at around 30-33 degrees Celsius.
* Temperatures increase normally on disk load but return to normal idle
  levels afterwards.
---
 drivers/nvme/host/nvme.h | 5 +++--
 drivers/nvme/host/pci.c  | 3 ++-
 2 files changed, 5 insertions(+), 3 deletions(-)

diff --git a/drivers/nvme/host/nvme.h b/drivers/nvme/host/nvme.h
index 2543e52d6358..6843d033e3bd 100644
--- a/drivers/nvme/host/nvme.h
+++ b/drivers/nvme/host/nvme.h
@@ -194,8 +194,9 @@ enum nvme_quirks {
 	NVME_QUIRK_ADMIN_PAGE_ALIGN		= (1 << 23),
 
 	/*
-	 * The device is extremely slow on FUA writes but fast on Flush;
-	 * do not advertise FUA so the block layer emulates it.
+	 * The device is extremely slow on FUA writes but fast on Flush, or
+	 * causes other unwanted behavior; do not advertise FUA so the block
+	 * layer emulates it.
 	 */
 	NVME_QUIRK_NO_FUA			= (1 << 24),
 };
diff --git a/drivers/nvme/host/pci.c b/drivers/nvme/host/pci.c
index 076603df01ab..951f65afd3fe 100644
--- a/drivers/nvme/host/pci.c
+++ b/drivers/nvme/host/pci.c
@@ -4449,7 +4449,8 @@ static const struct pci_device_id nvme_id_table[] = {
 	{ PCI_DEVICE(0x2646, 0x2263),   /* KINGSTON A2000 NVMe SSD  */
 		.driver_data = NVME_QUIRK_NO_DEEPEST_PS, },
 	{ PCI_DEVICE(0x2646, 0x5013),   /* Kingston KC3000, Kingston FURY Renegade */
-		.driver_data = NVME_QUIRK_NO_SECONDARY_TEMP_THRESH, },
+		.driver_data = NVME_QUIRK_NO_SECONDARY_TEMP_THRESH |
+				NVME_QUIRK_NO_FUA, },
 	{ PCI_DEVICE(0x2646, 0x5018),   /* KINGSTON OM8SFP4xxxxP OS21012 NVMe SSD */
 		.driver_data = NVME_QUIRK_DISABLE_WRITE_ZEROES, },
 	{ PCI_DEVICE(0x2646, 0x5016),   /* KINGSTON OM3PGP4xxxxP OS21011 NVMe SSD */

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261203-nvme-kc3000-nofua-bc671dafd38f

Best regards,
--  
Daniel Scheller <d.scheller@gmx.net>

