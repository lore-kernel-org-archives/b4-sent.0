From: Erik Peterson <emcp@enser.io>
Date: Mon, 21 Dec 2026 08:10:53 +0000
Subject: [PATCH] phy: mediatek: hdmi: Make the bias current properties
 optional
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-b4-mtk-hdmi-phy-bias-v1-1-0854a5a1a80e@enser.io>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/zWOyw6CMBBFf4V07URogIC/Ylz0MdjRUEinGgjpv
 9tqXJ6b+zoEYyBkcakOEfBNTIvP0JwqYZzydwSymYWsZd/IZgDdwhyf4OxMsLodNCmGXtV26Ka
 x7UYrcnQNONH2rb3efswv/UATS1dxaMUIOihvXJEKnj1uEf5DxeSI4xL2ci6l9AFKbwIQrAAAA
 A==
X-Change-ID: 20261218-b4-mtk-hdmi-phy-bias-6a0d85f9459d
To: Chun-Kuang Hu <chunkuang.hu@kernel.org>, 
 Philipp Zabel <p.zabel@pengutronix.de>, 
 Chunfeng Yun <chunfeng.yun@mediatek.com>, Vinod Koul <vkoul@kernel.org>, 
 Neil Armstrong <neil.armstrong@linaro.org>, 
 Manivannan Sadhasivam <mani@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>
Cc: dri-devel@lists.freedesktop.org, linux-mediatek@lists.infradead.org, 
 linux-arm-kernel@lists.infradead.org, linux-phy@lists.infradead.org, 
 linux-kernel@vger.kernel.org, Erik Peterson <emcp@enser.io>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797840653; l=1885;
 i=emcp@enser.io; s=ultron; h=from:subject:message-id;
 bh=G3Gs92+/1TlR3PBMGTNDxbMAtOlg9A+9eyvnwfYnDjk=;
 b=SreJQoUVEBMWsMzf90Y5z8LRYccg8gvplxSCaGEwyH3OZQWf4kXpUxwrycokl2VjgaOJGC4Vk
 XOXzyRP0/O1B1rCr0miyOxuqKZevgE3952Cl7/cCr8wC6ERL58lHn7Z
X-Developer-Key: i=emcp@enser.io; a=ed25519;
 pk=5sG48Lul+Vn7OzXu3VZrCWk5uvEFPYMXYnAV0TZR/tY=
X-Endpoint-Received: by B4 Relay for emcp@enser.io/ultron with auth_id=1598
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The binding lists mediatek,ibias and mediatek,ibias_up as optional, with
defaults, but the driver fails to probe without them. Use the defaults.

Prepared with help from an AI coding assistant.

Fixes: 8f83f26891e1 ("drm/mediatek: Add HDMI support")
Signed-off-by: Erik Peterson <emcp@enser.io>
---
Tested on an Amazon Fire HD 7 (2014, MT8135) running next-20261218 with
further MT8135 patches that are not posted yet. The kernel was started by
kexec from the vendor 3.10 kernel; a cold boot was not tested. The
PHY now probes without the two properties. HDMI output was not tested with
a display.
---
 drivers/phy/mediatek/phy-mtk-hdmi.c | 7 +++++--
 1 file changed, 5 insertions(+), 2 deletions(-)

diff --git a/drivers/phy/mediatek/phy-mtk-hdmi.c b/drivers/phy/mediatek/phy-mtk-hdmi.c
index d063fc787c28..a5034e96d04c 100644
--- a/drivers/phy/mediatek/phy-mtk-hdmi.c
+++ b/drivers/phy/mediatek/phy-mtk-hdmi.c
@@ -142,14 +142,17 @@ static int mtk_hdmi_phy_probe(struct platform_device *pdev)
 		return dev_err_probe(dev, PTR_ERR(hdmi_phy->pll),
 				    "Failed to register PLL\n");
 
+	/* Both are optional; these are the defaults in the binding */
+	hdmi_phy->ibias = 0xa;
 	ret = of_property_read_u32(dev->of_node, "mediatek,ibias",
 				   &hdmi_phy->ibias);
-	if (ret < 0)
+	if (ret < 0 && ret != -EINVAL)
 		return dev_err_probe(dev, ret, "Failed to get ibias\n");
 
+	hdmi_phy->ibias_up = 0x1c;
 	ret = of_property_read_u32(dev->of_node, "mediatek,ibias_up",
 				   &hdmi_phy->ibias_up);
-	if (ret < 0)
+	if (ret < 0 && ret != -EINVAL)
 		return dev_err_probe(dev, ret, "Failed to get ibias_up\n");
 
 	dev_info(dev, "Using default TX DRV impedance: 4.2k/36\n");

---
base-commit: 1c7085b7b1c1af7a491a7c8275f02acb853e4045
change-id: 20261218-b4-mtk-hdmi-phy-bias-6a0d85f9459d

Best regards,
--  
Erik Peterson <emcp@enser.io>

