From: Jerome Berclaz <jerome.berclaz@proton.me>
Subject: [PATCH 0/8] ARM: tegra: LP0 warm boot fixes for Tegra20, support
 for Tegra30
Date: Wed, 23 Dec 2026 11:55:32 -0800
Message-Id: <20261223-tegra-lp0-v1-0-635d7889fcad@proton.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXM0QpAMBSA4VfRubaaWciryMXYwZHQzkgt7264/
 OrvD8DoCBnqJIDDk5i2NSJLE+gns44oyEaDkqrIlMqFx9EZsexSVKUuzCCtRqsh9rvDga7v1bS
 /+ehm7P07gPt+AA/fWVFtAAAA
X-Change-ID: 20261223-tegra-lp0-8746af0d4ed4
To: u-boot@lists.u-boot-project.org, Ion Agorria <ion@agorria.com>
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thierry Reding <treding@nvidia.com>, Svyatoslav Ryhel <clamor95@gmail.com>, 
 =?utf-8?q?Jonas_Schw=C3=B6bel?= <jonasschwoebel@yahoo.de>, 
 Peter Geis <pgwipeout@gmail.com>, Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=4414;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=iDohWltcfU2xRH7gyxPy0ZCQKHsXCVh6NtWDGuAXpIA=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNk66iVSi27ZR7b8/L5rkel2Jcb3xu7f1izkaz7Kv19/4
 5SLOx7M6ihlYRDjYpAVU2RhbTBMnX+CLaBQf94hmDmsTCBDGLg4BWAilxIZ/lec/nf2xYGLieER
 DpOKIu+IL/8675pgvFXs8nTP7/tlnFMY/ukznfD/G7979Y8aH01PpoNbDtxz6Uo1ia3bIGtb/+j
 5cmYA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On LP0 (deep sleep) exit, the Tegra boot ROM restores SDRAM from the
PMC scratch registers, then runs the warm boot code that U-Boot
prepared, which restarts the CPU at the kernel's resume address.

On Tegra20 this path did not work with a mainline kernel. Patches 1-4
fix it:

- the PLLM entry of the PLL table had the wrong register layout, so
  SCRATCH2 held CPCON = 0 for the boot ROM (Tegra30 has the same
  entry and gets the same fix);
- the warm boot code wrote to the values of the flow controller
  registers instead of their addresses;
- the encrypted warm boot image was built from the wrong source
  layout, so the boot ROM of ODM production secure devices rejected
  it;
- only SCRATCH2, 4 and 24 were filled. The NVIDIA downstream kernel
  filled the rest itself, which mainline does not, so the boot ROM
  found zero SDRAM timings.

Patches 5-7 add the Tegra30 warm boot code (based on NVIDIA's L4T
U-Boot), share TEGRA_LP0 between both SoCs and pass the warm boot code
to Linux with the "nvidia,lp0-vec" property of the PMC node, which
Linux needs to enter LP0. Patch 8 enables LP0 on the Tegra20 and
Tegra30 boards that have the AES engine enabled.

Tested:
- Microsoft Surface RT (Tegra30, ODM production secure, encrypted and
  signed image): LP0 suspend and resume, waking by RTC alarm, power
  button and lid.
- LG P990 (Tegra20, not fused): LP0 suspend and resume, waking by RTC
  alarm and power button.
- Every patch builds without warnings for seaboard, surface-rt and
  star, and the series for all boards of patch 8.

The series is based on Svyatoslav Ryhel's Tegra tree
(https://codeberg.org/clamor-s/u-boot, master at c4bfc9b4b1b): the
Tegra30 warm boot code reads the SDRAM sets of the BCT through the
BCT layout of "ARM: tegra: Refactor BCT patching process", which is in
that tree.

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
Jerome Berclaz (8):
      ARM: tegra: clock: fix the Tegra20 and Tegra30 PLLM register layout
      ARM: tegra20: warmboot: fix the flow controller register writes
      ARM: tegra: warmboot: encrypt the header fields and the copied code
      ARM: tegra20: warmboot: save the PLLX and SDRAM settings for LP0
      ARM: tegra: move TEGRA_LP0 to the common Kconfig
      ARM: tegra30: add LP0 warm boot support
      ARM: tegra: pass the LP0 warm boot code to Linux
      ARM: tegra: enable LP0 on Tegra20 and Tegra30 boards

 arch/arm/dts/tegra30-microsoft-surface-rt.dts   |   4 +
 arch/arm/include/asm/arch-tegra/warmboot.h      |   5 +
 arch/arm/include/asm/arch-tegra20/tegra.h       |   1 +
 arch/arm/include/asm/arch-tegra30/sdram_param.h | 196 ++++++
 arch/arm/mach-tegra/Kconfig                     |  10 +
 arch/arm/mach-tegra/dt-setup.c                  |  68 +++
 arch/arm/mach-tegra/tegra20/Kconfig             |   5 -
 arch/arm/mach-tegra/tegra20/clock.c             |   4 +-
 arch/arm/mach-tegra/tegra20/warmboot.c          | 327 +++++++++-
 arch/arm/mach-tegra/tegra20/warmboot_avp.c      |   4 +-
 arch/arm/mach-tegra/tegra30/Makefile            |  10 +
 arch/arm/mach-tegra/tegra30/clock.c             |   4 +-
 arch/arm/mach-tegra/tegra30/warmboot.c          | 774 ++++++++++++++++++++++++
 arch/arm/mach-tegra/tegra30/warmboot_avp.c      | 273 +++++++++
 arch/arm/mach-tegra/tegra30/warmboot_avp.h      |  92 +++
 configs/endeavoru_defconfig                     |   1 +
 configs/grouper_defconfig                       |   1 +
 configs/ideapad-yoga-11_defconfig               |   1 +
 configs/mot_defconfig                           |   1 +
 configs/n1_defconfig                            |   1 +
 configs/ouya_defconfig                          |   1 +
 configs/picasso_defconfig                       |   1 +
 configs/qc750_defconfig                         |   1 +
 configs/star_defconfig                          |   1 +
 configs/surface-rt_defconfig                    |   1 +
 configs/transformer_t20_defconfig               |   1 +
 configs/transformer_t30_defconfig               |   1 +
 configs/x3_t30_defconfig                        |   1 +
 include/configs/tegra30-common.h                |   6 +
 29 files changed, 1779 insertions(+), 17 deletions(-)
---
base-commit: c4bfc9b4b1b55c00e15a1761a178fe65de0f8abe
change-id: 20261223-tegra-lp0-8746af0d4ed4

Best regards,
--  
Jerome Berclaz <jerome.berclaz@proton.me>

