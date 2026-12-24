From: Nizat Mikayilli <nacht@dxdmail.cc>
Subject: [PATCH v2 0/5] Input: s6sy761 - add support for ST FTS1BA90A
Date: Thu, 24 Dec 2026 18:16:14 +0100
Message-Id: <20261224-b4-s6sy761-fts1ba90a-v2-0-f6aa24a08f4d@dxdmail.cc>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/4WNTQ6CMBBGr0Jm7Zi2IlBX3sOwGPojkyiYDiEQw
 t2tXMDle8n3vg0kJA4Ct2KDFGYWHocM5lSA62l4BmSfGYwyldaqwa5EqWStK41xEt2RVYSGnC2
 pbnwwV8jTTwqRlyP7aDP3LNOY1uNl1j/7JzhrVGit7S4uUmyMv/vFv4lfZ+eg3ff9C7RicpC5A
 AAA
X-Change-ID: 20261108-b4-s6sy761-fts1ba90a-2ac94a78de25
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>, 
 Henrik Rydberg <rydberg@bitmath.org>, Rob Herring <robh@kernel.org>, 
 Krzysztof Kozlowski <krzk+dt@kernel.org>, 
 Conor Dooley <conor+dt@kernel.org>, Andi Shyti <andi.shyti@kernel.org>, 
 Andi Shyti <andi@etezian.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 devicetree@vger.kernel.org, David Heidelberg <david@ixit.cz>, 
 Paul Menzel <pmenzel@molgen.mpg.de>, 
 Lukas Timmermann <foss@timmermann.space>, 
 Nizat Mikayilli <nacht@dxdmail.cc>, 
 Krzysztof Kozlowski <krzysztof.kozlowski@oss.qualcomm.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798132576; l=1858;
 i=nacht@dxdmail.cc; s=20261004; h=from:subject:message-id;
 bh=NKMHT64cHxTzHnJgIp8fFWqqtQA9doSBDd65S/DK4Fg=;
 b=fUXUMEImFIr3bcw69eACD+WYE2zda4e282xK55GOVOax0l+jGMR6qPwsqlC7MlX2TP1+t2ACu
 SGxAkBWi1XrBtj4O5jUAbBKVR1pbdvh4Qa7kaooYRrOoepNQmPE5QSS
X-Developer-Key: i=nacht@dxdmail.cc; a=ed25519;
 pk=Kay3P3pOJq5klUD+0/I8QX8JGOh0CeQXEwRVv7CMm4k=
X-Endpoint-Received: by B4 Relay for nacht@dxdmail.cc/20261004 with auth_id=1111
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The ST FTS1BA90A in the Samsung Galaxy Tab S9 Wi-Fi speaks the S6SY761
protocol, so this series adds it to s6sy761. Patches 1 and 2 are
standalone fixes. The touchscreen node for the tablet will be sent
separately.

I tested it on the tablet, including unbind/bind, and suspend and resume
with pm_test. VDD never goes off there, so a cold power-on is untested. I
don't have a device with an S6SY761, so for that chip it is only
compile-tested.

The firmware in the Galaxy Tab A 10.1 (SM-T510) uses 8-byte events and is
not supported yet.

This conflicts with "Input: s6sy761 - add SPI support for the S6SY791" by
Lukas Timmermann, which splits the driver and changes the same binding. I
can rebase if that goes in first.

Signed-off-by: Nizat Mikayilli <nacht@dxdmail.cc>
---
Changes in v2:
- Wait for the boot complete event before the reset (Paul Menzel)
- Patch 5: name the scan mode bytes, reword the message
- Pick up Acked-by tag
- Rebase on input/next
- Link to v1: https://lore.kernel.org/r/20261108-b4-s6sy761-fts1ba90a-v1-0-999b3cfaf82d@dxdmail.cc

---
Nizat Mikayilli (5):
      Input: s6sy761 - apply the touchscreen inversion and swap properties
      Input: s6sy761 - check the multitouch axis ranges
      dt-bindings: input: samsung,s6sy761: Add ST FTS1BA90A
      Input: s6sy761 - move chip differences into per-chip data
      Input: s6sy761 - add support for ST FTS1BA90A

 .../input/touchscreen/samsung,s6sy761.yaml         |   6 +-
 drivers/input/touchscreen/Kconfig                  |   3 +-
 drivers/input/touchscreen/s6sy761.c                | 204 ++++++++++++++++-----
 3 files changed, 169 insertions(+), 44 deletions(-)
---
base-commit: a64dae82a55e429f1d6ffa57bd15aefab98f7ff4
change-id: 20261108-b4-s6sy761-fts1ba90a-2ac94a78de25

Best regards,
-- 
Nizat Mikayilli <nacht@dxdmail.cc>

