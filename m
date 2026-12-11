From: Arun Iyengar <aiyengar1990@gmail.com>
Subject: [PATCH v4 0/2] arm64: dts: allwinner: h616: Orange Pi Zero2 GPU
 DVFS
Date: Fri, 11 Dec 2026 04:48:11 +0000
Message-Id: <20261211-h616-zero2-dt-v4-0-51730d5bcd90@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3XNTQ6CMBCG4auYrq2ZGaCgK+9hXNRpkRqhpkXiT
 7i7RTeExOWXzPPOW0QbnI1it3qLYAcXne/SyNcrwY3uzlY6k7YgIIWIIBuFSr5s8CRNLzWfcmb
 LWkMtkrkFW7vHt3c4/na8ny6W+ykyXTQu9j48vw8HnO7+tQeUIKEoQJlSQU24P7faXTfsWzG1B
 5prXGpKuqpMBRnUvC2Lpc7mmpY6SxrZkFI5ZcDVXI/j+AGAIBFyOAEAAA==
X-Change-ID: 20261110-h616-zero2-dt-acb4ccecaa0f
To: Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Chen-Yu Tsai <wens@kernel.org>, 
 Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Ryan Walklin <ryan@testtoast.com>, 
 Andre Przywara <andre.przywara@arm.com>
Cc: devicetree@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-sunxi@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796964492; l=2858;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=pp6a/PG0CxdCncwWxLEZPX+rdfEEcPgoZ/JFFnAw+RU=;
 b=k0d7uhBJg60xBDxyKOHyrr1z1/2VufDDIoExsdJOLd8mXi3NyMgaR6HALALczA9zsTnT6tL88
 O21IlODVQhgDmEeI4CkWVfJTSZQXKadi936o/QoKmHLCNAhA/JAiIL4
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Patches 1-4 and 7 of v3 were applied to sunxi/dt-for-7.5 [1]. This
v4 contains the two that were not:

- orangepi-zero2: Keep VDD-SYS at or above 900 mV
- orangepi-zero2: Enable GPU DVFS

GPU_CLK1 note on v3 3/7: with 1/2 the GPU rail of this board stays at
or above 900 mV, and the OPP table allows 420 MHz from 850 mV, so the
400 MHz temporary clock is inside the table here. The divider change
is not part of this series.

Tested on an Orange Pi Zero2 with both patches (900 mV floor): with
the VE at the vendor rate of 624 MHz, 36 Main10 and 72 other 4K decodes
at 82 C and above were bit-exact. One earlier run at 900 mV had 3 of 8
Main10 decodes bad, for a cause that was not found. Control runs with a
lower floor: at 810 mV and the VE at 600 MHz, 6 of 13 4K H.265 decodes
were bit-exact; at 890 mV and 624 MHz one hot (82 C) 4K Main10 decode
was corrupt. The floor is 900 mV, the DCDCC power-on default, rather
than 890 mV. "make CHECK_DTBS=y W=1" gives no new warnings for this
board.

[1] 7d86907c33fb, 05006ae70803, e39ccc7f7493, ce0fd2bf5732,
    e51eaff703b1

These patches were written with Claude (Anthropic); I reviewed and
tested them.

---
Changes in v4:
- Only the two patches not applied from v3, renumbered 1/2 and 2/2,
  rebased on sunxi/dt-for-7.5 2a36207d0e7b.
- 1/2: shorter message, drop the regulator-core sentence (Chen-Yu
  Tsai) and the incorrect vendor BSP sentence; why 900 mV and not
  890 mV, and the test numbers, are in this cover.
- 2/2: drop the driver detail from the message (Chen-Yu Tsai).
- Link to v3: https://patch.msgid.link/20261112-h616-zero2-dt-v3-0-1cd2664230c8@gmail.com

Changes in v3:
- Dropped "orangepi-zero2: Add i2c aliases": the extension connector
  is not covered by the board DT, an overlay that enables a header bus
  can add its alias (Jernej Skrabec).
- Link to v2: https://patch.msgid.link/20261111-h616-zero2-dt-v2-0-88d8030fc975@gmail.com

Changes in v2:
- h616: Add GPU OPP table: use <target target max> voltage triplets
  like the H6 GPU OPP table, so that boards whose GPU supply cannot
  reach an OPP's target voltage lose that OPP instead of running it
  undervolted (found by the Sashiko AI review). No change on the
  Orange Pi Zero2 (AXP305 DCDCC at 900 to 990 mV keeps all ten OPPs).
- Link to v1: https://patch.msgid.link/20261110-h616-zero2-dt-v1-0-05506d760f21@gmail.com

---
Arun Iyengar (2):
      arm64: dts: allwinner: orangepi-zero2: Keep VDD-SYS at or above 900 mV
      arm64: dts: allwinner: orangepi-zero2: Enable GPU DVFS

 arch/arm64/boot/dts/allwinner/sun50i-h616-orangepi-zero2.dts | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)
---
base-commit: 2a36207d0e7b2d347b502f606eb092298d296c33
change-id: 20261110-h616-zero2-dt-acb4ccecaa0f

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

