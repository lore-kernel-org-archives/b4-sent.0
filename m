From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v4 0/2] ASoC: Add Maxim MAX98505 speaker amplifier support
Date: Mon, 21 Dec 2026 13:27:26 +0000
Message-Id: <20261221-asoc-max98505-v4-0-3acdd3927c97@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32PQW7DIBBFr2KxLhUewOCseo8qiwGGhKqOW3CsR
 JHvXux0EUVql1+a9/6fGyuUExW2a24s05xKGk81qJeG+SOeDsRTqJmBgK4FEBzL6PmAl95qoXk
 n+9iRExRcZJX5yhTTZfO97++5nN0H+WmV/F5k+j7Xoul+xhwW4n4chjTtGuHBeUPGRIuqNurQB
 ZQGhbI1RTIhKEeg2Go/pjKN+bqNn9tN9sfOueWCW49aShl9L/HtMGD6fK21m2mGf2moNKq2zrF
 ex14+0/KRbp9pudJQfyAwLsTwSC/L8gMJC590hAEAAA==
X-Change-ID: 20261220-asoc-max98505-639f6eb0edbf
To: lgirdwood@gmail.com, krzk+dt@kernel.org, broonie@kernel.org, 
 robh@kernel.org, conor+dt@kernel.org
Cc: perex@perex.cz, tiwai@suse.com, linux-sound@vger.kernel.org, 
 linux-kernel@vger.kernel.org, devicetree@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797859646; l=2064;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=Om/dUVfbyvfyZ1EhQGInBsJwZr/AcGHe7MY+/uZNfw8=;
 b=N9maatSpG2O9IXQ0+Tjw+yjUXkwYXaJBeb6B5U2EVC7CFYRdoNdbSMj9z4YXQT47Zc4cd11Qp
 /e5FuKwhv9LC+NhuyPWzCeoJw4ZMJF6bh4ihswYGb/CpJGyS/yYnTsc
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an I2S playback driver for the MAX98505 with a DAPM-controlled
mono output and speaker gain control. The codec consumes the serial
clocks. Its reference can be BCLK or an external MCLK.

Changes in v4
- Keep MCLK until the output has been muted and powered down.
- Quiesce the amplifier for sleep and restore the requested path and
  gain on resume, including after a failed I2C transfer.
- Drop a redundant include and collect the binding review tag.
- Link to v3: https://lore.kernel.org/r/20261221-asoc-max98505-v3-0-a27a0e27bdfd@gmail.com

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
 sound/soc/codecs/max98505.c                        | 722 +++++++++++++++++++++
 4 files changed, 803 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-asoc-max98505-639f6eb0edbf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

