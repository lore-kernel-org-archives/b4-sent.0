From: Igor Velkov <iav@iav.lv>
Subject: [PATCH v3 0/2] PCI: rockchip-host: Fix hibernation with endpoints
 in D0
Date: Fri, 18 Dec 2026 01:08:25 +0000
Message-Id: <20261218-b4-rockchip-pcie-hib-v3-0-07d30efb6636@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XNwQ6CMAzG8VchO1uzlgnqyfcwHsYortEA2cyiI
 by7g4OejMf/l/TXSUUOwlEdi0kFThJl6HOUm0I5b/srg7S5FWmqEPEAjYEwuJvzMsLohMFLA1o
 bRts6ow2pfDoG7uS5sudLbi/xMYTX+iXhsv4BEwKC3rUdGefqmquT2LS9J7Voib4CIf4QKAtE7
 PYG0VLZfIR5nt98r36z9wAAAA==
X-Change-ID: 20261119-b4-rockchip-pcie-hib-004e1adc4042
To: Shawn Lin <shawn.lin@rock-chips.com>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>
Cc: Rob Herring <robh@kernel.org>, Heiko Stuebner <heiko@sntech.de>, 
 Brian Norris <briannorris@chromium.org>, Anand Moon <linux.amoon@gmail.com>, 
 linux-pci@vger.kernel.org, linux-rockchip@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2832; i=iav@iav.lv;
 h=from:subject:message-id; bh=I0cBzSeRewAbwY4RpUpaCaIb0SODYNnRc8BivM5o6Yg=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkq7b1nLd3VmSK6dFc3SE6J+rFKd4KSyubrlqmxs24Uz
 /jc/4Gpo5SFQYyLQVZMkWXCIY1bGUuu/vX3MH8AM4eVCWQIAxenAEzE/Q/DP23Jhdt+9NUdsPjn
 6jv7DL/dM93iwP4VxioKzLPlZZX5VjEyrH0sJau28OJckY7zdfP2f3R1aWf82LPncfg2rjcmQpN
 6GAE=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patch 1 keeps the port up across hibernation freeze and suspend-to-idle
when the hierarchy does not allow D3cold, and powers it down and up
again on restore. Patch 2 makes an L2 timeout a warning, as asked in
the v2 review.

Tested with both patches on pci/next 04c8883c61a1, ROCK Pi 4A with a WD
SN770 NVMe: 5 of 5 hibernation cycles restored after a power cut;
3 of 3 hibernation runs with pm_test=core (restore in the same kernel);
s2idle 10 of 10 (NVMe in D3hot, port powered down), and 3 of 3 with
PME_Turn_Off skipped by a debug change, off by default in the tested
kernel, so that the L2 wait times out: the warning is printed, the port
is powered down and comes back. The NVMe was readable after each. Deep
sleep does not resume on this board, so the firmware suspend path is
untested.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
Changes in v3:
- Split the L2 timeout change into patch 2: warn and power the port
  down anyway, as dw_pcie_suspend_noirq() does (Mani)
- Add a TODO and a line in the commit message: wakeup from D3cold is not
  handled (Mani)
- Mask the parent interrupt of the chained INTx handler, made
  IRQ_DISABLE_UNLAZY, while the port is down (Sashiko)
- Mask that parent interrupt instead of writing PCIE_CLIENT_INT_MASK and
  PCIE_CORE_INT_MASK in restore (Mani): the controller may have no
  clocks there, and resume resets the core in rockchip_pcie_init_port()
  before it enables the interrupts again
- Return early from suspend if the port is already down
- Rebase onto pci/next 04c8883c61a1
- Link to v2: https://lore.kernel.org/r/20261211-b4-rockchip-pcie-hib-v2-1-22ec8411a23b@iav.lv

Changes in v2:
- Broadcast PME_Turn_Off only if pci_host_common_d3cold_possible()
  allows D3cold, instead of dropping the freeze and thaw callbacks (Mani)
- Keep powering the port down on firmware suspend
- Keep the callbacks listed one by one, now with freeze and thaw:
  NOIRQ_SYSTEM_SLEEP_PM_OPS() followed by .restore_noirq trips
  -Woverride-init with W=1
- Drop the comment above the pm_ops (Mani)
- Say "Fix" in the subject, add the Fixes tag (Mani)
- Rebase onto pci/next 403f34154288
- Link to v1: https://lore.kernel.org/r/20261119-b4-rockchip-pcie-hib-v1-1-05df24cc77e6@iav.lv

---
Igor Velkov (2):
      PCI: rockchip-host: Fix hibernation with endpoints in D0
      PCI: rockchip-host: Power the port down even if the link does not enter L2

 drivers/pci/controller/Kconfig              |  1 +
 drivers/pci/controller/pcie-rockchip-host.c | 89 ++++++++++++++++++++++-------
 drivers/pci/controller/pcie-rockchip.h      |  2 +
 3 files changed, 72 insertions(+), 20 deletions(-)
---
base-commit: 04c8883c61a1a55b006293d564b21ac55c785517
change-id: 20261119-b4-rockchip-pcie-hib-004e1adc4042

Best regards,
-- 
Igor Velkov <iav@iav.lv>

