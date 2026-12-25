From: Ricardo Pardini <ricardo@pardini.net>
Subject: [PATCH RFC 0/6] rockchip: Make the download key usable on newer
 SoCs
Date: Sat, 26 Dec 2026 00:24:31 +0100
Message-Id: <20261226-rockchip-download-key-v1-0-8820397a9455@pardini.net>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC/7LmsC/yWMywrCMBQFf6WctRfyEEW3gh/gVlzE5GqvlaQkP
 lpK/92oyxmYmVA4CxdsmwmZX1IkxQp60cC3Ll6ZJFSGUWaljV5STr7zrfQU0jvekwvU8UgbVsp
 ZZ+06aNS2z3yR4fc94rDf4fSX5Xm+sX98j5jnD3rA8aJ+AAAA
X-Change-ID: 20261214-rockchip-download-key-9e00a3a337d1
To: u-boot@lists.u-boot-project.org
Cc: Tom Rini <trini@konsulko.com>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Quentin Schulz <u-boot@0leil.net>, Ricardo Pardini <ricardo@pardini.net>, 
 Jonas Karlman <jonas@kwiboo.se>, Johan Jonker <jbx6244@gmail.com>, 
 Tianling Shen <cnsztl@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=5585; i=ricardo@pardini.net;
 h=from:subject:message-id; bh=XhgYz1gxFhF2XnJtqqg803Lel7e1+QCNzFbwzK8ARW0=;
 b=owEBbQGS/pANAwAKATteP+Oex+3pAcsmYgBrLvsx0TCvnn/xg0CREAk6mRXednwYh5nDNOBHC
 JGpwNfnE3CJATMEAAEKAB0WIQSsGCMM9q/qytxIiJM7Xj/jnsft6QUCay77MQAKCRA7Xj/jnsft
 6cPGB/9LRKiUSw73KJZ5dDO591fUP/hbIY8nL+HnG9aX8pd6P5OW9xR/NSyG16OVPTkvKKkoYPU
 1fT7NArwMh/acuoD+dUGtYZHw2zOieuAJmHQNe35NUUY9hk+2mSYXTAUBMEnHKVV+StiV4/Rvg1
 Qdj9ZMos0ZvkceWBIwOf8A4qo2AhjuQIPWHlT8QahHA3uJYk3307AYKTIFQcWZC5LgjpxKpDVoW
 jIRv5Nb32oHubZeFZF7TPmBuXzo4cBfwiCcMup5z6j/z57Dv2pk9z75ZCGr2IjIhgBDhsbv8SoR
 LpFYVldEbWDEBfxVrjvNk6JGI/pgfEEICTv97cLQmENdFM8p
X-Developer-Key: i=ricardo@pardini.net; a=openpgp;
 fpr=AC18230CF6AFEACADC4888933B5E3FE39EC7EDE9
X-Endpoint-Received: by B4 Relay for ricardo@pardini.net/default with auth_id=588
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

This RFC continues Jonas's "Reset to bootrom download mode on hang"
RFC [1] and Tianling's download key fix [2], and tries to address most
of the review comments on both. It might be doing too much at once,
but the idea is to show how the pieces could fit together; I'm happy to
split it or drop parts.

The starting point: holding the Recovery key at power-on on a
Mekotronics R58X-Pro (RK3588) with mainline U-Boot does not get the
board into MaskROM mode. Two things are in the way:

- The download key is not found: rockchip_dnl_key_pressed() looks for
  an ADC device named "saradc*", but the node is "adc@..." in newer
  device trees, and its 0-30 threshold was written for a 10-bit SARADC,
  while RK3576/RK3588 have 12-bit and RV1126B/RK3538 13-bit ones.

- Once the key is found, U-Boot writes BOOT_BROM_DOWNLOAD and resets,
  but the board just boots again (in a loop, as long as the key is
  held): TF-A leaves SOC_CON1 set, so the global reset clears the boot
  mode register before the DDR init blob gets to check it. Clearing
  SOC_CON1 first, as in [1], fixes this; confirmed at the U-Boot prompt
  with:

    => mw.l 0xfd58a004 0xffff0000; mw.l 0xfd588080 0xef08a53c; reset

  (the host then sees 2207:350b). This does not depend on the TF-A in
  use, mainline or vendor, nor on the DDR blob version.

