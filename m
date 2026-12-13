From: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
Subject: [PATCH 0/2] media: mediatek: vcodec: Encoder fixes
Date: Sun, 13 Dec 2026 14:03:09 +0530
Message-Id: <20261213-aries-vcodec-fixes-v1-0-912e71c0e397@yahoo.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMTQqAIBAG0KvErBNSwUVXiRY6TjUtKrQikO7eV
 MvH91MgU2LK0FYFEp2ceV0Euq4AJ7+MpDiKwTTGaaOt8m9dnbhGQjXwJQhuCGTRRu8syHBL9AW
 y6/rf+Qgz4f4+wX0/2us3B3YAAAA=
X-Change-ID: 20261213-aries-vcodec-fixes-b6fbe3c3da63
To: Tiffany Lin <tiffany.lin@mediatek.com>, 
 Andrew-CT Chen <andrew-ct.chen@mediatek.com>, 
 Yunfei Dong <yunfei.dong@mediatek.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Matthias Brugger <matthias.bgg@gmail.com>, 
 AngeloGioacchino Del Regno <angelogioacchino.delregno@collabora.com>, 
 Hans Verkuil <hverkuil@kernel.org>, 
 Alexandre Courbot <acourbot@chromium.org>
Cc: Mauro Carvalho Chehab <mchehab+huawei@kernel.org>, 
 linux-media@vger.kernel.org, linux-kernel@vger.kernel.org, 
 linux-arm-kernel@lists.infradead.org, linux-mediatek@lists.infradead.org, 
 phone-devel@vger.kernel.org, Venkat Yadlapati <venkat.yadlapati@yahoo.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797150789; l=1079;
 i=venkat.yadlapati@yahoo.com; s=20261023; h=from:subject:message-id;
 bh=sgDXqbab+DR2Mrd+G0XAxzbr17ksR0zHOpc6upbWF7U=;
 b=XSJezSg0QcGqNAnf5EpAR2ntUJFo66z5jEiD0usTmKxCMiyeSrUUyR1dKjKy2zlAdBXP+jA/9
 gJkaGf5+JVGCSV1pfgXPur3Kjf7NV2H9CyTih4iGyX1qSBVD7aWp9gG
X-Developer-Key: i=venkat.yadlapati@yahoo.com; a=ed25519;
 pk=e8KStCtEMvUP1Se/riB/KVnDAQFEVR2Dw2PcuA8/eME=
X-Endpoint-Received: by B4 Relay for venkat.yadlapati@yahoo.com/20261023 with auth_id=1303
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two encoder fixes found while adding the MT6983 VCP encoder: the default
frame rate is inverted, and the first job after the H.264 header skips
the parameter changes of its buffer, and is queued even when the header
fails.

The second patch also changes the behaviour of the MT81xx encoders. I
could only test it on MT6983 (OnePlus Pad), so testing on a Chromebook
would be welcome.

I used an LLM-based coding assistant to help write and split these
patches. I reviewed every change and tested them on the OnePlus Pad.

Signed-off-by: Venkat Yadlapati <venkat.yadlapati@yahoo.com>
---
Venkat Yadlapati (2):
      media: mediatek: vcodec: Fix the default encoder frame rate
      media: mediatek: vcodec: Fix the first job after the H.264 header

 .../media/platform/mediatek/vcodec/encoder/mtk_vcodec_enc.c  | 12 +++++-------
 1 file changed, 5 insertions(+), 7 deletions(-)
---
base-commit: b9e6e52465c9671bf006314041a9f8fd5277f9b1
change-id: 20261213-aries-vcodec-fixes-b6fbe3c3da63

Best regards,
--  
Venkat Yadlapati <venkat.yadlapati@yahoo.com>

