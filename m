From: Shashwath <shashwath.manjunath@gmail.com>
Subject: [PATCH 0/6] EDITME: cover title for b4/n94ap-dts
Date: Sat, 12 Dec 2026 09:20:27 -0800
Message-Id: <20261212-b4-n94ap-dts-v1-0-0d0516171be4@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMQQqDMBBA0avIrB1wQgi0VykuYjJpp4tUMipC8
 O5Gu3yL/ysoF2GFZ1eh8CYqv9xAfQfh4/ObUWIzmME4MkQ4WcwP62eMi6JNQ3DkYrLGQ0vmwkn
 2e/ca/9Z1+nJYrgccxwmHIXYbcAAAAA==
X-Change-ID: 20261211-b4-n94ap-dts-4f0c616df42a
To: robh@kernel.org, conor+dt@kernel.org, krzk+dt@kernel.org
Cc: Shashwath <shashwath.manjunath@gmail.com>, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797096036; l=10010;
 i=shashwath.manjunath@gmail.com; s=20261212; h=from:subject:message-id;
 bh=kkDEd/u3wWjrI06QIcJi1lNxPVerdv8Rhsn4KGSkFZc=;
 b=2KfAjZvXIuxNvZGqImG+bC3P6+niEsYbFw+M9W3gT7O1M0Q42ec0jPAe72EKa847WlpYSMf3T
 icb+QmS82pVD9hGZT2H+kgyutJ/Nw8sckZKEWWSwvMs8cohJMvW/SBq
X-Developer-Key: i=shashwath.manjunath@gmail.com; a=ed25519;
 pk=OqQm/YEIYLuONoRtwHHf3VSE6Jg4wn21ww0OWzg6Wgg=
