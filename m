From: Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
Subject: [PATCH 0/2] ARM: dts: ti: omap: overo: WiFi nReset polarity and
 CPU supply
Date: Mon, 21 Dec 2026 15:41:32 -0700
Message-Id: <20261221-overo-fixes-v1-0-7de627965441@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/yXMyw5AQAyF4VeRrk2idUl4FbFwKWphZMpEIt7dY
 Pnl5D8XKDthhSq6wLEXFbsGYBxBP7frxEaGYKCECiRCYz07a0Y5WU2KQ5ZjkY6EJYRic/wNIai
 b33p0C/f7ewH3/QDobxTVbwAAAA==
X-Change-ID: 20261221-overo-fixes-31d45163f219
To: Aaro Koskinen <aaro.koskinen@iki.fi>, 
 Andreas Kemnade <andreas@kemnade.info>, Kevin Hilman <khilman@baylibre.com>, 
 Roger Quadros <rogerq@kernel.org>, Tony Lindgren <tony@atomide.com>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>
Cc: linux-omap@vger.kernel.org, devicetree@vger.kernel.org, 
 stable@vger.kernel.org, Andrey Vyetchnost <andrey.vyetchnost@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797892895; l=1256;
 i=andrey.vyetchnost@gmail.com; s=20261221; h=from:subject:message-id;
 bh=ww/wBABD2uQ05t54ozaj/Lgwseio/6pq2ePh2sPvV2Y=;
 b=rTLFpp0qlTKk/mMLBE/BJIEkwNZDEehMMSNViEOQ3Q9m3fR1emfxjqRZT69uYINGTiuNQyTQ1
 EESKVxb8vzQDuuS8PBjD1X3epyufwcmY00U6gREoUFAtULCK5Uo5Gxt
X-Developer-Key: i=andrey.vyetchnost@gmail.com; a=ed25519;
 pk=BY/vTaNMJOYvKhLwato2Ci6YRKgX5gQp+diwUL2/zlM=
X-Endpoint-Received: by B4 Relay for andrey.vyetchnost@gmail.com/20261221 with auth_id=1954
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two device tree fixes for the Gumstix Overo, found while bringing up an
Overo FE (OMAP3530 ES3.1) on a Tobi with Linux 6.18.

Patch 1 makes the on-board W3CBW003C WiFi work: its nReset regulator
lacks enable-active-high, so enabling it as the vqmmc-supply of mmc2
holds the module in reset and the card never initialises. A 2015 patch
read the same regulator the other way round and changed the GPIO flag
to active low [1]; that was not merged, and it would keep "enabled"
meaning "held in reset".

Patch 2 adds cpu0-supply, so cpufreq raises VDD1 for 550 and 600 MHz
instead of running them at the 1.2 V the TWL4030 starts with.

Both were tested on Linux 6.18.67; they apply unchanged to mainline.

[1] https://lists.infradead.org/pipermail/linux-arm-kernel/2015-October/376698.html

---
Andrey Vyetchnost (2):
      ARM: dts: ti: omap: overo: fix polarity of the WiFi nReset regulator
      ARM: dts: ti: omap: overo: add the CPU supply for voltage scaling

 arch/arm/boot/dts/ti/omap/omap3-overo-base.dtsi | 6 ++++++
 1 file changed, 6 insertions(+)
---
base-commit: f0457033b41dc8e59db6532666f1f9024c1b4418
change-id: 20261221-overo-fixes-31d45163f219

Best regards,
--  
Andrey Vyetchnost <andrey.vyetchnost@gmail.com>

