From: Minase Ray <nemu1.2500.o.o@gmail.com>
Subject: [PATCH 0/2] memory: Remove child devices on driver unbind
Date: Fri, 18 Dec 2026 03:14:50 +0900
Message-Id: <20261218-memory-remove-children-v1-0-5c248f734472@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMwQ6CMBCE4Vche3aTdkmI+CrGg7SDLJFitkg0h
 He36mnyHebfKMMUmU7VRoZVs86pwB8qCsM13cAai0mcNF78kSdMs73ZyqzgMOg9GhI7tHUvdXS
 dNFTOD0Ovr1/4fPk7P7sRYfnWaN8/D9of/3oAAAA=
X-Change-ID: 20261218-memory-remove-children-0e93f23d0b26
To: Santosh Shilimkar <ssantosh@kernel.org>, 
 Krzysztof Kozlowski <krzk@kernel.org>
Cc: linux-kernel@vger.kernel.org, Minase Ray <nemu1.2500.o.o@gmail.com>, 
 stable@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797531290; l=1158;
 i=nemu1.2500.o.o@gmail.com; s=20261215; h=from:subject:message-id;
 bh=JciEls2jUMfbmCXOf5pSMorIXdNDDFchMyPNq0XE0TA=;
 b=bZBg7WpVnyiG1uoe/hOVO6BrVPgTKPlFjbdENW05+kVPvcP+zZP2NwsGJ8FCCrJX0TC0u/udb
 N6OLdD1DXiZA9ucK3nqV7PmXm/MJunjRmUpLf9ZFBKnci7x7davHxHo
X-Developer-Key: i=nemu1.2500.o.o@gmail.com; a=ed25519;
 pk=9wd0CUTSeF6wZ8XfZxKudI3ko8o+Fe2XFmlv3pc3Q4M=
X-Endpoint-Received: by B4 Relay for nemu1.2500.o.o@gmail.com/20261215 with auth_id=1884
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The TI AEMIF and ARM PL172 memory controller drivers create a platform
device for each chip select child, but their remove callbacks never
remove them. After the controller driver is unbound, the children stay
bound even though the controller has released its clocks and memory. On
ti-aemif, davinci_nand can then use freed data.

Remove the child devices before the controller resources are released.
of_platform_depopulate() cannot be used because the devices come from
the chip select subnodes rather than the controller node.

Tested in User Mode Linux with emulated registers, not on hardware.
Prepared with the help of Claude Code.

Signed-off-by: Minase Ray <nemu1.2500.o.o@gmail.com>
---
Minase Ray (2):
      memory: ti-aemif: Remove child devices on driver unbind
      memory: pl172: Remove child devices on driver unbind

 drivers/memory/pl172.c    | 11 +++++++++++
 drivers/memory/ti-aemif.c | 11 +++++++++++
 2 files changed, 22 insertions(+)
---
base-commit: 18bc3012f24ca15c0650f707cbaf55e49d3d64f8
change-id: 20261218-memory-remove-children-0e93f23d0b26

Best regards,
--  
Minase Ray <nemu1.2500.o.o@gmail.com>

