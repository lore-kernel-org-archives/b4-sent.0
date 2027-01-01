From: Maoyi Xie <maoyixie.tju@gmail.com>
Subject: [PATCH v3 0/2] Input: stmpe-keypad - fix out-of-bounds keymap
 accesses
Date: Fri, 01 Jan 2027 14:09:23 +0800
Message-Id: <20270101-stmpe-keypad-keymap-v3-0-62ca78e3e65d@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABNDN2sC/33Oyw6CMBAF0F8xXTumDE9d+R/GRR8DVC2QFomE8
 O9S3GhCXDW3uXNyJ+bJGfLstJuYo8F40zZLiPc7pmrRVARGL5khxyxCPILvbUdwp7ETOjxWdIB
 FTjxNeJyjYstl56g0r1W9XD/ZP+WNVB+o0JDCE0gnGlWHry00VEK1Nr5v3bguHKJA/h8zRBBBr
 lWcygxlgdm5ssI8Dqq1LIwZ8MuI+baBwCErS60SnSdc/xjzPL8BgW249jcBAAA=
X-Change-ID: 20261229-stmpe-keypad-keymap-287e0540372c
To: Dmitry Torokhov <dmitry.torokhov@gmail.com>
Cc: linux-input@vger.kernel.org, linux-arm-kernel@lists.infradead.org, 
 linux-stm32@st-md-mailman.stormreply.com, 
 Alexandre Torgue <alexandre.torgue@foss.st.com>, 
 Maxime Coquelin <mcoquelin.stm32@gmail.com>, 
 Maoyi Xie <maoyixie.tju@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798783763; l=1317;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=B1sgzBxvDagGDx/CV/xGv4y8dTREDTxGdx4SQ985lgU=;
 b=r7/1eS6ZTwV5BOSDXYHdftKVrtZqfkVCcBCBdV39zNBypyBM4b3bkoaMqfO6al7zELVNcmMqD
 6sykSVkdmtiBI5Nnf0dzK0P7itmE46Iwry6OMGHYvDdISCtril8G3TI
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The keymap of this driver has room for 8 rows, but STMPE2401 and
STMPE2403 support 12. Patch 1 sizes the keymap for 12 rows and rejects
a matrix larger than the chip supports. The code of patch 2 is
unchanged from v1. With patch 1 it ignores only rows 12 to 14.

Patch 2 fixes a bug found with a CodeQL-based static analysis tool that
we are developing. Each case was reproduced in a userspace harness
under AddressSanitizer. Not tested on hardware. Compile-tested with
W=1.

I used an LLM to help write the harness and these patches.

Changes in v3, from the Sashiko review of v2:
- Patch 1 checks the matrix size against the limits of the variant
  instead of 12x8. STMPE1601 supports 8 rows.

v2: https://lore.kernel.org/all/20261230-stmpe-keypad-keymap-v2-0-6ffdc4d740d6@gmail.com/
v1: https://lore.kernel.org/all/20261229-stmpe-keypad-keymap-v1-1-7dc35b62b826@gmail.com/
---
Maoyi Xie (2):
      Input: stmpe-keypad - size the keymap for 12 rows
      Input: stmpe-keypad - ignore key data outside the keymap

 drivers/input/keyboard/stmpe-keypad.c | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)
---
base-commit: 295899b6fd1b6aac9399e15c3b5d8265c9282389
change-id: 20261229-stmpe-keypad-keymap-287e0540372c

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

