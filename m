From: Igor Velkov <iav@iav.lv>
Subject: [PATCH v2 0/2] PCI: meson: Add system suspend/resume support
Date: Fri, 11 Dec 2026 19:37:15 +0000
Message-Id: <20261211-b4-pci-meson-suspend-v2-0-cd4fa0495430@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNQQ6CMBBFr0Jm7Zi2VBBX3sOwaGGUSbQlHW00h
 LtbuYDL95L//gJCiUngVC2QKLNwDAXMroJhcuFGyGNhMMo0WmuL3uI8MD5IYkB5yUxhRKPa7uh
 a33WHBsp0TnTl95a99IUnlmdMn+0l65/9E8waFXqqR2Wdrmtlz+zy/p6hX9f1C2RwM0u1AAAA
X-Change-ID: 20261114-b4-pci-meson-suspend-20798a7b9956
To: Yue Wang <yue.wang@Amlogic.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Andrew Murray <amurray@thegoodpenguin.co.uk>
Cc: linux-pci@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=1982; i=iav@iav.lv;
 h=from:subject:message-id; bh=AyASR3s1dPsgCRRYUUJjzBqHxUZA3uS+1RXyMdLxpIk=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkyAe/mLAubHTGlVKR31ZejJqdjX+6Pn6NTkvAn8vKK+
 9NXO7Ye7ShlYRDjYpAVU2SZcEjjVsaSq3/9PcwfwMxhZQIZwsDFKQATubyMkeF70f+muekaLacO
 uXzatDJ40XKf1mSt+wteec+cvPr64XJvhv8xayKe+Av4bD1y0fGCB8Pp83aZwtprFm/+fWZxTmz
 lxxp+AA==
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On SM1 the PCIe controller loses power in system suspend and the driver
has no PM callbacks, so the first config access after resume hangs the
CPU; on ODROID-HC4 s2idle never returns.

Patch 1 moves the PHY power-on and the resets into the host .init
callback and adds a .deinit.  Patch 2 adds noirq suspend/resume through
the DWC helpers.

Tested on ODROID-HC4 (SM1, ASM1061 SATA with one disk behind the port)
on pci/next 403f34154288 with this series: 120 suspend-to-RAM and 10
s2idle cycles, the link back at Gen2 x1 after each and the disk
readable after all but one: once, a read right after resume got "LBA
out of range" from the SSD, and the next cycle was fine.  Suspend-to-RAM
woke on the VRTC alarm via a patched BL301; the stock firmware has no
timer wake on this board.

ASPM was disabled on the link.  With L0s and L1 enabled the link to the
ASM1061 drops after some resumes, with v1 of this series as well; I will
handle that separately.

Not tested on G12A, G12B or AXG.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
Changes in v2:
- Rebase on pci/next, which has "PCI: dwc: Skip suspend if the
  'pci->suspended' flag is set"; drop the powered flag (Mani)
- Drop the power-domains check from the PM callbacks; it now only sets
  suspend_poweroff (Mani)
- Pass force = false to dw_pcie_suspend_noirq() and return int from
  .pme_turn_off, as pci/next expects
- Add a Fixes tag to patch 2
- Link to v1: https://lore.kernel.org/r/20261114-b4-pci-meson-suspend-v1-0-be3d04a13304@iav.lv

---
Igor Velkov (2):
      PCI: meson: Power the PHY on and reset the controller in host .init
      PCI: meson: Add system suspend/resume support

 drivers/pci/controller/dwc/pci-meson.c | 92 +++++++++++++++++++++++++++-------
 1 file changed, 73 insertions(+), 19 deletions(-)
---
base-commit: 403f34154288a368cfbf97fc654ecfdb1894b60e
change-id: 20261114-b4-pci-meson-suspend-20798a7b9956

Best regards,
-- 
Igor Velkov <iav@iav.lv>

