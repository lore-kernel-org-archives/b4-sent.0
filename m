From: Igor Velkov <iav@iav.lv>
Subject: [PATCH net-next v12 0/5] net: phy: postpone PHY interrupts during
 sleep with MAC-managed PM
Date: Mon, 14 Dec 2026 21:06:46 +0000
Message-Id: <20261214-b4-phylib-mac-pm-irq-v3-v12-0-8fef3c4163a2@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4XS22rEIBAG4FdZvK5FHQ+xV32P0guPXWE3myZBd
 lny7p3mJkkhqYigg5/Dj08ypL6kgbydnqRPtQzl1uKGi5cTCWfXfiVaIh4QwYTmTFjqJe3Oj0v
 x9OoC7a609N+0As1a6SgTD1pmgre7PuVyn+kP0qaRtuk+kk+snMsw3vrH/GaFuf6vjpNRZZlhU
 mUQnL0XV18vdQarXCHA9xH5i3gnwEPO1skNohYExz6iEPE+R69c9ibCBtFrBPYRjQhDQCgGwYs
 tYtbIQSYGkdj4JkvAZrTYIM0KEQedNIgkmw3TyVjNt5nYFQJsH7GIGG8DBOsCYhuEs0XBZV/hm
 AkV2UITpYHM/zB8zZgDhs9/xaZGRTDMLrlM0/QDRpen7vICAAA=
X-Change-ID: 20261029-b4-phylib-mac-pm-irq-v3-f656d4e1c64f
To: Andrew Lunn <andrew@lunn.ch>, Heiner Kallweit <hkallweit1@gmail.com>, 
 Russell King <linux@armlinux.org.uk>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: Thomas Gleixner <tglx@kernel.org>, linux-pm@vger.kernel.org, 
 Maxime Chevallier <maxime.chevallier@bootlin.com>, 
 Lukas Wunner <lukas@wunner.de>, 
 "Rafael J. Wysocki" <rafael.j.wysocki@intel.com>, 
 Wei Fang <wei.fang@nxp.com>, 
 =?utf-8?q?Niklas_S=C3=B6derlund?= <niklas.soderlund@ragnatech.se>, 
 Paul Barker <paul@pbarker.dev>, 
 Florian Fainelli <florian.fainelli@broadcom.com>, 
 Doug Berger <opendmb@gmail.com>, 
 Thangaraj Samynathan <Thangaraj.S@microchip.com>, 
 Shenwei Wang <shenwei.wang@nxp.com>, 
 Haoning Cheng <Haoning.CHENG@cn.bosch.com>, 
 Willem de Bruijn <willemb@google.com>, netdev@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-rockchip@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=4004; i=iav@iav.lv;
 h=from:subject:message-id; bh=5T8+nf89wPlx18SCHTKFaJAQ28VTkZRNTfECV2EJ0qI=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNkKUVnrTPVTSzw/Hw+4rXI7pJeZxSd5fv5ducpF9eeOz
 oisbPzUUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACYyL4+R4e3TOoGql6YuwQHq
 PM49nbZPNEy/ejU9zlT6uPOBsXr8LYb/vqGsRZ5ruKxiX2yzvV2VoXoheOv56yVz32Xf1Dhe+52
 bBQA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the MAC driver manages PHY PM, phylib does not postpone PHY
interrupts during a sleep transition, and the PHY driver's handler can
read the MDIO bus while the MAC has it powered down. On Helios64
(dwmac-rk, RTL8211F) s2idle without Wake-on-LAN hung or reset the board
10 of 10 times:

  watchdog: CPU0: Watchdog detected hard LOCKUP on cpu 1

Patches 1-4 fix the existing postponing: a lost flag update, three
paths that unbalance the line, a failed phy_suspend(), and a lost rerun
behind a nested threaded irqchip. They come from code inspection and
Sashiko review; none was reproduced. Patch 5 postpones the interrupts
of MAC-managed PHYs and keeps a wake line that a postponed interrupt
disabled usable in the noirq phase.

Thomas, patch 5 reads irqd_irq_disabled() and irqd_is_wakeup_armed()
from phylib. Would you rather have a helper in the irq core?

Tested with v11 on net-next d61ae230f2f0; v10 on 7.4-rc5 gave the same
results in longer series:
- Helios64: without Wake-on-LAN, 5 of 5 s2idle cycles suspended and
  resumed; with it, a magic packet woke the board 2 of 2, and under a
  flood of magic packets a postponed packet aborted the suspend 5 of 5,
  2 of them after the interface went down and up.
- ODROID-HC4 (dwmac-meson8b, RTL8211F behind mdio-mux-meson-g12a):
  under the flood a postponed packet aborted the suspend and was
  replayed after stmmac_resume() 5 of 5, 2 of them after down and up;
  without packets 2 of 2 slept until the RTC alarm. Hibernation: under
  the flood 1 of 1 aborted, without it 1 of 1 restored.
- Without the series, Helios64 hung or reset 10 of 10, and ODROID-HC4
  slept through the packets 5 of 5.
Haoning Cheng tested v5 on i.MX6 (fec).

Not covered: closing or opening the interface while the MDIO bus is
powered down; races with other users requesting or freeing a shared
line; a MAC-managed PHY behind a nested threaded irqchip cannot wake
the system after a postponed interrupt. On a level-triggered wake line,
a PHY that keeps a link interrupt asserted aborts every suspend unless
its driver masks it in its suspend callback; on an edge-triggered line,
a magic packet during the transition does not abort it.

Changes in v12:
- patch 5 commit message: phy_interrupt() reports no wakeup only while
  it postpones; a level-triggered wake line still asserted wakes the
  system, an edge consumed during the transition may not; a shared line
  gives its other users no interrupts until the complete callback
  (Sashiko on v11)
- patch 5 comments: the noirq wake line "can" wake the system
- rebased on net-next 5522001ea087: PM ops in the style of
  f1c42c4dd54f ("net: phy: convert mdio_bus_phy_pm_ops to
  DEFINE_SIMPLE_DEV_PM_OPS()"), without __maybe_unused (patches 2, 5)
- Link to v11: https://lore.kernel.org/r/20261207-b4-phylib-mac-pm-irq-v3-v11-0-599e85d37092@iav.lv

Changes in v11:
- net-next instead of net (Maxime)
- shorter commit messages, with how each bug was found and tested
- comments on irq_pm_lock, the direct handler call and MAC-managed
  postponing (Sashiko on v10)
- Link to v10: https://lore.kernel.org/r/20261202-b4-phylib-mac-pm-irq-v3-v10-0-2f938d473f17@iav.lv

---
Igor Velkov (5):
      net: phy: move irq_suspended and irq_rerun out of the bitfield
      net: phy: fix three paths that unbalance a postponed PHY interrupt line
      net: phy: stop postponing PHY interrupts when phy_suspend() fails
      net: phy: run a postponed PHY interrupt handler directly on resume
      net: phy: postpone PHY interrupts during sleep with MAC-managed PM

 drivers/net/phy/phy.c        |  38 +++++++++--
 drivers/net/phy/phy_device.c | 150 ++++++++++++++++++++++++++++++++++++-------
 include/linux/phy.h          |  33 ++++++++--
 3 files changed, 187 insertions(+), 34 deletions(-)
---
base-commit: 5522001ea087422dccd05018e1b7ec9dc1060cd7
change-id: 20261029-b4-phylib-mac-pm-irq-v3-f656d4e1c64f

Best regards,
-- 
Igor Velkov <iav@iav.lv>

