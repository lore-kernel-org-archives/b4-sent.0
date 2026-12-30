From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v2 0/2] Input: stmpe-keypad - fix out-of-bounds keymap
 accesses
Date: Wed, 30 Dec 2026 16:34:54 +0800
Message-Id: <20261230-stmpe-keypad-keymap-v2-0-6ffdc4d740d6@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAC7CNGsC/32Oyw6CMBBFf8XM2jF0kIeu/A/Doi0jVC00LRIJ4
 d+luDWuJndy7smdIbA3HOC8m8HzaILpuzXQfge6lV3DaOo1AyWUC6IThsE6xgdPTtbxWOmQyoK
 T7JikBWlYm87zzbw367X65vBSd9ZDVEVCycCovOx0G1+/pBGJaGvC0PtpWziKqPw/ZhQosKh1m
 qmcVEn5pbHSPA+6t1Aty/IB3tEoVPMAAAA=
X-Change-ID: 20261229-stmpe-keypad-keymap-287e0540372c
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 linux-arm-kernel@lists.infradead.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 linux-stm32@st-md-mailman.stormreply.com, linux-input@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798619694; l=1197;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=IXeXUe/DFEEONtvCIOGzJzQVYZTuqNdJXCeBsXqIJjg=;
 b=KFOa9c9AzAgv87/NlyQ5jDIGkikbecg1vnA8z50xhtram3Dx5W0I4lBL+wSQE9TqZq1TUGDBn
 Ck70pwrI0UtC8Ep30OPBHmObI3q7O5eGNgvShBWp0gnykjUp5a6o5+G
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The keymap of this driver has room for 8 rows, but STMPE2401 and
STMPE2403 support 12. Patch 1 sizes the keymap for 12 rows and rejects
a larger matrix. The code of patch 2 is unchanged from v1. With patch 1
it ignores only rows 12 to 14.

Patch 2 fixes a bug found with a CodeQL-based static analysis tool that
we are developing. Each case was reproduced in a userspace harness
under AddressSanitizer. Not tested on hardware. Compile-tested with
W=1.

I used an LLM to help write the harness and these patches.

Changes in v2, both from the Sashiko review:
- Patch 1 is new. v1 ignored the valid rows 8 to 11 of STMPE2401 and
  STMPE2403.
- Patch 2 has a Fixes tag.

v1: https://lore.kernel.org/all/20261229-stmpe-keypad-keymap-v1-1-7dc35b62b826@gmail.com/
---
Maoyi Xie (2):
      Input: stmpe-keypad - size the keymap for 12 rows
      Input: stmpe-keypad - ignore key data outside the keymap

 drivers/input/keyboard/stmpe-keypad.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)
---
base-commit: 295899b6fd1b6aac9399e15c3b5d8265c9282389
change-id: 20261229-stmpe-keypad-keymap-287e0540372c

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