X-Endpoint-Received: by B4 Relay for shashwath.manjunath@gmail.com/20261212 with auth_id=1852
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Signed-off-by: Shashwath <shashwath.manjunath@gmail.com>
---
Shashwath (6):
      ARM: dts: apple: Add Apple iPhone 4S (N94AP / S5L8940X) device tree
      dt-bindings: interrupt-controller: Add Apple AIC1 binding and Makefile
      dt-bindings: apple: Add S5L8940X (A5) and iPhone 4S device bindings
      ARM: apple: Add S5L8940X (A5) SoC and driver support
      dt-bindings: interrupt-controller: Fix apple,aic1 schema and compatible
      ARM: dts: apple: Fix PMD alignment, chosen framebuffer, and aic1 example

 .../devicetree/bindings/arm/apple,s5l8940x.yaml    |   23 +
 .../clock/apple,s5l8940x-pmgr-clk-gate.yaml        |   20 +
 .../bindings/display/apple,s5l8940x-clcd.yaml      |   20 +
 .../bindings/gpu/apple,s5l8940x-sgx.yaml           |   20 +
 .../bindings/i2c/apple,s5l8940x-i2c.yaml           |   20 +
 .../input/touchscreen/apple,z2-multitouch.yaml     |   20 +
 .../bindings/interrupt-controller/apple,aic1.yaml  |   57 +
 .../devicetree/bindings/mfd/apple,pmu-d1881.yaml   |   22 +
 .../bindings/mtd/apple,s5l8940x-fmi.yaml           |   20 +
 .../bindings/phy/apple,s5l8940x-otgphy.yaml        |   20 +
 .../bindings/pinctrl/apple,s5l8940x-gpio.yaml      |   20 +
 .../power/supply/apple,s5l8940x-hdq-battery.yaml   |   20 +
 .../devicetree/bindings/serial/apple,s5l-uart.yaml |   21 +
 .../bindings/soc/apple/apple,s5l8940x-pmgr.yaml    |   20 +
 .../bindings/spi/apple,s5l8940x-spi.yaml           |   20 +
 .../bindings/timer/apple,s5l8940x-wdt-timer.yaml   |   20 +
 .../bindings/usb/apple,s5l8940x-dwc2.yaml          |   20 +
 .../bindings/usb/apple,s5l8940x-ehci.yaml          |   20 +
 arch/arm/Kconfig                                   |    2 +
 arch/arm/Makefile                                  |    1 +
 arch/arm/boot/dts/Makefile                         |    1 +
 arch/arm/boot/dts/apple/Makefile                   |    1 +
 arch/arm/boot/dts/apple/s5l8940x-iphone4s.dts      |  796 +++++++
 arch/arm/include/asm/apple_boot.h                  |   50 +
 arch/arm/kernel/entry-armv.S                       |   10 +
 arch/arm/kernel/smp.c                              |    3 +-
 arch/arm/mach-apple/Kconfig                        |   30 +
 arch/arm/mach-apple/Makefile                       |    4 +
 arch/arm/mach-apple/apple.c                        |  441 ++++
 arch/arm/mach-apple/apple_pmu_clkevt.c             |  271 +++
 arch/arm/mach-apple/apple_sof_clkevt.c             |  201 ++
 arch/arm/mach-apple/apple_wdt_clkevt.c             |  243 ++
 arch/arm/mach-apple/font8x8.h                      |  109 +
 arch/arm/mach-apple/j1_earlyfb.c                   |  171 ++
 arch/arm/mach-apple/p105_fb_dbg.c                  |  212 ++
 arch/arm/mach-apple/p105_fb_dbg.h                  |   22 +
 arch/arm/mach-apple/platsmp.c                      |  224 ++
 arch/arm/mach-apple/pmccntr.c                      |  117 +
 arch/arm/mm/alignment.c                            |    9 +-
 drivers/bluetooth/btbcm.c                          |   15 +-
 drivers/clk/Kconfig                                |    8 +
 drivers/clk/Makefile                               |    1 +
 drivers/clk/clk-s5l8940x-pmgr.c                    |  514 ++++
 drivers/gpu/drm/Kconfig                            |    2 +
 drivers/gpu/drm/Makefile                           |    1 +
 drivers/gpu/drm/apple-sgx/Kconfig                  |   23 +
 drivers/gpu/drm/apple-sgx/Makefile                 |    3 +
 drivers/gpu/drm/apple-sgx/apple_sgx.h              |  249 ++
 drivers/gpu/drm/apple-sgx/apple_sgx_drm.c          | 1378 +++++++++++
 drivers/gpu/drm/apple-sgx/apple_sgx_hw.c           | 2497 ++++++++++++++++++++
 drivers/gpu/drm/apple-sgx/apple_sgx_kms.c          |  756 ++++++
 drivers/i2c/busses/Kconfig                         |    4 +
 drivers/i2c/busses/Makefile                        |    1 +
 drivers/i2c/busses/i2c-s3c2410.c                   |   23 +-
 drivers/i2c/busses/i2c-s5l8940x.c                  |  557 +++++
 drivers/iio/accel/Kconfig                          |    2 +-
 drivers/iio/accel/st_accel.h                       |    1 +
 drivers/iio/accel/st_accel_core.c                  |   91 +
 drivers/iio/accel/st_accel_i2c.c                   |    5 +
 drivers/iio/accel/st_accel_spi.c                   |    5 +
 drivers/input/touchscreen/Kconfig                  |    5 +
 drivers/input/touchscreen/Makefile                 |    1 +
 drivers/input/touchscreen/apple-z2.c               |  808 +++++++
 drivers/irqchip/Kconfig                            |   13 +
 drivers/irqchip/Makefile                           |    1 +
 drivers/irqchip/irq-apple-aic1.c                   | 1078 +++++++++
 drivers/media/platform/Kconfig                     |    1 +
 drivers/media/platform/Makefile                    |    1 +
 drivers/media/platform/apple/Kconfig               |   18 +
 drivers/media/platform/apple/Makefile              |    2 +
 drivers/media/platform/apple/apple-h4isp.c         | 2315 ++++++++++++++++++
 drivers/mfd/Kconfig                                |   15 +
 drivers/mfd/Makefile                               |    1 +
 drivers/mfd/apple-pmu-i2c.c                        |  388 +++
 drivers/mmc/host/Kconfig                           |   11 +
 drivers/mmc/host/Makefile                          |    1 +
 drivers/mmc/host/sdhci-apple-s5l.c                 |  522 ++++
 drivers/mtd/devices/Kconfig                        |   18 +
 drivers/mtd/devices/Makefile                       |    1 +
 drivers/mtd/devices/mtd-apple-h2fmi.c              |  656 +++++
 drivers/mtd/nand/Kconfig                           |    1 +
 drivers/mtd/nand/Makefile                          |    1 +
 drivers/mtd/nand/apple/Kbuild                      |   25 +
 drivers/mtd/nand/apple/Kconfig                     |   34 +
 drivers/mtd/nand/apple/apple_ftl_main.c            |  553 +++++
 drivers/mtd/nand/apple/apple_ppn.c                 | 1417 +++++++++++
 drivers/mtd/nand/apple/apple_ppn.h                 |   45 +
 drivers/mtd/nand/apple/sftl.h                      |  515 ++++
 drivers/mtd/nand/apple/sftl_format.c               |  222 ++
 drivers/mtd/nand/apple/sftl_lwvm.c                 |  152 ++
 drivers/mtd/nand/apple/sftl_map.c                  |   63 +
 drivers/mtd/nand/apple/sftl_mount.c                | 1231 ++++++++++
 drivers/mtd/nand/apple/sftl_port.h                 |   34 +
 drivers/mtd/nand/apple/sftl_write.c                | 1206 ++++++++++
 .../broadcom/brcm80211/brcmfmac/cfg80211.c         |   58 +-
 .../wireless/broadcom/brcm80211/brcmfmac/common.c  |   24 +-
 .../wireless/broadcom/brcm80211/brcmfmac/fweh.c    |   20 +-
 .../wireless/broadcom/brcm80211/brcmfmac/fwil.c    |   40 +
 .../net/wireless/broadcom/brcm80211/brcmfmac/usb.c |  198 +-
 drivers/phy/Kconfig                                |    8 +
 drivers/phy/Makefile                               |    1 +
 drivers/phy/phy-apple-s5l-usb.c                    |  674 ++++++
 drivers/pinctrl/Kconfig                            |    7 +
 drivers/pinctrl/Makefile                           |    1 +
 .../pinctrl/pinctrl-new/pinctrl-s5l8940x-gpio.c    |  541 +++++
 drivers/pinctrl/pinctrl-s5l8940x-gpio.c            |  629 +++++
 drivers/power/supply/Kconfig                       |   16 +
 drivers/power/supply/Makefile                      |    2 +
 drivers/power/supply/apple-hdq-battery.c           |  287 +++
 drivers/power/supply/apple-pmu-charger.c           |  416 ++++
 drivers/regulator/Kconfig                          |    4 +
 drivers/regulator/Makefile                         |    1 +
 drivers/regulator/apple-pmu-pwrsw.c                |  168 ++
 drivers/spi/Kconfig                                |   12 +
 drivers/spi/Makefile                               |    1 +
 drivers/spi/spi-s5l8940x.c                         |  476 ++++
 drivers/tty/serial/Kconfig                         |    2 +-
 drivers/tty/serial/samsung_tty.c                   |   44 +-
 drivers/usb/dwc2/core.c                            |   15 +-
 drivers/usb/dwc2/core_intr.c                       |   14 +
 drivers/usb/dwc2/gadget.c                          |   75 +
 drivers/usb/dwc2/params.c                          |   18 +
 drivers/usb/host/ehci-hub.c                        |   11 +-
 drivers/usb/host/ehci-platform.c                   |    2 +
 drivers/usb/host/ehci.h                            |    3 +
 drivers/video/backlight/Kconfig                    |    7 +
 drivers/video/backlight/Makefile                   |    1 +
 drivers/video/backlight/apple-pmu-wled.c           |  117 +
 fs/hfsplus/Kconfig                                 |    1 +
 fs/hfsplus/Makefile                                |    3 +-
 fs/hfsplus/decmpfs.c                               |  366 +++
 fs/hfsplus/hfsplus_fs.h                            |    7 +
 fs/hfsplus/super.c                                 |    8 +-
 include/linux/apple-pmu-i2c.h                      |   19 +
 include/uapi/drm/apple_sgx_drm.h                   |  263 +++
 init/main.c                                        |   93 +-
 kernel/fork.c                                      |   24 +
 net/bluetooth/hci_event.c                          |   10 +-
 sound/soc/apple/Kconfig                            |   14 +
 sound/soc/apple/Makefile                           |    3 +
 sound/soc/apple/s5l-audio.c                        | 1046 ++++++++
 sound/soc/codecs/Kconfig                           |   17 +
 sound/soc/codecs/Makefile                          |    4 +
 sound/soc/codecs/cs35l19.c                         |  408 ++++
 sound/soc/codecs/cs42l63-seq.h                     |  394 +++
 sound/soc/codecs/cs42l63.c                         | 1220 ++++++++++
 146 files changed, 28561 insertions(+), 44 deletions(-)
---
base-commit: adc218676eef25575469234709c2d87185ca223a
change-id: 20261211-b4-n94ap-dts-4f0c616df42a

Best regards,
--  
Shashwath <shashwath.manjunath@gmail.com>

