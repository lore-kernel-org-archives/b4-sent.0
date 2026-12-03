From: Igor Velkov <iav@iav.lv>
Subject: [PATCH v3 0/2] rockchip: Double the dw_mmc card clock in the mmc
 driver
Date: Thu, 03 Dec 2026 22:59:20 +0000
Message-Id: <20261203-rk3568-sdmmc-clk-v3-0-8dc993f6078f@iav.lv>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAEj0EWsC/32Nyw6CMBBFf4V07RhmChRc+R/GRSmDNLxMaxoN4
 d8tLIwL4/Lc5Jy7CM/OshenZBGOg/V2niLIQyJMp6cbg20iC0qpQMQUXC/zogTfjKMBM/RQ5bU
 xmhWRUiJqd8etfe7JyzVyZ/1jdq/9IeC2/okFBISsJOY6ozZXeLY6HIcgtlKgL1v+sglS0KXCK
 mNZt6n52Ou6vgF1Nuqw6wAAAA==
To: Quentin Schulz <u-boot@0leil.net>, Jonas Karlman <jonas@kwiboo.se>
Cc: Peng Fan <peng.fan@nxp.com>, Jaehoon Chung <jh80.chung@samsung.com>, 
 Tanmay Kathpalia <tanmay.kathpalia@altera.com>, 
 Lukasz Majewski <lukma@nabladev.com>, Tom Rini <trini@konsulko.com>, 
 Kever Yang <kever.yang@rock-chips.com>, 
 Elaine Zhang <zhangqing@rock-chips.com>, 
 Massimo Pegorer <massimo.pegorer+oss@gmail.com>, 
 u-boot@lists.u-boot-project.org, Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3365; i=iav@iav.lv;
 h=from:subject:message-id; bh=z7CoPlxr8wSfmxQ9OEQQqIwusIU+x5G+RZsXyy5Ojv8=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNmCXzztuRauaumqlqph+a+dw2c641Sy/h4njrSqv1f/t
 vQfMJzTUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACay6AjDX7kV+VIxTudObf+y
 /J19Yl3Zl6Pd4uE9Ht0TNuj8T/j3K4Hhf2jw3tlxYTZrfvOwvCvoevfix+2y+Q8Dyzk6HGRtVy7
 zYAAA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The CLKGEN unit of the Rockchip dw_mmc controllers divides the input
clock cclkin by 2 to make the CIU clock. Thirteen clock drivers hide
it by setting twice the requested rate, the newer ones do not, and
there the card runs at half the requested clock.

v1 doubled the rate in the RK3568 clock driver. As Jonas and Quentin
asked, this version requests twice the card clock in rockchip_dw_mmc
and drops the doubling from the clock drivers, in one commit. Patch 1
only prepares the RK3568 clock driver for the rates this asks for.

U-Boot proper with this series was chainloaded from the installed
U-Boot and read 512 MiB from an SD card in high speed mode; the CRC32
is the same as without the series:

- RK3568, ODROID-M1: 44.5 s without, 22.3 s with; the clk_sdmmc0
  parent goes from 50 MHz to 100 MHz
- RK3328, ROCK64: 23.2 s both; CLKSEL_CON30 stays 0x105
- RK3399, Helios64, with the board patch from the list on top: 22.7 s
  both; CLKSEL_CON16 stays 0x105

On ODROID-M1, with SPL and U-Boot of this series written to the SD
card and the SPI SPL erased, the board boots from the card after a
reboot and after a power cycle. eMMC and SDIO were not tested.

Built for one board of each SoC that enables the driver: evb-rk3036,
mk808, evb-rk3128, rock, evb-rk3229, firefly-rk3288, rock-pi-s-rk3308,
rock64-rk3328, evb-px5, rock-pi-4-rk3399, evb-px30, elgin-rv1108,
sonoff-ihost-rv1126, generic-rk3528, odroid-m1-rk3568, generic-rk3576,
generic-rk3588.

By the code, RK3506, RK3528, RK3576 and RK3588 now run the card at
the requested clock instead of half of it. I have none of them.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
Changes in v3:
- Reword the RK3288_CLKGEN_DIV comment and the commit message of
  patch 2: CLKGEN divides cclkin by 2 to make the CIU clock (Massimo)
- Link to v2: https://lore.kernel.org/r/20261130-rk3568-sdmmc-clk-v2-0-a87194e3bf0c@iav.lv

Changes in v2:
- Request twice the card clock in rockchip_dw_mmc and drop the doubling
  from the thirteen clock drivers that had it (Jonas, Quentin)
- RK3568: keep only the parent selection, as a separate patch
- Link to v1: https://lore.kernel.org/r/20261110-rk3568-sdmmc-clk-v1-1-482eeb42f571@iav.lv

---
Igor Velkov (2):
      clk: rockchip: rk3568: Select an SD/SDIO parent for any rate
      rockchip: Move the dw_mmc clock doubling into the mmc driver

 drivers/clk/rockchip/clk_px30.c   |  9 ++++-----
 drivers/clk/rockchip/clk_rk3036.c |  7 +++----
 drivers/clk/rockchip/clk_rk3066.c |  7 +++----
 drivers/clk/rockchip/clk_rk3128.c |  5 ++---
 drivers/clk/rockchip/clk_rk3188.c |  7 +++----
 drivers/clk/rockchip/clk_rk322x.c |  7 +++----
 drivers/clk/rockchip/clk_rk3288.c |  5 ++---
 drivers/clk/rockchip/clk_rk3308.c |  9 ++++-----
 drivers/clk/rockchip/clk_rk3328.c |  9 ++++-----
 drivers/clk/rockchip/clk_rk3368.c |  6 +++---
 drivers/clk/rockchip/clk_rk3399.c | 12 +++---------
 drivers/clk/rockchip/clk_rk3568.c | 29 ++++++++---------------------
 drivers/clk/rockchip/clk_rv1108.c |  8 ++++----
 drivers/clk/rockchip/clk_rv1126.c | 11 +++++------
 drivers/mmc/rockchip_dw_mmc.c     |  5 ++++-
 15 files changed, 55 insertions(+), 81 deletions(-)
---
base-commit: 55e5c6c34c519947641c3a02e449f09a6c5e8fad
change-id: 20261110-rk3568-sdmmc-clk-95bccae72277

Best regards,
-- 
Igor Velkov <iav@iav.lv>

