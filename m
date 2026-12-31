From: Petr Hodina <petr.hodina@protonmail.com>
Subject: [PATCH v3 00/14] pinephone-pro-rk3399: enable display and USB
 gadget
Date: Thu, 31 Dec 2026 20:23:05 +0100
Message-Id: <20261231-b4-pinephone-pro-defconfig-v3-0-6695bcd44f80@protonmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/42NwQrCMBAFf6Xk7EqStkn15H+IhyZu7IpNSlKLI
 v13U70Igngc3mPmwRJGwsS2xYNFnChR8BnKVcFs1/oTAh0zM8mlElxwMBUM5HHogkcYYoAjOhu
 8oxO4pmwVb3WtlWZZMER0dHvJ94c3p6s5ox0X4/LoKI0h3l/1SSy/v0KTAAF1XTUaGyvVBnd5H
 4PvW7qsbejZUpvkp0/89EngoIw2WNbOIOov3zzPT+IaPn4rAQAA
X-Change-ID: 20261010-b4-pinephone-pro-defconfig-f83a60a75767
To: u-boot@lists.u-boot-project.org
Cc: Simon Glass <sjg@chromium.org>, 
 Philipp Tomsich <philipp.tomsich@vrull.eu>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Quentin Schulz <quentin.schulz@cherry.de>, 
 Peter Robinson <pbrobinson@gmail.com>, Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, Ondrej Jirman <megi@xff.cz>, 
 Petr Hodina <petr.hodina@protonmail.com>, 
 Anatolij Gustschin <ag.dev.uboot@gmail.com>, 
 David Heidelberg <david@ixit.cz>, Rudraksha Gupta <guptarud@gmail.com>, 
 Lukasz Majewski <lukma@nabladev.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798744990; l=3266;
 i=petr.hodina@protonmail.com; s=20260107; h=from:subject:message-id;
 bh=VVpOGVFnZTXBFstOJX+p6Uejep/KezNv77RtB0c0pgc=;
 b=5dXyeeUiGTRsihlbKVUcBdOT+eTA9CAMUapOmfe/+YvKldFBj6xy2oxHXfVCJ9SegR1eKxA8h
 V7fbgDISoFnD/7bXF+ok6kzokWSmTCtU1SrVJxeUOixEh2uGnspCjLN
X-Developer-Key: i=petr.hodina@protonmail.com; a=ed25519;
 pk=3QaVc6AaAu1IsyyH86+LIOOFhD7kCws8Xhe+wwyE7Bg=
X-Endpoint-Received: by B4 Relay for petr.hodina@protonmail.com/20260107 with auth_id=594
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Enable the MIPI-DSI panel and the USB gadget stack on the Pinephone Pro,
together with the buttons, DFU, mass storage and watchdog needed to drive
it without a serial console. The DSI/VOP display code is based on Ondrej
Jirman's tree and was tested on a Pinephone Pro. The volume keys depend on
the "button: adc: implement get_code()" series.

DFU targets the SPI NOR, so the firmware only needs to be flashed once
with rkdeveloptool and can be updated over USB afterwards. The USB
peripheral devicetree change is being sent to Linux first and is not part
of this series.

Rudraksha Gupta please rebase your changes on the v3 and send for review
the button debounce and enter the the MaskROM image.

Signed-off-by: Petr Hodina <petr.hodina@protonmail.com>
---
Changes in v3:
- Drop the USB peripheral devicetree patch, sent to Linux first
https://lore.kernel.org/all/20261231-b4-pinephonepro-uboot-v1-1-7cee52710e32@protonmail.com/
- Drop the VOP clock assignments devicetree patch
- Group SCLK_DPHY_PLL with the other 24 MHz clocks, and implement the
  parents of the VOP dclks instead of ignoring them
- Split the defconfig update into one patch per feature, explain the
  eDP, clk and pause changes
- Add Quentin's Acked-by to the DFU patch
- Link to v2: https://patch.msgid.link/20261011-b4-pinephone-pro-defconfig-v2-0-6b7be35fbee7@protonmail.com

Changes in v2:
- Add USB peripheral mode
- Add the DSI/VOP display stack
- Split into clk, DSI core, lane rate, dphy, display adapter and DTS
- Update defconfig patch
- Define DFU spinor target
- Link to v1: https://patch.msgid.link/20261010-b4-pinephone-pro-defconfig-v1-1-55487e8c269e@protonmail.com

---
Petr Hodina (14):
      clk: rockchip: rk3399: add the clocks the DSI and VOP paths need
      video: dw_mipi_dsi: sync LP command and clock lane handling with Linux
      video: rockchip: dw_mipi_dsi: account for burst mode in the lane rate
      video: rockchip: dw_mipi_dsi: tolerate -ENOENT for the optional dphy
      video: rockchip: dw_mipi_dsi: add a UCLASS_DISPLAY adapter for rk_vop
      configs: pinephone-pro-rk3399: enable the MIPI DSI display output
      configs: pinephone-pro-rk3399: drop the eDP display driver
      configs: pinephone-pro-rk3399: enable the ADC volume keys
      configs: pinephone-pro-rk3399: enable the watchdog
      configs: pinephone-pro-rk3399: enable the USB gadget and DFU
      configs: pinephone-pro-rk3399: enable USB mass storage
      configs: pinephone-pro-rk3399: enable the clk command
      configs: pinephone-pro-rk3399: enable the pause command
      configs: pinephone-pro-rk3399: add a DFU alt setting for the SPI NOR

 configs/pinephone-pro-rk3399_defconfig        | 17 ++++-
 drivers/clk/rockchip/clk_rk3399.c             | 88 ++++++++++++++++++++++++
 drivers/video/dw_mipi_dsi.c                   | 33 ++++++---
 drivers/video/rockchip/dw_mipi_dsi_rockchip.c | 96 ++++++++++++++++++++++-----
 include/configs/pinephone-pro-rk3399.h        |  3 +-
 5 files changed, 210 insertions(+), 27 deletions(-)
---
base-commit: 673981ba9307e7b48ff1ee7882535c1cc86cf49a
change-id: 20261010-b4-pinephone-pro-defconfig-f83a60a75767

Best regards,
--  
Petr Hodina <petr.hodina@protonmail.com>

