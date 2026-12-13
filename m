From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/6] pmdomain: mediatek: Add MT6983
Date: Sun, 13 Dec 2026 14:03:42 +0530
Message-Id: <20261213-aries-pmdomain-v1-0-325880e0685d@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMyw5AMBCF4VeRWWui07i+iliUDkaipEUk4t0Vy
 y8557/Ak2PyUEUXODrY82IDZBxBN2o7kGATDJhgJlEqod+5WGezzJqtyFUqMStKNKggnFZHPZ9
 fsG5++72dqNveCtz3A0ndWRdyAAAA
X-Change-ID: 20261213-aries-pmdomain-735126892d23
To: Lee Jones <lee@kernel.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: mfd@lists.linux.dev, devicetree@vger.kernel.org, 
 linux-kernel@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-mediatek@lists.infradead.org, linux-pm@vger.kernel.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150822; l=2418;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=FLIY/rKDjETsIbMJszSH29HEe8muXRLJHo+Sb4h5P58=;
 b=7k+MdbdcvlsyIZsyNaXj8GJA3RgBjCwhkZ2jEJXxjGszV1zioUGxG24+qhjHBjLWlN1FujquE
 pfCPFtiz/F7AULrmxqMD4x2Nik4clzIxR+1nIoE3DB9UQy0IdO4AUTm
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the power domains of the MediaTek MT6983 (Dimensity 9000), as found
on the OnePlus Pad: modem, connectivity, the multimedia infrastructure,
the two display domains, the audio DSP infrastructure and audio, the VCP
multimedia processor, camera, and the video decoder and encoder domains.

The common driver needs three things for it: an extra SRAM bank enable
bit on some domains, bus protection blocks that are optional per domain
(the VLPCFG ones are only used by a few domains), and room for the ten
bus protection steps of the multimedia infrastructure domain.

Patch 3 is a fix: when a bus protection step fails during power off, the
steps already enabled were left on, isolating part of the bus of a
domain that stays on. This happened with the VDE1 video decoder domain.

The multimedia infrastructure and display domains are kept on for now:
the SMI, IOMMU and display routing state isn't restored after a power
cycle yet. With the display domain turned off in s2idle, the CRTC timed
out waiting for a vblank on resume.

Tested on the OnePlus Pad: s2idle, the video decoder and encoder,
cameras, and the audio domains turning off when idle.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (6):
      dt-bindings: power: mediatek: Add MT6983 power controller
      pmdomain: mediatek: Support extra SRAM bank enable bits
      pmdomain: mediatek: Undo the bus protection of a failed power off
      pmdomain: mediatek: Allow optional bus protection blocks
      pmdomain: mediatek: Allow ten bus protection steps per domain
      pmdomain: mediatek: Add MT6983 power domains

 .../bindings/mfd/mediatek,mt8195-scpsys.yaml       |   1 +
 .../bindings/power/mediatek,power-controller.yaml  |  22 ++
 drivers/pmdomain/mediatek/mt6983-pm-domains.h      | 346 +++++++++++++++++++++
 drivers/pmdomain/mediatek/mtk-pm-domains.c         |  85 ++++-
 drivers/pmdomain/mediatek/mtk-pm-domains.h         |   7 +-
 include/dt-bindings/power/mediatek,mt6983-power.h  |  22 ++
 6 files changed, 466 insertions(+), 17 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-pmdomain-735126892d23

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

