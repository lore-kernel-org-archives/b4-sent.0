From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/6] Add the MediaTek MT6983 GPU
Date: Sun, 13 Dec 2026 14:04:37 +0530
Message-Id: <20261213-aries-gpu-v1-0-dce6149d3a96@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqAIBBA4avErBPUqLCrRIt+RpsWJpoRRHdPa
 /nB490Q0BMG6IobPJ4UaLcJoixgXkdrkNGSDJLLRkhRsTHnzLjIlKok11zXbcsh9c6jput79cP
 vEKcN5yMP4HleOFBriG0AAAA=
X-Change-ID: 20261213-aries-gpu-99320f0f5770
To: Daniel Almeida <daniel.almeida@collabora.com>, 
 Alice Ryhl <aliceryhl@google.com>, 
 Boris Brezillon <boris.brezillon@collabora.com>, 
 Steven Price <steven.price@arm.com>, Liviu Dudau <liviu.dudau@arm.com>, 
 Akash Goel <akash.goel@arm.com>, Karunika Choo <karunika.choo@arm.com>, 
 Lukas Zapolskas <lukas.zapolskas@arm.com>, 
 Chris Diamand <chris.diamand@arm.com>, David Airlie <airlied@gmail.com>, 
 Simona Vetter <simona@ffwll.ch>, 
 Maarten Lankhorst <maarten.lankhorst@linux.intel.com>, 
 Maxime Ripard <mripard@kernel.org>, Thomas Zimmermann <tzimmermann@suse.de>, 
 Rob Herring <robh@kernel.org>, Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Jassi Brar <jassisinghbrar@gmail.com>, 
 Nicolas Frattaroli <nicolas.frattaroli@collabora.com>, 
 Ulf Hansson <ulfh@kernel.org>
Cc: dri-devel@lists.freedesktop.org, rust-for-linux@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 linux-pm@vger.kernel.org, phone-devel@vger.kernel.org, 
 Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150878; l=1454;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=PUHcVSQcxX9YxNJ4PBmfIcXFTbGNpx353TjKhoKZRgQ=;
 b=LxHtJE2nUwGGZFhSMasmqrlYolzMnxko0VIC/7ABYPNNXmlIY2eiYxA+7GxjAgOtwiJ8+EFae
 I+DIrS1oZ65AkVH2w6twzjM65mQI9Okq8/bCGrhiKeCIWdXnMAWUtRs
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the Mali-G710 of the MediaTek MT6983 (Dimensity 9000) to the
mtk-mfg power domain and GPUEB mailbox drivers. The MT6983 runs an older
GPUEB firmware with another IPI ABI and shared memory layout, which is
moved into the variant data first.

Tested with panthor on the OnePlus Pad (Mesa needs the G710 id).

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (6):
      dt-bindings: gpu: mali-valhall-csf: Add MT6983
      dt-bindings: mailbox: mediatek,mt8196-gpueb-mbox: Add MT6983
      dt-bindings: power: mediatek,mt8196-gpufreq: Add MT6983
      mailbox: mtk-gpueb: Add MT6983
      pmdomain: mediatek: mtk-mfg: Move the firmware ABI to the variant
      pmdomain: mediatek: mtk-mfg: Add MT6983

 .../bindings/gpu/arm,mali-valhall-csf.yaml         |   5 +-
 .../mailbox/mediatek,mt8196-gpueb-mbox.yaml        |  15 +-
 .../bindings/power/mediatek,mt8196-gpufreq.yaml    |  84 ++++--
 drivers/mailbox/mtk-gpueb-mailbox.c                |  26 +-
 drivers/pmdomain/mediatek/mtk-mfg-pmdomain.c       | 322 +++++++++++++++++++--
 5 files changed, 409 insertions(+), 43 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-gpu-99320f0f5770

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