Patches 1-2 are Jonas's RFC [1], split in two: the SOC_CON1 fix, now
as a per-SoC hook, and the reset to MaskROM mode on hang, now disabled
by default and not enabled in the generic defconfigs, as asked in the
review of [1]. The hang part is otherwise independent of the rest, but
it stays as patch 2 because it introduces the reset-to-download-mode
helper that patch 3 reuses.

Patches 3-5 follow the review of [2]: simply matching any Rockchip
SARADC would start sampling channel 1 on boards where it was never
read, so the existing behavior stays the default and boards opt in,
either:

- with a recovery-button in /options/u-boot, a phandle (not a path, as
  asked by Quentin in [3]) to a button from the board's upstream DTS;
  a path reference in the -u-boot.dtsi gives that phandle without
  needing a label, or
- with Kconfig options for the SARADC channel and threshold, scaled to
  the SARADC resolution (or in mV).

The key can also run ums or rockusb instead of resetting to MaskROM
mode, chosen in Kconfig or per board in /options/u-boot.

Patch 6 documents it all next to the MaskROM mode section.

The new /options/u-boot properties (recovery-button, recovery-action,
recovery-action-args) would go into dt-schema's options/u-boot.yaml,
next to boot-led and activity-led (Quentin's binding question in [3]);
I'd send that separately. A board using recovery-button (the R58X-Pro)
would follow once its DT is in dts/upstream.

Jonas, about your work in progress: the series applies cleanly on your
rk3506 and ci-clk branches, and only has small context conflicts with
rk3562 (rk3568.c, rk3588.c and the mach-rockchip Makefile, all in
patches 1-2). With a U-Boot TPL as the first stage, the SOC_CON1 clear
is still needed.

Tested on a Mekotronics R58X-Pro (RK3588), with the recovery-button
in its -u-boot.dtsi and U-Boot loaded over USB (an older U-Boot on the
eMMC): with the Recovery key held, U-Boot resets straight back into
MaskROM mode; without it, boot continues:

  download key: button-recovery pressed
  download key pressed, entering download mode ...
  resetting ...
  [MaskROM mode, loaded over USB again]
  download key: button-recovery released

The ums action was tested the same way, with recovery-action = "ums":
the eMMC shows up on the host as a USB disk (with the board's
usbdp_phy0 fixes in its -u-boot.dtsi).

Also tested on a Mekotronics R35 (RK3539, 13-bit SARADC), with
patches 1-5 on top of v2027.01-rc5 and Jonas's RK3538 work, U-Boot on
the eMMC and the recovery-button in its -u-boot.dtsi: with the key
held at power-on, U-Boot resets into MaskROM mode (the host sees
2207:351b); without it, boot continues. No SOC_CON1 clear is needed
there, the flag survives the reset. (The R35 reads 91 pressed, 8190
released with the plain SARADC channel option.)

[1] https://lore.kernel.org/r/20240202001221.531207-1-jonas@kwiboo.se
[2] https://lore.kernel.org/r/20260610030154.173455-1-cnsztl@gmail.com
[3] https://lore.kernel.org/r/d1471aa7-dc32-45f6-93d0-e55fb278945b@cherry.de

I used Claude for review and research of related threads on lore.

---
Jonas Karlman (2):
      rockchip: Keep boot mode register across the download mode reset
      rockchip: Reset to BootROM download mode on hang

Ricardo Pardini (4):
      rockchip: boot_mode: Add download key actions
      rockchip: boot_mode: Add opt-in SARADC download key
      rockchip: boot_mode: Support a recovery button in /options/u-boot
      doc: rockchip: Document the download key options

 arch/arm/include/asm/arch-rockchip/boot_mode.h |   7 +
 arch/arm/mach-rockchip/Kconfig                 |  91 +++++++++++
 arch/arm/mach-rockchip/Makefile                |   7 +-
 arch/arm/mach-rockchip/boot_mode.c             | 215 ++++++++++++++++++++++++-
 arch/arm/mach-rockchip/rk3568/rk3568.c         |  13 ++
 arch/arm/mach-rockchip/rk3588/rk3588.c         |  15 ++
 doc/board/rockchip/rockchip.rst                |  41 +++++
 7 files changed, 379 insertions(+), 10 deletions(-)
---
base-commit: 76e22b74997a8346a8b63cb51d92fb73041d01a3
change-id: 20261214-rockchip-download-key-9e00a3a337d1

Best regards,
--  
Ricardo Pardini <ricardo@pardini.net>

