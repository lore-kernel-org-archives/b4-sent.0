From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v3 0/2] ASoC: Add Maxim MAX98505 speaker amplifier support
Date: Mon, 21 Dec 2026 00:34:55 +0000
Message-Id: <20261221-asoc-max98505-v3-0-a27a0e27bdfd@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Oy27CMBREfyXyukaOH7HDqv+BWFxfX4NRQ6gdI
 iqUf68JLLopyyPNnJk7K5QTFbZt7izTnEoazxXUR8PwCOcD8RQqMylk10opOJQR+QC33hlheKf
 62JEXFHxktXPJFNNt9e32Ty5XfyKcHpJXItP3tQ5NzxjzUIjjOAxp2jYCpUdL1kYHui6a0AVQF
 oR2lSLZELQnqdnDfkxlGvPPen5uV9k/P+eWC+4QjFIqYq/g8zBA+trU2dU0y7dtWdug23rHoYm
 9+tteluUXbMosfUYBAAA=
X-Change-ID: 20261220-asoc-max98505-639f6eb0edbf
To: krzk+dt@kernel.org, broonie@kernel.org, lgirdwood@gmail.com, 
 robh@kernel.org, conor+dt@kernel.org
Cc: tiwai@suse.com, perex@perex.cz, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, linux-sound@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797813296; l=1700;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=/q+XUjyBJP28SznrzxkqgskcuS570Y9KN0luL9VADFI=;
 b=ogr1VPrEABYjbL5p4jQqZoGMlEDl4zEl9hLjwC/UmMfLARuJqJ5fOcJLASQYjr2HK+iK/oYCn
 ujN3zqYee0VDLUonLr40nPjknT2jygbz6yzPyeowPWg81t5aubfPqEL
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an I2S playback driver for the MAX98505 with a DAPM-controlled
mono output and speaker gain control. The codec consumes the serial
clocks. Its reference can be BCLK or an external MCLK.

Changes in v3
- Enable supplies before the first I2C access.
- Manage the optional MCLK over the stream lifetime and select the
  source together with its dividers, independently of set_fmt().
- Cache configuration across system sleep and mute on shutdown.
- Link to v2: https://lore.kernel.org/r/20261220-asoc-max98505-v2-0-a411258c5f93@gmail.com

Changes in v2
- Describe the supplies, optional MCLK and interrupt.
- Validate the signed volume before conversion and accept clock release.
- Separate DAPM locking from power-up rollback and name the I2C ID field.
- Link to v1: https://lore.kernel.org/r/20261220-asoc-max98505-v1-0-8ca5333fc93a@gmail.com

Sashiko flagged issues in v2. OpenAI Codex (GPT-6) assisted with
review, code, commit messages and local testing. The changes were
built on v7.4-rc7. They have not been tested on hardware.

---
Jiang Tianyou (2):
      ASoC: dt-bindings: maxim,max98505: Describe the speaker amplifier
      ASoC: codecs: Add Maxim MAX98505 speaker amplifier support

 .../devicetree/bindings/sound/maxim,max98505.yaml  |  67 ++
 sound/soc/codecs/Kconfig                           |  12 +
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/max98505.c                        | 699 +++++++++++++++++++++
 4 files changed, 780 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-asoc-max98505-639f6eb0edbf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

