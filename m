From: Jiang Tianyou <jiangtianyou189@gmail.com>
Subject: [PATCH v5 0/2] ASoC: Add Maxim MAX98505 speaker amplifier support
Date: Sat, 26 Dec 2026 11:49:05 +0000
Message-Id: <20261226-asoc-max98505-v5-0-d1981aeb8303@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32Py27CMBBFfyXyuq4cP+KYVf8DsRiPx+CqITQOE
 RXKv9cJXaBIZXmlOefeubNMQ6LMdtWdDTSlnPpzCeatYniC85F4CiUzKWRTSyk45B55BzfXGmF
 4o1xsyAsKPrLCXAaK6bb69odHzlf/STgukr+Lgb6vpWh8nDEPmTj2XZfGXSVQerRkbWxBl0YTm
 gDKgtBtSZFsCNqT1Gyxn1Ie++FnHT/Vq+yfnVPNBW8RjFIqolPwcewgfb2X2tU0yZe0LDTousx
 p0USntrR6pustrRZalh9IWh9i2NL6Ja0LrQBDUE5adPaZnuf5FwbhvATCAQAA
X-Change-ID: 20261220-asoc-max98505-639f6eb0edbf
To: krzk+dt@kernel.org, conor+dt@kernel.org, robh@kernel.org, 
 broonie@kernel.org, lgirdwood@gmail.com
Cc: perex@perex.cz, devicetree@vger.kernel.org, tiwai@suse.com, 
 linux-sound@vger.kernel.org, linux-kernel@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798285745; l=2923;
 i=jiangtianyou189@gmail.com; s=default; h=from:subject:message-id;
 bh=FpMTiEGkCZvESfpsZPgTLvMT4Dq/2rJhft0VchhdIa0=;
 b=YpaHRRr/DXKQXTE2dGWpd3q/SBza7XNQDvdqKny2fJUrTnB3iNTVwZc1NkNZxZR/bhNWAysg6
 VQHvdSw9AfIBVBCerS3hdFKrAP7hLUk7iy/+qjdeNj/Uorz1hL3zrDP
X-Developer-Key: i=jiangtianyou189@gmail.com; a=ed25519;
 pk=4uLehdKTyYvyZDq7e33C2k5cY7Jo95krjI//yU5NOKo=
X-Endpoint-Received: by B4 Relay for jiangtianyou189@gmail.com/default with auth_id=1914
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add an I2S playback driver for the MAX98505 with a DAPM-controlled
mono output and speaker gain control. The codec consumes the serial
clocks. Its reference can be BCLK or an external MCLK.

Changes in v5
- Use regmap_write_bits() and mark cache dirty on failed DAI/probe writes.
- In BCLK slave mode, stop programming the MCLK MDLL/M/N dividers (matching
  max98926); keep MDLL/M/N programming for MCLK mode (matching max98925).
- Reject MCLK selection when probe found no MCLK, and manage MCLK across
  active BCLK/MCLK clock switches.
- Guard amp_disable() when already inactive, keep active/hw_dirty state on
  quiesce failures, and unregister the ASoC component before latching
  shutdown and running devm teardown.
- Guard live speaker volume writes in max98505_spk_vol_put() with
  dapm_on && active && !hw_dirty so deferred volume changes apply on the
  next power-up or sync.
- Keep clk_id and missing-MCLK checks effective when set_sysclk() is
  called with freq == 0.
- Serialize DAI callbacks and component probe with the codec mutex.
- Link to v4: https://lore.kernel.org/r/20261221-asoc-max98505-v4-0-3acdd3927c97@gmail.com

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

Sashiko flagged issues in v2 and v4. This revision has not been tested on
hardware.

---
Jiang Tianyou (2):
      ASoC: dt-bindings: maxim,max98505: Describe the speaker amplifier
      ASoC: codecs: Add Maxim MAX98505 speaker amplifier support

 .../devicetree/bindings/sound/maxim,max98505.yaml  |  67 ++
 sound/soc/codecs/Kconfig                           |  12 +
 sound/soc/codecs/Makefile                          |   2 +
 sound/soc/codecs/max98505.c                        | 884 +++++++++++++++++++++
 4 files changed, 965 insertions(+)
---
base-commit: 0c2bc7e77f8a46125d6da37a048612fe7dd4be24
change-id: 20261220-asoc-max98505-639f6eb0edbf

Best regards,
--  
Jiang Tianyou <jiangtianyou189@gmail.com>

