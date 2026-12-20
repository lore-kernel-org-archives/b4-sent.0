From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v2 0/2] ASoC: Add Maxim MAX98505 speaker amplifier support
Date: Sun, 20 Dec 2026 14:54:13 +0000
Message-Id: <20261220-asoc-max98505-v2-0-a411258c5f93@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/3WOQQ6CMBREr0L+2prSAgVX3sO4+G1/oUZEWyQaw
 90t4NblS2bezAciBU8RDtkHAk0++uGWQOwyMB3eWmLeJgbBRZULwRnGwbAeX01d8pJVsnEVaU5
 WO0ideyDnX6vvdN44PvWFzLhIfolAj2caGrcYaIzEzND3fjxk3AhtFCnlaizSYmkri1IhL+pEj
 pS1hSZRwGLvfByH8F7PT/kq+/NzyhlntcFSSulMI/HY9uiv+zQL53mevxtl1cwIAQAA
X-Change-ID: 20261220-asoc-max98505-639f6eb0edbf
To: broonie@kernel.org, krzk+dt@kernel.org, conor+dt@kernel.org, 
 lgirdwood@gmail.com, robh@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, linux-sound@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797778453; l=1264;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=fSUpYvL9DyXZRUCNh/GRKIzsPbfUB6kxfQ1bjHzXq+s=;
 b=+KHW2aynRqVlKuYMdszqnFkHN8h9K4YMpXA2ywlaPeAdCiw4u8dAViszqxUi8OHgGA0/dWN5v
 v0mx48pj2ZxA+sd+DERXY/xFVjsfyViYmvSkORO6TP5A3LGA+ceZ3AG
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an I2S playback driver for the MAX98505 with a DAPM-controlled
mono output and speaker gain control.

Changes in v2
- Describe the supplies, optional MCLK and interrupt.
- Validate the signed volume before conversion and accept clock release.
- Separate DAPM locking from power-up rollback and name the I2C ID field.
- Link to v1: https://lore.kernel.org/r/20261220-asoc-max98505-v1-0-8ca5333fc93a@gmail.com

OpenAI Codex (GPT-6) assisted with review, code, commit messages and
local validation. These revisions have not been tested on hardware.

Signed-off-by: Jiang Tianyou <jiangtianyou189@gmail.com>
---
Jiang Tianyou (2):
      ASoC: dt-bindings: maxim,max98505: Describe the speaker amplifier
      ASoC: codecs: Add Maxim MAX98505 speaker amplifier support

 .../devicetree/bindings/sound/maxim,max98505.yaml  |  67 +++
 sound/soc/codecs/Kconfig                           |  12 +
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/max98505.c                        | 598 +++++++++++++++++++++
 4 files changed, 679 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-asoc-max98505-639f6eb0edbf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

