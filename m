From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH 0/2] ASoC: Add Maxim MAX98505 speaker amplifier support
Date: Sun, 20 Dec 2026 09:10:46 +0000
Message-Id: <20261220-asoc-max98505-v1-0-8ca5333fc93a@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/y2NwQ6DIBAFf8XsuSSICOqvNB4WWFqaqC1gY2L89
 9La4yTz5u2QKAZKMFQ7RHqHFJa5QH2pwN5xvhELrjAILlQtBGeYFssm3Pqu5S1TTe8VGU7OeCi
 bZyQftl/vOp6cVvMgm7+RvxHptZajfGpgMBGzyzSFPFTcCmM1ae07lOWxdcpho5HLrpAn7Zw0J
 CSMx/EBtRInt70AAAA=
X-Change-ID: 20261220-asoc-max98505-639f6eb0edbf
To: broonie@kernel.org, lgirdwood@gmail.com, robh@kernel.org, 
 conor+dt@kernel.org, krzk+dt@kernel.org
Cc: tiwai@suse.com, perex@perex.cz, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797757846; l=1213;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=aQByxTKqCeQ2zf+JEk466m9w3tWxBRiR95DK2P7tmvU=;
 b=ygiCOkK95pwVaWRD8LUeaPqWHGdiPqSncskefSDLV1D+IB1lbNiiszbGBKwS6i2NcLxkEusxK
 BvwZdBm0xHrADniuWmA6krDIsCCDNTjRvEJhaAsaZZmtJynC72Lvhb3
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the MAX98505 binding and an I2S playback driver. The amplifier
consumes BCLK and frame sync, accepts an explicit slot ratio and
exposes a DAPM-managed mono speaker with a volume control.

OpenAI Codex (GPT-6) assisted with a review of kernel conflicts,
matching, error paths and submission rules, then revised the code,
bindings and commit messages. Checks included git apply, checkpatch,
arm64 W=1 object builds and targeted DT schema validation. These
revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      ASoC: dt-bindings: maxim,max98505: Describe the speaker amplifier
      ASoC: codecs: Add Maxim MAX98505 speaker amplifier support

 .../devicetree/bindings/sound/maxim,max98505.yaml  |  48 ++
 sound/soc/codecs/Kconfig                           |  12 +
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/max98505.c                        | 589 +++++++++++++++++++++
 4 files changed, 651 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-asoc-max98505-639f6eb0edbf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

