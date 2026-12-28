From: Xingjian Du <xingjian.du97@gmail.com>
Subject: [PATCH 0/6] ARM: pxa27x: Device Tree boot and DVFS fixes
Date: Sun, 27 Dec 2026 23:38:38 -0500
Message-Id: <20261227-b4-series-1-pxa27x-fixes-v1-0-a63c1416be8d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAM7nMWsC/yXMQQqDQAyF4atI1g2YWBS9SunC0YzGhcpMlQHx7
 qa6/Hj874AoQSVCkx0QZNeoy2ygVwbd2M6DoPZm4JxLYq7QvfFJkHBNLVcJvSZj7XrvfF54IgH
 L1yD3YPXn+zhubpLu9/+D87wAIMS8L3wAAAA=
X-Change-ID: 20261227-b4-series-1-pxa27x-fixes-9bdfbf03f11e
To: Daniel Mack <daniel@zonque.org>, 
 Haojian Zhuang <haojian.zhuang@gmail.com>, 
 Robert Jarzmik <robert.jarzmik@free.fr>, 
 Russell King <linux@armlinux.org.uk>, Stephen Boyd <sboyd@kernel.org>, 
 Brian Masney <bmasney+clk@redhat.com>, 
 Jerome Brunet <jbrunet+clk@baylibre.com>, Linus Walleij <linusw@kernel.org>, 
 Bartosz Golaszewski <brgl@kernel.org>, 
 Dominik Brodowski <linux@dominikbrodowski.net>
Cc: Arnd Bergmann <arnd@kernel.org>, soc@kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-clk@vger.kernel.org, 
 linux-gpio@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Xingjian Du <xingjian.du97@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798432719; l=3405;
 i=xingjian.du97@gmail.com; s=20261228; h=from:subject:message-id;
 bh=/tePAW/XQE86vyc5Y/QzPgkQ7eXt1FumDuUbzBTsm4g=;
 b=TgCN7yXyRLhXzIYc0XvPNpmYyRHsFdNA6M6fd7T+RDGIq4r5ERg4dGPcaf4LcUSl3JcalTvpy
 LxicEsHO3OTA7iNdUX7fMhMGdRsrjzgSoDPiDQo4OXpKtfwsrueTqfa
X-Developer-Key: i=xingjian.du97@gmail.com; a=ed25519;
 pk=GpFy4vAWEcPF9KpjB4bG0NmCI97UaWCgbQow8i5E0gc=
X-Endpoint-Received: by B4 Relay for xingjian.du97@gmail.com/20261228 with auth_id=2024
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Now that the legacy PXA27x board files have been removed in v7.5, PXA27x
devices such as the Sharp Zaurus SL-C3200 boot solely from Device Tree.
While bringing up a Device Tree port for the SL-C3200, I ran into six
standalone bugs in the core PXA27x clock, GPIO, pinctrl, PCMCIA, and
power-I2C code that prevent a clean DT boot or break peripherals and CPU
frequency scaling.

All six patches are self-contained and apply directly on top of
mainline:

- Patch 1 fixes a clock registration failure: the read-only mux macro
  (MUX_RO_RATE_RO_OPS) provides .set_parent without .determine_rate,
  which the common clock core rejects with -EINVAL, preventing the
  system bus, memory, and LCD clocks from registering.
- Patch 2 fixes the clock parent used to compute PCMCIA/CF card timings:
  pxa27x_membus was parented to lcd_base instead of memory, making card
  wait states up to half as long as required whenever CCCR[A] is set.
- Patch 3 fixes gpio-pxa failing to probe with -EBUSY on DT boots: its
  MMIO range overlaps the direction registers already claimed by
  pinctrl-pxa27x, so it should map its registers without an exclusive
  region request.
- Patch 4 fixes pinctrl-pxa27x leaving LCD data lines (LDD<0..15>) and
  I2S_BITCLK stuck as inputs: the input and output pin functions shared
  the same name and lookup always stopped at the input entry first.
  Giving the output variants distinct *_OUT names makes them selectable
  from DT.
- Patch 5 fixes PCMCIA/CF timing updates during CPU frequency scaling:
  the notifier previously recalculated wait states on CPUFREQ_PRECHANGE
  before speeding up, when clk_get_rate() still returned the old slower
  clock. Moving the update to CPUFREQ_POSTCHANGE ensures timings match
  the new clock rate.
- Patch 6 enables the PXA27x Power I2C controller (PCFR_PI2CEN) during
  pxa27x_init() when /pxabus/i2c@40f00180 is enabled in DT, replacing
  what legacy board files did so the core voltage PMIC is reachable even
  if the bootloader left the bit clear.

Testing:
All patches were cross-compiled for ARMv5 with W=1 (zero new warnings)
and boot-tested in QEMU's terrier (Sharp Zaurus SL-C3200) machine with a
Device Tree kernel, covering LCD output, SD/CF access, power I2C, and
cpufreq-dt transitions. Physical SL-C3200 hardware testing is still
pending.

---
Xingjian Du (6):
      clk: pxa: add determine_rate to muxes that have set_parent
      clk: pxa27x: use the memory clock for the card timing
      gpio: pxa: do not claim the registers shared with the pin controller
      pinctrl: pxa27x: make the LCD and I2S clock output functions selectable
      pcmcia: pxa2xx: update socket timing after every CPU frequency change
      ARM: pxa27x: enable PCFR_PI2CEN when power I2C is enabled in DT

 arch/arm/mach-pxa/pxa27x.c           | 13 +++++++++++++
 drivers/clk/pxa/clk-pxa.h            |  1 +
 drivers/clk/pxa/clk-pxa27x.c         |  2 +-
 drivers/gpio/gpio-pxa.c              | 14 +++++++++++---
 drivers/pcmcia/pxa2xx_base.c         | 29 +++++++++--------------------
 drivers/pinctrl/pxa/pinctrl-pxa27x.c | 34 +++++++++++++++++-----------------
 6 files changed, 52 insertions(+), 41 deletions(-)
---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261227-b4-series-1-pxa27x-fixes-9bdfbf03f11e

Best regards,
--  
Xingjian Du <xingjian.du97@gmail.com>

