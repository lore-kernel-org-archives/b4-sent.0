From: Igor Velkov <iav@iav.lv>
Subject: [PATCH v3 0/2] PCI: dwc: meson: Raise N_FTS and advertise the
 matching L0s exit latency
Date: Tue, 22 Dec 2026 05:04:08 +0000
Message-Id: <20261222-b4-pci-meson-n-fts-v3-0-5f84858b41d5@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0K6dozT0kpdeQ/jAsogk2ghLWk0h
 LtbWBgXxuX7yXt/FpECUxSnYhaBEkcefAa1K4Tra38j4DazkAdpUKKFpoTRMTwoDh48dFOExlK
 tzJEqbazI4hio4+cWvVwz9xynIby2j4Tr+jeXEBCMtpWmrkJ06sx12t+TWFtJfvkSf/oy+1q3V
 pdGO+Xsx1+W5Q3b+IK28QAAAA==
X-Change-ID: 20261219-b4-pci-meson-n-fts-b9ea367e8569
To: Yue Wang <yue.wang@Amlogic.com>, 
 Lorenzo Pieralisi <lpieralisi@kernel.org>, 
 =?utf-8?q?Krzysztof_Wilczy=C5=84ski?= <kwilczynski@kernel.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, Rob Herring <robh@kernel.org>, 
 Bjorn Helgaas <bhelgaas@google.com>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Kevin Hilman <khilman@baylibre.com>, Jerome Brunet <jbrunet@baylibre.com>, 
 Martin Blumenstingl <martin.blumenstingl@googlemail.com>, 
 Heiko Stuebner <heiko@sntech.de>, Hanjie Lin <hanjie.lin@amlogic.com>, 
 Jingoo Han <jingoohan1@gmail.com>
Cc: linux-pci@vger.kernel.org, linux-amlogic@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-kernel@vger.kernel.org, 
 Lucas Tanure <tanure@linux.com>, 
 Krishna Chaitanya Chundru <krishna.chundru@oss.qualcomm.com>, 
 Shawn Lin <shawn.lin@rock-chips.com>, linux-rockchip@lists.infradead.org, 
 stable@vger.kernel.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2550; i=iav@iav.lv;
 h=from:subject:message-id; bh=qCQuyZDBX6IPS8TP8AW0Lj/yv3Rl8Rfvf+DP3J/+iu4=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNlaLGdjrPK9+RY93BE5L2fr+z15v1W2uwisK22eJm29f
 9+DYLnHHaUsDGJcDLJiiiwTDmncylhy9a+/h/kDmDmsTCBDGLg4BWAi78IYGRraZ3etbHApKtnz
 8+PZi4bSblP3NCrOi341IWjmty6HP5cZGQ5JHJ2dW75jo7ufrtjDmkNrtzFGZedUKp1e0xsS+sH
 hPgsA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On ODROID-HC4 the SATA controller drops off the PCIe link with ASPM L0s
and L1 on, because the Amlogic Root Port asks for too few FTS.  Patch 2
raises N_FTS and advertises an L0s exit latency that covers it; patch 1
lets a DWC driver set that latency next to N_FTS.

This is the N_FTS change that the cover letter of the meson PCIe suspend
series v3 mentions; it does not depend on that series.

The 1700 rounds with 255 in patch 2 were run with L0s on and the old
latency.  With v3, L0s stays off on ODROID-HC4: 200 rebinds, then 3
s2idle, 5 suspend-to-RAM and 3 hibernation cycles (on top of the suspend
series), no loss and no error in AER.  The Root Port reads back L0SEL 7
after each part.

On SM1 the common clock N_FTS field of PORT_AFAC (bits 23:16) still
reads 44 after the write; the other two N_FTS fields read 255.

The 6.18 backport of patch 1 needs dw_pcie_find_capability() instead of
dw_pcie_get_pcie_cap(); I will send it.

With L0s on, the Root Port logged a Replay Timer Timeout in every round I
checked, with N_FTS 44, 128, 192 and 255, and with 255 mostly a replay
number rollover too; with L1 alone there was none.  I do not know which
end of the link is at fault.

Tested on one board with one endpoint, at 5 GT/s only.  I have no G12A,
G12B or AXG board to try it on.  If you have one and see a device drop
off the link with ASPM on, please try this series.

Yue, which N_FTS does Amlogic recommend for this controller?

---
Changes in v3:
- Program the L0s exit latency in dw_pcie_setup() instead of in the meson
  driver: new patch 1 (Shawn)
- Link to v2: https://lore.kernel.org/r/20261221-b4-pci-meson-n-fts-v2-1-55d95465c3c9@iav.lv

Changes in v2:
- Keep N_FTS and the L0s exit latency in match data (Krishna)
- Advertise an L0s exit latency of more than 4 us instead of 2 us to
  4 us: 255 FTS take 4.08 us at 2.5 GT/s (Sashiko)
- Link to v1: https://lore.kernel.org/r/20261219-b4-pci-meson-n-fts-v1-1-65985ef811c3@iav.lv

---
Igor Velkov (2):
      PCI: dwc: Let drivers set the advertised L0s exit latency
      PCI: meson: Raise N_FTS and advertise the matching L0s exit latency

 drivers/pci/controller/dwc/pci-meson.c       | 23 +++++++++++++++++++++++
 drivers/pci/controller/dwc/pcie-designware.c |  9 +++++++++
 drivers/pci/controller/dwc/pcie-designware.h |  1 +
 3 files changed, 33 insertions(+)
---
base-commit: 42afe1f0e3020f9235be74e308c649a25470ac51
change-id: 20261219-b4-pci-meson-n-fts-b9ea367e8569

Best regards,
-- 
Igor Velkov <iav@iav.lv>

