From: Igor Velkov <iav@iav.lv>
Subject: [PATCH v3 0/2] PCI: meson: Add system suspend/resume support
Date: Sat, 19 Dec 2026 01:17:49 +0000
Message-Id: <20261219-b4-pci-meson-suspend-v3-0-f4496cfb7be6@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNQQ6CMBCF4auQrh3TaQtYV97DuCh0lEkUSKuNh
 nB3CwtdGZf/S+abSUQKTFHsi0kEShx56HPoTSHazvUXAva5hZKqQkQDjYGxZbhRHHqIjzhS70H
 J2u5c3VhbViKfjoHO/FzZ4yl3x/E+hNf6JeGy/gETgoSGtJfGodbSHNil7TWJRUvqKyjEH4LKQ
 uvN2UljS6PlR5jn+Q0FaM9d9wAAAA==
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
 Lucas Tanure <tanure@linux.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=3414; i=iav@iav.lv;
 h=from:subject:message-id; bh=m58dDe77DO1Aasyz9YzsDFxykEE7/ylkmQxHWo1mW4M=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmqtx2ObA7s1UyX3v1/Zc9J/qmy/+JvH69U9vwufv7l0
 9eMMYpPO0pZGMS4GGTFFFkmHNK4lbHk6l9/D/MHMHNYmUCGMHBxCsBEeGczMhxgC2oM+1mRsSFh
 Xc0nZr6DCnlnzS2O8d7aXXBB8qxL2HJGhmdMp3YxJ/DZtUmFKp4uUfry9VzVsgVsvEt/R7387XT
 nJDcA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On SM1 the PCIe controller loses power in system suspend and the driver
has no PM callbacks, so the first config access after resume hangs the
CPU; on ODROID-HC4 s2idle never returns.

Patch 1 moves the PHY power-on and the PHY and controller reset into the
host .init callback and adds a .deinit.  Patch 2 adds noirq
suspend/resume and hibernation callbacks through the DWC helpers.

Tested on ODROID-HC4 (SM1, ASM1061 SATA with an SSD behind the port) on
pci/next 42afe1f0e302 with this series, ASPM at its defaults (L1 on the
Root Port, L0s and L1 on the ASM1061):

  s2idle            10/10
  suspend-to-RAM    30/30 (woken by the VRTC alarm, patched BL301)
  hibernation       10/10 (/sys/power/disk = reboot)

After each cycle the link was back at Gen2 x1 and 64 MiB read from the
SSD.  There was no L2 entry timeout in the log.  The driver was built
in, so it was bound in the kernel that loads the hibernation image; I
have not tested it as a module loaded later.

The test kernel also had:
- N_FTS of the Root Port raised to 255, not posted yet: with the default
  44 the link to the ASM1061 drops after some driver rebinds and resumes
  when L0s and L1 are on, independent of this series
- the RTC interrupt in the HC4 DT and a gpio-shared-proxy fix
- three fixes for hibernation that are not merged yet, for
  irqchip/meson-gpio, meson_uart and the RTL8211F PHY

Not tested on G12A, G12B or AXG.  On AXG both ports share one PHY and
its reset, so .init of one port resets the PHY under the other.  Probe
already does that; resume now repeats it.

Yue, can you confirm that bit 12 of PCIE_CFG0 is apps_pm_xmt_turnoff on
AXG too?

Lucas, patch 2 changed, so I have not carried your Tested-by.  Could you
run v3 on the T7?

Signed-off-by: Igor Velkov <iav@iav.lv>
---
Changes in v3:
- Rebase on pci/next 42afe1f0e302, which removed meson_set_max_payload()
- Set broken_l1ss_resume together with suspend_poweroff, so that nvme
  does not stay in D0 when the link goes down (Sashiko)
- Add a freeze_noirq callback that passes force = true, so that
  restore_noirq programs the controller without a PM domain too
  (Sashiko)
- Read PCIE_CFG0 back between the two writes of the PME_Turn_Off pulse
  (Sashiko)
- Set suspend_poweroff from dev->pm_domain instead of the DT property
  (Sashiko)
- Test with ASPM on, and test hibernation
- Link to v2: https://lore.kernel.org/r/20261211-b4-pci-meson-suspend-v2-0-cd4fa0495430@iav.lv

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

 drivers/pci/controller/dwc/pci-meson.c | 111 +++++++++++++++++++++++++++------
 1 file changed, 92 insertions(+), 19 deletions(-)
---
base-commit: 42afe1f0e3020f9235be74e308c649a25470ac51
change-id: 20261114-b4-pci-meson-suspend-20798a7b9956

Best regards,
-- 
Igor Velkov <iav@iav.lv>

