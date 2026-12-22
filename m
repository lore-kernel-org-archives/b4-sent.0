From: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
Subject: [PATCH v2 0/2] ARM: dts: ti: omap: overo: WiFi nReset and CPU
 supply
Date: Tue, 22 Dec 2026 04:50:02 -0700
Message-Id: <20261222-overo-fixes-v2-0-8543c7e5609c@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/22NwQ6CMBBEf4Xs2Rp2gRI8+R+GA5YF1gglLTYaw
 r9b8OrxZebNrODZCXu4JCs4DuLFThHolIAZmqlnJW1koJQ0EqGygZ1VnbzZqwzbvECddYQVRGN
 2fARRuNU/9q/7g82yT+yNQfxi3ee4C7j3/i8HVKkqW9ZUVrrIc7z2YyPPs7Ej1Nu2fQGOOREOu
 AAAAA==
X-Change-ID: 20261221-overo-fixes-31d45163f219
To: Aaro Koskinen <aaro.koskinen@iki.fi>, 
 Andreas Kemnade <andreas@kemnade.info>, Kevin Hilman <khilman@baylibre.com>, 
 Roger Quadros <rogerq@kernel.org>, Tony Lindgren <tony@atomide.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-omap@vger.kernel.org, devicetree@vger.kernel.org, 
 stable@vger.kernel.org, Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797940205; l=1270;
 i=andrey.vyetchnost@gmail.com; s=20261221; h=from:subject:message-id;
 bh=T2p7k2imql0jLZT1le2qzTS/v7FImCW/9Rxx8mu2uog=;
 b=HgFBSaSfo6cCXQbi6lBcJnuccD28Z+rIrmEf2HQo+7PO3jumznHL1BOBLCB8tsEshgdllJQj3
 F7GPBCzVftqBi4Re6AG3SX4kDUPPBaiQ+FxjQz+PvXaKTocoRNZiMXp
X-Developer-Key: i=andrey.vyetchnost@gmail.com; a=ed25519;
 pk=BY/vTaNMJOYvKhLwato2Ci6YRKgX5gQp+diwUL2/zlM=
X-Endpoint-Received: by B4 Relay for andrey.vyetchnost@gmail.com/20261221 with auth_id=1954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two device tree fixes for the Gumstix Overo, found while bringing up an
Overo FE (OMAP3530 ES3.1) on a Tobi with Linux 6.18.

Patch 1 makes the on-board W3CBW003C WiFi work: its nReset line is
described as a fixed regulator without enable-active-high, used as the
vqmmc-supply of mmc2, so powering up the card holds the module in reset
and it never initialises. It now uses mmc-pwrseq-simple instead.

Patch 2 adds cpu0-supply, so cpufreq raises VDD1 for 550 and 600 MHz
instead of running them at the 1.2 V the TWL4030 starts with.

Both were tested on Linux 6.18.67; they apply unchanged to mainline.

Changes in v2:
- Patch 1: describe nReset with mmc-pwrseq-simple instead of adding
  enable-active-high to the regulator (Andreas Kemnade).
- Patch 2: unchanged.

---
Andrey Vyetchnost (2):
      ARM: dts: ti: omap: overo: use mmc-pwrseq-simple for the WiFi nReset
      ARM: dts: ti: omap: overo: add the CPU supply for voltage scaling

 arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi | 20 +++++++++++---------
 1 file changed, 11 insertions(+), 9 deletions(-)
---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261221-overo-fixes-31d45163f219

Best regards,
--  
Andrey Vyetchnost <andrey.vyetchnost@gmail.com>

